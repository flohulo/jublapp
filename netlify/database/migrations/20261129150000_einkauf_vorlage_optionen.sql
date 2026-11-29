-- Einstellungen der Schubladen-Codes (siehe backend/functions/schublade.mjs):
-- ohne_login: Hinzufügen per Code geht auch ohne PIN-Anmeldung.
-- menge_frei: Wer scannt, gibt die Menge selbst ein (Vorgabe: menge).
ALTER TABLE einkauf_vorlage
  ADD COLUMN ohne_login BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN menge_frei BOOLEAN NOT NULL DEFAULT FALSE;
