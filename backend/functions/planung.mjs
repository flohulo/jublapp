// Leiterplanung als Netlify Function im neuen Format (default export), weil
// nur dieses die Datenbankverbindung (NETLIFY_DB_URL) bekommt. Logik in
// lib/planung-handler.js und lib/planung-store.js. @netlify/database muss
// statisch importiert werden (siehe lager.mjs).
import { getDatabase } from "@netlify/database";
import planungHandler from "./lib/planung-handler.js";
import planungStore from "./lib/planung-store.js";
import session from "./lib/session.js";

let sharedStore = null;
function defaultStore() {
  if (!sharedStore) sharedStore = planungStore.createPlanungStore(getDatabase().sql);
  return sharedStore;
}

function isAuthed(cookieHeader) {
  const match = cookieHeader.match(/(?:^|;\s*)auth=([^;]+)/);
  return session.verifySessionToken(match ? match[1] : null);
}

export default planungHandler.createHandler(defaultStore, isAuthed);
