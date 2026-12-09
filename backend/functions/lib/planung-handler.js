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
// POST ?semester=1 {aktion, ...}  Änderungen im Sheet (alle mit PIN); "von" ist der Name der Person, die ändert:
//   {aktion:"eintragen", zeile, rolle:"haupt"|"hilfs", name}                    (409 duplicate/taken)
//   {aktion:"austragen", zeile, rolle, name, von, grund}                        Grund Pflicht
//   {aktion:"wechseln",  zeile, rolle, alt, neu, von, grund}                    Grund Pflicht (409 changed/duplicate)
//   {aktion:"bemerkung", zeile, bemerkung, titel?, von, grund}                  Grund Pflicht; titel nur bei Hinweisen
//   {aktion:"ausfall",   zeile, ausfall: true|false, von, grund}                Grund Pflicht (steht auf der Karte); false = findet doch statt
//   {aktion:"termin",    datum, typ:"gruppenstunde"|"hinweis", titel?, bemerkung?, von}   neue Zeile (400 date_in_past)
//   Jede Änderung hängt eine Zeile an den Verlauf (Spalte E).
// POST {name, link}              -> { ok }                  Semester hinzufügen (Admin)
// DELETE ?semester=1             -> { ok }                  Semester entfernen (Admin)
const { corsHeaders } = require("./cors");
const { validateSemester, validateName } = require("./planung-store");
const { cellDate, MAX_TEXT } = require("./planung-sheet");

const ROLLEN = ["haupt", "hilfs"];
const MAX_TITEL = 100;

/** Getrimmter Text bis [max] Zeichen; [required] verlangt mindestens eines. */
function cleanText(value, { max = MAX_TEXT, required = false } = {}) {
  const v = typeof value === "string" ? value.trim().replace(/\s+/g, " ") : "";
  if (v.length > max || (required && !v)) return null;
  return v;
}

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

/** Führt eine Änderung aus [body] im Sheet aus; Ergebnis {} oder {status, error}. */
async function change(sheets, sheetId, body, today) {
  const bad = (error) => ({ status: 400, error });
  const data = body && typeof body === "object" ? body : {};
  const zeile = Number.isInteger(data.zeile) ? data.zeile : null;
  const fromResult = (result, ok = "ok") =>
    result === ok ? {} : result === "not_found" ? { status: 404, error: "not_found" } : { status: 409, error: result };

  const von = validateName({ name: data.von });
  const grund = cleanText(data.grund, { required: true });
  switch (data.aktion) {
    case "eintragen": {
      const name = validateName(data);
      if (name.error) return bad(name.error);
      if (zeile === null || !ROLLEN.includes(data.rolle)) return bad("invalid_id");
      return fromResult(await sheets.addEintrag(sheetId, zeile, data.rolle, name.value.name));
    }
    case "austragen": {
      const name = validateName(data);
      if (name.error) return bad(name.error);
      if (zeile === null || !ROLLEN.includes(data.rolle)) return bad("invalid_id");
      if (von.error) return bad("invalid_by");
      if (grund === null) return bad("invalid_reason");
      const removed = await sheets.removeEintrag(sheetId, zeile, data.rolle, name.value.name, von.value.name, grund);
      return removed ? {} : { status: 404, error: "not_found" };
    }
    case "wechseln": {
      const alt = validateName({ name: data.alt });
      const neu = validateName({ name: data.neu });
      if (alt.error || neu.error) return bad("invalid_name");
      if (zeile === null || !ROLLEN.includes(data.rolle)) return bad("invalid_id");
      if (von.error) return bad("invalid_by");
      if (grund === null) return bad("invalid_reason");
      return fromResult(
        await sheets.wechsel(sheetId, zeile, data.rolle, alt.value.name, neu.value.name, von.value.name, grund),
      );
    }
    case "bemerkung": {
      const bemerkung = cleanText(data.bemerkung);
      const titel = data.titel === undefined ? undefined : cleanText(data.titel, { max: MAX_TITEL, required: true });
      if (bemerkung === null) return bad("invalid_note");
      if (titel === null) return bad("invalid_title");
      if (zeile === null) return bad("invalid_id");
      if (von.error) return bad("invalid_by");
      if (grund === null) return bad("invalid_reason");
      return fromResult(await sheets.setBemerkung(sheetId, zeile, { bemerkung, titel }, von.value.name, grund));
    }
    case "ausfall": {
      if (zeile === null || typeof data.ausfall !== "boolean") return bad("invalid_id");
      if (von.error) return bad("invalid_by");
      if (grund === null) return bad("invalid_reason");
      return fromResult(await sheets.setAusfall(sheetId, zeile, data.ausfall, von.value.name, grund));
    }
    case "termin": {
      const datum = cellDate(data.datum);
      if (!datum) return bad("invalid_date");
      if (datum < today) return bad("date_in_past");
      if (!["gruppenstunde", "hinweis"].includes(data.typ)) return bad("invalid_type");
      const titel = data.typ === "hinweis" ? cleanText(data.titel, { max: MAX_TITEL, required: true }) : "";
      const bemerkung = cleanText(data.bemerkung);
      if (titel === null) return bad("invalid_title");
      if (bemerkung === null) return bad("invalid_note");
      if (von.error) return bad("invalid_by");
      return fromResult(await sheets.addTermin(sheetId, { datum, typ: data.typ, titel, bemerkung }, von.value.name));
    }
    default:
      return bad("invalid_action");
  }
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
        if (id === null) return fail(400, "invalid_id");
        const semester = (await store.listSemester()).find((s) => s.id === id);
        if (!semester) return fail(404, "not_found");
        const outcome = await change(getSheets(), semester.sheetId, body, today());
        if (outcome.error) return fail(outcome.status, outcome.error);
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
