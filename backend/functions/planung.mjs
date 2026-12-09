// Leiterplanung als Netlify Function im neuen Format (default export), weil
// nur dieses die Datenbankverbindung (NETLIFY_DB_URL) bekommt. Logik in
// lib/planung-handler.js, Semester in lib/planung-store.js (Datenbank), die
// Gruppenstunden in lib/planung-sheet.js (Google Sheet). @netlify/database muss
// statisch importiert werden (siehe lager.mjs). Semester hinzufügen und
// entfernen verlangt zusätzlich die Netlify-Identity-Anmeldung (Admin).
import { getDatabase } from "@netlify/database";
import { identityUser } from "./lib/lager-function.mjs";
import planungHandler from "./lib/planung-handler.js";
import planungSheet from "./lib/planung-sheet.js";
import planungStore from "./lib/planung-store.js";
import session from "./lib/session.js";

let sharedStore = null;
function defaultStore() {
  if (!sharedStore) sharedStore = planungStore.createPlanungStore(getDatabase().sql);
  return sharedStore;
}

let sharedSheets = null;
function defaultSheets() {
  if (!sharedSheets) sharedSheets = planungSheet.createSheets();
  return sharedSheets;
}

function isAuthed(cookieHeader) {
  const match = cookieHeader.match(/(?:^|;\s*)auth=([^;]+)/);
  return session.verifySessionToken(match ? match[1] : null);
}

async function isAdmin(req) {
  return (await identityUser(req)) !== null;
}

export default planungHandler.createHandler({
  getStore: defaultStore,
  getSheets: defaultSheets,
  isAuthed,
  isAdmin,
  konto: process.env.GOOGLE_SERVICE_ACCOUNT_EMAIL || "",
});
