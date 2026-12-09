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
    id: 2, datum: "2026-08-07", typ: "hinweis", titel: "Ferien", bemerkung: "", verlauf: "",
  });
  assert.deepEqual(parseTermin(rows[3], 4, known), {
    id: 4, datum: "2026-08-28", typ: "gruppenstunde", haupt: "Florian", hilfs: "Michaela",
    bemerkung: "Vorbereitung Neuzuzügertag", verlauf: "", ausfall: "",
  });
  assert.equal(parseTermin(rows[4], 5, known).typ, "hinweis");
  // Nur ein bekannter Name in B: Gruppenstunde mit offener Hilfsleitung.
  assert.deepEqual(parseTermin(rows[6], 7, known), {
    id: 7, datum: "2026-11-13", typ: "gruppenstunde", haupt: "Silvan", hilfs: "", bemerkung: "", verlauf: "", ausfall: "",
  });
  // Leere Zeile mit Datum: beide Stellen offen.
  assert.deepEqual(parseTermin(rows[7], 8, known), {
    id: 8, datum: "2026-11-20", typ: "gruppenstunde", haupt: "", hilfs: "", bemerkung: "", verlauf: "", ausfall: "",
  });
  assert.equal(parseTermin(rows[8], 9, known), null);
  assert.equal(parseTermin(rows[0], 1, known), null);
  // Klammern (unsichere Zusage) bleiben im Text.
  assert.equal(parseTermin(rows[5], 6, known).haupt, "(Florian)");
});

// Gefälschtes Sheet: speichert Zellen wie das echte (batchUpdate und PUT).
function fakeSheetRequest(rows) {
  const calls = [];
  const setCell = (a1, value) => {
    const cell = /^([A-Z])(\d+)$/.exec(a1);
    const row = rows[Number(cell[2]) - 1] || (rows[Number(cell[2]) - 1] = []);
    row[cell[1].charCodeAt(0) - 65] = value;
  };
  const request = async (method, sheetId, path, body) => {
    calls.push([method, path, body]);
    const range = path.split("?")[0];
    if (method === "GET") {
      const one = /^A(\d+):[EF]\1$/.exec(range);
      if (one) return { values: [rows[Number(one[1]) - 1] || []] };
      return { values: rows };
    }
    if (path === ":batchUpdate") {
      for (const d of body.data) setCell(d.range, d.values[0][0]);
    } else if (method === "PUT") {
      const m = /^A(\d+):E\1$/.exec(range);
      rows[Number(m[1]) - 1] = body.values[0];
    }
    return {};
  };
  return { request, calls };
}

const NOW = "09.12.2026 14:05";
const sheetsFor = (rows) => {
  const f = fakeSheetRequest(rows);
  return { sheets: createSheets(f.request, () => NOW), ...f };
};

test("readTermine: ab heute, nach Datum, mit Zeilennummer und Verlauf", async () => {
  const rows = sheetRows();
  rows[3][4] = "01.08.2026 10:00 Anna: Hilfsleitung Michaela eingetragen";
  const { sheets } = sheetsFor(rows);
  const termine = await sheets.readTermine(ID, "2026-08-28");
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
  assert.equal(termine[0].verlauf, "01.08.2026 10:00 Anna: Hilfsleitung Michaela eingetragen");
});

test("addEintrag füllt die gewählte Stelle, prüft Duplikate und schreibt den Verlauf", async () => {
  const rows = sheetRows();
  const { sheets, calls } = sheetsFor(rows);
  assert.equal(await sheets.addEintrag(ID, 7, "hilfs", "Dora"), "ok");
  assert.equal(rows[6][2], "Dora");
  assert.equal(rows[6][4], `${NOW} Dora: als Hilfsleitung eingetragen`);
  assert.equal(calls.at(-1)[2].valueInputOption, "RAW");
  assert.equal(await sheets.addEintrag(ID, 8, "haupt", "Eva"), "ok");
  assert.equal(rows[7][1], "Eva");
  assert.equal(await sheets.addEintrag(ID, 8, "hilfs", "eva"), "duplicate");
  assert.equal(await sheets.addEintrag(ID, 8, "hilfs", "Silvan"), "ok");
  // Der Verlauf wächst mit jeder Änderung.
  assert.equal(rows[7][4].split("\n").length, 2);
  assert.equal(await sheets.addEintrag(ID, 8, "hilfs", "Zoe"), "taken");
  assert.equal(await sheets.addEintrag(ID, 9, "haupt", "X"), "not_found"); // kein Datum
  assert.equal(await sheets.addEintrag(ID, 1, "haupt", "X"), "not_found"); // Kopfzeile
  assert.equal(await sheets.addEintrag(ID, 9999, "haupt", "X"), "not_found");
  assert.equal(await sheets.addEintrag(ID, 7, "chef", "X"), "not_found");
  // Formeln werden roh als Text geschrieben; (Florian) zählt als Florian.
  assert.equal(await sheets.addEintrag(ID, 2, "hilfs", "=1+1"), "ok");
  assert.equal(rows[1][2], "=1+1");
  assert.equal(await sheets.addEintrag(ID, 6, "haupt", "florian"), "duplicate");
});

