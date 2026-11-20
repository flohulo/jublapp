"use strict";

// Spesen einreichen: Mail mit Belegen an die Kasse (SPESEN_EMAIL, sonst
// SCHARLEITUNG_EMAIL) und Zeile im Blatt "Spesen". Aufruf: POST /api/spesen
// (app/lib/screens/spesen_screen.dart). Die Logik steht in lib/spesen.js.
const { verifyAuth } = require("./lib/auth");
const { getAccessToken } = require("./lib/google-auth");
const { appendRow } = require("./lib/sheets-api");
const { sendMail } = require("./lib/mailer");
const { createHandler } = require("./lib/spesen");

exports.handler = createHandler({
  auth: verifyAuth,
  token: getAccessToken,
  append: appendRow,
  mail: sendMail,
  // undefined: sendMail nimmt dann SCHARLEITUNG_EMAIL.
  recipient: () => (process.env.SPESEN_EMAIL || "").trim() || undefined,
});
