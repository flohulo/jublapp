const test = require("node:test");
const assert = require("node:assert/strict");
const { parseSpiele, ort, number } = require("./spiele");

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

test("Handler verlangt Anmeldung, liest das Sheet und speichert kurz zwischen", async () => {
  const before = { PIN: process.env.PIN, SESSION_SECRET: process.env.SESSION_SECRET };
  process.env.PIN = "123456";
  process.env.SESSION_SECRET = "s".repeat(40);
  try {
    const { createSessionToken } = require("./session");
    const { createHandler, resetCache } = require("../spiele");
    resetCache();
    let loads = 0;
    let time = 0;
    const handler = createHandler({
      load: async () => {
        loads++;
        return [header, ["Sitzball"]];
      },
      now: () => time,
    });
    const cookie = { cookie: "auth=" + createSessionToken() };

    assert.equal((await handler({ httpMethod: "GET", headers: {} })).statusCode, 401);
    assert.equal((await handler({ httpMethod: "POST", headers: cookie })).statusCode, 405);

    const res = await handler({ httpMethod: "GET", headers: cookie });
    assert.equal(res.statusCode, 200);
    assert.equal(JSON.parse(res.body).spiele[0].name, "Sitzball");
    await handler({ httpMethod: "GET", headers: cookie });
    assert.equal(loads, 1);
    time += 6 * 60 * 1000;
    await handler({ httpMethod: "GET", headers: cookie });
    assert.equal(loads, 2);

    resetCache();
    const failing = createHandler({ load: async () => { throw new Error("boom"); } });
    const err = await failing({ httpMethod: "GET", headers: cookie });
    assert.equal(err.statusCode, 502);
    assert.equal(JSON.parse(err.body).error, "load_failed");
  } finally {
    for (const [k, v] of Object.entries(before)) {
      if (v === undefined) delete process.env[k];
      else process.env[k] = v;
    }
  }
});