test("removeEintrag leert nur die Zelle mit dem Namen und vermerkt den Grund", async () => {
  const rows = sheetRows();
  const { sheets } = sheetsFor(rows);
  assert.equal(await sheets.removeEintrag(ID, 4, "hilfs", "michaela", "Anna", "krank"), true);
  assert.equal(rows[3][2], "");
  assert.equal(rows[3][4], `${NOW} Anna: Hilfsleitung Michaela ausgetragen (krank)`);
  assert.equal(await sheets.removeEintrag(ID, 4, "hilfs", "Michaela", "Anna", "x"), false);
  assert.equal(await sheets.removeEintrag(ID, 4, "haupt", "Silvan", "Anna", "x"), false); // anderer Name
  assert.equal(await sheets.removeEintrag(ID, 9, "haupt", "X", "Anna", "x"), false);
  // Klammern und doppelte Leerzeichen im Sheet verhindern das Austragen nicht.
  assert.equal(await sheets.removeEintrag(ID, 6, "haupt", "Florian", "Anna", "x"), true);
  rows[7][1] = "Eva  Muster";
  assert.equal(await sheets.removeEintrag(ID, 8, "haupt", "Eva Muster", "Anna", "x"), true);
});

test("wechsel ersetzt die Person und prüft den alten Stand", async () => {
  const rows = sheetRows();
  const { sheets } = sheetsFor(rows);
  assert.equal(await sheets.wechsel(ID, 4, "haupt", "Florian", "Tobias", "Anna", "krank"), "ok");
  assert.equal(rows[3][1], "Tobias");
  assert.equal(rows[3][4], `${NOW} Anna: Hauptleitung Florian zu Tobias gewechselt (krank)`);
  assert.equal(await sheets.wechsel(ID, 4, "haupt", "Florian", "Zoe", "Anna", "x"), "changed");
  assert.equal(await sheets.wechsel(ID, 4, "haupt", "Tobias", "Michaela", "Anna", "x"), "duplicate");
  assert.equal(await sheets.wechsel(ID, 9, "haupt", "A", "B", "Anna", "x"), "not_found");
});

test("setBemerkung ändert Bemerkung und bei Hinweisen den Text", async () => {
  const rows = sheetRows();
  const { sheets } = sheetsFor(rows);
  assert.equal(await sheets.setBemerkung(ID, 4, { bemerkung: "Treffpunkt Bahnhof" }, "Anna", "Ort geändert"), "ok");
  assert.equal(rows[3][3], "Treffpunkt Bahnhof");
  assert.match(rows[3][4], /Bemerkung geändert zu "Treffpunkt Bahnhof" \(Ort geändert\)$/);
  assert.equal(await sheets.setBemerkung(ID, 2, { bemerkung: "", titel: "Herbstferien" }, "Anna", "genauer"), "ok");
  assert.equal(rows[1][1], "Herbstferien");
  // Bei einer Gruppenstunde (Hilfsleitung gesetzt) bleibt B unberührt.
  await sheets.setBemerkung(ID, 3, { bemerkung: "x", titel: "Ferien" }, "Anna", "x");
  assert.equal(rows[2][1], "Silvan");
  assert.equal(await sheets.setBemerkung(ID, 9, { bemerkung: "x" }, "Anna", "x"), "not_found");
});

test("Ausfall: setzen, anzeigen, keine Eintragung, aufheben", async () => {
  const rows = sheetRows();
  const { sheets } = sheetsFor(rows);
  assert.equal(await sheets.setAusfall(ID, 4, true, "Anna", "zu wenig Leitende"), "ok");
  assert.equal(rows[3][5], "zu wenig Leitende");
  assert.equal(rows[3][4], `${NOW} Anna: Gruppenstunde fällt aus (zu wenig Leitende)`);
  const termine = await sheets.readTermine(ID, "2026-08-28");
  assert.equal(termine.find((t) => t.id === 4).ausfall, "zu wenig Leitende");
  assert.equal(termine.find((t) => t.id === 7).ausfall, "");
  // Bei einer ausfallenden Gruppenstunde trägt sich niemand ein.
  assert.equal(await sheets.addEintrag(ID, 4, "haupt", "Neu"), "taken");
  rows[7][1] = "";
  assert.equal(await sheets.setAusfall(ID, 8, true, "Anna", "Ferien"), "ok");
  assert.equal(await sheets.addEintrag(ID, 8, "haupt", "Neu"), "cancelled");
  assert.equal(await sheets.setAusfall(ID, 4, false, "Anna", "doch genug"), "ok");
  assert.equal(rows[3][5], "");
  assert.match(rows[3][4], /Gruppenstunde findet doch statt \(doch genug\)$/);
  assert.equal(await sheets.setAusfall(ID, 9, true, "Anna", "x"), "not_found");
});

