const test = require("node:test");
const assert = require("node:assert/strict");
const { validateArtikel, MAX_ITEMS } = require("./einkauf-store");
const { createHandler } = require("./einkauf-handler");

test("validateArtikel übernimmt Artikel und Menge, Menge ist freiwillig", () => {
  assert.deepEqual(validateArtikel({ artikel: " Milch ", menge: " 2 l " }).value, {
    artikel: "Milch", menge: "2 l", erledigt: false,
  });
  assert.equal(validateArtikel({ artikel: "Brot" }).value.menge, "");
});

test("validateArtikel lehnt ungültige Werte ab", () => {
  assert.equal(validateArtikel({ artikel: " " }).error, "invalid_item");
  assert.equal(validateArtikel({ artikel: "x".repeat(101) }).error, "invalid_item");
  assert.equal(validateArtikel({ artikel: "A", menge: 3 }).error, "invalid_amount");
  assert.equal(validateArtikel({ artikel: "A", erledigt: "ja" }).error, "invalid_done");
  assert.equal(validateArtikel({}, { partial: true }).error, "nothing_to_change");
  assert.deepEqual(validateArtikel({ erledigt: true }, { partial: true }).value, { erledigt: true });
});

function fakeStore(overrides = {}) {
  const calls = [];
  return {
    calls,
    list: async () => (calls.push(["list"]), [{ id: 1, artikel: "Milch", menge: "", erledigt: false }]),
    count: async () => 0,
    create: async (v) => (calls.push(["create", v]), { id: 2, ...v }),
    update: async (id, v) => (calls.push(["update", id, v]), id === 9 ? null : { id, ...v }),
    remove: async (id) => (calls.push(["remove", id]), id !== 9),
    removeDone: async () => (calls.push(["removeDone"]), 3),
    ...overrides,
  };
}

const req = (method, path = "", body) =>
  new Request(`https://x.test/api/einkauf${path}`, {
    method,
    headers: { cookie: "auth=ok" },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
const handler = (store) => createHandler(() => store, (c) => c.includes("auth=ok"));

test("ohne Login gibt es 401", async () => {
  const h = createHandler(() => fakeStore(), () => false);
  assert.equal((await h(req("GET"))).status, 401);
});

test("GET liefert die Liste, POST legt an", async () => {
  const store = fakeStore();
  const list = await (await handler(store)(req("GET"))).json();
  assert.equal(list.artikel[0].artikel, "Milch");
  const res = await handler(store)(req("POST", "", { artikel: "Brot", menge: "1" }));
  assert.equal(res.status, 200);
  assert.deepEqual(store.calls.at(-1), ["create", { artikel: "Brot", menge: "1", erledigt: false }]);
  assert.equal((await handler(store)(req("POST", "", { artikel: "" }))).status, 400);
});

test("POST lehnt ab, wenn die Liste voll ist", async () => {
  const res = await handler(fakeStore({ count: async () => MAX_ITEMS }))(req("POST", "", { artikel: "A" }));
  assert.equal((await res.json()).error, "list_full");
});

test("PUT hakt ab, DELETE entfernt einzeln oder alle erledigten", async () => {
  const store = fakeStore();
  assert.equal((await handler(store)(req("PUT", "?id=1", { erledigt: true }))).status, 200);
  assert.deepEqual(store.calls.at(-1), ["update", 1, { erledigt: true }]);
  assert.equal((await handler(store)(req("PUT", "?id=9", { erledigt: true }))).status, 404);
  assert.equal((await handler(store)(req("PUT", "?id=x", { erledigt: true }))).status, 400);
  assert.equal((await handler(store)(req("DELETE", "?id=1"))).status, 200);
  assert.equal((await handler(store)(req("DELETE", "?id=9"))).status, 404);
  const done = await (await handler(store)(req("DELETE", "?erledigt=1"))).json();
  assert.equal(done.entfernt, 3);
});

test("Datenbankfehler ergibt 503 mit kurzem Code", async () => {
  const err = Object.assign(new Error("secret url"), { code: "42P01" });
  const res = await handler(fakeStore({ list: async () => { throw err; } }))(req("GET"));
  assert.equal(res.status, 503);
  const body = await res.json();
  assert.equal(body.code, "42P01");
  assert.ok(!JSON.stringify(body).includes("secret"));
});
