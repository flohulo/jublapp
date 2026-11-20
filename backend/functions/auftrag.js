"use strict";

const { corsHeaders } = require("./lib/cors");
const { verifyAuth } = require("./lib/auth");
const { parseAuftrag, createAuftrag } = require("./lib/workflowy");

const CORS = corsHeaders({ "Content-Type": "application/json" });
const reply = (statusCode, body) => ({
  statusCode,
  headers: CORS,
  body: JSON.stringify(body),
});

// Auftrag für die Scharleitung erfassen -> Eintrag in WorkFlowY.
// Umgebung: WORKFLOWY_API_KEY (Pflicht), WORKFLOWY_PARENT_ID (optional,
// Standard "inbox"). Der Aufrufer in der App ist
// app/lib/screens/auftrag_screen.dart.
exports.handler = async (event, _context, deps = {}) => {
  if (event.httpMethod === "OPTIONS")
    return { statusCode: 200, headers: CORS, body: "" };
  if (event.httpMethod !== "POST")
    return reply(405, { ok: false, error: "Method not allowed" });
  if (!verifyAuth(event)) return reply(401, { ok: false, error: "Unauthorized" });

  let body;
  try {
    body = JSON.parse(event.body);
  } catch {
    return reply(400, { ok: false, error: "Invalid Request Body" });
  }
  const parsed = parseAuftrag(body);
  if (parsed.error) return reply(400, { ok: false, error: parsed.error });

  const apiKey = process.env.WORKFLOWY_API_KEY;
  if (!apiKey) {
    console.error("Auftrag nicht möglich: WORKFLOWY_API_KEY ist nicht gesetzt.");
    return reply(503, { ok: false, error: "Not configured" });
  }

  try {
    const id = await createAuftrag(parsed.value, {
      apiKey,
      parentId: process.env.WORKFLOWY_PARENT_ID,
      fetchFn: deps.fetchFn,
    });
    return reply(200, { ok: true, id });
  } catch (e) {
    console.error("WorkFlowY-Fehler:", e.name, e.status || "");
    return reply(502, { ok: false, error: "Upstream error" });
  }
};
