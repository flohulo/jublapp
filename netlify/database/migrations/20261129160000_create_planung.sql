-- Leiterplanung: Gruppenstunden-Termine und die eingetragenen Leitenden
-- (siehe backend/functions/planung.mjs).
CREATE TABLE planung_termin (
  id SERIAL PRIMARY KEY,
  datum DATE NOT NULL,
  titel TEXT NOT NULL,
  benoetigt INTEGER NOT NULL DEFAULT 2,
  erstellt TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE planung_eintrag (
  id SERIAL PRIMARY KEY,
  termin_id INTEGER NOT NULL REFERENCES planung_termin(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  erstellt TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Pro Termin jeden Namen nur einmal (ohne Gross-/Kleinschreibung).
CREATE UNIQUE INDEX planung_eintrag_name ON planung_eintrag (termin_id, lower(name));
