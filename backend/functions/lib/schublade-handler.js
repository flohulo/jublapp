"use strict";

// Scannen eines Schubladen-Codes (Funktion: ../schublade.mjs). Diese Function
// ist ohne Sitzung erreichbar (Ausnahme in backend/edge-functions/auth.js) und
// prüft selbst: Ohne PIN-Login geht es nur bei Codes mit ohneLogin.
//
// GET  ?id=7            -> { ok, vorlage: { id, artikel, menge, mengeFrei } }
// POST ?id=7 {menge?}   -> { ok, artikel, menge }   setzt den Artikel auf die Liste
//
// Fehler: 404 not_found (Code gibt es nicht), 401 login_required (Code
// verlangt die Anmeldung), 400 invalid_amount / list_full.
const { corsHeaders } = require("./cors");
const { MAX_ITEMS } = require("./einkauf-store");

const MAX_MENGE = 40;

function parseId(query) {
  return /^\d{1,9}$/.test(query.id || "") ? Number(query.id) : null;
}

function errorCode(e) {
  const raw = (e && (e.code || e.name)) || "unknown";
  return String(raw).replace(/[^A-Za-z0-9_.-]/g, "").slice(0, 60) || "unknown";
}

/**
 * @param getStores  () => ({ vorlagen, einkauf }) (Tests setzen eigene ein)
 * @param isAuthed   (cookieHeader) => boolean, PIN-Login
 */
function createHandler(getStores, isAuthed) {
  return async (req) => {
    const headers = corsHeaders({
      "Content-Type": "application/json",
      "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
    });
    const respond = (status, body) => new Response(JSON.stringify(body), { status, headers });
    const fail = (status, error) => respond(status, { ok: false, error });

    if (req.method === "OPTIONS") return new Response(null, { status: 200, headers });
    if (req.method !== "GET" && req.method !== "POST") return fail(405, "Method not allowed");

    const id = parseId(Object.fromEntries(new URL(req.url).searchParams));
    if (id === null) return fail(400, "invalid_id");

    let body = {};
    if (req.method === "POST") {
      try {
        body = JSON.parse((await req.text()) || "{}");
      } catch (e) {
        return fail(400, "invalid_json");
      }
    }

    try {
      const { vorlagen, einkauf } = getStores();
      const vorlage = await vorlagen.get(id);
      if (!vorlage) return fail(404, "not_found");
      if (!vorlage.ohneLogin && !isAuthed(req.headers.get("cookie") || "")) {
        return fail(401, "login_required");
      }

      if (req.method === "GET") {
        const { artikel, menge, mengeFrei } = vorlage;
        return respond(200, { ok: true, vorlage: { id, artikel, menge, mengeFrei } });
      }

      // Menge: bei mengeFrei die eingegebene (leer = Vorgabe), sonst immer die Vorgabe.
      let menge = vorlage.menge;
      if (vorlage.mengeFrei && body && body.menge !== undefined && body.menge !== null) {
        if (typeof body.menge !== "string" || body.menge.trim().length > MAX_MENGE) {
          return fail(400, "invalid_amount");
        }
        menge = body.menge.trim() || vorlage.menge;
      }
      if ((await einkauf.count()) >= MAX_ITEMS) return fail(400, "list_full");
      await einkauf.create({ artikel: vorlage.artikel, menge, erledigt: false });
      return respond(200, { ok: true, artikel: vorlage.artikel, menge });
    } catch (e) {
      console.error("Schubladen-Code nicht verfügbar:", e && e.message);
      return respond(503, { ok: false, error: "unavailable", code: errorCode(e) });
    }
  };
}

module.exports = { createHandler };
