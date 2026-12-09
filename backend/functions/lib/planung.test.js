const test = require("node:test");
const assert = require("node:assert/strict");
const { validateSemester, validateName } = require("./planung-store");
const { createSheets, sheetIdFromLink, cellDate, parseTermin, knownNames } = require("./planung-sheet");
const { createHandler, todayZurich } = require("./planung-handler");

const ID = "1AbCdEfGhIjKlMnOpQrStUvWxYz0123456789";
const LINK = `https://docs.google.com/spreadsheets/d/${ID}/edit#gid=0`;

test("sheetIdFromLink liest die Tabellen-ID", () => {
  assert.equal(sheetIdFromLink(LINK), ID);
  assert.equal(sheetIdFromLink(` https://docs.google.com/spreadsheets/d/${ID} `), ID);
  assert.equal(sheetIdFromLink("https://example.com/spreadsheets/d/" + ID), null);
  assert.equal(sheetIdFromLink("http://docs.google.com/spreadsheets/d/" + ID), null);
  assert.equal(sheetIdFromLink("https://docs.google.com/spreadsheets/d/kurz"), null);
  assert.equal(sheetIdFromLink(42), null);
});

test("validateSemester", () => {
  assert.deepEqual(validateSemester({ name: "  Frühling   2027 ", link: LINK }).value, {
    name: "Frühling 2027",
    sheetId: ID,
  });
  assert.equal(validateSemester({ name: "", link: LINK }).error, "invalid_name");
  assert.equal(validateSemester({ name: "x".repeat(61), link: LINK }).error, "invalid_name");
  assert.equal(validateSemester({ name: "FS", link: "nope" }).error, "invalid_link");
});

test("validateName fasst Leerzeichen zusammen", () => {
  assert.equal(validateName({ name: "  Anna   Muster " }).value.name, "Anna Muster");
  assert.equal(validateName({ name: " " }).error, "invalid_name");
  assert.equal(validateName({ name: "x".repeat(61) }).error, "invalid_name");
});

test("cellDate versteht Text und Sheets-Datumszahlen", () => {
  assert.equal(cellDate("7.3.2026"), "2026-03-07");
  assert.equal(cellDate("2026-03-07"), "2026-03-07");
  assert.equal(cellDate(46088), "2026-03-07"); // 7.3.2026 als Sheets-Datumszahl
  assert.equal(cellDate("30.2.2026"), null);
  assert.equal(cellDate("Datum"), null);
  assert.equal(cellDate(undefined), null);
});

test("todayZurich nutzt Schweizer Zeit", () => {
  // 23:30 UTC am 31.12. ist in Zürich schon Neujahr.
  assert.equal(todayZurich(new Date("2026-12-31T23:30:00Z")), "2027-01-01");
});

// Layout wie im echten Sheet: A Datum, B Hauptleitung, C Hilfsleitung, D Bemerkung.
const sheetRows = () => [
  ["", "Hauptleitung", "Hilfsleitung", ""],
  ["7.8.2026", "Ferien"],
  ["21.8.2026", "Silvan", "Kathrin"],
  ["28.8.2026", "Florian", "Michaela", "Vorbereitung Neuzuzügertag"],
  ["29.8.2026", "Neuzuzügertag"],
  ["6.11.2026", "(Florian)", "(Magdalena)", "evtl. Pippilangstrumpftag"],
  ["13.11.2026", "Silvan"], // Hauptleitung gesetzt, Hilfsleitung offen
  ["20.11.2026", "", ""], // beide offen
  ["Pause"], // kein Datum
];

test("knownNames sammelt Namen aus Zeilen mit Hilfsleitung", () => {
  const known = knownNames(sheetRows().slice(1));
  assert.deepEqual([...known].sort(), ["florian", "kathrin", "magdalena", "michaela", "silvan"]);
});

