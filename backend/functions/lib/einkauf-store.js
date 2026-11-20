"use strict";

// Gemeinsame Einkaufsliste. Die Daten liegen in Netlify DB (Postgres), Zugriff
// über den tagged-template-Client `sql` von @netlify/database; die Tabelle legt
// netlify/database/migrations/20261120120000_create_einkauf.sql an.

const MAX_ARTIKEL = 100;
const MAX_MENGE = 40;
const MAX_ITEMS = 500;

/** Prüft Eingaben für einen Artikel. Gibt { value } oder { error } zurück. */
function validateArtikel(input, { partial = false } = {}) {
  const data = input && typeof input === "object" ? input : {};
  const value = {};

  if (!partial || data.artikel !== undefined) {
    const artikel = typeof data.artikel === "string" ? data.artikel.trim() : "";
    if (!artikel || artikel.length > MAX_ARTIKEL) return { error: "invalid_item" };
    value.artikel = artikel;
  }

  if (!partial || data.menge !== undefined) {
    if (data.menge == null && !partial) {
      value.menge = "";
    } else {
      const menge = typeof data.menge === "string" ? data.menge.trim() : null;
      if (menge === null || menge.length > MAX_MENGE) return { error: "invalid_amount" };
      value.menge = menge;
    }
  }

  if (data.erledigt !== undefined) {
    if (typeof data.erledigt !== "boolean") return { error: "invalid_done" };
    value.erledigt = data.erledigt;
  } else if (!partial) {
    value.erledigt = false;
  }

  if (partial && Object.keys(value).length === 0) return { error: "nothing_to_change" };
  return { value };
}

function toArtikel(row) {
  return {
    id: Number(row.id),
    artikel: row.artikel,
    menge: row.menge,
    erledigt: row.erledigt,
  };
}

function createEinkaufStore(sql) {
  return {
    /** Offene zuerst, dann erledigte; jeweils in der Reihenfolge des Erfassens. */
    async list() {
      const rows = await sql`
        SELECT id, artikel, menge, erledigt FROM einkauf
        ORDER BY erledigt, id`;
      return rows.map(toArtikel);
    },

    async count() {
      const rows = await sql`SELECT COUNT(*)::int AS n FROM einkauf`;
      return Number(rows[0].n);
    },

    async create({ artikel, menge, erledigt }) {
      const rows = await sql`
        INSERT INTO einkauf (artikel, menge, erledigt)
        VALUES (${artikel}, ${menge}, ${erledigt})
        RETURNING id, artikel, menge, erledigt`;
      return toArtikel(rows[0]);
    },

    async update(id, { artikel, menge, erledigt }) {
      const rows = await sql`
        UPDATE einkauf SET
          artikel = COALESCE(${artikel ?? null}, artikel),
          menge = COALESCE(${menge ?? null}, menge),
          erledigt = COALESCE(${erledigt ?? null}, erledigt)
        WHERE id = ${id}
        RETURNING id, artikel, menge, erledigt`;
      return rows.length ? toArtikel(rows[0]) : null;
    },

    async remove(id) {
      const rows = await sql`DELETE FROM einkauf WHERE id = ${id} RETURNING id`;
      return rows.length > 0;
    },

    /** Alle abgehakten Artikel löschen; gibt die Anzahl zurück. */
    async removeDone() {
      const rows = await sql`DELETE FROM einkauf WHERE erledigt RETURNING id`;
      return rows.length;
    },
  };
}

module.exports = { createEinkaufStore, validateArtikel, MAX_ITEMS };
