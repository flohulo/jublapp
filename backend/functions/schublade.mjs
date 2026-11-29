// Scannen eines Schubladen-Codes (QR/NFC) als Netlify Function im neuen
// Format, weil nur dieses die Datenbankverbindung (NETLIFY_DB_URL) bekommt.
// Ohne Sitzung erreichbar (siehe backend/edge-functions/auth.js); die Logik in
// lib/schublade-handler.js lässt ohne PIN-Login nur Codes mit ohneLogin zu.
// @netlify/database muss statisch importiert werden (siehe lager.mjs).
import { getDatabase } from "@netlify/database";
import schubladeHandler from "./lib/schublade-handler.js";
import vorlageStore from "./lib/vorlage-store.js";
import einkaufStore from "./lib/einkauf-store.js";
import session from "./lib/session.js";

let shared = null;
function defaultStores() {
  if (!shared) {
    const { sql } = getDatabase();
    shared = {
      vorlagen: vorlageStore.createVorlageStore(sql),
      einkauf: einkaufStore.createEinkaufStore(sql),
    };
  }
  return shared;
}

function isAuthed(cookieHeader) {
  const match = cookieHeader.match(/(?:^|;\s*)auth=([^;]+)/);
  return session.verifySessionToken(match ? match[1] : null);
}

export default schubladeHandler.createHandler(defaultStores, isAuthed);
