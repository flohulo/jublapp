"use strict";

// Logik der Barkasse (Funktion: ../barkasse.mjs). Jeder mit PIN angemeldete
// Nutzer darf lesen, buchen und Buchungen löschen (Korrektur von Fehlern).
//
// GET                -> { ok, saldoRappen, buchungen: [...] }
// POST {datum, art: "einnahme"|"ausgabe", betrag, beschreibung, erfasstVon}
//                    -> { ok, buchung, saldoRappen }
// DELETE ?id=1       -> { ok, saldoRappen }
const { corsHeaders } = require("./cors");
const { validateBuchung } = require("./barkasse-store");

function parseId(query) {
  return /^\d{1,9}$/.test(query.id || "") ? Number(query.id) : null;
}

function errorCode(e) {
  const raw = (e && (e.code || e.name)) || "unknown";
  return String(raw).replace(/[^A-Za-z0-9_.-]/g, "").slice(0, 60) || "unknown";
}

function createHandler(getStore, isAuthed) {
  return async (req) => {
    const headers = corsHeaders({
      "Content-Type": "application/json",
      "Access-Control-Allow-Methods": "GET, POST, DELETE, OPTIONS",
    });
    const respond = (status, body) => new Response(JSON.stringify(body), { status, headers });

    if (req.method === "OPTIONS") return new Response(null, { status: 200, headers });
    if (!isAuthed(req.headers.get("cookie") || "")) {
      return respond(401, { ok: false, error: "Unauthorized" });
    }
    const query = Object.fromEntries(new URL(req.url).searchParams);

    try {
      const store = getStore();
      switch (req.method) {
        case "GET": {
          const [buchungen, saldoRappen] = await Promise.all([store.list(), store.saldo()]);
          return respond(200, { ok: true, saldoRappen, buchungen });
        }
        case "POST": {
          let body;
          try {
            body = JSON.parse((await req.text()) || "{}");
          } catch (e) {
            return respond(400, { ok: false, error: "invalid_json" });
          }
          const checked = validateBuchung(body);
          if (checked.error) return respond(400, { ok: false, error: checked.error });
          const buchung = await store.create(checked.value);
          return respond(200, { ok: true, buchung, saldoRappen: await store.saldo() });
        }
        case "DELETE": {
          const id = parseId(query);
          if (id === null) return respond(400, { ok: false, error: "invalid_id" });
          if (!(await store.remove(id))) return respond(404, { ok: false, error: "not_found" });
          return respond(200, { ok: true, saldoRappen: await store.saldo() });
        }
        default:
          return respond(405, { ok: false, error: "Method not allowed" });
      }
    } catch (e) {
      console.error("Barkasse nicht verfügbar:", e && e.message);
      return respond(503, { ok: false, error: "unavailable", code: errorCode(e) });
    }
  };
}

module.exports = { createHandler };
