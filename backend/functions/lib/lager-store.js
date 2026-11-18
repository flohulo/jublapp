"use strict";

// Lager mit je eigenem Padlet. Die Daten liegen in Netlify DB (Postgres),
// Zugriff über den tagged-template-Client `sql` von @netlify/database.

const MAX_NAME_LENGTH = 80;
const MAX_URL_LENGTH = 300;

/**
 * Prüft Eingaben für ein Lager. Gibt { value } oder { error } zurück.
 * Nur https-Adressen auf padlet.com sind erlaubt, weil die Adresse im Web
 * als iframe eingebettet wird.
 */
function validateLager(input, { partial = false } = {}) {
  const data = input && typeof input === "object" ? input : {};
  const value = {};

  if (!partial || data.name !== undefined) {
    const name = typeof data.name === "string" ? data.name.trim() : "";
    if (!name || name.length > MAX_NAME_LENGTH) return { error: "invalid_name" };
    value.name = name;
  }

  if (!partial || data.padletUrl !== undefined) {
    const raw = typeof data.padletUrl === "string" ? data.padletUrl.trim() : "";
    if (!raw || raw.length > MAX_URL_LENGTH) return { error: "invalid_url" };
    let url;
    try {
      url = new URL(raw);
    } catch (e) {
      return { error: "invalid_url" };
    }
    const host = url.hostname.toLowerCase();
    if (
      url.protocol !== "https:" ||
      url.username ||
      url.password ||
      (host !== "padlet.com" && !host.endsWith(".padlet.com"))
    ) {
      return { error: "invalid_url" };
    }
    value.padletUrl = url.toString();
  }

  if (!partial || data.aktiv !== undefined) {
    if (typeof data.aktiv !== "boolean") {
      if (!partial && data.aktiv === undefined) value.aktiv = false;
      else return { error: "invalid_aktiv" };
    } else {
      value.aktiv = data.aktiv;
    }
  }

  return { value };
}

function toLager(row) {
  return {
    id: Number(row.id),
    name: row.name,
    padletUrl: row.padlet_url,
    aktiv: row.aktiv,
  };
}

/** @param sql  tagged-template-Funktion (getDatabase().sql); `await sql`...`` liefert die Zeilen */
function createLagerStore(sql) {
  let ready = null;
  const ensureTable = () => {
    if (!ready) {
      ready = (async () => {
        await sql`
          CREATE TABLE IF NOT EXISTS lager (
            id SERIAL PRIMARY KEY,
            name TEXT NOT NULL,
            padlet_url TEXT NOT NULL,
            aktiv BOOLEAN NOT NULL DEFAULT FALSE,
            erstellt TIMESTAMPTZ NOT NULL DEFAULT NOW()
          )`;
      })().catch((e) => {
        ready = null;
        throw e;
      });
    }
    return ready;
  };

  return {
    async list({ onlyActive }) {
      await ensureTable();
      const rows = onlyActive
        ? await sql`SELECT id, name, padlet_url, aktiv FROM lager WHERE aktiv ORDER BY name, id`
        : await sql`SELECT id, name, padlet_url, aktiv FROM lager ORDER BY aktiv DESC, name, id`;
      return rows.map(toLager);
    },

    async create({ name, padletUrl, aktiv }) {
      await ensureTable();
      const rows = await sql`
        INSERT INTO lager (name, padlet_url, aktiv)
        VALUES (${name}, ${padletUrl}, ${aktiv})
        RETURNING id, name, padlet_url, aktiv`;
      return toLager(rows[0]);
    },

    /** Nur übergebene Felder ändern; null, wenn es das Lager nicht gibt. */
    async update(id, { name, padletUrl, aktiv }) {
      await ensureTable();
      const rows = await sql`
        UPDATE lager SET
          name = COALESCE(${name ?? null}, name),
          padlet_url = COALESCE(${padletUrl ?? null}, padlet_url),
          aktiv = COALESCE(${aktiv ?? null}, aktiv)
        WHERE id = ${id}
        RETURNING id, name, padlet_url, aktiv`;
      return rows.length ? toLager(rows[0]) : null;
    },

    async remove(id) {
      await ensureTable();
      const rows = await sql`DELETE FROM lager WHERE id = ${id} RETURNING id`;
      return rows.length > 0;
    },
  };
}

module.exports = { createLagerStore, validateLager };
