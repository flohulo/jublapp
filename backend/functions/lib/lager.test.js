const test = require("node:test");
const assert = require("node:assert/strict");
const { createLagerStore, validateLager } = require("./lager-store");
const { createHandler } = require("../lager");

const good = { name: " Sola 26 ", padletUrl: "https://padlet.com/embed/abc123", aktiv: true };

test("validateLager übernimmt gültige Werte", () => {
  const { value } = validateLager(good);
  assert.equal(value.name, "Sola 26");
  assert.equal(value.padletUrl, "https://padlet.com/embed/abc123");
  assert.equal(value.aktiv, true);
});

test("validateLager lehnt fremde oder unsichere Adressen ab", () => {
  for (const padletUrl of [
    "http://padlet.com/embed/x",
    "https://evil.example/embed/x",
    "https://padlet.com.evil.example/x",
    "javascript:alert(1)",
    "https://user:pw@padlet.com/x",
    "",
    42,
  ]) {
    assert.equal(validateLager({ ...good, padletUrl }).error, "invalid_url", String(padletUrl));
  }
  assert.ok(validateLager({ ...good, padletUrl: "https://de.padlet.com/x" }).value);
});

test("validateLager prüft Name und aktiv, PUT darf Felder weglassen", () => {
  assert.equal(validateLager({ ...good, name: "  " }).error, "invalid_name");
  assert.equal(validateLager({ ...good, aktiv: "ja" }).error, "invalid_aktiv");
  assert.equal(validateLager({ name: "A", padletUrl: good.padletUrl }).value.aktiv, false);
  assert.deepEqual(validateLager({ aktiv: false }, { partial: true }).value, { aktiv: false });
});

function fakeStore() {
  const calls = [];
  return {
    calls,
    list: async (o) => (calls.push(["list", o]), [{ id: 1, name: "A", padletUrl: "u", aktiv: true }]),
    create: async (v) => (calls.push(["create", v]), { id: 2, ...v }),
    update: async (id, v) => (calls.push(["update", id, v]), id === 9 ? null : { id, ...v }),
    remove: async (id) => (calls.push(["remove", id]), id !== 9),
  };
}

const admin = { clientContext: { user: { email: "a@b.ch" } } };
const req = (httpMethod, extra = {}) => ({ httpMethod, queryStringParameters: {}, ...extra });

test("GET liefert ohne Identity nur aktive Lager", async () => {
  const store = fakeStore();
  const res = await createHandler(() => store)(req("GET"), {});
  assert.equal(res.statusCode, 200);
  assert.deepEqual(store.calls[0], ["list", { onlyActive: true }]);
});

test("Verwalten und alle Lager brauchen Identity", async () => {
  const store = fakeStore();
  const h = createHandler(() => store);
  for (const e of [
    req("GET", { queryStringParameters: { all: "1" } }),
    req("POST", { body: JSON.stringify(good) }),
    req("PUT", { queryStringParameters: { id: "1" }, body: "{}" }),
    req("DELETE", { queryStringParameters: { id: "1" } }),
  ]) {
    assert.equal((await h(e, {})).statusCode, 401);
  }
  assert.equal(store.calls.length, 0);
});

test("Admin kann anlegen, ändern, löschen und alle sehen", async () => {
  const store = fakeStore();
  const h = createHandler(() => store);
  assert.equal((await h(req("GET", { queryStringParameters: { all: "1" } }), admin)).statusCode, 200);
  assert.deepEqual(store.calls.at(-1), ["list", { onlyActive: false }]);
  assert.equal((await h(req("POST", { body: JSON.stringify(good) }), admin)).statusCode, 200);
  const put = req("PUT", { queryStringParameters: { id: "1" }, body: JSON.stringify({ aktiv: false }) });
  assert.equal((await h(put, admin)).statusCode, 200);
  assert.deepEqual(store.calls.at(-1), ["update", 1, { aktiv: false }]);
  assert.equal((await h(req("DELETE", { queryStringParameters: { id: "1" } }), admin)).statusCode, 200);
  assert.equal((await h(req("DELETE", { queryStringParameters: { id: "9" } }), admin)).statusCode, 404);
});

test("Ungültige Eingaben ergeben 400", async () => {
  const h = createHandler(() => fakeStore());
  const bad = req("POST", { body: JSON.stringify({ ...good, padletUrl: "https://evil.example" }) });
  assert.equal((await h(bad, admin)).statusCode, 400);
  assert.equal((await h(req("PUT", { body: "{}" }), admin)).statusCode, 400);
  assert.equal((await h(req("POST", { body: "{" }), admin)).statusCode, 400);
});

test("Datenbankfehler ergeben 503 mit Fehlercode ohne Meldung", async () => {
  const h = createHandler(() => {
    const e = new Error("postgres://user:geheim@host/db nicht erreichbar");
    e.name = "MissingDatabaseConnectionError";
    throw e;
  });
  const res = await h(req("GET"), {});
  assert.equal(res.statusCode, 503);
  const body = JSON.parse(res.body);
  assert.equal(body.code, "MissingDatabaseConnectionError");
  assert.ok(!res.body.includes("geheim"));
});

test("Postgres-Fehlercode hat Vorrang vor dem Namen", async () => {
  const h = createHandler(() => ({
    list: async () => {
      throw Object.assign(new Error("denied"), { code: "42501" });
    },
  }));
  const res = await h(req("GET"), {});
  assert.equal(JSON.parse(res.body).code, "42501");
});

test("Store bildet Zeilen ab und legt keine Tabellen zur Laufzeit an", async () => {
  const queries = [];
  const sql = async (strings, ...values) => {
    queries.push(strings.join("?"));
    if (/INSERT/.test(strings[0])) return [{ id: "3", name: values[0], padlet_url: values[1], aktiv: values[2] }];
    return [];
  };
  const store = createLagerStore(sql);
  const created = await store.create({ name: "A", padletUrl: "u", aktiv: true });
  assert.deepEqual(created, { id: 3, name: "A", padletUrl: "u", aktiv: true });
  await store.list({ onlyActive: true });
  assert.equal(queries.filter((q) => /CREATE TABLE/.test(q)).length, 0);
  assert.equal(await store.update(5, { name: "B" }), null);
  assert.equal(await store.remove(5), false);
});
