"use strict";

// Logik der Einkaufsliste (Funktion: ../einkauf.mjs). Jeder mit PIN angemeldete
// Nutzer darf lesen, hinzufügen, abhaken und löschen. Die Edge Function prüft
// das Login schon; hier wird es zusätzlich geprüft (verifyAuth).
//
// GET                    -> { ok, artikel: [...] }
// POST   {artikel,menge} -> { ok, artikel }
// PUT    ?id=1 {...}     -> { ok, artikel }
// DELETE ?id=1           -> { ok }
// DELETE ?erledigt=1     -> { ok, entfernt }
const { corsHeaders } = require("./cors");
const { validateArtikel, MAX_ITEMS } = require("./einkauf-store");

function parseId(query) {
  return /^\d{1,9}$/.test(query.id || "") ? Number(query.id) : null;
}

function errorCode(e) {
  const raw = (e && (e.code || e.name)) || "unknown";
  return String(raw).replace(/[^A-Za-z0-9_.-]/g, "").slice(0, 60) || "unknown";
}

/**
 * @param getStore  liefert den Store (Tests setzen einen eigenen ein)
 * @param isAuthed  (cookieHeader) => boolean
 */
function createHandler(getStore, isAuthed) {
  return async (req) => {
    const headers = corsHeaders({
      "Content-Type": "application/json",
      "Access-Control-Allow-Methods": "GET, POST, PUT, DELETE, OPTIONS",
    });
    const respond = (status, body) =>
      new Response(JSON.stringify(body), { status, headers });

    if (req.method === "OPTIONS") return new Response(null, { status: 200, headers });
    if (!isAuthed(req.headers.get("cookie") || "")) {
      return respond(401, { ok: false, error: "Unauthorized" });
    }

    const query = Object.fromEntries(new URL(req.url).searchParams);
    let body = {};
    if (req.method === "POST" || req.method === "PUT") {
      try {
        body = JSON.parse((await req.text()) || "{}");
      } catch (e) {
        return respond(400, { ok: false, error: "invalid_json" });
      }
    }

    try {
      const store = getStore();
      switch (req.method) {
        case "GET":
          return respond(200, { ok: true, artikel: await store.list() });
        case "POST": {
          const checked = validateArtikel(body);
          if (checked.error) return respond(400, { ok: false, error: checked.error });
          if ((await store.count()) >= MAX_ITEMS) {
            return respond(400, { ok: false, error: "list_full" });
          }
          return respond(200, { ok: true, artikel: await store.create(checked.value) });
        }
        case "PUT": {
          const id = parseId(query);
          if (id === null) return respond(400, { ok: false, error: "invalid_id" });
          const checked = validateArtikel(body, { partial: true });
          if (checked.error) return respond(400, { ok: false, error: checked.error });
          const artikel = await store.update(id, checked.value);
          return artikel
            ? respond(200, { ok: true, artikel })
            : respond(404, { ok: false, error: "not_found" });
        }
        case "DELETE": {
          if (query.erledigt === "1") {
            return respond(200, { ok: true, entfernt: await store.removeDone() });
          }
          const id = parseId(query);
          if (id === null) return respond(400, { ok: false, error: "invalid_id" });
          return (await store.remove(id))
            ? respond(200, { ok: true })
            : respond(404, { ok: false, error: "not_found" });
        }
        default:
          return respond(405, { ok: false, error: "Method not allowed" });
      }
    } catch (e) {
      console.error("Einkaufsliste nicht verfügbar:", e && e.message);
      return respond(503, { ok: false, error: "unavailable", code: errorCode(e) });
    }
  };
}

module.exports = { createHandler };
