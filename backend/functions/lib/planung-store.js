"use strict";

// Semester der Leiterplanung in Netlify DB (Postgres): je Semester Name und
// Link (Tabellen-ID) zum Google Sheet mit den Gruppenstunden. Tabelle aus
// netlify/database/migrations/20261209120000_planung_semester.sql. Die Termine
// selbst stehen im Sheet (siehe planung-sheet.js).
const { sheetIdFromLink } = require("./planung-sheet");

const MAX_SEMESTER_NAME = 60;
const MAX_NAME = 60;

function validateSemester(input) {
  const data = input && typeof input === "object" ? input : {};
  const name = typeof data.name === "string" ? data.name.trim().replace(/\s+/g, " ") : "";
  if (!name || name.length > MAX_SEMESTER_NAME) return { error: "invalid_name" };
  const sheetId = sheetIdFromLink(data.link);
  if (!sheetId) return { error: "invalid_link" };
  return { value: { name, sheetId } };
}

function validateName(input) {
  const data = input && typeof input === "object" ? input : {};
  const name = typeof data.name === "string" ? data.name.trim().replace(/\s+/g, " ") : "";
  if (!name || name.length > MAX_NAME) return { error: "invalid_name" };
  return { value: { name } };
}

function toSemester(row) {
  return { id: Number(row.id), name: row.name, sheetId: row.sheet_id };
}

function createPlanungStore(sql) {
  return {
    /** Alle Semester, das neuste (zuletzt angelegte) zuerst. */
    async listSemester() {
      const rows = await sql`
        SELECT id, name, sheet_id FROM planung_semester ORDER BY id DESC LIMIT 50`;
      return rows.map(toSemester);
    },

    async createSemester({ name, sheetId }) {
      const rows = await sql`
        INSERT INTO planung_semester (name, sheet_id) VALUES (${name}, ${sheetId}) RETURNING id`;
      return Number(rows[0].id);
    },

    async removeSemester(id) {
      const rows = await sql`DELETE FROM planung_semester WHERE id = ${id} RETURNING id`;
      return rows.length > 0;
    },
  };
}

module.exports = { createPlanungStore, validateSemester, validateName };
