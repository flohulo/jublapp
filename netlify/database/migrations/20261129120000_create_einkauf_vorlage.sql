-- Schubladen-Codes der Einkaufsliste (siehe backend/functions/einkauf-vorlage.mjs).
-- Ein QR-Code oder NFC-Kleber an der Schublade enthält nur die id; Artikel
-- und Menge lassen sich hier ändern, ohne den Kleber neu zu drucken.
CREATE TABLE einkauf_vorlage (
  id SERIAL PRIMARY KEY,
  artikel TEXT NOT NULL,
  menge TEXT NOT NULL DEFAULT '',
  erstellt TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
