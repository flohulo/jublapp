const test = require("node:test");
const assert = require("node:assert/strict");
const { handler } = require("../auftrag");
const { createAuftrag, parseAuftrag, plainLine } = require("./workflowy");
const session = require("./session");

const SECRET = "s".repeat(40);

function authedHeaders() {
  const token = session.createSessionToken();
  return { cookie: `auth=${token}`, "content-type": "application/json" };
}

function call(body, { headers = authedHeaders(), deps, method = "POST" } = {}) {
  return handler(
    { httpMethod: method, headers, body: JSON.stringify(body) },
    {},
    deps,
  );
}

function withEnv(env, fn) {
  return async () => {
    const saved = {};
    const all = { PIN: "123456", SESSION_SECRET: SECRET, ...env };
    for (const k of Object.keys(all)) saved[k] = process.env[k];
    for (const [k, v] of Object.entries(all)) {
      if (v === undefined) delete process.env[k];
      else process.env[k] = v;
    }
    try {
      await fn();
    } finally {
      for (const [k, v] of Object.entries(saved)) {
        if (v === undefined) delete process.env[k];
        else process.env[k] = v;
      }
    }
  };
}

const valid = { titel: "Zelte prüfen", beschreibung: "Vor dem Lager", melder_name: "Anna" };

test("plainLine entschärft Markdown, HTML und Zeilenumbrüche", () => {
  assert.equal(plainLine("a\nb"), "a b");
  assert.equal(plainLine("**fett** <b>x</b>"), "\\*\\*fett\\*\\* &lt;b&gt;x&lt;/b&gt;");
});

test("parseAuftrag verlangt Titel und Name und begrenzt die Länge", () => {
  assert.equal(parseAuftrag({ ...valid, titel: " " }).error, "titel missing");
  assert.equal(parseAuftrag({ ...valid, melder_name: "" }).error, "melder_name missing");
  assert.equal(parseAuftrag({ ...valid, titel: "x".repeat(201) }).error, "titel too long");
  assert.deepEqual(parseAuftrag(valid).value, {
    titel: "Zelte prüfen",
    beschreibung: "Vor dem Lager",
    melder: "Anna",
  });
});

test("createAuftrag sendet To-do mit Notiz an die WorkFlowY-API", async () => {
  let seen;
  const fetchFn = async (url, init) => {
    seen = { url, init };
    return { ok: true, json: async () => ({ item_id: "abc" }) };
  };
  const id = await createAuftrag(parseAuftrag(valid).value, {
    apiKey: "KEY",
    parentId: "rd",
    fetchFn,
  });
  assert.equal(id, "abc");
  assert.equal(seen.url, "https://workflowy.com/api/v1/nodes");
  assert.equal(seen.init.method, "POST");
  assert.equal(seen.init.headers.Authorization, "Bearer KEY");
  const sent = JSON.parse(seen.init.body);
  assert.equal(sent.parent_id, "rd");
  assert.equal(sent.name, "Zelte prüfen");
  assert.equal(sent.layoutMode, "todo");
  assert.equal(sent.position, "top");
  assert.equal(sent.note, "Vor dem Lager\nErfasst von: Anna");
});

test("ohne Anmeldung: 401", withEnv({ WORKFLOWY_API_KEY: "KEY" }, async () => {
  const res = await call(valid, { headers: {} });
  assert.equal(res.statusCode, 401);
}));

test("ungültige Eingabe: 400", withEnv({ WORKFLOWY_API_KEY: "KEY" }, async () => {
  const res = await call({ ...valid, titel: "" });
  assert.equal(res.statusCode, 400);
}));

test("ohne WORKFLOWY_API_KEY: 503", withEnv({ WORKFLOWY_API_KEY: undefined }, async () => {
  const res = await call(valid);
  assert.equal(res.statusCode, 503);
}));

test("Erfolg: 200 mit ID, Standard-Ziel inbox", withEnv({ WORKFLOWY_API_KEY: "KEY", WORKFLOWY_PARENT_ID: undefined }, async () => {
  let sent;
  const fetchFn = async (_url, init) => {
    sent = JSON.parse(init.body);
    return { ok: true, json: async () => ({ item_id: "n1" }) };
  };
  const res = await call(valid, { deps: { fetchFn } });
  assert.equal(res.statusCode, 200);
  assert.deepEqual(JSON.parse(res.body), { ok: true, id: "n1" });
  assert.equal(sent.parent_id, "inbox");
}));

test("WorkFlowY-Fehler: 502, Key steht nicht in der Antwort", withEnv({ WORKFLOWY_API_KEY: "KEY" }, async () => {
  const fetchFn = async () => ({ ok: false, status: 401, json: async () => ({}) });
  const res = await call(valid, { deps: { fetchFn } });
  assert.equal(res.statusCode, 502);
  assert.ok(!res.body.includes("KEY"));
}));
