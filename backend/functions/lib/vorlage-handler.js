"use strict";

// Schubladen-Codes der Einkaufsliste (Funktion: ../einkauf-vorlage.mjs).
//
// Mit PIN-Login (wer den Code an der Schublade scannt):
//   GET ?id=1              -> { ok, vorlage: { id, artikel, menge } }
// Zusätzlich mit Netlify-Identity-Anmeldung (Admin, wie bei den Lagern):
//   GET ?all=1             -> { ok, vorlagen: [...] }
//   POST {artikel, menge}  -> { ok, vorlage }
//   PUT ?id=1 {...}        -> { ok, vorlage }
//   DELETE ?id=1           -> { ok }
//
// Den Artikel auf die Einkaufsliste setzt danach die App über /api/einkauf.
const { corsHeaders } = require("./cors");
const { validateVorlage, MAX_VORLAGEN } = require("./vorlage-store");

function parseId(query) {
  return /^\d{1,9}$/.test(query.id || "") ? Number(query.id) : null;
}

function errorCode(e) {
  const raw = (e && (e.code || e.name)) || "unknown";
  return String(raw).replace(/[^A-Za-z0-9_.-]/g, "").slice(0, 60) || "unknown";
}

/**
 * @param getStore  liefert den Store (Tests setzen einen eigenen ein)
 * @param isAuthed  (cookieHeader) => boolean, PIN-Login
 * @param isAdmin   async (req) => boolean, Netlify-Identity-Anmeldung
 */
function createHandler(getStore, isAuthed, isAdmin) {
  return async (req) => {
    const headers = corsHeaders({
      "Content-Type": "application/json",
      "Access-Control-Allow-Headers": "Content-Type, Authorization",
      "Access-Control-Allow-Methods": "GET, POST, PUT, DELETE, OPTIONS",
    });
    const respond = (status, body) => new Response(JSON.stringify(body), { status, headers });
    const fail = (status, error) => respond(status, { ok: false, error });

    if (req.method === "OPTIONS") return new Response(null, { status: 200, headers });
    if (!isAuthed(req.headers.get("cookie") || "")) return fail(401, "Unauthorized");
    const query = Object.fromEntries(new URL(req.url).searchParams);

    try {
      if (req.method === "GET" && query.all !== "1") {
        const id = parseId(query);
        if (id === null) return fail(400, "invalid_id");
        const vorlage = await getStore().get(id);
        return vorlage ? respond(200, { ok: true, vorlage }) : fail(404, "not_found");
      }

      if (!["GET", "POST", "PUT", "DELETE"].includes(req.method)) {
        return fail(405, "Method not allowed");
      }
      if (!(await isAdmin(req))) return fail(403, "admin_required");

      const store = getStore();
      if (req.method === "GET") {
        return respond(200, { ok: true, vorlagen: await store.list() });
      }

      let body = {};
      if (req.method !== "DELETE") {
        try {
          body = JSON.parse((await req.text()) || "{}");
        } catch (e) {
          return fail(400, "invalid_json");
        }
      }

      if (req.method === "POST") {
        const checked = validateVorlage(body);
        if (checked.error) return fail(400, checked.error);
        if ((await store.count()) >= MAX_VORLAGEN) return fail(400, "list_full");
        return respond(200, { ok: true, vorlage: await store.create(checked.value) });
      }

      const id = parseId(query);
      if (id === null) return fail(400, "invalid_id");
      if (req.method === "PUT") {
        const checked = validateVorlage(body, { partial: true });
        if (checked.error) return fail(400, checked.error);
        const vorlage = await store.update(id, checked.value);
        return vorlage ? respond(200, { ok: true, vorlage }) : fail(404, "not_found");
      }
      return (await store.remove(id)) ? respond(200, { ok: true }) : fail(404, "not_found");
    } catch (e) {
      console.error("Schubladen-Codes nicht verfügbar:", e && e.message);
      return respond(503, { ok: false, error: "unavailable", code: errorCode(e) });
    }
  };
}

module.exports = { createHandler };