test("parseTermin unterscheidet Gruppenstunde und Hinweis", () => {
  const rows = sheetRows();
  const known = knownNames(rows.slice(1));
  assert.deepEqual(parseTermin(rows[1], 2, known), {
    id: 2, datum: "2026-08-07", typ: "hinweis", titel: "Ferien", bemerkung: "",
  });
  assert.deepEqual(parseTermin(rows[3], 4, known), {
    id: 4, datum: "2026-08-28", typ: "gruppenstunde", haupt: "Florian", hilfs: "Michaela",
    bemerkung: "Vorbereitung Neuzuzügertag",
  });
  assert.equal(parseTermin(rows[4], 5, known).typ, "hinweis");
  // Nur ein bekannter Name in B: Gruppenstunde mit offener Hilfsleitung.
  assert.deepEqual(parseTermin(rows[6], 7, known), {
    id: 7, datum: "2026-11-13", typ: "gruppenstunde", haupt: "Silvan", hilfs: "", bemerkung: "",
  });
  // Leere Zeile mit Datum: beide Stellen offen.
  assert.deepEqual(parseTermin(rows[7], 8, known), {
    id: 8, datum: "2026-11-20", typ: "gruppenstunde", haupt: "", hilfs: "", bemerkung: "",
  });
  assert.equal(parseTermin(rows[8], 9, known), null);
  assert.equal(parseTermin(rows[0], 1, known), null);
  // Klammern (unsichere Zusage) bleiben im Text.
  assert.equal(parseTermin(rows[5], 6, known).haupt, "(Florian)");
});

// Gefälschtes Sheet.
function fakeSheetRequest(rows) {
  const calls = [];
  const request = async (method, sheetId, path, body) => {
    calls.push([method, path, body]);
    const range = path.split("?")[0];
    if (method === "GET") {
      const one = /^A(\d+):D\1$/.exec(range);
      if (one) return { values: [rows[Number(one[1]) - 1] || []] };
      return { values: rows };
    }
    const cell = /^([A-Z])(\d+)/.exec(range);
    const col = cell[1].charCodeAt(0) - 65;
    const row = rows[Number(cell[2]) - 1];
    row[col] = method === "PUT" ? body.values[0][0] : "";
    return {};
  };
  return { request, calls };
}

test("readTermine: ab heute, nach Datum, mit Zeilennummer", async () => {
  const { request } = fakeSheetRequest(sheetRows());
  const termine = await createSheets(request).readTermine(ID, "2026-08-28");
  assert.deepEqual(
    termine.map((t) => [t.id, t.datum, t.typ]),
    [
      [4, "2026-08-28", "gruppenstunde"],
      [5, "2026-08-29", "hinweis"],
      [6, "2026-11-06", "gruppenstunde"],
      [7, "2026-11-13", "gruppenstunde"],
      [8, "2026-11-20", "gruppenstunde"],
    ],
  );
});

test("addEintrag füllt die gewählte Stelle und prüft Duplikate", async () => {
  const rows = sheetRows();
  const { request, calls } = fakeSheetRequest(rows);
  const sheets = createSheets(request);
  assert.equal(await sheets.addEintrag(ID, 7, "hilfs", "Dora"), "ok");
  assert.deepEqual(calls.at(-1), ["PUT", "C7?valueInputOption=RAW", { values: [["Dora"]] }]);
  assert.equal(await sheets.addEintrag(ID, 8, "haupt", "Eva"), "ok");
  assert.deepEqual(calls.at(-1)[0] + calls.at(-1)[1], "PUTB8?valueInputOption=RAW");
  assert.equal(await sheets.addEintrag(ID, 8, "hilfs", "eva"), "duplicate");
  assert.equal(await sheets.addEintrag(ID, 8, "hilfs", "Silvan"), "ok");
  assert.equal(await sheets.addEintrag(ID, 8, "hilfs", "Zoe"), "taken");
  assert.equal(await sheets.addEintrag(ID, 9, "haupt", "X"), "not_found"); // kein Datum
  assert.equal(await sheets.addEintrag(ID, 1, "haupt", "X"), "not_found"); // Kopfzeile
  assert.equal(await sheets.addEintrag(ID, 9999, "haupt", "X"), "not_found");
  assert.equal(await sheets.addEintrag(ID, 7, "chef", "X"), "not_found");
  // Formeln werden roh als Text geschrieben; (Florian) zählt als Florian.
  assert.equal(await sheets.addEintrag(ID, 2, "hilfs", "=1+1"), "ok");
  assert.deepEqual(calls.at(-1)[2], { values: [["=1+1"]] });
  assert.equal(await sheets.addEintrag(ID, 6, "haupt", "florian"), "duplicate");
});

