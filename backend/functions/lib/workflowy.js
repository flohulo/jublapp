"use strict";

// Aufträge für die Scharleitung als Eintrag in WorkFlowY anlegen
// (https://workflowy.com/api-reference/, Endpoint POST /api/v1/nodes).

const API_URL = "https://workflowy.com/api/v1/nodes";
const DEFAULT_PARENT = "inbox";

const MAX_TITLE = 200;
const MAX_DESCRIPTION = 5000;
const MAX_NAME = 100;

class WorkflowyError extends Error {
  constructor(message, status) {
    super(message);
    this.name = "WorkflowyError";
    this.status = status;
  }
}

// WorkFlowY wertet Markdown und HTML im Namen aus; Nutzereingaben bleiben
// Klartext, daher Zeilenumbrüche (würden Unterpunkte erzeugen) und
// Sonderzeichen entschärfen.
function plainLine(text) {
  return String(text)
    .replace(/\s*[\r\n]+\s*/g, " ")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/([*_`~[\]\\])/g, "\\$1")
    .trim();
}

/**
 * Prüft und bereinigt die Eingabe. Gibt { value } oder { error } zurück.
 */
function parseAuftrag(body) {
  const titel = String(body?.titel ?? "").trim();
  const beschreibung = String(body?.beschreibung ?? "").trim();
  const melder = String(body?.melder_name ?? "").trim();
  if (!titel) return { error: "titel missing" };
  if (!melder) return { error: "melder_name missing" };
  if (titel.length > MAX_TITLE) return { error: "titel too long" };
  if (beschreibung.length > MAX_DESCRIPTION)
    return { error: "beschreibung too long" };
  if (melder.length > MAX_NAME) return { error: "melder_name too long" };
  return { value: { titel, beschreibung, melder } };
}

/**
 * Legt den Auftrag als To-do oben im Zielknoten an.
 * @param {{titel:string, beschreibung:string, melder:string}} auftrag
 * @param {{apiKey:string, parentId?:string, fetchFn?:Function}} options
 * @returns {Promise<string>} ID des neuen Knotens
 */
async function createAuftrag(auftrag, { apiKey, parentId, fetchFn = fetch }) {
  const noteLines = [];
  if (auftrag.beschreibung) noteLines.push(auftrag.beschreibung);
  noteLines.push(`Erfasst von: ${auftrag.melder}`);

  const response = await fetchFn(API_URL, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${apiKey}`,
    },
    body: JSON.stringify({
      parent_id: parentId || DEFAULT_PARENT,
      name: plainLine(auftrag.titel),
      layoutMode: "todo",
      note: noteLines.join("\n"),
      position: "top",
    }),
  });

  if (!response.ok) {
    // Nur den Status melden, nie Key oder Antworttext ins Log schreiben.
    throw new WorkflowyError("WorkFlowY request failed", response.status);
  }
  const data = await response.json();
  return data.item_id;
}

module.exports = {
  API_URL,
  DEFAULT_PARENT,
  WorkflowyError,
  parseAuftrag,
  createAuftrag,
  plainLine,
};
