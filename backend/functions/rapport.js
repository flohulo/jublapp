"use strict";

// Gruppenstunden-Rapport: speichert ihn im Blatt "Reporting" der Google-Tabelle
// und schickt ihn per Mail an die Scharleitung. Aufruf: POST /api/rapport
// (app/lib/screens/rapport_screen.dart). Die Logik steht in lib/rapport.js.
const { verifyAuth } = require("./lib/auth");
const { getAccessToken } = require("./lib/google-auth");
const { appendRow } = require("./lib/sheets-api");
const { sendMail } = require("./lib/mailer");
const { createHandler } = require("./lib/rapport");

exports.handler = createHandler({
  auth: verifyAuth,
  token: getAccessToken,
  append: appendRow,
  mail: sendMail,
});