test("removeEintrag leert nur die Zelle mit dem Namen", async () => {
  const rows = sheetRows();
  const { request, calls } = fakeSheetRequest(rows);
  const sheets = createSheets(request);
  assert.equal(await sheets.removeEintrag(ID, 4, "hilfs", "michaela"), true);
  assert.deepEqual(calls.at(-1).slice(0, 2), ["POST", "C4:clear"]);
  assert.equal(await sheets.removeEintrag(ID, 4, "hilfs", "Michaela"), false);
  assert.equal(await sheets.removeEintrag(ID, 4, "haupt", "Silvan"), false); // anderer Name
  assert.equal(await sheets.removeEintrag(ID, 9, "haupt", "X"), false);
  // Klammern und doppelte Leerzeichen im Sheet verhindern das Austragen nicht.
  assert.equal(await sheets.removeEintrag(ID, 6, "haupt", "Florian"), true);
  rows[7][1] = "Eva  Muster";
  assert.equal(await sheets.removeEintrag(ID, 8, "haupt", "Eva Muster"), true);
});

function fakeStore(overrides = {}) {
  const calls = [];
  return {
    calls,
    listSemester: async () => [
      { id: 2, name: "Frühling 2027", sheetId: ID },
      { id: 1, name: "Herbst 2026", sheetId: "alt" },
    ],
    createSemester: async (v) => (calls.push(["createSemester", v]), 3),
    removeSemester: async (id) => (calls.push(["removeSemester", id]), id !== 9),
    ...overrides,
  };
}

function fakeSheets(overrides = {}) {
  const calls = [];
  return {
    calls,
    check: async (id) => calls.push(["check", id]),
    readTermine: async (id, ab) => (
      calls.push(["readTermine", id, ab]),
      [{ id: 3, datum: "2026-12-05", typ: "gruppenstunde", haupt: "", hilfs: "", bemerkung: "" }]
    ),
    addEintrag: async (id, zeile, rolle, name) => (
      calls.push(["addEintrag", id, zeile, rolle, name]),
      zeile === 9 ? "not_found" : name === "Dup" ? "duplicate" : name === "Spät" ? "taken" : "ok"
    ),
    removeEintrag: async (id, zeile, rolle, name) => (calls.push(["removeEintrag", id, zeile, rolle, name]), zeile !== 9),
    ...overrides,
  };
}

const req = (method, path = "", body) =>
  new Request(`https://x.test/api/planung${path}`, {
    method,
    headers: { cookie: "auth=ok" },
    body: body === undefined ? undefined : JSON.stringify(body),
  });

function handler({ store = fakeStore(), sheets = fakeSheets(), admin = true } = {}) {
  return createHandler({
    getStore: () => store,
    getSheets: () => sheets,
    isAuthed: (c) => c.includes("auth=ok"),
    isAdmin: async () => admin,
    today: () => "2026-03-01",
    konto: "bot@example.iam",
  });
}

test("ohne Login 401", async () => {
  const h = createHandler({ getStore: fakeStore, getSheets: fakeSheets, isAuthed: () => false });
  assert.equal((await h(req("GET"))).status, 401);
});

test("GET liest das neuste Semester ab heute", async () => {
  const sheets = fakeSheets();
  const body = await (await handler({ sheets })(req("GET"))).json();
  assert.equal(body.aktiv, 2);
  assert.deepEqual(body.semester, [{ id: 2, name: "Frühling 2027" }, { id: 1, name: "Herbst 2026" }]);
  assert.equal(body.termine.length, 1);
  assert.deepEqual(sheets.calls[0], ["readTermine", ID, "2026-03-01"]);
});

test("GET mit Semester, ohne Semester und mit unbekanntem Semester", async () => {
  const sheets = fakeSheets();
  assert.equal((await (await handler({ sheets })(req("GET", "?semester=1"))).json()).aktiv, 1);
  assert.deepEqual(sheets.calls[0], ["readTermine", "alt", "2026-03-01"]);
  assert.equal((await handler()(req("GET", "?semester=7"))).status, 404);
  assert.equal((await handler()(req("GET", "?semester=x"))).status, 400);
  const leer = await (await handler({ store: fakeStore({ listSemester: async () => [] }) })(req("GET"))).json();
  assert.deepEqual([leer.aktiv, leer.termine], [null, []]);
});

test("nur_semester liest das Sheet nicht und nennt das Konto", async () => {
  const sheets = fakeSheets();
  const body = await (await handler({ sheets })(req("GET", "?nur_semester=1"))).json();
  assert.equal(body.konto, "bot@example.iam");
  assert.equal(body.semester.length, 2);
  assert.deepEqual(sheets.calls, []);
});

