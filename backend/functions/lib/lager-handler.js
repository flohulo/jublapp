"use strict";

// Logik der Lager-Verwaltung (Funktion: backend/functions/lager.mjs). Die Lesezugriffe (aktive Lager) stehen jedem angemeldeten
// App-Nutzer offen (PIN-Login, geprüft von der Edge Function). Anlegen, Ändern
// und Löschen sowie die Liste aller Lager verlangen zusätzlich eine
// Netlify-Identity-Anmeldung: lager.mjs prüft das JWT im Authorization-Header
// gegen den Identity-Endpunkt und legt den Nutzer in context.clientContext.user ab.
const { corsHeaders } = require("./cors");
const { createLagerStore, validateLager } = require("./lager-store");

function respond(statusCode, body, headers) {
  return { statusCode, headers, body: JSON.stringify(body) };
}

function parseId(event) {
  const raw = event.queryStringParameters && event.queryStringParameters.id;
  return /^\d{1,9}$/.test(raw || "") ? Number(raw) : null;
}

// Pro Funktionsinstanz einmal anlegen (Verbindung und Tabellenprüfung wiederverwenden).
let sharedStore = null;
function defaultStore() {
  if (!sharedStore) {
    const { getDatabase } = require("@netlify/database");
    sharedStore = createLagerStore(getDatabase().sql);
  }
  return sharedStore;
}

/** Handler-Fabrik, damit Tests einen Store einsetzen können. */
function createHandler(getStore = defaultStore) {
  return async (event, context) => {
    const headers = corsHeaders({
      "Content-Type": "application/json",
      "Access-Control-Allow-Headers": "Content-Type, Authorization",
    });
    const method = event.httpMethod;

    if (method === "OPTIONS") return { statusCode: 200, headers, body: "" };

    const isAdmin = Boolean(context && context.clientContext && context.clientContext.user);
    const wantsAll = event.queryStringParameters && event.queryStringParameters.all === "1";

    if (method === "GET" && !wantsAll) {
      return run(headers, async (store) => ({
        ok: true,
        lager: await store.list({ onlyActive: true }),
      }), getStore);
    }

    if (!["GET", "POST", "PUT", "DELETE"].includes(method)) {
      return respond(405, { error: "Method not allowed" }, headers);
    }
    if (!isAdmin) return respond(401, { error: "Unauthorized" }, headers);

    if (method === "GET") {
      return run(headers, async (store) => ({
        ok: true,
        lager: await store.list({ onlyActive: false }),
      }), getStore);
    }

    let body = {};
    if (method !== "DELETE") {
      try {
        body = JSON.parse(event.body || "{}");
      } catch (e) {
        return respond(400, { error: "invalid_json" }, headers);
      }
    }

    const id = method === "POST" ? null : parseId(event);
    if (method !== "POST" && id === null) {
      return respond(400, { error: "invalid_id" }, headers);
    }

    const checked = method === "DELETE" ? { value: {} } : validateLager(body, { partial: method === "PUT" });
    if (checked.error) return respond(400, { error: checked.error }, headers);

    return run(headers, async (store) => {
      if (method === "POST") return { ok: true, lager: await store.create(checked.value) };
      if (method === "PUT") {
        const lager = await store.update(id, checked.value);
        return lager ? { ok: true, lager } : null;
      }
      return (await store.remove(id)) ? { ok: true } : null;
    }, getStore);
  };
}

/**
 * Kurzer Fehlercode für die Fehlersuche (Postgres-Code oder Fehlername, z. B.
 * "42501" oder "MissingDatabaseConnectionError"). Bewusst ohne die Meldung,
 * weil diese Verbindungsdaten enthalten kann.
 */
function errorCode(e) {
  const raw = (e && (e.code || e.name)) || "unknown";
  return String(raw).replace(/[^A-Za-z0-9_.-]/g, "").slice(0, 60) || "unknown";
}

async function run(headers, action, getStore) {
  try {
    const result = await action(getStore());
    return result ? respond(200, result, headers) : respond(404, { error: "Not found" }, headers);
  } catch (e) {
    console.error("Lager-Datenbank nicht verfügbar:", e && e.message);
    return respond(
      503,
      { error: "Lager temporarily unavailable", code: errorCode(e) },
      headers,
    );
  }
}

module.exports = { createHandler, defaultStore };
