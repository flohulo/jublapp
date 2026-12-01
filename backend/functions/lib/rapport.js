"use strict";

const { corsHeaders } = require("./cors");

// Gruppenstunden-Rapport: Prüfung der Eingaben, Tabellenzeile und Mail an die
// Scharleitung. Die Funktion selbst steht in ../rapport.js.

const MAX_SHORT = 120;
const MAX_LONG = 4000;
const MAX_KIDS = 500;

function text(value, max) {
  if (typeof value !== "string") return null;
  const trimmed = value.trim();
  return trimmed.length > max ? null : trimmed;
}

/** Datum als TT.MM.JJJJ (wie im Formular) oder JJJJ-MM-TT → JJJJ-MM-TT. */
function isoDate(value) {
  if (typeof value !== "string") return null;
  const v = value.trim();
  let m = /^(\d{1,2})\.(\d{1,2})\.(\d{4})$/.exec(v);
  if (m) return `${m[3]}-${m[2].padStart(2, "0")}-${m[1].padStart(2, "0")}`;
  m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(v);
  return m ? v : null;
}

/** Gibt { value } oder { error } (Fehlercode für die App) zurück. */
function validateRapport(input) {
  const data = input && typeof input === "object" ? input : {};
  const datum = isoDate(data.datum);
  if (!datum) return { error: "invalid_date" };
  const gruppe = text(data.gruppe, MAX_SHORT);
  if (!gruppe) return { error: "invalid_group" };
  const hauptleitung = text(data.hauptleitung, MAX_SHORT);
  if (!hauptleitung) return { error: "invalid_main_leader" };
  const leitende = data.leitende == null ? "" : text(data.leitende, MAX_SHORT * 2);
  if (leitende === null) return { error: "invalid_leaders" };
  const anzahl = Number(data.anzahlKinder);
  if (!Number.isInteger(anzahl) || anzahl < 0 || anzahl > MAX_KIDS) {
    return { error: "invalid_count" };
  }
  const dynamik = Number(data.dynamik);
  if (!Number.isInteger(dynamik) || dynamik < 1 || dynamik > 5) {
    return { error: "invalid_dynamics" };
  }
  const programm = text(data.programm, MAX_LONG);
  if (!programm) return { error: "invalid_program" };
  const bemerkungen = data.bemerkungen == null ? "" : text(data.bemerkungen, MAX_LONG);
  if (bemerkungen === null) return { error: "invalid_notes" };
  const version = text(data.version, 30) || "";
  return { value: { datum, gruppe, hauptleitung, leitende, anzahlKinder: anzahl, dynamik, programm, bemerkungen, version } };
}

// Spalten im Blatt "Reporting" (Überschriften im Blatt in Klammern). Datum,
// Hauptleitung, Kinder, Dynamik und Bemerkungen liest der monatliche Export
// (COL in ../monthly-export.js) an genau diesen Stellen.
// [0] A (timestamp)          Zeitstempel
// [1] B (Datum)              Datum
// [2] C (Melder)             Hauptleitung (erfasst den Rapport)
// [3] D (Hauptleitung)       Hauptleitung
// [4] E (Hilfsleitung)       leer, das Formular fragt sie nicht ab
// [5] F (Anzahl Kinder)      Anzahl Kinder
// [6] G (Zusätzliche Leiter) weitere Leitende
// [7] H (Dynamik)            Dynamik 1-5
// [8] I (Bemerkungen)        Bemerkungen
// [9] J (appVersion)         App-Version
// [10] K (Email)             leer
// [11] L (Gruppe)            Gruppe
// [12] M (Programm)          Programm
function buildRow(r, now = new Date()) {
  const ts = now.toISOString().replace("T", " ").split(".")[0];
  return [
    ts, r.datum, r.hauptleitung, r.hauptleitung, "",
    r.anzahlKinder, r.leitende, r.dynamik, r.bemerkungen, r.version, "",
    r.gruppe, r.programm,
  ];
}

function buildMail(r) {
  const lines = [
    "Hoi Scharleitung",
    "",
    `Neuer Rapport der Gruppenstunde vom ${r.datum}:`,
    "",
    `Gruppe: ${r.gruppe}`,
    `Hauptleitung: ${r.hauptleitung}`,
    ...(r.leitende ? [`Weitere Leitende: ${r.leitende}`] : []),
    `Anzahl Kinder: ${r.anzahlKinder}`,
    `Dynamik (1-5): ${r.dynamik}`,
    "",
    "Programm:",
    r.programm,
  ];
  if (r.bemerkungen) lines.push("", "Bemerkungen:", r.bemerkungen);
  lines.push("", "──────────────────────", "JUBL(A)PP · Rapport");
  return { subject: `Rapport Gruppenstunde ${r.gruppe} (${r.datum})`, text: lines.join("\n") };
}

// Name wie in ../monthly-export.js (dort über SHEET_NAME änderbar).
const SHEET = process.env.SHEET_NAME || "Reporting";

/** Handler-Fabrik; Login-Prüfung, Tabelle und Mail werden eingesetzt (Tests ohne Pakete). */
function createHandler(deps) {
  const { auth, token, append, mail } = deps;
  return async (event) => {
    const headers = corsHeaders({ "Content-Type": "application/json" });
    const respond = (statusCode, body) => ({ statusCode, headers, body: JSON.stringify(body) });

    if (event.httpMethod === "OPTIONS") return { statusCode: 200, headers, body: "" };
    if (event.httpMethod !== "POST") return respond(405, { ok: false, error: "Method not allowed" });
    if (!auth(event)) return respond(401, { ok: false, error: "Unauthorized" });

    let body;
    try {
      body = JSON.parse(event.body || "{}");
    } catch (e) {
      return respond(400, { ok: false, error: "invalid_json" });
    }
    const checked = validateRapport(body);
    if (checked.error) return respond(400, { ok: false, error: checked.error });
    const rapport = checked.value;

    try {
      await append(await token(), SHEET, buildRow(rapport));
    } catch (e) {
      console.error("Rapport nicht gespeichert:", e && e.message);
      return respond(500, { ok: false, error: "save_failed" });
    }

    let mailSent = false;
    try {
      const { subject, text } = buildMail(rapport);
      await mail(subject, text);
      mailSent = true;
    } catch (e) {
      console.error("Rapport-Mail fehlgeschlagen:", e && e.message);
    }
    return respond(200, { ok: true, mailSent });
  };
}

module.exports = { validateRapport, buildRow, buildMail, isoDate, createHandler, SHEET };
