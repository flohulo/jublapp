"use strict";

// Logik der Leiterplanung (Funktion: ../planung.mjs). Jeder mit PIN
// angemeldete Nutzer darf Termine lesen und sich (oder andere) ein- und
// austragen. Termine anlegen und löschen darf nur ein Admin (zusätzlich
// Netlify-Identity-Anmeldung wie bei den Lagern), sonst 403 admin_required.
//
// GET                          -> { ok, termine: [{ id, datum, titel, benoetigt, leitende: [{ id, name }] }] }
//                                 (ab heute, Zeitzone Europe/Zurich)
// POST {datum, titel, benoetigt} -> { ok }              Termin anlegen (Admin)
// DELETE ?id=1                 -> { ok }              Termin löschen samt Einträgen (Admin)
// POST ?termin=1 {name}        -> { ok }              eintragen
// DELETE ?eintrag=5            -> { ok }              austragen
const { corsHeaders } = require("./cors");
const { validateTermin, validateName } = require("./planung-store");

function parseId(raw) {
  return /^\d{1,9}$/.test(raw || "") ? Number(raw) : null;
}

function errorCode(e) {
  const raw = (e && (e.code || e.name)) || "unknown";
  return String(raw).replace(/[^A-Za-z0-9_.-]/g, "").slice(0, 60) || "unknown";
}

/** Heutiges Datum in der Schweiz als JJJJ-MM-TT. */
function todayZurich(now = new Date()) {
  return new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Zurich" }).format(now);
}

/**
 * @param getStore  liefert den Store (Tests setzen einen eigenen ein)
 * @param isAuthed  (cookieHeader) => boolean, PIN-Login
 * @param isAdmin   async (req) => boolean, Netlify-Identity-Anmeldung
 * @param today     heutiges Datum (Tests)
 */
function createHandler(getStore, isAuthed, isAdmin, today = todayZurich) {
  return async (req) => {
    const headers = corsHeaders({
      "Content-Type": "application/json",
      "Access-Control-Allow-Headers": "Content-Type, Authorization",
      "Access-Control-Allow-Methods": "GET, POST, DELETE, OPTIONS",
    });
    const respond = (status, body) => new Response(JSON.stringify(body), { status, headers });
    const fail = (status, error) => respond(status, { ok: false, error });

    if (req.method === "OPTIONS") return new Response(null, { status: 200, headers });
    if (!isAuthed(req.headers.get("cookie") || "")) return fail(401, "Unauthorized");
    const query = Object.fromEntries(new URL(req.url).searchParams);

    let body = {};
    if (req.method === "POST") {
      try {
        body = JSON.parse((await req.text()) || "{}");
      } catch (e) {
        return fail(400, "invalid_json");
      }
    }

    try {
      const store = getStore();
      if (req.method === "GET") {
        return respond(200, { ok: true, termine: await store.list(today()) });
      }
      if (req.method === "POST" && query.termin !== undefined) {
        const terminId = parseId(query.termin);
        if (terminId === null) return fail(400, "invalid_id");
        const checked = validateName(body);
        if (checked.error) return fail(400, checked.error);
        const result = await store.addEintrag(terminId, checked.value.name);
        if (result === "not_found") return fail(404, "not_found");
        if (result !== "ok") return fail(409, result);
        return respond(200, { ok: true });
      }
      if (req.method === "POST") {
        if (!(await isAdmin(req))) return fail(403, "admin_required");
        const checked = validateTermin(body);
        if (checked.error) return fail(400, checked.error);
        if (checked.value.datum < today()) return fail(400, "date_in_past");
        await store.createTermin(checked.value);
        return respond(200, { ok: true });
      }
      if (req.method === "DELETE" && query.eintrag !== undefined) {
        const id = parseId(query.eintrag);
        if (id === null) return fail(400, "invalid_id");
        return (await store.removeEintrag(id)) ? respond(200, { ok: true }) : fail(404, "not_found");
      }
      if (req.method === "DELETE") {
        if (!(await isAdmin(req))) return fail(403, "admin_required");
        const id = parseId(query.id);
        if (id === null) return fail(400, "invalid_id");
        return (await store.removeTermin(id)) ? respond(200, { ok: true }) : fail(404, "not_found");
      }
      return fail(405, "Method not allowed");
    } catch (e) {
      console.error("Leiterplanung nicht verfügbar:", e && e.message);
      return respond(503, { ok: false, error: "unavailable", code: errorCode(e) });
    }
  };
}

module.exports = { createHandler, todayZurich };
