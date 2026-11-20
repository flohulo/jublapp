// Gemeinsame Einkaufsliste als Netlify Function im neuen Format (default
// export), weil nur dieses die Datenbankverbindung (NETLIFY_DB_URL) bekommt.
// Logik in lib/einkauf-handler.js und lib/einkauf-store.js. @netlify/database
// muss statisch importiert werden (siehe lager.mjs).
import { getDatabase } from "@netlify/database";
import einkaufHandler from "./lib/einkauf-handler.js";
import einkaufStore from "./lib/einkauf-store.js";
import session from "./lib/session.js";

let sharedStore = null;
function defaultStore() {
  if (!sharedStore) sharedStore = einkaufStore.createEinkaufStore(getDatabase().sql);
  return sharedStore;
}

function isAuthed(cookieHeader) {
  const match = cookieHeader.match(/(?:^|;\s*)auth=([^;]+)/);
  return session.verifySessionToken(match ? match[1] : null);
}

export default einkaufHandler.createHandler(defaultStore, isAuthed);
