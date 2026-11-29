const test = require("node:test");
const assert = require("node:assert/strict");
const { validateSpesen, normalizeIban, parseAmount, buildRow, buildMail, createHandler } = require("./spesen");

// Gültige Beispiel-IBAN (Prüfziffer stimmt).
const IBAN = "CH93 0076 2011 6238 5295 7";
const png = Buffer.from("fakepng").toString("base64");
const good = {
  datum: "07.03.2026",
  name: "Anna Muster",
  betrag: "23.50",
  zweck: "Bastelmaterial",
  iban: IBAN,
  belege: [{ type: "image/png", data: png }],
  version: "0.15.0",
};

test("normalizeIban prüft die Prüfziffer", () => {
  assert.equal(normalizeIban(IBAN), "CH9300762011623852957");
  assert.equal(normalizeIban("ch93 0076 2011 6238 5295 7"), "CH9300762011623852957");
  assert.equal(normalizeIban("CH94 0076 2011 6238 5295 7"), null);
  assert.equal(normalizeIban("hallo"), null);
  assert.equal(normalizeIban(5), null);
});

test("parseAmount akzeptiert Komma und Punkt, höchstens 2 Nachkommastellen", () => {
  assert.equal(parseAmount("23,5"), 23.5);
  assert.equal(parseAmount("23.50"), 23.5);
  assert.equal(parseAmount(12), 12);
  for (const bad of ["0", "-3", "1.234", "abc", "", "10000.01", null]) {
    assert.equal(parseAmount(bad), null, String(bad));
  }
});

test("validateSpesen übernimmt gültige Werte und meldet Fehler", () => {
  const { value } = validateSpesen(good);
  assert.equal(value.datum, "2026-03-07");
  assert.equal(value.betrag, 23.5);
  assert.equal(value.belege[0].filename, "beleg_1.png");
  assert.equal(value.belege[0].content.toString(), "fakepng");
  assert.equal(validateSpesen({ ...good, datum: "x" }).error, "invalid_date");
  assert.equal(validateSpesen({ ...good, name: "" }).error, "invalid_name");
  assert.equal(validateSpesen({ ...good, betrag: "0" }).error, "invalid_amount");
  assert.equal(validateSpesen({ ...good, zweck: " " }).error, "invalid_purpose");
  assert.equal(validateSpesen({ ...good, iban: "CH00" }).error, "invalid_iban");
  assert.equal(validateSpesen({ ...good, belege: [] }).error, "invalid_receipts");
  assert.equal(validateSpesen({ ...good, belege: [{ type: "text/html", data: png }] }).error, "invalid_receipts");
  assert.equal(validateSpesen({ ...good, belege: Array(4).fill(good.belege[0]) }).error, "invalid_receipts");
  const huge = Buffer.alloc(2 * 1024 * 1024 + 1).toString("base64");
  assert.equal(validateSpesen({ ...good, belege: [{ type: "image/jpeg", data: huge }] }).error, "invalid_receipts");
});

test("buildRow und buildMail", () => {
  const s = validateSpesen(good).value;
  assert.deepEqual(buildRow(s, new Date("2026-03-07T10:00:00Z")), [
    "2026-03-07 10:00:00", "2026-03-07", "Anna Muster", "23.50", "Bastelmaterial",
    "CH93 0076 2011 6238 5295 7", 1, "offen", "0.15.0",
  ]);
  const mail = buildMail(s);
  assert.match(mail.subject, /CHF 23\.50/);
  assert.match(mail.text, /CH93 0076/);
  assert.equal(mail.attachments.length, 1);
});

function deps(overrides = {}) {
  const calls = [];
  return {
    calls,
    auth: () => true,
    token: async () => "t",
    append: async (...a) => calls.push(["append", ...a]),
    mail: async (...a) => calls.push(["mail", ...a]),
    recipient: () => "kasse@example.ch",
    ...overrides,
  };
}
const post = (body) => ({ httpMethod: "POST", headers: {}, body: JSON.stringify(body) });

test("Handler mailt zuerst, dann Tabelle", async () => {
  const d = deps();
  const res = await createHandler(d)(post(good));
  assert.equal(res.statusCode, 200);
  assert.deepEqual(JSON.parse(res.body), { ok: true, saved: true });
  assert.equal(d.calls[0][0], "mail");
  assert.equal(d.calls[0][3], "kasse@example.ch");
  assert.equal(d.calls[0][4].length, 1);
  assert.equal(d.calls[1][2], "Spesen");
});

test("Handler: Login, Methode, Eingaben, Base64-Body", async () => {
  assert.equal((await createHandler(deps({ auth: () => false }))(post(good))).statusCode, 401);
  assert.equal((await createHandler(deps())({ httpMethod: "GET", headers: {} })).statusCode, 405);
  const bad = await createHandler(deps())(post({ ...good, iban: "x" }));
  assert.equal(JSON.parse(bad.body).error, "invalid_iban");
  const b64 = { httpMethod: "POST", headers: {}, isBase64Encoded: true, body: Buffer.from(JSON.stringify(good)).toString("base64") };
  assert.equal((await createHandler(deps())(b64)).statusCode, 200);
});

test("Mail-Fehler: nichts gespeichert; Tabellen-Fehler: trotzdem ok", async () => {
  const d = deps({ mail: async () => { throw new Error("smtp"); } });
  const res = await createHandler(d)(post(good));
  assert.equal(res.statusCode, 502);
  assert.equal(d.calls.length, 0);
  const noSheet = await createHandler(deps({ append: async () => { throw new Error("x"); } }))(post(good));
  assert.deepEqual(JSON.parse(noSheet.body), { ok: true, saved: false });
});
