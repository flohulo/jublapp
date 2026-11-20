-- Gemeinsame Einkaufsliste (siehe backend/functions/einkauf.mjs).
CREATE TABLE einkauf (
  id SERIAL PRIMARY KEY,
  artikel TEXT NOT NULL,
  menge TEXT NOT NULL DEFAULT '',
  erledigt BOOLEAN NOT NULL DEFAULT FALSE,
  erstellt TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