test("addTermin hängt eine neue Zeile an", async () => {
  const rows = sheetRows();
  const n = rows.length;
  const { sheets } = sheetsFor(rows);
  assert.equal(await sheets.addTermin(ID, { datum: "2026-12-18", typ: "gruppenstunde", titel: "", bemerkung: "evtl. Feier" }, "Anna"), "ok");
  assert.deepEqual(rows[n], ["18.12.2026", "", "", "evtl. Feier", `${NOW} Anna: Termin angelegt`]);
  assert.equal(await sheets.addTermin(ID, { datum: "2026-12-24", typ: "hinweis", titel: "Weihnachtsverkauf", bemerkung: "" }, "Anna"), "ok");
  assert.equal(rows[n + 1][1], "Weihnachtsverkauf");
  const termine = await sheets.readTermine(ID, "2026-12-01");
  assert.deepEqual(termine.map((t) => t.typ), ["gruppenstunde", "hinweis"]);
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
  const rec = (name, result) => async (...args) => (calls.push([name, ...args]), result(...args));
  return {
    calls,
    check: rec("check", () => undefined),
    readTermine: rec("readTermine", () => [
      { id: 3, datum: "2026-12-05", typ: "gruppenstunde", haupt: "", hilfs: "", bemerkung: "", verlauf: "" },
    ]),
    addEintrag: rec("addEintrag", (id, zeile, rolle, name) =>
      zeile === 9 ? "not_found" : name === "Dup" ? "duplicate" : name === "Spät" ? "taken" : "ok"),
    removeEintrag: rec("removeEintrag", (id, zeile) => zeile !== 9),
    setAusfall: rec("setAusfall", (id, zeile) => (zeile === 9 ? "not_found" : "ok")),
    wechsel: rec("wechsel", (id, zeile, rolle, alt) => (zeile === 9 ? "not_found" : alt === "Alt" ? "changed" : "ok")),
    setBemerkung: rec("setBemerkung", (id, zeile) => (zeile === 9 ? "not_found" : "ok")),
    addTermin: rec("addTermin", () => "ok"),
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

test("Semester verwalten nur als Admin, Änderungen im Sheet für alle", async () => {
  const store = fakeStore();
  const h = handler({ store, admin: false });
  const post = await h(req("POST", "", { name: "X", link: LINK }));
  assert.equal(post.status, 403);
  assert.equal((await post.json()).error, "admin_required");
  assert.equal((await h(req("DELETE", "?semester=1"))).status, 403);
  assert.deepEqual(store.calls, []);
  assert.equal((await h(req("GET"))).status, 200);
  assert.equal((await h(req("POST", "?semester=2", { aktion: "eintragen", zeile: 3, rolle: "haupt", name: "Anna" }))).status, 200);
});

const post = (h, body, query = "?semester=2") => h(req("POST", query, body));

test("eintragen", async () => {
  const sheets = fakeSheets();
  const h = handler({ sheets });
  const base = { aktion: "eintragen", zeile: 3, rolle: "hilfs" };
  assert.equal((await post(h, { ...base, name: "Anna" })).status, 200);
  assert.deepEqual(sheets.calls.at(-1), ["addEintrag", ID, 3, "hilfs", "Anna"]);
  const dup = await post(h, { ...base, name: "Dup" });
  assert.equal(dup.status, 409);
  assert.equal((await dup.json()).error, "duplicate");
  assert.equal((await (await post(h, { ...base, name: "Spät" })).json()).error, "taken");
  assert.equal((await post(h, { ...base, zeile: 9, name: "A" })).status, 404);
  assert.equal((await post(h, { ...base, name: "A" }, "?semester=7")).status, 404);
  assert.equal((await post(h, { ...base, zeile: "x", name: "A" })).status, 400);
  assert.equal((await post(h, { ...base, rolle: "chef", name: "A" })).status, 400);
  assert.equal((await post(h, { ...base, name: "" })).status, 400);
  assert.equal((await post(h, { aktion: "unbekannt" })).status, 400);
});

test("austragen und wechseln verlangen Name und Grund", async () => {
  const sheets = fakeSheets();
  const h = handler({ sheets });
  const aus = { aktion: "austragen", zeile: 3, rolle: "haupt", name: "Anna", von: "Ben", grund: "krank" };
  assert.equal((await post(h, aus)).status, 200);
  assert.deepEqual(sheets.calls.at(-1), ["removeEintrag", ID, 3, "haupt", "Anna", "Ben", "krank"]);
  assert.equal((await (await post(h, { ...aus, grund: " " })).json()).error, "invalid_reason");
  assert.equal((await (await post(h, { ...aus, von: "" })).json()).error, "invalid_by");
  assert.equal((await post(h, { ...aus, zeile: 9 })).status, 404);

  const wech = { aktion: "wechseln", zeile: 3, rolle: "haupt", alt: "Anna", neu: "Ben", von: "Ben", grund: "Tausch" };
  assert.equal((await post(h, wech)).status, 200);
  assert.deepEqual(sheets.calls.at(-1), ["wechsel", ID, 3, "haupt", "Anna", "Ben", "Ben", "Tausch"]);
  assert.equal((await (await post(h, { ...wech, alt: "Alt" })).json()).error, "changed");
  assert.equal((await (await post(h, { ...wech, grund: "" })).json()).error, "invalid_reason");
  assert.equal((await (await post(h, { ...wech, neu: "" })).json()).error, "invalid_name");
});

test("Bemerkung ändern", async () => {
  const sheets = fakeSheets();
  const h = handler({ sheets });
  const body = { aktion: "bemerkung", zeile: 3, bemerkung: " Treffpunkt  Bahnhof ", von: "Ben", grund: "Ort" };
  assert.equal((await post(h, body)).status, 200);
  assert.deepEqual(sheets.calls.at(-1), ["setBemerkung", ID, 3, { bemerkung: "Treffpunkt Bahnhof", titel: undefined }, "Ben", "Ort"]);
  assert.equal((await post(h, { ...body, bemerkung: "", titel: "Ferien" })).status, 200);
  assert.equal((await (await post(h, { ...body, titel: " " })).json()).error, "invalid_title");
  assert.equal((await (await post(h, { ...body, bemerkung: "x".repeat(201) })).json()).error, "invalid_note");
  assert.equal((await (await post(h, { ...body, grund: "" })).json()).error, "invalid_reason");
});

test("Ausfall melden und aufheben", async () => {
  const sheets = fakeSheets();
  const h = handler({ sheets });
  const body = { aktion: "ausfall", zeile: 3, ausfall: true, von: "Ben", grund: "Ferien" };
  assert.equal((await post(h, body)).status, 200);
  assert.deepEqual(sheets.calls.at(-1), ["setAusfall", ID, 3, true, "Ben", "Ferien"]);
  assert.equal((await post(h, { ...body, ausfall: false, grund: "findet statt" })).status, 200);
  assert.equal((await (await post(h, { ...body, grund: "" })).json()).error, "invalid_reason");
  assert.equal((await (await post(h, { ...body, von: "" })).json()).error, "invalid_by");
  assert.equal((await (await post(h, { ...body, ausfall: "ja" })).json()).error, "invalid_id");
  assert.equal((await post(h, { ...body, zeile: 9 })).status, 404);
});

test("Termin anlegen", async () => {
  const sheets = fakeSheets();
  const h = handler({ sheets });
  const body = { aktion: "termin", datum: "18.12.2026", typ: "gruppenstunde", bemerkung: "Feier", von: "Ben" };
  assert.equal((await post(h, body)).status, 200);
  assert.deepEqual(sheets.calls.at(-1), ["addTermin", ID, { datum: "2026-12-18", typ: "gruppenstunde", titel: "", bemerkung: "Feier" }, "Ben"]);
  assert.equal((await post(h, { ...body, typ: "hinweis", titel: "Ferien" })).status, 200);
  assert.equal((await (await post(h, { ...body, typ: "hinweis" })).json()).error, "invalid_title");
  assert.equal((await (await post(h, { ...body, datum: "1.1.2026" })).json()).error, "date_in_past");
  assert.equal((await (await post(h, { ...body, datum: "x" })).json()).error, "invalid_date");
  assert.equal((await (await post(h, { ...body, typ: "x" })).json()).error, "invalid_type");
  assert.equal((await (await post(h, { ...body, von: "" })).json()).error, "invalid_by");
  const full = fakeSheets({ addTermin: async () => "full" });
  assert.equal((await post(handler({ sheets: full }), body)).status, 409);
});

test("Fehler beim Lesen ergibt 503 mit Code", async () => {
  const sheets = fakeSheets({ readTermine: async () => { throw Object.assign(new Error("x"), { code: "sheets_403" }); } });
  const res = await handler({ sheets })(req("GET"));
  assert.equal(res.status, 503);
  assert.equal((await res.json()).code, "sheets_403");
});
