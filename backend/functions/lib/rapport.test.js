const test = require("node:test");
const assert = require("node:assert/strict");
const { validateRapport, buildRow, buildMail, createHandler } = require("./rapport");

const good = {
  datum: "7.3.2026",
  gruppe: " Wölfe ",
  hauptleitung: "Anna",
  leitende: "Ben, Chiara",
  anzahlKinder: 12,
  dynamik: 2,
  programm: "Geländespiel im Wald",
  bemerkungen: "",
  version: "0.15.0",
};

test("validateRapport übernimmt gültige Werte und normalisiert das Datum", () => {
  const { value } = validateRapport(good);
  assert.equal(value.datum, "2026-03-07");
  assert.equal(value.gruppe, "Wölfe");
  assert.equal(value.anzahlKinder, 12);
  assert.equal(validateRapport({ ...good, datum: "2026-03-07" }).value.datum, "2026-03-07");
  assert.equal(validateRapport({ ...good, bemerkungen: undefined }).value.bemerkungen, "");
});

test("validateRapport meldet fehlende oder falsche Felder", () => {
  assert.equal(validateRapport({ ...good, datum: "gestern" }).error, "invalid_date");
  assert.equal(validateRapport({ ...good, gruppe: " " }).error, "invalid_group");
  assert.equal(validateRapport({ ...good, hauptleitung: "" }).error, "invalid_main_leader");
  assert.equal(validateRapport({ ...good, leitende: 3 }).error, "invalid_leaders");
  assert.equal(validateRapport({ ...good, leitende: undefined }).value.leitende, "");
  assert.equal(validateRapport({ ...good, dynamik: 0 }).error, "invalid_dynamics");
  assert.equal(validateRapport({ ...good, dynamik: 6 }).error, "invalid_dynamics");
  assert.equal(validateRapport({ ...good, anzahlKinder: -1 }).error, "invalid_count");
  assert.equal(validateRapport({ ...good, anzahlKinder: 2.5 }).error, "invalid_count");
  assert.equal(validateRapport({ ...good, programm: "" }).error, "invalid_program");
  assert.equal(validateRapport({ ...good, bemerkungen: 5 }).error, "invalid_notes");
  assert.equal(validateRapport(null).error, "invalid_date");
});

test("buildRow und buildMail enthalten alle Angaben", () => {
  const r = validateRapport({ ...good, bemerkungen: "Regen" }).value;
  const row = buildRow(r, new Date("2026-03-07T18:30:00Z"));
  assert.deepEqual(row, [
    "2026-03-07 18:30:00", "2026-03-07", "Anna", "Anna", "", 12,
    "Ben, Chiara", 2, "Regen", "0.15.0", "",
    "Wölfe", "Geländespiel im Wald",
  ]);
  // Spalten wie die Überschriften im Blatt "Reporting".
  const SHEET = {
    melder: 2, hilfsleitung: 4, zusaetzlicheLeiter: 6, appVersion: 9, email: 10, gruppe: 11, programm: 12,
  };
  assert.equal(row[SHEET.melder], "Anna");
  assert.equal(row[SHEET.hilfsleitung], "");
  assert.equal(row[SHEET.zusaetzlicheLeiter], "Ben, Chiara");
  assert.equal(row[SHEET.appVersion], "0.15.0");
  assert.equal(row[SHEET.email], "");
  assert.equal(row[SHEET.gruppe], "Wölfe");
  assert.equal(row[SHEET.programm], "Geländespiel im Wald");
  // Spalten, die der monatliche Export liest (COL in monthly-export.js).
  const COL = { DATUM: 1, HL: 3, KINDER: 5, DYNAMIK: 7, BEMERKUNGEN: 8 };
  assert.equal(row[COL.DATUM], "2026-03-07");
  assert.equal(row[COL.HL], "Anna");
  assert.equal(row[COL.KINDER], 12);
  assert.equal(row[COL.DYNAMIK], 2);
  assert.equal(row[COL.BEMERKUNGEN], "Regen");
  const mail = buildMail(r);
  assert.match(mail.subject, /Wölfe/);
  assert.match(mail.text, /Geländespiel im Wald/);
  assert.match(mail.text, /Bemerkungen:\nRegen/);
});

function deps(overrides = {}) {
  const calls = [];
  return {
    calls,
    auth: () => true,
    token: async () => "t",
    append: async (...a) => calls.push(["append", ...a]),
    mail: async (...a) => calls.push(["mail", ...a]),
    ...overrides,
  };
}

const post = (body) => ({ httpMethod: "POST", headers: {}, body: JSON.stringify(body) });

test("Handler speichert, mailt und antwortet ok", async () => {
  const d = deps();
  const res = await createHandler(d)(post(good));
  assert.equal(res.statusCode, 200);
  assert.deepEqual(JSON.parse(res.body), { ok: true, mailSent: true });
  assert.equal(d.calls[0][2], "Reporting");
  assert.equal(d.calls[1][0], "mail");
});

test("Handler verlangt Login und gültige Eingaben", async () => {
  assert.equal((await createHandler(deps({ auth: () => false }))(post(good))).statusCode, 401);
  assert.equal((await createHandler(deps())({ httpMethod: "GET", headers: {} })).statusCode, 405);
  const bad = await createHandler(deps())(post({ ...good, programm: "" }));
  assert.equal(bad.statusCode, 400);
  assert.equal(JSON.parse(bad.body).error, "invalid_program");
});

test("Mail-Fehler bricht das Speichern nicht ab, Tabellen-Fehler schon", async () => {
  const noMail = await createHandler(deps({ mail: async () => { throw new Error("smtp"); } }))(post(good));
  assert.equal(noMail.statusCode, 200);
  assert.equal(JSON.parse(noMail.body).mailSent, false);
  const noSheet = await createHandler(deps({ append: async () => { throw new Error("x"); } }))(post(good));
  assert.equal(noSheet.statusCode, 500);
});
