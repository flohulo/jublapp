const test = require("node:test");
const assert = require("node:assert/strict");
const { parseSpiele, ort, number, validateSpiel, toRow } = require("./spiele");

const header = [
  "Name",
  "Beschreibung",
  "Kategorie",
  "Ort",
  "Kinder min",
  "Kinder max",
  "Alter ab",
  "Alter bis",
  "Dauer (Min.)",
  "Material",
];

test("parseSpiele liest Zeilen anhand der Spaltentitel", () => {
  const spiele = parseSpiele([
    header,
    ["  Sitzball ", "Alle gegen alle", "Ballspiel", "Halle", "6", "30", "ab 8", "16", "20 Min.", "1 Softball"],
    ["", "ohne Namen wird übersprungen"],
    ["Werwolf", "Rollenspiel im Kreis", "Kreisspiel", "beides"],
  ]);
  assert.equal(spiele.length, 2);
  assert.deepEqual(spiele[0], {
    id: 2,
    name: "Sitzball",
    beschreibung: "Alle gegen alle",
    kategorie: "Ballspiel",
    ort: "drinnen",
    kinderMin: 6,
    kinderMax: 30,
    alterMin: 8,
    alterMax: 16,
    dauer: 20,
    material: "1 Softball",
  });
  assert.equal(spiele[1].id, 4);
  assert.equal(spiele[1].ort, "beides");
  assert.equal(spiele[1].kinderMin, null);
  assert.equal(spiele[1].material, "");
});

test("parseSpiele akzeptiert andere Spaltenreihenfolge und fehlende Spalten", () => {
  const spiele = parseSpiele([
    ["Material", "SPIEL", "Drinnen/Draussen"],
    ["Seil", "Fahnenklau", "Wald"],
  ]);
  assert.equal(spiele[0].name, "Fahnenklau");
  assert.equal(spiele[0].material, "Seil");
  assert.equal(spiele[0].ort, "draussen");
  assert.equal(spiele[0].kategorie, "");
});

test("parseSpiele ohne Namensspalte oder ohne Daten gibt eine leere Liste", () => {
  assert.deepEqual(parseSpiele([["Beschreibung"], ["x"]]), []);
  assert.deepEqual(parseSpiele([]), []);
  assert.deepEqual(parseSpiele(undefined), []);
});

test("ort und number erkennen übliche Schreibweisen", () => {
  assert.equal(ort("Draussen"), "draussen");
  assert.equal(ort("drinnen und draussen"), "beides");
  assert.equal(ort("egal"), "beides");
  assert.equal(ort("Mond"), null);
  assert.equal(number("ca. 15–20"), 15);
  assert.equal(number("-"), null);
});

test("validateSpiel prüft Pflichtfeld, Längen, Ort und Zahlen", () => {
  const { value } = validateSpiel({ name: " Sitzball ", ort: "drinnen", dauer: 20, kinderMin: 6 });
  assert.equal(value.name, "Sitzball");
  assert.equal(value.beschreibung, "");
  assert.equal(value.kinderMax, null);
  assert.equal(validateSpiel({ name: "  " }).error, "invalid_name");
  assert.equal(validateSpiel({ name: "x".repeat(101) }).error, "invalid_name");
  assert.equal(validateSpiel({ name: "A", ort: "Mond" }).error, "invalid_ort");
  assert.equal(validateSpiel({ name: "A", dauer: "20" }).error, "invalid_dauer");
  assert.equal(validateSpiel({ name: "A", dauer: 1.5 }).error, "invalid_dauer");
  assert.equal(validateSpiel({ name: "A", kinderMin: 10, kinderMax: 5 }).error, "invalid_kinderMax");
  assert.equal(validateSpiel({ name: "A", material: 3 }).error, "invalid_material");
  assert.equal(validateSpiel(null).error, "invalid_name");
});

test("toRow schreibt in die passenden Spalten und behält fremde Spalten", () => {
  const head = ["Notiz", "Name", "Ort", "Dauer"];
  const { value } = validateSpiel({ name: "Werwolf", ort: "beides" });
  assert.deepEqual(toRow(head, value), ["", "Werwolf", "beides", ""]);
  assert.deepEqual(toRow(head, value, ["bleibt", "Alt", "drinnen", "30"]), [
    "bleibt",
    "Werwolf",
    "beides",
    "",
  ]);
});

function withSession(fn) {
  return async () => {
    const before = { PIN: process.env.PIN, SESSION_SECRET: process.env.SESSION_SECRET };
    process.env.PIN = "123456";
    process.env.SESSION_SECRET = "s".repeat(40);
    try {
      const { createSessionToken } = require("./session");
      require("../spiele").resetCache();
      await fn({ cookie: "auth=" + createSessionToken() });
    } finally {
      for (const [k, v] of Object.entries(before)) {
        if (v === undefined) delete process.env[k];
        else process.env[k] = v;
      }
    }
  };
}

