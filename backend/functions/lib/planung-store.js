"use strict";

// Leiterplanung in Netlify DB (Postgres): Termine (planung_termin) und
// eingetragene Leitende (planung_eintrag). Tabellen aus
// netlify/database/migrations/20261120140000_create_planung.sql.

const MAX_TITEL = 100;
const MAX_NAME = 60;
const MAX_BENOETIGT = 20;
const MAX_EINTRAEGE = 20;

function isoDate(value) {
  if (typeof value !== "string") return null;
  const v = value.trim();
  const m = /^(\d{1,2})\.(\d{1,2})\.(\d{4})$/.exec(v);
  const iso = m
    ? `${m[3]}-${m[2].padStart(2, "0")}-${m[1].padStart(2, "0")}`
    : /^\d{4}-\d{2}-\d{2}$/.test(v) ? v : null;
  if (!iso) return null;
  const d = new Date(`${iso}T00:00:00Z`);
  return !isNaN(d) && d.toISOString().startsWith(iso) ? iso : null;
}

function validateTermin(input) {
  const data = input && typeof input === "object" ? input : {};
  const datum = isoDate(data.datum);
  if (!datum) return { error: "invalid_date" };
  const titel = typeof data.titel === "string" ? data.titel.trim() : "";
  if (!titel || titel.length > MAX_TITEL) return { error: "invalid_title" };
  const benoetigt = data.benoetigt === undefined ? 2 : Number(data.benoetigt);
  if (!Number.isInteger(benoetigt) || benoetigt < 1 || benoetigt > MAX_BENOETIGT) {
    return { error: "invalid_needed" };
  }
  return { value: { datum, titel, benoetigt } };
}

function validateName(input) {
  const data = input && typeof input === "object" ? input : {};
  const name = typeof data.name === "string" ? data.name.trim().replace(/\s+/g, " ") : "";
  if (!name || name.length > MAX_NAME) return { error: "invalid_name" };
  return { value: { name } };
}

function toTermin(row) {
  // json_agg kommt je nach Treiber als Array oder als JSON-Text.
  const leitende = typeof row.leitende === "string" ? JSON.parse(row.leitende) : row.leitende || [];
  return {
    id: Number(row.id),
    datum: row.datum,
    titel: row.titel,
    benoetigt: Number(row.benoetigt),
    leitende: leitende.map((e) => ({ id: Number(e.id), name: e.name })),
  };
}

function createPlanungStore(sql) {
  return {
    /** Termine ab [ab] (JJJJ-MM-TT), aufsteigend, mit eingetragenen Leitenden. */
    async list(ab) {
      const rows = await sql`
        SELECT t.id, to_char(t.datum, 'YYYY-MM-DD') AS datum, t.titel, t.benoetigt,
          COALESCE(
            json_agg(json_build_object('id', e.id, 'name', e.name) ORDER BY e.id)
              FILTER (WHERE e.id IS NOT NULL),
            '[]'
          ) AS leitende
        FROM planung_termin t
        LEFT JOIN planung_eintrag e ON e.termin_id = t.id
        WHERE t.datum >= ${ab}
        GROUP BY t.id
        ORDER BY t.datum, t.id
        LIMIT 100`;
      return rows.map(toTermin);
    },

    async createTermin({ datum, titel, benoetigt }) {
      const rows = await sql`
        INSERT INTO planung_termin (datum, titel, benoetigt)
        VALUES (${datum}, ${titel}, ${benoetigt}) RETURNING id`;
      return Number(rows[0].id);
    },

    async removeTermin(id) {
      const rows = await sql`DELETE FROM planung_termin WHERE id = ${id} RETURNING id`;
      return rows.length > 0;
    },

    /**
     * Trägt [name] beim Termin ein. Ergebnis: "ok", "not_found" (Termin fehlt),
     * "duplicate" (Name schon eingetragen) oder "full" (zu viele Einträge).
     */
    async addEintrag(terminId, name) {
      const termin = await sql`SELECT id FROM planung_termin WHERE id = ${terminId}`;
      if (termin.length === 0) return "not_found";
      const count = await sql`SELECT COUNT(*)::int AS n FROM planung_eintrag WHERE termin_id = ${terminId}`;
      if (Number(count[0].n) >= MAX_EINTRAEGE) return "full";
      const rows = await sql`
        INSERT INTO planung_eintrag (termin_id, name) VALUES (${terminId}, ${name})
        ON CONFLICT DO NOTHING RETURNING id`;
      return rows.length ? "ok" : "duplicate";
    },

    async removeEintrag(id) {
      const rows = await sql`DELETE FROM planung_eintrag WHERE id = ${id} RETURNING id`;
      return rows.length > 0;
    },
  };
}

module.exports = { createPlanungStore, validateTermin, validateName, isoDate, toTermin };
