"use strict";

// Spieledatenbank: liest die Spiele aus dem Google Sheet (Tab «Spiele») und
// gibt sie angemeldeten Leitenden als JSON zurück. Gepflegt werden die Spiele
// direkt im Sheet.

const { corsHeaders } = require("./lib/cors");
const { verifyAuth } = require("./lib/auth");
const { getAccessToken } = require("./lib/google-auth");
const { httpGet } = require("./lib/http");
const { parseSpiele } = require("./lib/spiele");

// Kurzer Zwischenspeicher pro Funktionsinstanz, damit nicht jeder Aufruf das
// Sheet liest. Änderungen im Sheet sind spätestens nach dieser Zeit sichtbar.
const CACHE_MS = 5 * 60 * 1000;
let cache = null;

async function loadValues() {
  const id = process.env.GOOGLE_SHEET_ID;
  if (!id) throw new Error("GOOGLE_SHEET_ID missing in environment!");
  const sheet = process.env.SPIELE_SHEET || "Spiele";
  const token = await getAccessToken();
  const url = `https://sheets.googleapis.com/v4/spreadsheets/${id}/values/${encodeURIComponent(sheet)}`;
  const parsed = JSON.parse(await httpGet(url, { Authorization: "Bearer " + token }));
  if (parsed.error) throw new Error(parsed.error.message);
  return parsed.values || [];
}

function createHandler({ load = loadValues, now = Date.now } = {}) {
  return async (event) => {
    const headers = corsHeaders({ "Content-Type": "application/json" });
    const reply = (statusCode, body) => ({
      statusCode,
      headers,
      body: JSON.stringify(body),
    });

    if (event.httpMethod === "OPTIONS") return { statusCode: 200, headers, body: "" };
    if (event.httpMethod !== "GET") return reply(405, { ok: false, error: "method_not_allowed" });
    if (!verifyAuth(event)) return reply(401, { ok: false, error: "unauthorized" });

    try {
      if (!cache || now() - cache.at > CACHE_MS) {
        cache = { at: now(), spiele: parseSpiele(await load()) };
      }
      return reply(200, { ok: true, spiele: cache.spiele });
    } catch (e) {
      console.error("Spiele laden fehlgeschlagen:", e.message);
      return reply(502, { ok: false, error: "load_failed", code: "SheetFehler" });
    }
  };
}

function resetCache() {
  cache = null;
}

exports.handler = createHandler();
exports.createHandler = createHandler;
exports.resetCache = resetCache;
