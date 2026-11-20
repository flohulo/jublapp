// Kassenbuch der Barkasse als Netlify Function im neuen Format (default
// export), weil nur dieses die Datenbankverbindung (NETLIFY_DB_URL) bekommt.
// Logik in lib/barkasse-handler.js und lib/barkasse-store.js. @netlify/database
// muss statisch importiert werden (siehe lager.mjs).
import { getDatabase } from "@netlify/database";
import barkasseHandler from "./lib/barkasse-handler.js";
import barkasseStore from "./lib/barkasse-store.js";
import session from "./lib/session.js";

let sharedStore = null;
function defaultStore() {
  if (!sharedStore) sharedStore = barkasseStore.createBarkasseStore(getDatabase().sql);
  return sharedStore;
}

function isAuthed(cookieHeader) {
  const match = cookieHeader.match(/(?:^|;\s*)auth=([^;]+)/);
  return session.verifySessionToken(match ? match[1] : null);
}

export default barkasseHandler.createHandler(defaultStore, isAuthed);
