"use strict";

// Leiterplanung im Google Sheet eines Semesters. Das erste Blatt hat in Zeile 1
// Überschriften; ab Zeile 2 steht je Gruppenstunde eine Zeile:
//   A Datum | B Gruppe oder Programm | C benötigte Leitende | D... je ein Name
// Die Termin-ID ist die Zeilennummer im Sheet. Zugriff über den Service-Account
// (das Sheet muss für ihn zum Bearbeiten freigegeben sein).
const { httpGet, httpPost, httpPut } = require("./http");
const { getAccessToken } = require("./google-auth");

const FIRST_NAME_COL = 3; // Spalte D
const LAST_COL = 25; // Spalte Z
const MAX_ROWS = 300;
const MAX_TERMINE = 100;
const MAX_BENOETIGT = 20;
const DEFAULT_BENOETIGT = 2;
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

/** Name für Vergleiche: Leerzeichen zusammengefasst, ohne Gross-/Kleinschreibung. */
function norm(value) {
  return text(value).replace(/\s+/g, " ").toLowerCase();
}

function names(row) {
  return row.slice(FIRST_NAME_COL, LAST_COL + 1).map(text).filter(Boolean);
}

/** Termin aus einer Sheet-Zeile; null, wenn Spalte A kein Datum enthält. */
function parseTermin(row, zeile) {
  const datum = cellDate(row[0]);
  if (!datum) return null;
  const n = Number(row[2]);
  return {
    id: zeile,
    datum,
    titel: text(row[1]),
    benoetigt: Number.isInteger(n) && n >= 1 && n <= MAX_BENOETIGT ? n : DEFAULT_BENOETIGT,
    leitende: names(row).map((name) => ({ name })),
  };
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
    const res = await request("GET", sheetId, `A${zeile}:Z${zeile}?${RENDER}`);
    return (res.values && res.values[0]) || [];
  }

  const validRow = (zeile) => Number.isInteger(zeile) && zeile >= 2 && zeile <= MAX_ROWS;

  return {
    /** Prüft, dass das Sheet lesbar ist (wirft sonst). */
    async check(sheetId) {
      await request("GET", sheetId, "A1:Z1");
    },

    /** Termine ab [ab] (JJJJ-MM-TT), aufsteigend nach Datum und Zeile. */
    async readTermine(sheetId, ab) {
      const res = await request("GET", sheetId, `A1:Z${MAX_ROWS}?${RENDER}`);
      const termine = [];
      (res.values || []).forEach((row, i) => {
        const t = i === 0 ? null : parseTermin(row, i + 1);
        if (t && t.datum >= ab) termine.push(t);
      });
      termine.sort((a, b) => (a.datum < b.datum ? -1 : a.datum > b.datum ? 1 : a.id - b.id));
      return termine.slice(0, MAX_TERMINE);
    },

    /** "ok", "not_found" (Zeile ist keine Gruppenstunde), "duplicate" oder "full". */
    async addEintrag(sheetId, zeile, name) {
      if (!validRow(zeile)) return "not_found";
      const row = await readRow(sheetId, zeile);
      if (!parseTermin(row, zeile)) return "not_found";
      const wanted = norm(name);
      if (names(row).some((n) => norm(n) === wanted)) return "duplicate";
      let col = -1;
      for (let c = FIRST_NAME_COL; c <= LAST_COL; c++) {
        if (text(row[c]) === "") {
          col = c;
          break;
        }
      }
      if (col < 0) return "full";
      // RAW: Der Name bleibt Text (keine Formel, kein Datum, keine Zahl).
      await request("PUT", sheetId, `${colLetter(col)}${zeile}?valueInputOption=RAW`, {
        values: [[name]],
      });
      return "ok";
    },

    /** Leert die Zelle mit [name]; false, wenn der Name nicht (mehr) dasteht. */
    async removeEintrag(sheetId, zeile, name) {
      if (!validRow(zeile)) return false;
      const row = await readRow(sheetId, zeile);
      if (!parseTermin(row, zeile)) return false;
      const wanted = norm(name);
      for (let c = FIRST_NAME_COL; c <= LAST_COL; c++) {
        if (norm(row[c]) === wanted) {
          await request("POST", sheetId, `${colLetter(c)}${zeile}:clear`);
          return true;
        }
      }
      return false;
    },
  };
}

module.exports = { createSheets, sheetIdFromLink, cellDate, parseTermin };
