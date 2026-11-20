-- Kassenbuch der Barkasse (siehe backend/functions/barkasse.mjs).
-- betrag_rappen: Einnahmen positiv, Ausgaben negativ; ganze Rappen, damit
-- der Saldo ohne Rundungsfehler stimmt.
CREATE TABLE barkasse (
  id SERIAL PRIMARY KEY,
  datum DATE NOT NULL,
  beschreibung TEXT NOT NULL,
  betrag_rappen INTEGER NOT NULL,
  erfasst_von TEXT NOT NULL,
  erstellt TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
