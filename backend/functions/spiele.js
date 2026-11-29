"use strict";

// Spieledatenbank: liest die Spiele aus dem Google Sheet (Tab «Spiele») und
// gibt sie angemeldeten Leitenden als JSON zurück. Angemeldete Leitende
// können Spiele auch anlegen (POST) und bearbeiten (PUT ?id=<Zeile>).
// Gelöscht wird nur direkt im Sheet.

const { corsHeaders } = require("./lib/cors");
const { verifyAuth } = require("./lib/auth");
const { getAccessToken } = require("./lib/google-auth");
const { httpGet, httpSend } = require("./lib/http");
const { sanitizeCell } = require("./lib/sheets-api");
const { parseSpiele, mapHeader, text, validateSpiel, toRow } = require("./lib/spiele");

// Kurzer Zwischenspeicher pro Funktionsinstanz, damit nicht jeder Aufruf das
// Sheet liest. Änderungen im Sheet sind spätestens nach dieser Zeit sichtbar,
// Änderungen aus der App sofort (der Speicher wird dann geleert).
const CACHE_MS = 5 * 60 * 1000;
let cache = null;

function sheetUrl(range, query = "") {
  const id = process.env.GOOGLE_SHEET_ID;
  if (!id) throw new Error("GOOGLE_SHEET_ID missing in environment!");
  return `https://sheets.googleapis.com/v4/spreadsheets/${id}/values/${encodeURIComponent(range)}${query}`;
}

function sheetName() {
  return process.env.SPIELE_SHEET || "Spiele";
}

function parse(raw) {
  const parsed = JSON.parse(raw);
  if (parsed.error) throw new Error(parsed.error.message);
  return parsed;
}

/** Zugriff auf das Google Sheet (in Tests ersetzbar). */
const sheetStore = {
  async readValues() {
    const token = await getAccessToken();
    const raw = await httpGet(sheetUrl(sheetName()), { Authorization: "Bearer " + token });
    return parse(raw).values || [];
  },
  async appendRow(row) {
    const token = await getAccessToken();
    parse(
      await httpSend(
        "POST",
        sheetUrl(sheetName(), ":append?valueInputOption=USER_ENTERED&insertDataOption=INSERT_ROWS"),
        JSON.stringify({ values: [row.map(sanitizeCell)] }),
        { Authorization: "Bearer " + token, "Content-Type": "application/json" },
      ),
    );
  },
  async updateRow(rowNumber, row) {
    const token = await getAccessToken();
    parse(
      await httpSend(
        "PUT",
        sheetUrl(`${sheetName()}!A${rowNumber}`, "?valueInputOption=USER_ENTERED"),
        JSON.stringify({ values: [row.map(sanitizeCell)] }),
        { Authorization: "Bearer " + token, "Content-Type": "application/json" },
      ),
    );
  },
};

function parseBody(event) {
  try {
    const raw = event.isBase64Encoded
      ? Buffer.from(event.body || "", "base64").toString("utf8")
      : event.body || "";
    return JSON.parse(raw);
  } catch (e) {
    return null;
  }
}

function createHandler({ store = sheetStore, now = Date.now } = {}) {
  return async (event) => {
    const headers = corsHeaders({ "Content-Type": "application/json" });
    const reply = (statusCode, body) => ({
      statusCode,
      headers,
      body: JSON.stringify(body),
    });
    const method = event.httpMethod;

    if (method === "OPTIONS") return { statusCode: 200, headers, body: "" };
    if (!["GET", "POST", "PUT"].includes(method)) {
      return reply(405, { ok: false, error: "method_not_allowed" });
    }
    if (!verifyAuth(event)) return reply(401, { ok: false, error: "unauthorized" });

    if (method === "GET") {
      try {
        if (!cache || now() - cache.at > CACHE_MS) {
          cache = { at: now(), spiele: parseSpiele(await store.readValues()) };
        }
        return reply(200, { ok: true, spiele: cache.spiele });
      } catch (e) {
        console.error("Spiele laden fehlgeschlagen:", e.message);
        return reply(502, { ok: false, error: "load_failed", code: "SheetFehler" });
      }
    }

    const body = parseBody(event);
    if (!body) return reply(400, { ok: false, error: "invalid_body" });
    const { value, error } = validateSpiel(body);
    if (error) return reply(400, { ok: false, error });

    let id = null;
    if (method === "PUT") {
      id = Number(event.queryStringParameters?.id);
      if (!Number.isInteger(id) || id < 2) return reply(400, { ok: false, error: "invalid_id" });
    }

    try {
      const values = await store.readValues();
      const header = values[0] || [];
      const col = mapHeader(header);
      if (col.name < 0) return reply(500, { ok: false, error: "save_failed", code: "SpalteNameFehlt" });

      if (method === "POST") {
        await store.appendRow(toRow(header, value));
      } else {
        // Die ID ist die Zeilennummer. Wurden im Sheet inzwischen Zeilen
        // verschoben, steht dort ein anderes Spiel: dann nicht überschreiben.
        const existing = values[id - 1];
        const original = typeof body.originalName === "string" ? body.originalName.trim() : "";
        if (!existing || text(existing[col.name]) !== original) {
          return reply(409, { ok: false, error: "conflict" });
        }
        await store.updateRow(id, toRow(header, value, existing));
      }
      cache = null;
      return reply(200, { ok: true });
    } catch (e) {
      console.error("Spiel speichern fehlgeschlagen:", e.message);
      return reply(502, { ok: false, error: "save_failed", code: "SheetFehler" });
    }
  };
}

function resetCache() {
  cache = null;
}

exports.handler = createHandler();
exports.createHandler = createHandler;
exports.resetCache = resetCache;
