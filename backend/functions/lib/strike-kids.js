"use strict";

// Liest die Kinderzeilen des Strike-Formulars (child_name_N, child_strikes_N,
// child_reason_N) aus. Kinder ohne Strikes fallen weg; kommt ein Name doppelt
// vor, zählt die höhere Anzahl und die Begründungen werden zusammengefügt.

const MAX_REASON = 300;

function cleanReason(value) {
  if (typeof value !== "string") return "";
  return value.trim().replace(/\s+/g, " ").slice(0, MAX_REASON);
}

/** @returns {{ name: string, strikes: number, begruendung: string }[]} */
function parseKids(body, maxKids) {
  const seen = new Map();
  const kids = [];
  for (let i = 1; i <= maxKids; i++) {
    const name = body[`child_name_${i}`];
    const strikes = parseInt(body[`child_strikes_${i}`], 10);
    if (typeof name !== "string" || name.trim() === "" || isNaN(strikes) || strikes <= 0) {
      continue;
    }
    const begruendung = cleanReason(body[`child_reason_${i}`]);
    const key = name.trim().toLowerCase();
    if (seen.has(key)) {
      const entry = seen.get(key);
      entry.strikes = Math.max(entry.strikes, strikes);
      if (begruendung && !entry.begruendung.includes(begruendung)) {
        entry.begruendung = entry.begruendung
          ? `${entry.begruendung} / ${begruendung}`.slice(0, MAX_REASON)
          : begruendung;
      }
    } else {
      const entry = { name: name.trim(), strikes, begruendung };
      seen.set(key, entry);
      kids.push(entry);
    }
  }
  return kids;
}

module.exports = { parseKids, MAX_REASON };
