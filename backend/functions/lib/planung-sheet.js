"use strict";

// Leiterplanung im Google Sheet eines Semesters. Das erste Blatt hat in Zeile 1
// Überschriften; ab Zeile 2 steht je Datum eine Zeile:
//   A Datum | B Hauptleitung | C Hilfsleitung | D Bemerkung
// Zeilen wie "Ferien" oder "Kinderfestival" (Text in B, sonst nichts) sind
// Hinweise ohne Gruppenstunde. Die Termin-ID ist die Zeilennummer im Sheet.
// Zugriff über den Service-Account (das Sheet muss für ihn zum Bearbeiten
// freigegeben sein).
const { httpGet, httpPost, httpPut } = require("./http");
const { getAccessToken } = require("./google-auth");

const COL = { haupt: 1, hilfs: 2 };
const MAX_ROWS = 300;
const MAX_TERMINE = 100;
const RENDER = "valueRenderOption=UNFORMATTED_VALUE&dateTimeRenderOption=SERIAL_NUMBER";

/** Tabellen-ID aus einem Sheets-Link, sonst null. */
function sheetIdFromLink(link) {
  if (typeof link !== "string") return null;
  const m = /^https:\/\/docs\.google\.com\/spreadsheets\/d\/([A-Za-z0-9_-]{20,})(?:[/?#].*)?$/.exec(
    link.trim(),
  );
  return m ? m[1] : null;
}

/** JJJJ-MM-TT aus "TT.MM.JJJJ", "JJJJ-MM-TT" oder einer Sheets-Datumszahl. */
function cellDate(value) {
  let iso = null;
  if (typeof value === "number") {
    if (value > 0 && value < 100000) {
      iso = new Date(Date.UTC(1899, 11, 30) + Math.floor(value) * 86400000).toISOString().slice(0, 10);
    }
  } else if (typeof value === "string") {
    const v = value.trim();
    const m = /^(\d{1,2})\.(\d{1,2})\.(\d{4})$/.exec(v);
    if (m) iso = `${m[3]}-${m[2].padStart(2, "0")}-${m[1].padStart(2, "0")}`;
    else if (/^\d{4}-\d{2}-\d{2}$/.test(v)) iso = v;
  }
  if (!iso) return null;
  const d = new Date(`${iso}T00:00:00Z`);
  return !isNaN(d) && d.toISOString().startsWith(iso) ? iso : null;
}

function text(value) {
  return value === undefined || value === null ? "" : String(value).trim();
}

/** Name für Vergleiche: ohne Klammern (unsichere Zusage), Leerzeichen zusammengefasst, klein. */
function norm(value) {
  return text(value).replace(/[()]/g, "").replace(/\s+/g, " ").trim().toLowerCase();
}

/** Namen, die in einer Zeile mit Hilfsleitung vorkommen (Haupt- oder Hilfsleitung). */
function knownNames(rows) {
  const known = new Set();
  for (const row of rows) {
    if (text(row[COL.hilfs]) === "") continue;
    for (const c of [COL.haupt, COL.hilfs]) {
      const n = norm(row[c]);
      if (n) known.add(n);
    }
  }
  return known;
}

/**
 * Termin aus einer Sheet-Zeile; null, wenn Spalte A kein Datum enthält.
 * Gruppenstunde: { id, datum, typ: "gruppenstunde", haupt, hilfs, bemerkung }
 * (leer = noch offen). Hinweis (z. B. Ferien): { id, datum, typ: "hinweis", titel, bemerkung }.
 * Steht nur in B etwas, ist es eine Gruppenstunde mit offener Hilfsleitung, wenn
 * der Text ein bekannter Name ist (steht sonst irgendwo als Leitung), sonst ein Hinweis.
 */
function parseTermin(row, zeile, known = new Set()) {
  const datum = cellDate(row[0]);
  if (!datum) return null;
  const haupt = text(row[COL.haupt]);
  const hilfs = text(row[COL.hilfs]);
  const bemerkung = text(row[3]);
  const hinweis = hilfs === "" && haupt !== "" && !known.has(norm(haupt));
  if (hinweis) return { id: zeile, datum, typ: "hinweis", titel: haupt, bemerkung };
  return { id: zeile, datum, typ: "gruppenstunde", haupt, hilfs, bemerkung };
}

function colLetter(index) {
  return String.fromCharCode(65 + index);
}

async function defaultRequest(method, sheetId, path, body) {
  const headers = {
    Authorization: "Bearer " + (await getAccessToken()),
    "Content-Type": "application/json",
  };
  const url = `https://sheets.googleapis.com/v4/spreadsheets/${sheetId}/values/${path}`;
  const json = JSON.stringify(body || {});
  const raw =
    method === "GET"
      ? await httpGet(url, headers)
      : method === "PUT"
        ? await httpPut(url, json, headers)
        : await httpPost(url, json, headers);
  let parsed;
  try {
    parsed = JSON.parse(raw);
  } catch (e) {
    throw Object.assign(new Error("Ungültige Antwort von Google"), { code: "sheets_invalid" });
  }
  if (parsed.error) {
    throw Object.assign(new Error(parsed.error.message), { code: `sheets_${parsed.error.code}` });
  }
  return parsed;
}

/** @param request (method, sheetId, path, body) => geparste Antwort (Tests setzen eine eigene ein) */
function createSheets(request = defaultRequest) {
  async function readRow(sheetId, zeile) {
    const res = await request("GET", sheetId, `A${zeile}:D${zeile}?${RENDER}`);
    return (res.values && res.values[0]) || [];
  }

  const validRow = (zeile) => Number.isInteger(zeile) && zeile >= 2 && zeile <= MAX_ROWS;

  return {
    /** Prüft, dass das Sheet lesbar ist (wirft sonst). */
    async check(sheetId) {
      await request("GET", sheetId, "A1:D1");
    },

    /** Termine und Hinweise ab [ab] (JJJJ-MM-TT), aufsteigend nach Datum und Zeile. */
    async readTermine(sheetId, ab) {
      const res = await request("GET", sheetId, `A1:D${MAX_ROWS}?${RENDER}`);
      const rows = res.values || [];
      const known = knownNames(rows.slice(1));
      const termine = [];
      rows.forEach((row, i) => {
        const t = i === 0 ? null : parseTermin(row, i + 1, known);
        if (t && t.datum >= ab) termine.push(t);
      });
      termine.sort((a, b) => (a.datum < b.datum ? -1 : a.datum > b.datum ? 1 : a.id - b.id));
      return termine.slice(0, MAX_TERMINE);
    },

    /**
     * Trägt [name] als [rolle] ("haupt" oder "hilfs") ein. Ergebnis: "ok",
     * "not_found" (Zeile hat kein Datum), "duplicate" (Name steht schon in der
     * Zeile) oder "taken" (die Stelle ist schon besetzt).
     */
    async addEintrag(sheetId, zeile, rolle, name) {
      if (!validRow(zeile) || !(rolle in COL)) return "not_found";
      const row = await readRow(sheetId, zeile);
      if (cellDate(row[0]) === null) return "not_found";
      const wanted = norm(name);
      if ([COL.haupt, COL.hilfs].some((c) => norm(row[c]) === wanted)) return "duplicate";
      if (text(row[COL[rolle]]) !== "") return "taken";
      // RAW: Der Name bleibt Text (keine Formel, kein Datum, keine Zahl).
      await request("PUT", sheetId, `${colLetter(COL[rolle])}${zeile}?valueInputOption=RAW`, {
        values: [[name]],
      });
      return "ok";
    },

    /** Leert die Zelle der [rolle], wenn dort [name] steht; sonst false. */
    async removeEintrag(sheetId, zeile, rolle, name) {
      if (!validRow(zeile) || !(rolle in COL)) return false;
      const row = await readRow(sheetId, zeile);
      if (cellDate(row[0]) === null || norm(row[COL[rolle]]) !== norm(name)) return false;
      await request("POST", sheetId, `${colLetter(COL[rolle])}${zeile}:clear`);
      return true;
    },
  };
}

module.exports = { createSheets, sheetIdFromLink, cellDate, parseTermin, knownNames };
