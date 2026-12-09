"use strict";

// Leiterplanung im Google Sheet eines Semesters. Das erste Blatt hat in Zeile 1
// Überschriften; ab Zeile 2 steht je Datum eine Zeile:
//   A Datum | B Hauptleitung | C Hilfsleitung | D Bemerkung | E Verlauf | F Ausfall
// Steht in F ein Text (der Grund), fällt die Gruppenstunde aus.
// Spalte E führt die App: jede Änderung hängt eine Zeile "Zeitpunkt Name: Text" an.
// Zeilen wie "Ferien" oder "Kinderfestival" (Text in B, sonst nichts) sind
// Hinweise ohne Gruppenstunde. Die Termin-ID ist die Zeilennummer im Sheet.
// Zugriff über den Service-Account (das Sheet muss für ihn zum Bearbeiten
// freigegeben sein).
const { httpGet, httpPost, httpPut } = require("./http");
const { getAccessToken } = require("./google-auth");

const COL = { haupt: 1, hilfs: 2 };
const MAX_ROWS = 300;
const MAX_TERMINE = 100;
const MAX_TEXT = 200;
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

/** Zeitpunkt für den Verlauf, z. B. "09.12.2026 14:05" (Schweizer Zeit). */
function nowZurich(date = new Date()) {
  const parts = new Intl.DateTimeFormat("de-CH", {
    timeZone: "Europe/Zurich",
    day: "2-digit",
    month: "2-digit",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
    hourCycle: "h23",
  }).formatToParts(date);
  const get = (type) => parts.find((p) => p.type === type).value;
  return `${get("day")}.${get("month")}.${get("year")} ${get("hour")}:${get("minute")}`;
}

/** "JJJJ-MM-TT" als "TT.MM.JJJJ". */
function germanDate(iso) {
  const [y, m, d] = iso.split("-");
  return `${Number(d)}.${Number(m)}.${y}`;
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
  const verlauf = text(row[4]);
  const ausfall = text(row[5]);
  const hinweis = hilfs === "" && haupt !== "" && !known.has(norm(haupt));
  if (hinweis) return { id: zeile, datum, typ: "hinweis", titel: haupt, bemerkung, verlauf };
  return { id: zeile, datum, typ: "gruppenstunde", haupt, hilfs, bemerkung, verlauf, ausfall };
}

function colLetter(index) {
  return String.fromCharCode(65 + index);
}

