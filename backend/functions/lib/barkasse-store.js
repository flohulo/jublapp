"use strict";

// Kassenbuch der Barkasse in Netlify DB (Postgres), Tabelle aus
// netlify/database/migrations/20261120130000_create_barkasse.sql.
// Beträge in ganzen Rappen: Einnahmen positiv, Ausgaben negativ.

const MAX_TEXT = 200;
const MAX_NAME = 80;
const MAX_RAPPEN = 10000 * 100;
const LIST_LIMIT = 300;

function isoDate(value) {
  if (typeof value !== "string") return null;
  const v = value.trim();
  let m = /^(\d{1,2})\.(\d{1,2})\.(\d{4})$/.exec(v);
  const iso = m
    ? `${m[3]}-${m[2].padStart(2, "0")}-${m[1].padStart(2, "0")}`
    : /^\d{4}-\d{2}-\d{2}$/.test(v) ? v : null;
  if (!iso) return null;
  const d = new Date(`${iso}T00:00:00Z`);
  return !isNaN(d) && d.toISOString().startsWith(iso) ? iso : null;
}

/** "23.50" / "23,5" / 12 -> Rappen (positiv) oder null. */
function toRappen(value) {
  const raw = typeof value === "number" ? String(value) : typeof value === "string" ? value.trim() : "";
  const m = /^(\d{1,5})(?:[.,](\d{1,2}))?$/.exec(raw);
  if (!m) return null;
  const rappen = Number(m[1]) * 100 + Number((m[2] || "0").padEnd(2, "0"));
  return rappen > 0 && rappen <= MAX_RAPPEN ? rappen : null;
}

/** Gibt { value } oder { error } zurück. */
function validateBuchung(input) {
  const data = input && typeof input === "object" ? input : {};
  const datum = isoDate(data.datum);
  if (!datum) return { error: "invalid_date" };
  if (data.art !== "einnahme" && data.art !== "ausgabe") return { error: "invalid_type" };
  const rappen = toRappen(data.betrag);
  if (rappen === null) return { error: "invalid_amount" };
  const beschreibung = typeof data.beschreibung === "string" ? data.beschreibung.trim() : "";
  if (!beschreibung || beschreibung.length > MAX_TEXT) return { error: "invalid_description" };
  const erfasstVon = typeof data.erfasstVon === "string" ? data.erfasstVon.trim() : "";
  if (!erfasstVon || erfasstVon.length > MAX_NAME) return { error: "invalid_name" };
  return {
    value: {
      datum,
      beschreibung,
      betragRappen: data.art === "ausgabe" ? -rappen : rappen,
      erfasstVon,
    },
  };
}

function toBuchung(row) {
  const datum = row.datum instanceof Date ? row.datum.toISOString().slice(0, 10) : String(row.datum).slice(0, 10);
  return {
    id: Number(row.id),
    datum,
    beschreibung: row.beschreibung,
    betragRappen: Number(row.betrag_rappen),
    erfasstVon: row.erfasst_von,
  };
}

function createBarkasseStore(sql) {
  return {
    /** Neueste zuerst, höchstens LIST_LIMIT Einträge. */
    async list() {
      const rows = await sql`
        SELECT id, to_char(datum, 'YYYY-MM-DD') AS datum, beschreibung, betrag_rappen, erfasst_von
        FROM barkasse ORDER BY datum DESC, id DESC LIMIT ${LIST_LIMIT}`;
      return rows.map(toBuchung);
    },

    /** Saldo über alle Buchungen in Rappen. */
    async saldo() {
      const rows = await sql`SELECT COALESCE(SUM(betrag_rappen), 0)::bigint AS saldo FROM barkasse`;
      return Number(rows[0].saldo);
    },

    async create({ datum, beschreibung, betragRappen, erfasstVon }) {
      const rows = await sql`
        INSERT INTO barkasse (datum, beschreibung, betrag_rappen, erfasst_von)
        VALUES (${datum}, ${beschreibung}, ${betragRappen}, ${erfasstVon})
        RETURNING id, to_char(datum, 'YYYY-MM-DD') AS datum, beschreibung, betrag_rappen, erfasst_von`;
      return toBuchung(rows[0]);
    },

    async remove(id) {
      const rows = await sql`DELETE FROM barkasse WHERE id = ${id} RETURNING id`;
      return rows.length > 0;
    },
  };
}

module.exports = { createBarkasseStore, validateBuchung, toRappen, isoDate, LIST_LIMIT };
