"use strict";

// Spesen: Prüfung, Tabellenzeile, Mail mit Belegen. Funktion: ../spesen.js.
// Ablauf: zuerst die Mail mit den Belegen (ohne sie ist die Abrechnung
// wertlos), dann die Zeile im Blatt "Spesen". Die Belege selbst stehen nur in
// der Mail, nicht in der Tabelle.
const { corsHeaders } = require("./cors");

const SHEET = "Spesen";
const MAX_TEXT = 120;
const MAX_LONG = 1000;
const MAX_AMOUNT = 10000;
const MAX_BELEGE = 3;
const MAX_BELEG_BYTES = 2 * 1024 * 1024;
const MAX_TOTAL_BYTES = 4 * 1024 * 1024;
const BELEG_TYPES = { "image/jpeg": "jpg", "image/png": "png", "image/webp": "webp", "application/pdf": "pdf" };

function text(value, max) {
  if (typeof value !== "string") return null;
  const t = value.trim();
  return t && t.length <= max ? t : null;
}

function isoDate(value) {
  if (typeof value !== "string") return null;
  const v = value.trim();
  let m = /^(\d{1,2})\.(\d{1,2})\.(\d{4})$/.exec(v);
  if (m) return `${m[3]}-${m[2].padStart(2, "0")}-${m[1].padStart(2, "0")}`;
  m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(v);
  return m ? v : null;
}

/** IBAN ohne Leerzeichen, in Grossbuchstaben, mit gültiger Prüfziffer (mod 97); sonst null. */
function normalizeIban(value) {
  if (typeof value !== "string") return null;
  const iban = value.replace(/\s+/g, "").toUpperCase();
  if (!/^[A-Z]{2}\d{2}[A-Z0-9]{10,30}$/.test(iban)) return null;
  const moved = iban.slice(4) + iban.slice(0, 4);
  let rest = 0;
  for (const ch of moved) {
    const n = ch >= "A" ? String(ch.charCodeAt(0) - 55) : ch;
    for (const d of n) rest = (rest * 10 + Number(d)) % 97;
  }
  return rest === 1 ? iban : null;
}

function formatIban(iban) {
  return iban.replace(/(.{4})/g, "$1 ").trim();
}

/** Betrag in CHF, höchstens zwei Nachkommastellen; Komma oder Punkt. */
function parseAmount(value) {
  const raw = typeof value === "number" ? String(value) : typeof value === "string" ? value.trim() : "";
  if (!/^\d{1,5}([.,]\d{1,2})?$/.test(raw)) return null;
  const amount = Number(raw.replace(",", "."));
  return amount > 0 && amount <= MAX_AMOUNT ? amount : null;
}

function validateBelege(list) {
  if (!Array.isArray(list) || list.length < 1 || list.length > MAX_BELEGE) return null;
  let total = 0;
  const out = [];
  for (let i = 0; i < list.length; i++) {
    const b = list[i] || {};
    const ext = BELEG_TYPES[b.type];
    if (!ext || typeof b.data !== "string" || !/^[A-Za-z0-9+/]+={0,2}$/.test(b.data)) return null;
    const content = Buffer.from(b.data, "base64");
    if (content.length === 0 || content.length > MAX_BELEG_BYTES) return null;
    total += content.length;
    out.push({ filename: `beleg_${i + 1}.${ext}`, content, contentType: b.type });
  }
  return total <= MAX_TOTAL_BYTES ? out : null;
}

/** Gibt { value } oder { error } (Fehlercode für die App) zurück. */
function validateSpesen(input) {
  const data = input && typeof input === "object" ? input : {};
  const datum = isoDate(data.datum);
  if (!datum) return { error: "invalid_date" };
  const name = text(data.name, MAX_TEXT);
  if (!name) return { error: "invalid_name" };
  const betrag = parseAmount(data.betrag);
  if (betrag === null) return { error: "invalid_amount" };
  const zweck = text(data.zweck, MAX_LONG);
  if (!zweck) return { error: "invalid_purpose" };
  const iban = normalizeIban(data.iban);
  if (!iban) return { error: "invalid_iban" };
  const belege = validateBelege(data.belege);
  if (!belege) return { error: "invalid_receipts" };
  const version = (typeof data.version === "string" && data.version.trim().slice(0, 30)) || "";
  return { value: { datum, name, betrag, zweck, iban, belege, version } };
}

// Spalten im Blatt "Spesen":
// [0]Zeitstempel [1]Datum [2]Name [3]Betrag CHF [4]Zweck [5]IBAN [6]Anzahl Belege [7]Status [8]Version
// Den Status ("offen") setzt die Kasse nach der Auszahlung im Blatt auf "bezahlt".
function buildRow(s, now = new Date()) {
  const ts = now.toISOString().replace("T", " ").split(".")[0];
  return [ts, s.datum, s.name, s.betrag.toFixed(2), s.zweck, formatIban(s.iban), s.belege.length, "offen", s.version];
}

function buildMail(s) {
  const text = [
    "Hoi",
    "",
    `${s.name} hat Spesen eingereicht:`,
    "",
    `Datum: ${s.datum}`,
    `Betrag: CHF ${s.betrag.toFixed(2)}`,
    `Zweck: ${s.zweck}`,
    `IBAN: ${formatIban(s.iban)}`,
    `Belege: ${s.belege.length} (im Anhang)`,
    "",
    "Nach der Auszahlung bitte im Blatt \"Spesen\" den Status auf \"bezahlt\" setzen.",
    "",
    "──────────────────────",
    "JUBL(A)PP · Spesen",
  ].join("\n");
  return {
    subject: `Spesen ${s.name}: CHF ${s.betrag.toFixed(2)} (${s.datum})`,
    text,
    attachments: s.belege,
  };
}

/** Handler-Fabrik; Login, Tabelle, Mail und Empfänger werden eingesetzt. */
function createHandler(deps) {
  const { auth, token, append, mail, recipient } = deps;
  return async (event) => {
    const headers = corsHeaders({ "Content-Type": "application/json" });
    const respond = (statusCode, body) => ({ statusCode, headers, body: JSON.stringify(body) });

    if (event.httpMethod === "OPTIONS") return { statusCode: 200, headers, body: "" };
    if (event.httpMethod !== "POST") return respond(405, { ok: false, error: "Method not allowed" });
    if (!auth(event)) return respond(401, { ok: false, error: "Unauthorized" });

    let body;
    try {
      const raw = event.isBase64Encoded
        ? Buffer.from(event.body || "", "base64").toString("utf8")
        : event.body || "{}";
      body = JSON.parse(raw);
    } catch (e) {
      return respond(400, { ok: false, error: "invalid_json" });
    }
    const checked = validateSpesen(body);
    if (checked.error) return respond(400, { ok: false, error: checked.error });
    const spesen = checked.value;

    try {
      const { subject, text, attachments } = buildMail(spesen);
      await mail(subject, text, recipient(), attachments);
    } catch (e) {
      console.error("Spesen-Mail fehlgeschlagen:", e && e.message);
      return respond(502, { ok: false, error: "mail_failed" });
    }

    let saved = true;
    try {
      await append(await token(), SHEET, buildRow(spesen));
    } catch (e) {
      saved = false;
      console.error("Spesen nicht in der Tabelle gespeichert:", e && e.message);
    }
    return respond(200, { ok: true, saved });
  };
}

module.exports = {
  validateSpesen, normalizeIban, parseAmount, buildRow, buildMail, createHandler,
  SHEET, MAX_BELEGE,
};
