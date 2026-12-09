"use strict";

// Logik der Leiterplanung (Funktion: ../planung.mjs). Die Gruppenstunden stehen
// je Semester in einem Google Sheet (planung-sheet.js), die Semester samt
// Sheet-Link in der Datenbank (planung-store.js). Jeder mit PIN angemeldete
// Nutzer darf lesen und sich (oder andere) ein- und austragen. Semester
// hinzufügen und entfernen darf nur ein Admin (zusätzlich Netlify-Identity-
// Anmeldung wie bei den Lagern), sonst 403 admin_required.
//
// GET [?semester=1]              -> { ok, semester: [{ id, name }], aktiv, termine }
//                                   Termine ab heute (Europe/Zurich); ohne ?semester das neuste. id = Zeile im Sheet.
//                                   Gruppenstunde: { id, datum, typ: "gruppenstunde", haupt, hilfs, bemerkung } (leer = offen),
//                                   Hinweis (Ferien usw.): { id, datum, typ: "hinweis", titel, bemerkung }
// GET ?nur_semester=1            -> { ok, semester, konto }  nur die Semester (ohne das Sheet zu lesen)
// POST ?semester=1&zeile=5&rolle=haupt|hilfs {name} -> { ok }   eintragen (409 duplicate/taken)
// DELETE ?semester=1&zeile=5&rolle=haupt|hilfs&name=Anna -> { ok } austragen
// POST {name, link}              -> { ok }                  Semester hinzufügen (Admin)
// DELETE ?semester=1             -> { ok }                  Semester entfernen (Admin)
const { corsHeaders } = require("./cors");
const { validateSemester, validateName } = require("./planung-store");

const ROLLEN = ["haupt", "hilfs"];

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
 * @param getStore  liefert den Semester-Store (Tests setzen einen eigenen ein)
 * @param getSheets liefert den Sheet-Zugriff (createSheets aus planung-sheet.js)
 * @param isAuthed  (cookieHeader) => boolean, PIN-Login
 * @param isAdmin   async (req) => boolean, Netlify-Identity-Anmeldung
 * @param today     heutiges Datum (Tests)
 * @param konto     E-Mail des Service-Kontos, für das die Sheets freizugeben sind
 */
function createHandler({ getStore, getSheets, isAuthed, isAdmin, today = todayZurich, konto = "" }) {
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
      const publicList = (list) => list.map(({ id, name }) => ({ id, name }));

      if (req.method === "GET") {
        const semester = await store.listSemester();
        if (query.nur_semester !== undefined) {
          return respond(200, { ok: true, semester: publicList(semester), konto });
        }
        let aktiv = semester[0] || null;
        if (query.semester !== undefined) {
          const id = parseId(query.semester);
          if (id === null) return fail(400, "invalid_id");
          aktiv = semester.find((s) => s.id === id) || null;
          if (!aktiv) return fail(404, "not_found");
        }
        const termine = aktiv ? await getSheets().readTermine(aktiv.sheetId, today()) : [];
        return respond(200, {
          ok: true,
          semester: publicList(semester),
          aktiv: aktiv ? aktiv.id : null,
          termine,
        });
      }

      if (req.method === "POST" && query.semester !== undefined) {
        const id = parseId(query.semester);
        const zeile = parseId(query.zeile);
        if (id === null || zeile === null) return fail(400, "invalid_id");
        if (!ROLLEN.includes(query.rolle)) return fail(400, "invalid_role");
        const checked = validateName(body);
        if (checked.error) return fail(400, checked.error);
        const semester = (await store.listSemester()).find((s) => s.id === id);
        if (!semester) return fail(404, "not_found");
        const result = await getSheets().addEintrag(semester.sheetId, zeile, query.rolle, checked.value.name);
        if (result === "not_found") return fail(404, "not_found");
        if (result !== "ok") return fail(409, result);
        return respond(200, { ok: true });
      }

      if (req.method === "POST") {
        if (!(await isAdmin(req))) return fail(403, "admin_required");
        const checked = validateSemester(body);
        if (checked.error) return fail(400, checked.error);
        try {
          await getSheets().check(checked.value.sheetId);
        } catch (e) {
          return respond(400, { ok: false, error: "sheet_unreachable", code: errorCode(e) });
        }
        await store.createSemester(checked.value);
        return respond(200, { ok: true });
      }

      if (req.method === "DELETE" && query.zeile !== undefined) {
        const id = parseId(query.semester);
        const zeile = parseId(query.zeile);
        if (id === null || zeile === null) return fail(400, "invalid_id");
        if (!ROLLEN.includes(query.rolle)) return fail(400, "invalid_role");
        const checked = validateName({ name: query.name });
        if (checked.error) return fail(400, checked.error);
        const semester = (await store.listSemester()).find((s) => s.id === id);
        if (!semester) return fail(404, "not_found");
        const removed = await getSheets().removeEintrag(semester.sheetId, zeile, query.rolle, checked.value.name);
        return removed ? respond(200, { ok: true }) : fail(404, "not_found");
      }

      if (req.method === "DELETE") {
        if (!(await isAdmin(req))) return fail(403, "admin_required");
        const id = parseId(query.semester);
        if (id === null) return fail(400, "invalid_id");
        return (await store.removeSemester(id)) ? respond(200, { ok: true }) : fail(404, "not_found");
      }

      return fail(405, "Method not allowed");
    } catch (e) {
      console.error("Leiterplanung nicht verfügbar:", e && e.message);
      return respond(503, { ok: false, error: "unavailable", code: errorCode(e) });
    }
  };
}

module.exports = { createHandler, todayZurich };
