"use strict";

// Schubladen-Codes der Einkaufsliste in Netlify DB (Postgres), Tabelle aus
// netlify/database/migrations/20261129120000_create_einkauf_vorlage.sql,
// Einstellungen ohne_login und menge_frei aus 20261129150000_einkauf_vorlage_optionen.sql.
// Gleiche Grenzen für Artikel und Menge wie auf der Einkaufsliste.
const { validateArtikel } = require("./einkauf-store");

const MAX_VORLAGEN = 200;

/**
 * Prüft Artikel, Menge und die Einstellungen ohneLogin / mengeFrei.
 * Gibt { value } oder { error } zurück.
 */
function validateVorlage(input, { partial = false } = {}) {
  const data = input && typeof input === "object" ? input : {};
  // Nur Artikel und Menge; "erledigt" gibt es bei Vorlagen nicht.
  // Bei einer Teiländerung nur der Einstellungen gibt es nichts zu prüfen.
  const onlyOptions = partial && data.artikel === undefined && data.menge === undefined;
  const checked = onlyOptions
    ? { value: {} }
    : validateArtikel({ artikel: data.artikel, menge: data.menge }, { partial });
  if (checked.error) return checked;
  const { artikel, menge } = checked.value;
  const value = {};
  if (artikel !== undefined) value.artikel = artikel;
  if (menge !== undefined) value.menge = menge;
  for (const key of ["ohneLogin", "mengeFrei"]) {
    if (data[key] === undefined) {
      if (!partial) value[key] = false;
    } else if (typeof data[key] !== "boolean") {
      return { error: "invalid_option" };
    } else {
      value[key] = data[key];
    }
  }
  if (partial && Object.keys(value).length === 0) return { error: "nothing_to_change" };
  return { value };
}

function toVorlage(row) {
  return {
    id: Number(row.id),
    artikel: row.artikel,
    menge: row.menge,
    ohneLogin: Boolean(row.ohne_login),
    mengeFrei: Boolean(row.menge_frei),
  };
}

function createVorlageStore(sql) {
  return {
    async get(id) {
      const rows = await sql`SELECT id, artikel, menge, ohne_login, menge_frei FROM einkauf_vorlage WHERE id = ${id}`;
      return rows.length ? toVorlage(rows[0]) : null;
    },

    async list() {
      const rows = await sql`SELECT id, artikel, menge, ohne_login, menge_frei FROM einkauf_vorlage ORDER BY artikel, id`;
      return rows.map(toVorlage);
    },

    async count() {
      const rows = await sql`SELECT COUNT(*)::int AS n FROM einkauf_vorlage`;
      return Number(rows[0].n);
    },

    async create({ artikel, menge, ohneLogin, mengeFrei }) {
      const rows = await sql`
        INSERT INTO einkauf_vorlage (artikel, menge, ohne_login, menge_frei)
        VALUES (${artikel}, ${menge}, ${ohneLogin}, ${mengeFrei})
        RETURNING id, artikel, menge, ohne_login, menge_frei`;
      return toVorlage(rows[0]);
    },

    async update(id, { artikel, menge, ohneLogin, mengeFrei }) {
      const rows = await sql`
        UPDATE einkauf_vorlage SET
          artikel = COALESCE(${artikel ?? null}, artikel),
          menge = COALESCE(${menge ?? null}, menge),
          ohne_login = COALESCE(${ohneLogin ?? null}, ohne_login),
          menge_frei = COALESCE(${mengeFrei ?? null}, menge_frei)
        WHERE id = ${id}
        RETURNING id, artikel, menge, ohne_login, menge_frei`;
      return rows.length ? toVorlage(rows[0]) : null;
    },

    async remove(id) {
      const rows = await sql`DELETE FROM einkauf_vorlage WHERE id = ${id} RETURNING id`;
      return rows.length > 0;
    },
  };
}

module.exports = { createVorlageStore, validateVorlage, MAX_VORLAGEN };