function fakeStore(values) {
  const calls = [];
  return {
    calls,
    values,
    async readValues() {
      calls.push("read");
      return values;
    },
    async appendRow(row) {
      calls.push(["append", row]);
      values.push(row);
    },
    async updateRow(n, row) {
      calls.push(["update", n, row]);
      values[n - 1] = row;
    },
  };
}

test(
  "Handler verlangt Anmeldung, liest das Sheet und speichert kurz zwischen",
  withSession(async (cookie) => {
    const { createHandler } = require("../spiele");
    let time = 0;
    const store = fakeStore([header, ["Sitzball"]]);
    const handler = createHandler({ store, now: () => time });

    assert.equal((await handler({ httpMethod: "GET", headers: {} })).statusCode, 401);
    assert.equal((await handler({ httpMethod: "POST", headers: {} })).statusCode, 401);
    assert.equal((await handler({ httpMethod: "DELETE", headers: cookie })).statusCode, 405);

    const res = await handler({ httpMethod: "GET", headers: cookie });
    assert.equal(res.statusCode, 200);
    assert.equal(JSON.parse(res.body).spiele[0].name, "Sitzball");
    await handler({ httpMethod: "GET", headers: cookie });
    assert.equal(store.calls.length, 1);
    time += 6 * 60 * 1000;
    await handler({ httpMethod: "GET", headers: cookie });
    assert.equal(store.calls.length, 2);

    require("../spiele").resetCache();
    const failing = createHandler({
      store: { readValues: async () => { throw new Error("boom"); } },
    });
    const err = await failing({ httpMethod: "GET", headers: cookie });
    assert.equal(err.statusCode, 502);
    assert.equal(JSON.parse(err.body).error, "load_failed");
  }),
);

test(
  "POST legt ein Spiel an und leert den Zwischenspeicher",
  withSession(async (cookie) => {
    const { createHandler } = require("../spiele");
    const store = fakeStore([header, ["Sitzball"]]);
    const handler = createHandler({ store });
    await handler({ httpMethod: "GET", headers: cookie });

    const bad = await handler({ httpMethod: "POST", headers: cookie, body: '{"name":""}' });
    assert.equal(bad.statusCode, 400);
    assert.equal(JSON.parse(bad.body).error, "invalid_name");
    assert.equal((await handler({ httpMethod: "POST", headers: cookie, body: "{" })).statusCode, 400);

    const res = await handler({
      httpMethod: "POST",
      headers: cookie,
      body: JSON.stringify({ name: "=Fahnenklau", ort: "draussen", dauer: 60 }),
    });
    assert.equal(res.statusCode, 200);
    const [, row] = store.calls.find((c) => c[0] === "append");
    assert.equal(row.length, header.length);
    assert.equal(row[0], "=Fahnenklau"); // Formelschutz macht sheetStore beim Senden
    assert.equal(row[3], "draussen");
    assert.equal(row[8], 60);

    const list = JSON.parse((await handler({ httpMethod: "GET", headers: cookie })).body).spiele;
    assert.deepEqual(list.map((s) => s.name), ["Sitzball", "=Fahnenklau"]);
  }),
);

test(
  "PUT ändert die Zeile nur, wenn dort noch dasselbe Spiel steht",
  withSession(async (cookie) => {
    const { createHandler } = require("../spiele");
    const store = fakeStore([header, ["Sitzball", "alt", "", "", "", "", "", "", "", "", "Notiz"]]);
    const handler = createHandler({ store });
    const put = (id, body) =>
      handler({
        httpMethod: "PUT",
        headers: cookie,
        queryStringParameters: { id: String(id) },
        body: JSON.stringify(body),
      });

    assert.equal((await put(1, { name: "X", originalName: "Sitzball" })).statusCode, 400);
    assert.equal((await put(2, { name: "X", originalName: "Werwolf" })).statusCode, 409);
    assert.equal((await put(9, { name: "X", originalName: "Sitzball" })).statusCode, 409);

    const res = await put(2, { name: "Sitzball XL", beschreibung: "neu", originalName: "Sitzball" });
    assert.equal(res.statusCode, 200);
    const [, n, row] = store.calls.find((c) => c[0] === "update");
    assert.equal(n, 2);
    assert.equal(row[0], "Sitzball XL");
    assert.equal(row[1], "neu");
    assert.equal(row[10], "Notiz");
  }),
);
