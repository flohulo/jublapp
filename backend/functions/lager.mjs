// Lager-Verwaltung als Netlify Function im neuen Format (default export).
// Nur dort stellt Netlify die Datenbankverbindung (NETLIFY_DB_URL) bereit; das
// alte Lambda-Format (exports.handler) bekommt sie nicht.
//
// Die Logik steckt in lib/lager-handler.js und lib/lager-function.mjs. Diese
// Datei verdrahtet sie mit der Datenbank.
//
// Wichtig: @netlify/database muss statisch importiert werden. Netlify liefert
// Pakete nur mit, wenn es sie im Quelltext findet; ein require() innerhalb einer
// Funktion wurde nicht erkannt (Fehler MODULE_NOT_FOUND).
import { getDatabase } from "@netlify/database";
import { createFunction } from "./lib/lager-function.mjs";
import lagerStore from "./lib/lager-store.js";

// Pro Funktionsinstanz einmal anlegen (Verbindung wiederverwenden).
let sharedStore = null;
function defaultStore() {
  if (!sharedStore) sharedStore = lagerStore.createLagerStore(getDatabase().sql);
  return sharedStore;
}

export default createFunction(defaultStore);
