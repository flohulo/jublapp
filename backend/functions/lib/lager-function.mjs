// Request/Response-Teil der Lager-Funktion (siehe ../lager.mjs). Bewusst ohne
// Datenbank-Import, damit die Tests ohne installierte Pakete laufen.
import lagerHandler from "./lager-handler.js";

/**
 * Gibt den Identity-Nutzer zum Bearer-Token zurück, sonst null. Das Token wird
 * beim Identity-Endpunkt der Site geprüft (GET /.netlify/identity/user).
 */
export async function identityUser(req, fetchImpl = fetch) {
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
export function createFunction(getStore, fetchImpl = fetch) {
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