test("Semester hinzufügen und entfernen", async () => {
  const store = fakeStore();
  const sheets = fakeSheets();
  const ok = await handler({ store, sheets })(req("POST", "", { name: "Herbst 2027", link: LINK }));
  assert.equal(ok.status, 200);
  assert.deepEqual(sheets.calls[0], ["check", ID]);
  assert.deepEqual(store.calls.at(-1), ["createSemester", { name: "Herbst 2027", sheetId: ID }]);
  assert.equal((await handler({ store })(req("POST", "", { name: "X", link: "nope" }))).status, 400);
  assert.equal((await handler({ store })(req("DELETE", "?semester=1"))).status, 200);
  assert.equal((await handler({ store })(req("DELETE", "?semester=9"))).status, 404);
  assert.equal((await handler({ store })(req("DELETE"))).status, 400);
});

test("nicht lesbares Sheet wird beim Hinzufügen abgelehnt", async () => {
  const store = fakeStore();
  const sheets = fakeSheets({ check: async () => { throw Object.assign(new Error("x"), { code: "sheets_403" }); } });
  const res = await handler({ store, sheets })(req("POST", "", { name: "X", link: LINK }));
  assert.equal(res.status, 400);
  assert.deepEqual(await res.json(), { ok: false, error: "sheet_unreachable", code: "sheets_403" });
  assert.deepEqual(store.calls, []);
});

test("Semester verwalten nur als Admin", async () => {
  const store = fakeStore();
  const h = handler({ store, admin: false });
  const post = await h(req("POST", "", { name: "X", link: LINK }));
  assert.equal(post.status, 403);
  assert.equal((await post.json()).error, "admin_required");
  assert.equal((await h(req("DELETE", "?semester=1"))).status, 403);
  assert.deepEqual(store.calls, []);
  // Lesen, ein- und austragen bleiben ohne Admin möglich.
  assert.equal((await h(req("GET"))).status, 200);
  assert.equal((await h(req("POST", "?semester=2&zeile=3&rolle=haupt", { name: "Anna" }))).status, 200);
  assert.equal((await h(req("DELETE", "?semester=2&zeile=3&rolle=haupt&name=Anna"))).status, 200);
});

test("ein- und austragen", async () => {
  const sheets = fakeSheets();
  const h = handler({ sheets });
  const url = "?semester=2&zeile=3&rolle=hilfs";
  assert.equal((await h(req("POST", url, { name: "Anna" }))).status, 200);
  assert.deepEqual(sheets.calls.at(-1), ["addEintrag", ID, 3, "hilfs", "Anna"]);
  const dup = await h(req("POST", url, { name: "Dup" }));
  assert.equal(dup.status, 409);
  assert.equal((await dup.json()).error, "duplicate");
  const taken = await h(req("POST", url, { name: "Spät" }));
  assert.equal(taken.status, 409);
  assert.equal((await taken.json()).error, "taken");
  assert.equal((await h(req("POST", "?semester=2&zeile=9&rolle=haupt", { name: "A" }))).status, 404);
  assert.equal((await h(req("POST", "?semester=7&zeile=3&rolle=haupt", { name: "A" }))).status, 404);
  assert.equal((await h(req("POST", "?semester=2&zeile=x&rolle=haupt", { name: "A" }))).status, 400);
  assert.equal((await h(req("POST", "?semester=2&zeile=3&rolle=chef", { name: "A" }))).status, 400);
  assert.equal((await h(req("POST", url, { name: "" }))).status, 400);
  assert.equal((await h(req("DELETE", `${url}&name=Anna`))).status, 200);
  assert.deepEqual(sheets.calls.at(-1), ["removeEintrag", ID, 3, "hilfs", "Anna"]);
  assert.equal((await h(req("DELETE", "?semester=2&zeile=9&rolle=haupt&name=Anna"))).status, 404);
  assert.equal((await h(req("DELETE", url))).status, 400);
  assert.equal((await h(req("DELETE", "?semester=2&zeile=3&name=Anna"))).status, 400);
});

test("Fehler beim Lesen ergibt 503 mit Code", async () => {
  const sheets = fakeSheets({ readTermine: async () => { throw Object.assign(new Error("x"), { code: "sheets_403" }); } });
  const res = await handler({ sheets })(req("GET"));
  assert.equal(res.status, 503);
  assert.equal((await res.json()).code, "sheets_403");
});
