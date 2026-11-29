const test = require("node:test");
const assert = require("node:assert/strict");
const { createHandler } = require("./schublade-handler");
const { MAX_ITEMS } = require("./einkauf-store");

const codes = {
  7: { id: 7, artikel: "Milch", menge: "2 l", ohneLogin: false, mengeFrei: false },
  8: { id: 8, artikel: "Zucker", menge: "1 kg", ohneLogin: true, mengeFrei: true },
};

function stores(overrides = {}) {
  const added = [];
  return {
    added,
    vorlagen: { get: async (id) => codes[id] || null },
    einkauf: {
      count: async () => 0,
      create: async (v) => (added.push(v), { id: 1, ...v }),
      ...overrides,
    },
  };
}
const req = (method, query, body, cookie) =>
  new Request(`https://x.test/api/schublade${query}`, {
    method,
    headers: cookie ? { cookie } : {},
    body: body === undefined ? undefined : JSON.stringify(body),
  });
const handler = (s) => createHandler(() => s, (c) => c.includes("auth=ok"));

test("Code mit Anmeldung: ohne Login 401, mit Login lesbar", async () => {
  const s = stores();
  const res = await handler(s)(req("GET", "?id=7"));
  assert.equal(res.status, 401);
  assert.equal((await res.json()).error, "login_required");
  const ok = await (await handler(s)(req("GET", "?id=7", undefined, "auth=ok"))).json();
  assert.deepEqual(ok.vorlage, { id: 7, artikel: "Milch", menge: "2 l", mengeFrei: false });
  assert.equal((await handler(s)(req("POST", "?id=7", {}))).status, 401);
  assert.equal(s.added.length, 0);
});

test("Code ohne Anmeldung: lesen und hinzufügen ohne Login", async () => {
  const s = stores();
  const got = await (await handler(s)(req("GET", "?id=8"))).json();
  assert.equal(got.vorlage.artikel, "Zucker");
  assert.equal(got.vorlage.mengeFrei, true);
  assert.equal(got.vorlage.ohneLogin, undefined);
  const res = await handler(s)(req("POST", "?id=8", { menge: " 3 kg " }));
  assert.deepEqual(await res.json(), { ok: true, artikel: "Zucker", menge: "3 kg" });
  assert.deepEqual(s.added.at(-1), { artikel: "Zucker", menge: "3 kg", erledigt: false });
});

test("Menge: leer ergibt Vorgabe, ohne mengeFrei zählt immer die Vorgabe", async () => {
  const s = stores();
  await handler(s)(req("POST", "?id=8", { menge: "" }));
  assert.equal(s.added.at(-1).menge, "1 kg");
  await handler(s)(req("POST", "?id=7", { menge: "99 l" }, "auth=ok"));
  assert.equal(s.added.at(-1).menge, "2 l");
  const bad = await handler(s)(req("POST", "?id=8", { menge: "x".repeat(41) }));
  assert.equal((await bad.json()).error, "invalid_amount");
  const badType = await handler(s)(req("POST", "?id=8", { menge: 3 }));
  assert.equal(badType.status, 400);
});

test("unbekannter Code, falsche Nummer, volle Liste, falsche Methode", async () => {
  assert.equal((await handler(stores())(req("GET", "?id=99"))).status, 404);
  assert.equal((await handler(stores())(req("GET", "?id=x"))).status, 400);
  assert.equal((await handler(stores())(req("DELETE", "?id=8"))).status, 405);
  const full = await handler(stores({ count: async () => MAX_ITEMS }))(req("POST", "?id=8", {}));
  assert.equal((await full.json()).error, "list_full");
});

test("Datenbankfehler ergibt 503 ohne Details", async () => {
  const s = stores();
  s.vorlagen.get = async () => { throw Object.assign(new Error("geheim"), { code: "08006" }); };
  const res = await handler(s)(req("GET", "?id=8"));
  assert.equal(res.status, 503);
  assert.ok(!JSON.stringify(await res.json()).includes("geheim"));
});
