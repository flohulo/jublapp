"use strict";

// Schubladen-Codes der Einkaufsliste in Netlify DB (Postgres), Tabelle aus
// netlify/database/migrations/20261129120000_create_einkauf_vorlage.sql.
// Gleiche Grenzen für Artikel und Menge wie auf der Einkaufsliste.
const { validateArtikel } = require("./einkauf-store");

const MAX_VORLAGEN = 200;

/** Prüft Artikel und Menge. Gibt { value } oder { error } zurück. */
function validateVorlage(input, { partial = false } = {}) {
  const data = input && typeof input === "object" ? input : {};
  // Nur Artikel und Menge; "erledigt" gibt es bei Vorlagen nicht.
  const checked = validateArtikel({ artikel: data.artikel, menge: data.menge }, { partial });
  if (checked.error) return checked;
  const { artikel, menge } = checked.value;
  const value = {};
  if (artikel !== undefined) value.artikel = artikel;
  if (menge !== undefined) value.menge = menge;
  if (partial && Object.keys(value).length === 0) return { error: "nothing_to_change" };
  return { value };
}

function toVorlage(row) {
  return { id: Number(row.id), artikel: row.artikel, menge: row.menge };
}

function createVorlageStore(sql) {
  return {
    async get(id) {
      const rows = await sql`SELECT id, artikel, menge FROM einkauf_vorlage WHERE id = ${id}`;
      return rows.length ? toVorlage(rows[0]) : null;
    },

    async list() {
      const rows = await sql`SELECT id, artikel, menge FROM einkauf_vorlage ORDER BY artikel, id`;
      return rows.map(toVorlage);
    },

    async count() {
      const rows = await sql`SELECT COUNT(*)::int AS n FROM einkauf_vorlage`;
      return Number(rows[0].n);
    },

    async create({ artikel, menge }) {
      const rows = await sql`
        INSERT INTO einkauf_vorlage (artikel, menge) VALUES (${artikel}, ${menge})
        RETURNING id, artikel, menge`;
      return toVorlage(rows[0]);
    },

    async update(id, { artikel, menge }) {
      const rows = await sql`
        UPDATE einkauf_vorlage SET
          artikel = COALESCE(${artikel ?? null}, artikel),
          menge = COALESCE(${menge ?? null}, menge)
        WHERE id = ${id}
        RETURNING id, artikel, menge`;
      return rows.length ? toVorlage(rows[0]) : null;
    },

    async remove(id) {
      const rows = await sql`DELETE FROM einkauf_vorlage WHERE id = ${id} RETURNING id`;
      return rows.length > 0;
    },
  };
}

module.exports = { createVorlageStore, validateVorlage, MAX_VORLAGEN };
