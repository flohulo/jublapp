const test = require("node:test");
const assert = require("node:assert/strict");
const { parseKids, parseKidList, MAX_REASON } = require("./strike-kids");

test("JSON-Liste: ungültige Einträge fallen weg, Zahlen als Text werden gelesen", () => {
  const kids = parseKidList(
    [
      { name: " Max ", strikes: "2", begruendung: "laut" },
      { name: 5, strikes: 1 },
      { name: "Lea", strikes: -1 },
      null,
      "Tim",
      { name: "Zoe", strikes: 3 },
    ],
    20,
  );
  assert.deepEqual(kids, [
    { name: "Max", strikes: 2, begruendung: "laut" },
    { name: "Zoe", strikes: 3, begruendung: "" },
  ]);
  assert.deepEqual(parseKidList("kein Array", 20), []);
  assert.equal(
    parseKidList(Array.from({ length: 50 }, (_, i) => ({ name: `K${i}`, strikes: 1 })), 20).length,
    20,
  );
});

test("liest Name, Strikes und optionale Begründung", () => {
  const kids = parseKids({
    child_name_1: " Max ", child_strikes_1: "2", child_reason_1: "  hat   gestört ",
    child_name_2: "Lea", child_strikes_2: "1",
    child_name_3: "Tim", child_strikes_3: "0", child_reason_3: "zählt nicht",
    child_name_4: "", child_strikes_4: "3",
  }, 20);
  assert.deepEqual(kids, [
    { name: "Max", strikes: 2, begruendung: "hat gestört" },
    { name: "Lea", strikes: 1, begruendung: "" },
  ]);
});

test("doppelte Namen: höhere Anzahl, Begründungen zusammen", () => {
  const kids = parseKids({
    child_name_1: "Max", child_strikes_1: "1", child_reason_1: "laut",
    child_name_2: "max", child_strikes_2: "3", child_reason_2: "Streit",
    child_name_3: "MAX", child_strikes_3: "2", child_reason_3: "laut",
  }, 20);
  assert.deepEqual(kids, [{ name: "Max", strikes: 3, begruendung: "laut / Streit" }]);
});

test("Begründung wird gekürzt, nur Text zählt, Grenze maxKids", () => {
  const long = "x".repeat(MAX_REASON + 50);
  const [kid] = parseKids({ child_name_1: "A", child_strikes_1: "1", child_reason_1: long }, 20);
  assert.equal(kid.begruendung.length, MAX_REASON);
  const [other] = parseKids({ child_name_1: "B", child_strikes_1: "1", child_reason_1: 5 }, 20);
  assert.equal(other.begruendung, "");
  assert.deepEqual(parseKids({ child_name_3: "C", child_strikes_3: "1" }, 2), []);
});
