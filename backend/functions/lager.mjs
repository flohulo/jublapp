// Lager-Verwaltung als Netlify Function im neuen Format (default export).
// Nur dort stellt Netlify die Datenbankverbindung (NETLIFY_DB_URL) bereit; das
// alte Lambda-Format (exports.handler) bekommt sie nicht.
//
// Die Logik steckt in lib/lager-handler.js. Diese Datei übersetzt zwischen
// Request/Response und dem Handler und prüft die Identity-Anmeldung.
//
// Wichtig: @netlify/database muss statisch importiert werden. Netlify liefert
// Pakete nur mit, wenn es sie im Quelltext findet; ein require() innerhalb einer
// Funktion wurde nicht erkannt (Fehler MODULE_NOT_FOUND).
import { getDatabase } from "@netlify/database";
import lagerHandler from "./lib/lager-handler.js";
import lagerStore from "./lib/lager-store.js";

// Pro Funktionsinstanz einmal anlegen (Verbindung wiederverwenden).
let sharedStore = null;
function defaultStore() {
  if (!sharedStore) sharedStore = lagerStore.createLagerStore(getDatabase().sql);
  return sharedStore;
}

/**
 * Gibt den Identity-Nutzer zum Bearer-Token zurück, sonst null. Das Token wird
 * beim Identity-Endpunkt der Site geprüft (GET /.netlify/identity/user).
 */
async function identityUser(req, fetchImpl) {
  const auth = req.headers.get("authorization") || "";
  if (!/^Bearer\s+\S+$/.test(auth)) return null;
  try {
    const res = await fetchImpl(new URL("/.netlify/identity/user", req.url), {
      headers: { Authorization: auth },
    });
    if (!res.ok) return null;
    const user = await res.json();
    return user && typeof user === "object" ? user : null;
  } catch (e) {
    return null;
  }
}

/** Fabrik, damit Tests Store und fetch einsetzen können. */
export function createFunction(getStore = defaultStore, fetchImpl = fetch) {
  const handler = lagerHandler.createHandler(getStore);
  return async (req) => {
    const url = new URL(req.url);
    const hasBody = req.method === "POST" || req.method === "PUT";
    const user = await identityUser(req, fetchImpl);
    const result = await handler(
      {
        httpMethod: req.method,
        queryStringParameters: Object.fromEntries(url.searchParams),
        body: hasBody ? await req.text() : null,
      },
      { clientContext: user ? { user } : {} },
    );
    return new Response(result.body || null, {
      status: result.statusCode,
      headers: result.headers,
    });
  };
}

export default createFunction();
