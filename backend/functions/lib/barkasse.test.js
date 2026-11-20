const test = require("node:test");
const assert = require("node:assert/strict");
const { validateBuchung, toRappen, isoDate } = require("./barkasse-store");
const { createHandler } = require("./barkasse-handler");

const good = { datum: "7.3.2026", art: "ausgabe", betrag: "12,50", beschreibung: " Znüni ", erfasstVon: "Anna" };

test("toRappen rechnet ohne Rundungsfehler", () => {
  assert.equal(toRappen("12,50"), 1250);
  assert.equal(toRappen("12.5"), 1250);
  assert.equal(toRappen("0.05"), 5);
  assert.equal(toRappen(3), 300);
  assert.equal(toRappen("0.1"), 10);
  for (const bad of ["0", "0.00", "-1", "1.234", "x", "", "10000.01"]) {
    assert.equal(toRappen(bad), null, bad);
  }
});

test("isoDate prüft echte Kalendertage", () => {
  assert.equal(isoDate("7.3.2026"), "2026-03-07");
  assert.equal(isoDate("2026-02-28"), "2026-02-28");
  assert.equal(isoDate("31.02.2026"), null);
  assert.equal(isoDate("morgen"), null);
});

test("validateBuchung: Ausgaben negativ, Einnahmen positiv", () => {
  assert.deepEqual(validateBuchung(good).value, {
    datum: "2026-03-07", beschreibung: "Znüni", betragRappen: -1250, erfasstVon: "Anna",
  });
  assert.equal(validateBuchung({ ...good, art: "einnahme" }).value.betragRappen, 1250);
  assert.equal(validateBuchung({ ...good, art: "x" }).error, "invalid_type");
  assert.equal(validateBuchung({ ...good, betrag: "-3" }).error, "invalid_amount");
  assert.equal(validateBuchung({ ...good, beschreibung: "" }).error, "invalid_description");
  assert.equal(validateBuchung({ ...good, erfasstVon: " " }).error, "invalid_name");
  assert.equal(validateBuchung({ ...good, datum: "" }).error, "invalid_date");
});

function fakeStore(overrides = {}) {
  const calls = [];
  return {
    calls,
    list: async () => [{ id: 1, datum: "2026-03-07", beschreibung: "A", betragRappen: 500, erfasstVon: "B" }],
    saldo: async () => 500,
    create: async (v) => (calls.push(["create", v]), { id: 2, ...v }),
    remove: async (id) => (calls.push(["remove", id]), id !== 9),
    ...overrides,
  };
}
const req = (method, path = "", body) =>
  new Request(`https://x.test/api/barkasse${path}`, {
    method,
    headers: { cookie: "auth=ok" },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
const handler = (store) => createHandler(() => store, (c) => c.includes("auth=ok"));

test("ohne Login 401, falsche Methode 405", async () => {
  assert.equal((await createHandler(() => fakeStore(), () => false)(req("GET"))).status, 401);
  assert.equal((await handler(fakeStore())(req("PUT", "?id=1", {}))).status, 405);
});

test("GET liefert Saldo und Buchungen", async () => {
  const body = await (await handler(fakeStore())(req("GET"))).json();
  assert.equal(body.saldoRappen, 500);
  assert.equal(body.buchungen.length, 1);
});

test("POST bucht, DELETE löscht, jeweils mit neuem Saldo", async () => {
  const store = fakeStore();
  const res = await handler(store)(req("POST", "", good));
  assert.equal(res.status, 200);
  assert.equal(store.calls[0][1].betragRappen, -1250);
  assert.equal((await res.json()).saldoRappen, 500);
  assert.equal((await handler(store)(req("POST", "", { ...good, betrag: "x" }))).status, 400);
  assert.equal((await handler(store)(req("DELETE", "?id=1"))).status, 200);
  assert.equal((await handler(store)(req("DELETE", "?id=9"))).status, 404);
  assert.equal((await handler(store)(req("DELETE"))).status, 400);
});

test("Datenbankfehler ergibt 503 ohne Details", async () => {
  const res = await handler(fakeStore({ saldo: async () => { throw Object.assign(new Error("pw"), { code: "08006" }); } }))(req("GET"));
  assert.equal(res.status, 503);
  assert.equal((await res.json()).code, "08006");
});