async function defaultRequest(method, sheetId, path, body) {
  const headers = {
    Authorization: "Bearer " + (await getAccessToken()),
    "Content-Type": "application/json",
  };
  // Pfade mit ":" vorne (":batchUpdate") gehören direkt an "values".
  const url = `https://sheets.googleapis.com/v4/spreadsheets/${sheetId}/values${path.startsWith(":") ? "" : "/"}${path}`;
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

const ROLLEN = { haupt: "Hauptleitung", hilfs: "Hilfsleitung" };

/** @param request (method, sheetId, path, body) => geparste Antwort; @param now () => Zeitpunkt (Tests setzen eigene ein) */
function createSheets(request = defaultRequest, now = nowZurich) {
  async function readRow(sheetId, zeile) {
    const res = await request("GET", sheetId, `A${zeile}:F${zeile}?${RENDER}`);
    return (res.values && res.values[0]) || [];
  }

  /** Schreibt Zellen [{ range, value }] in einem Aufruf (RAW: Text bleibt Text). */
  async function write(sheetId, cells) {
    await request("POST", sheetId, ":batchUpdate", {
      valueInputOption: "RAW",
      data: cells.map((c) => ({ range: c.range, values: [[c.value]] })),
    });
  }

  /** Verlauf der Zeile [row] mit einer neuen Zeile am Ende, als Zelle E[zeile]. */
  function verlauf(row, zeile, von, textLine) {
    const line = `${now()} ${von}: ${textLine}`;
    const old = text(row[4]);
    return { range: `E${zeile}`, value: old ? `${old}\n${line}` : line };
  }

  const validRow = (zeile) => Number.isInteger(zeile) && zeile >= 2 && zeile <= MAX_ROWS;
  const isTermin = (row) => cellDate(row[0]) !== null;
  const withGrund = (grund) => (grund ? ` (${grund})` : "");

  return {
    /** Prüft, dass das Sheet lesbar ist (wirft sonst). */
    async check(sheetId) {
      await request("GET", sheetId, "A1:F1");
    },

    /** Termine und Hinweise ab [ab] (JJJJ-MM-TT), aufsteigend nach Datum und Zeile. */
    async readTermine(sheetId, ab) {
      const res = await request("GET", sheetId, `A1:F${MAX_ROWS}?${RENDER}`);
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
      if (!isTermin(row)) return "not_found";
      const wanted = norm(name);
      if ([COL.haupt, COL.hilfs].some((c) => norm(row[c]) === wanted)) return "duplicate";
      if (text(row[COL[rolle]]) !== "") return "taken";
      if (text(row[5]) !== "") return "cancelled";
      await write(sheetId, [
        { range: `${colLetter(COL[rolle])}${zeile}`, value: name },
        verlauf(row, zeile, name, `als ${ROLLEN[rolle]} eingetragen`),
      ]);
      return "ok";
    },

    /** Leert die Zelle der [rolle], wenn dort [name] steht; sonst false. [von] trägt die Änderung ein. */
    async removeEintrag(sheetId, zeile, rolle, name, von, grund) {
      if (!validRow(zeile) || !(rolle in COL)) return false;
      const row = await readRow(sheetId, zeile);
      if (!isTermin(row) || norm(row[COL[rolle]]) !== norm(name)) return false;
      await write(sheetId, [
        { range: `${colLetter(COL[rolle])}${zeile}`, value: "" },
        verlauf(row, zeile, von, `${ROLLEN[rolle]} ${text(row[COL[rolle]])} ausgetragen${withGrund(grund)}`),
      ]);
      return true;
    },

    /**
     * Ersetzt [alt] durch [neu] bei [rolle]. Ergebnis: "ok", "not_found",
     * "changed" (dort steht nicht mehr [alt]) oder "duplicate" ([neu] steht schon in der Zeile).
     */
    async wechsel(sheetId, zeile, rolle, alt, neu, von, grund) {
      if (!validRow(zeile) || !(rolle in COL)) return "not_found";
      const row = await readRow(sheetId, zeile);
      if (!isTermin(row)) return "not_found";
      if (norm(row[COL[rolle]]) !== norm(alt)) return "changed";
      const wanted = norm(neu);
      if (wanted !== norm(alt) && [COL.haupt, COL.hilfs].some((c) => norm(row[c]) === wanted)) {
        return "duplicate";
      }
      await write(sheetId, [
        { range: `${colLetter(COL[rolle])}${zeile}`, value: neu },
        verlauf(row, zeile, von, `${ROLLEN[rolle]} ${text(row[COL[rolle]])} zu ${neu} gewechselt${withGrund(grund)}`),
      ]);
      return "ok";
    },

    /**
     * Ändert die Bemerkung (D) und, bei einem Hinweis (nur B gefüllt), den Text in B.
     * Ergebnis: "ok" oder "not_found".
     */
    async setBemerkung(sheetId, zeile, { bemerkung, titel }, von, grund) {
      if (!validRow(zeile)) return "not_found";
      const row = await readRow(sheetId, zeile);
      if (!isTermin(row)) return "not_found";
      const cells = [{ range: `D${zeile}`, value: bemerkung }];
      const lines = [];
      if (bemerkung !== text(row[3])) lines.push(`Bemerkung geändert zu "${bemerkung}"`);
      if (titel !== undefined && text(row[COL.hilfs]) === "" && titel !== text(row[COL.haupt])) {
        cells.push({ range: `B${zeile}`, value: titel });
        lines.push(`Text geändert zu "${titel}"`);
      }
      const v = verlauf(row, zeile, von, `${lines.join(", ") || "Bemerkung bestätigt"}${withGrund(grund)}`);
      await write(sheetId, [...cells, v]);
      return "ok";
    },

    /**
     * Setzt den Ausfall (F) einer Gruppenstunde: [ausfall] true schreibt [grund]
     * als Text in F, false leert F (die Gruppenstunde findet doch statt).
     * Ergebnis: "ok" oder "not_found".
     */
    async setAusfall(sheetId, zeile, ausfall, von, grund) {
      if (!validRow(zeile)) return "not_found";
      const row = await readRow(sheetId, zeile);
      if (!isTermin(row)) return "not_found";
      await write(sheetId, [
        { range: `F${zeile}`, value: ausfall ? grund : "" },
        verlauf(
          row,
          zeile,
          von,
          ausfall ? `Gruppenstunde fällt aus (${grund})` : `Gruppenstunde findet doch statt${withGrund(grund)}`,
        ),
      ]);
      return "ok";
    },

    /**
     * Legt einen Termin am Ende des Sheets an: [typ] "gruppenstunde" (beide
     * Stellen offen) oder "hinweis" (Text [titel] in B). Ergebnis: "ok" oder "full".
     */
    async addTermin(sheetId, { datum, typ, titel, bemerkung }, von) {
      const res = await request("GET", sheetId, `A1:E${MAX_ROWS}?${RENDER}`);
      const zeile = (res.values || []).length + 1;
      if (zeile > MAX_ROWS) return "full";
      const row = [germanDate(datum), typ === "hinweis" ? titel : "", "", bemerkung || ""];
      const line = `${now()} ${von}: Termin angelegt`;
      await request("PUT", sheetId, `A${zeile}:E${zeile}?valueInputOption=RAW`, {
        values: [[...row, line]],
      });
      return "ok";
    },
  };
}

module.exports = { createSheets, sheetIdFromLink, cellDate, parseTermin, knownNames, nowZurich, MAX_TEXT };
