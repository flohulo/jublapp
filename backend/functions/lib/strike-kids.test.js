const test = require("node:test");
const assert = require("node:assert/strict");
const { parseKids, MAX_REASON } = require("./strike-kids");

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
