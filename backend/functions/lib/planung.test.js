const test = require("node:test");
const assert = require("node:assert/strict");
const { validateTermin, validateName, toTermin } = require("./planung-store");
const { createHandler, todayZurich } = require("./planung-handler");

test("validateTermin", () => {
  assert.deepEqual(validateTermin({ datum: "7.3.2026", titel: " Wölfe " }).value, {
    datum: "2026-03-07", titel: "Wölfe", benoetigt: 2,
  });
  assert.equal(validateTermin({ datum: "2026-03-07", titel: "A", benoetigt: 3 }).value.benoetigt, 3);
  assert.equal(validateTermin({ datum: "30.2.2026", titel: "A" }).error, "invalid_date");
  assert.equal(validateTermin({ datum: "7.3.2026", titel: "" }).error, "invalid_title");
  assert.equal(validateTermin({ datum: "7.3.2026", titel: "A", benoetigt: 0 }).error, "invalid_needed");
  assert.equal(validateTermin({ datum: "7.3.2026", titel: "A", benoetigt: 1.5 }).error, "invalid_needed");
});

test("validateName fasst Leerzeichen zusammen", () => {
  assert.equal(validateName({ name: "  Anna   Muster " }).value.name, "Anna Muster");
  assert.equal(validateName({ name: " " }).error, "invalid_name");
  assert.equal(validateName({ name: "x".repeat(61) }).error, "invalid_name");
});

test("toTermin liest json_agg als Array oder Text", () => {
  const row = { id: "3", datum: "2026-03-07", titel: "W", benoetigt: "2", leitende: [{ id: 5, name: "Anna" }] };
  assert.deepEqual(toTermin(row).leitende, [{ id: 5, name: "Anna" }]);
  assert.deepEqual(toTermin({ ...row, leitende: '[{"id":6,"name":"Ben"}]' }).leitende, [{ id: 6, name: "Ben" }]);
  assert.equal(toTermin(row).benoetigt, 2);
});

test("todayZurich nutzt Schweizer Zeit", () => {
  // 23:30 UTC am 31.12. ist in Zürich schon Neujahr.
  assert.equal(todayZurich(new Date("2026-12-31T23:30:00Z")), "2027-01-01");
});

function fakeStore(overrides = {}) {
  const calls = [];
  return {
    calls,
    list: async (ab) => (calls.push(["list", ab]), [{ id: 1, datum: "2026-03-07", titel: "W", benoetigt: 2, leitende: [] }]),
    createTermin: async (v) => (calls.push(["createTermin", v]), 2),
    removeTermin: async (id) => (calls.push(["removeTermin", id]), id !== 9),
    addEintrag: async (id, name) => (calls.push(["addEintrag", id, name]), id === 9 ? "not_found" : name === "Dup" ? "duplicate" : "ok"),
    removeEintrag: async (id) => (calls.push(["removeEintrag", id]), id !== 9),
    ...overrides,
  };
}
const req = (method, path = "", body) =>
  new Request(`https://x.test/api/planung${path}`, {
    method,
    headers: { cookie: "auth=ok" },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
const handler = (store, admin = true) =>
  createHandler(() => store, (c) => c.includes("auth=ok"), async () => admin, () => "2026-03-01");

test("ohne Login 401", async () => {
  assert.equal((await createHandler(() => fakeStore(), () => false)(req("GET"))).status, 401);
});

test("GET listet ab heute", async () => {
  const store = fakeStore();
  const body = await (await handler(store)(req("GET"))).json();
  assert.equal(body.termine.length, 1);
  assert.deepEqual(store.calls[0], ["list", "2026-03-01"]);
});

test("Termin anlegen und löschen", async () => {
  const store = fakeStore();
  assert.equal((await handler(store)(req("POST", "", { datum: "7.3.2026", titel: "Wölfe", benoetigt: 3 }))).status, 200);
  assert.deepEqual(store.calls.at(-1), ["createTermin", { datum: "2026-03-07", titel: "Wölfe", benoetigt: 3 }]);
  const past = await handler(store)(req("POST", "", { datum: "1.1.2026", titel: "A" }));
  assert.equal((await past.json()).error, "date_in_past");
  assert.equal((await handler(store)(req("DELETE", "?id=1"))).status, 200);
  assert.equal((await handler(store)(req("DELETE", "?id=9"))).status, 404);
  assert.equal((await handler(store)(req("DELETE"))).status, 400);
});

test("Termin anlegen und löschen nur als Admin", async () => {
  const store = fakeStore();
  const post = await handler(store, false)(req("POST", "", { datum: "7.3.2026", titel: "Wölfe" }));
  assert.equal(post.status, 403);
  assert.equal((await post.json()).error, "admin_required");
  assert.equal((await handler(store, false)(req("DELETE", "?id=1"))).status, 403);
  assert.deepEqual(store.calls, []);
  // Lesen, ein- und austragen bleiben ohne Admin möglich.
  assert.equal((await handler(store, false)(req("GET"))).status, 200);
  assert.equal((await handler(store, false)(req("POST", "?termin=1", { name: "Anna" }))).status, 200);
  assert.equal((await handler(store, false)(req("DELETE", "?eintrag=5"))).status, 200);
});

test("ein- und austragen", async () => {
  const store = fakeStore();
  assert.equal((await handler(store)(req("POST", "?termin=1", { name: "Anna" }))).status, 200);
  assert.deepEqual(store.calls.at(-1), ["addEintrag", 1, "Anna"]);
  const dup = await handler(store)(req("POST", "?termin=1", { name: "Dup" }));
  assert.equal(dup.status, 409);
  assert.equal((await dup.json()).error, "duplicate");
  assert.equal((await handler(store)(req("POST", "?termin=9", { name: "A" }))).status, 404);
  assert.equal((await handler(store)(req("POST", "?termin=x", { name: "A" }))).status, 400);
  assert.equal((await handler(store)(req("POST", "?termin=1", { name: "" }))).status, 400);
  assert.equal((await handler(store)(req("DELETE", "?eintrag=5"))).status, 200);
  assert.equal((await handler(store)(req("DELETE", "?eintrag=9"))).status, 404);
});

test("Datenbankfehler ergibt 503", async () => {
  const res = await handler(fakeStore({ list: async () => { throw Object.assign(new Error("x"), { code: "42P01" }); } }))(req("GET"));
  assert.equal(res.status, 503);
});
