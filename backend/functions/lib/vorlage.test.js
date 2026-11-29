const test = require("node:test");
const assert = require("node:assert/strict");
const { validateVorlage, MAX_VORLAGEN } = require("./vorlage-store");
const { createHandler } = require("./vorlage-handler");

test("validateVorlage übernimmt Artikel und Menge, ignoriert erledigt", () => {
  assert.deepEqual(validateVorlage({ artikel: " Milch ", menge: " 2 l ", erledigt: true }).value, {
    artikel: "Milch", menge: "2 l", ohneLogin: false, mengeFrei: false,
  });
  assert.deepEqual(validateVorlage({ artikel: "A", ohneLogin: true, mengeFrei: true }).value, {
    artikel: "A", menge: "", ohneLogin: true, mengeFrei: true,
  });
  assert.equal(validateVorlage({ artikel: "A", ohneLogin: "ja" }).error, "invalid_option");
  assert.deepEqual(validateVorlage({ mengeFrei: true }, { partial: true }).value, { mengeFrei: true });
  assert.equal(validateVorlage({ artikel: "Brot" }).value.menge, "");
  assert.equal(validateVorlage({ artikel: "" }).error, "invalid_item");
  assert.equal(validateVorlage({ artikel: "A", menge: 3 }).error, "invalid_amount");
  assert.deepEqual(validateVorlage({ menge: "1" }, { partial: true }).value, { menge: "1" });
  assert.equal(validateVorlage({ erledigt: true }, { partial: true }).error, "nothing_to_change");
});

function fakeStore(overrides = {}) {
  const calls = [];
  return {
    calls,
    get: async (id) => (id === 1 ? { id: 1, artikel: "Milch", menge: "2 l" } : null),
    list: async () => [{ id: 1, artikel: "Milch", menge: "2 l" }],
    count: async () => 0,
    create: async (v) => (calls.push(["create", v]), { id: 2, ...v }),
    update: async (id, v) => (calls.push(["update", id, v]), id === 9 ? null : { id, ...v }),
    remove: async (id) => (calls.push(["remove", id]), id !== 9),
    ...overrides,
  };
}
const req = (method, path = "", body, admin = false) =>
  new Request(`https://x.test/api/einkauf-vorlage${path}`, {
    method,
    headers: { cookie: "auth=ok", ...(admin ? { authorization: "Bearer jwt" } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
const handler = (store) =>
  createHandler(
    () => store,
    (c) => c.includes("auth=ok"),
    async (r) => r.headers.get("authorization") === "Bearer jwt",
  );

test("ohne PIN-Login 401", async () => {
  const h = createHandler(() => fakeStore(), () => false, async () => true);
  assert.equal((await h(req("GET", "?id=1"))).status, 401);
});

test("eine Vorlage lesen geht mit PIN-Login", async () => {
  const res = await handler(fakeStore())(req("GET", "?id=1"));
  assert.equal(res.status, 200);
  assert.equal((await res.json()).vorlage.artikel, "Milch");
  assert.equal((await handler(fakeStore())(req("GET", "?id=5"))).status, 404);
  assert.equal((await handler(fakeStore())(req("GET", "?id=x"))).status, 400);
});

test("Liste und Verwalten brauchen die Admin-Anmeldung", async () => {
  const store = fakeStore();
  assert.equal((await handler(store)(req("GET", "?all=1"))).status, 403);
  assert.equal((await handler(store)(req("POST", "", { artikel: "A" }))).status, 403);
  assert.equal((await handler(store)(req("DELETE", "?id=1"))).status, 403);
  assert.equal(store.calls.length, 0);
  const list = await (await handler(store)(req("GET", "?all=1", undefined, true))).json();
  assert.equal(list.vorlagen.length, 1);
});

test("Admin legt an, ändert und löscht", async () => {
  const store = fakeStore();
  const created = await handler(store)(req("POST", "", { artikel: "Brot", menge: "" }, true));
  assert.equal(created.status, 200);
  assert.deepEqual(store.calls.at(-1), ["create", { artikel: "Brot", menge: "", ohneLogin: false, mengeFrei: false }]);
  assert.equal((await handler(store)(req("POST", "", { artikel: "" }, true))).status, 400);
  assert.equal((await handler(store)(req("PUT", "?id=1", { menge: "3" }, true))).status, 200);
  assert.deepEqual(store.calls.at(-1), ["update", 1, { menge: "3" }]);
  assert.equal((await handler(store)(req("PUT", "?id=9", { menge: "3" }, true))).status, 404);
  assert.equal((await handler(store)(req("DELETE", "?id=1", undefined, true))).status, 200);
  assert.equal((await handler(store)(req("DELETE", "?id=9", undefined, true))).status, 404);
  assert.equal((await handler(store)(req("DELETE", "", undefined, true))).status, 400);
});

test("höchstens MAX_VORLAGEN Codes", async () => {
  const res = await handler(fakeStore({ count: async () => MAX_VORLAGEN }))(req("POST", "", { artikel: "A" }, true));
  assert.equal((await res.json()).error, "list_full");
});

test("Datenbankfehler ergibt 503 mit kurzem Code", async () => {
  const err = Object.assign(new Error("geheim"), { code: "42P01" });
  const res = await handler(fakeStore({ get: async () => { throw err; } }))(req("GET", "?id=1"));
  assert.equal(res.status, 503);
  const body = await res.json();
  assert.equal(body.code, "42P01");
  assert.ok(!JSON.stringify(body).includes("geheim"));
});
