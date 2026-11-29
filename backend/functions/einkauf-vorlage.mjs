// Schubladen-Codes der Einkaufsliste als Netlify Function im neuen Format
// (default export), weil nur dieses die Datenbankverbindung (NETLIFY_DB_URL)
// bekommt. Logik in lib/vorlage-handler.js und lib/vorlage-store.js.
// Lesen einer Vorlage braucht das PIN-Login, Verwalten zusätzlich die
// Netlify-Identity-Anmeldung wie bei den Lagern (lib/lager-function.mjs).
// @netlify/database muss statisch importiert werden (siehe lager.mjs).
import { getDatabase } from "@netlify/database";
import { identityUser } from "./lib/lager-function.mjs";
import vorlageHandler from "./lib/vorlage-handler.js";
import vorlageStore from "./lib/vorlage-store.js";
import session from "./lib/session.js";

let sharedStore = null;
function defaultStore() {
  if (!sharedStore) sharedStore = vorlageStore.createVorlageStore(getDatabase().sql);
  return sharedStore;
}

function isAuthed(cookieHeader) {
  const match = cookieHeader.match(/(?:^|;\s*)auth=([^;]+)/);
  return session.verifySessionToken(match ? match[1] : null);
}

async function isAdmin(req) {
  return (await identityUser(req)) !== null;
}

export default vorlageHandler.createHandler(defaultStore, isAuthed, isAdmin);
