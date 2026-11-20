"use strict";

// Spieledatenbank aus dem Google Sheet. Der Tab (Standard «Spiele», änderbar
// mit SPIELE_SHEET) hat in Zeile 1 die Spaltentitel; die Reihenfolge der
// Spalten ist frei, erkannt werden sie am Titel (Gross-/Kleinschreibung,
// Leerzeichen und Umlaute egal).

const COLUMNS = {
  name: ["name", "spiel", "titel"],
  beschreibung: ["beschreibung", "anleitung", "ablauf"],
  kategorie: ["kategorie", "art"],
  ort: ["ort", "drinnendraussen"],
  kinderMin: ["kindermin", "minkinder", "anzahlmin", "gruppengroessemin"],
  kinderMax: ["kindermax", "maxkinder", "anzahlmax", "gruppengroessemax"],
  alterMin: ["altermin", "alterab", "abalter"],
  alterMax: ["altermax", "alterbis", "bisalter"],
  dauer: ["dauer", "dauermin", "dauerminuten", "minuten"],
  material: ["material"],
};

const MAX_TEXT = 4000;

function normalizeHeader(value) {
  return String(value || "")
    .toLowerCase()
    .replace(/ä/g, "ae")
    .replace(/ö/g, "oe")
    .replace(/ü/g, "ue")
    .replace(/ß/g, "ss")
    .replace(/[^a-z0-9]/g, "");
}

/** Ordnet jedem Feld den Spaltenindex zu (oder -1, wenn die Spalte fehlt). */
function mapHeader(header) {
  const normalized = (header || []).map(normalizeHeader);
  const map = {};
  for (const [field, names] of Object.entries(COLUMNS)) {
    map[field] = normalized.findIndex((h) => names.includes(h));
  }
  return map;
}

function text(value) {
  return String(value ?? "").trim().slice(0, MAX_TEXT);
}

/** Erste ganze Zahl in der Zelle (z. B. «ab 8» → 8, «20 Min.» → 20). */
function number(value) {
  const match = String(value ?? "").match(/\d+/);
  if (!match) return null;
  const n = parseInt(match[0], 10);
  return Number.isFinite(n) && n >= 0 && n < 10000 ? n : null;
}

/** «drinnen», «draussen» oder «beides»; sonst null. */
function ort(value) {
  const v = normalizeHeader(value);
  if (!v) return null;
  const drinnen = /drinnen|innen|halle|haus/.test(v);
  const draussen = /draussen|aussen|wald|wiese|freien/.test(v);
  if (/beide|egal|ueberall/.test(v) || (drinnen && draussen)) return "beides";
  if (drinnen) return "drinnen";
  if (draussen) return "draussen";
  return null;
}

/** Wandelt die Zeilen des Sheets (inkl. Titelzeile) in Spiele um. */
function parseSpiele(values) {
  const [header, ...rows] = values || [];
  const col = mapHeader(header);
  if (col.name < 0) return [];
  const cell = (row, field) => (col[field] < 0 ? "" : row[col[field]]);
  const spiele = [];
  rows.forEach((row, index) => {
    const name = text(cell(row, "name"));
    if (!name) return;
    spiele.push({
      // Zeilennummer im Sheet (Titelzeile = 1): stabil genug für die App.
      id: index + 2,
      name,
      beschreibung: text(cell(row, "beschreibung")),
      kategorie: text(cell(row, "kategorie")),
      ort: ort(cell(row, "ort")),
      kinderMin: number(cell(row, "kinderMin")),
      kinderMax: number(cell(row, "kinderMax")),
      alterMin: number(cell(row, "alterMin")),
      alterMax: number(cell(row, "alterMax")),
      dauer: number(cell(row, "dauer")),
      material: text(cell(row, "material")),
    });
  });
  return spiele;
}

const LIMITS = { name: 100, beschreibung: 4000, kategorie: 50, material: 500 };
const NUMBER_FIELDS = ["kinderMin", "kinderMax", "alterMin", "alterMax", "dauer"];
const ORTE = ["drinnen", "draussen", "beides"];

/**
 * Prüft ein Spiel aus der App. Gibt { value } oder { error } zurück.
 * Leere Felder sind erlaubt (ausser Name); Zahlen müssen ganz und 0–999 sein.
 */
function validateSpiel(input) {
  const data = input && typeof input === "object" ? input : {};
  const value = {};
  for (const [field, max] of Object.entries(LIMITS)) {
    const raw = data[field] ?? "";
    if (typeof raw !== "string") return { error: `invalid_${field}` };
    const v = raw.trim();
    if (v.length > max) return { error: `invalid_${field}` };
    value[field] = v;
  }
  if (!value.name) return { error: "invalid_name" };
  const o = data.ort ?? null;
  if (o !== null && !ORTE.includes(o)) return { error: "invalid_ort" };
  value.ort = o;
  for (const field of NUMBER_FIELDS) {
    const n = data[field] ?? null;
    if (n !== null && !(Number.isInteger(n) && n >= 0 && n <= 999)) {
      return { error: `invalid_${field}` };
    }
    value[field] = n;
  }
  if (value.kinderMin !== null && value.kinderMax !== null && value.kinderMin > value.kinderMax) {
    return { error: "invalid_kinderMax" };
  }
  if (value.alterMin !== null && value.alterMax !== null && value.alterMin > value.alterMax) {
    return { error: "invalid_alterMax" };
  }
  return { value };
}

/**
 * Schreibt ein geprüftes Spiel in eine Sheet-Zeile. Spalten, die die App
 * nicht kennt (z. B. Notizen), bleiben aus [existing] erhalten.
 */
function toRow(header, spiel, existing = []) {
  const col = mapHeader(header);
  const length = Math.max((header || []).length, existing.length);
  const row = Array.from({ length }, (_, i) => existing[i] ?? "");
  for (const field of Object.keys(COLUMNS)) {
    if (col[field] < 0) continue;
    const v = spiel[field];
    row[col[field]] = v === null || v === undefined ? "" : v;
  }
  return row;
}

module.exports = {
  parseSpiele,
  mapHeader,
  normalizeHeader,
  ort,
  number,
  text,
  validateSpiel,
  toRow,
};
