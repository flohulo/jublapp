-- Lager mit je eigenem Padlet (siehe backend/functions/lager.js).
CREATE TABLE lager (
  id SERIAL PRIMARY KEY,
  name TEXT NOT NULL,
  padlet_url TEXT NOT NULL,
  aktiv BOOLEAN NOT NULL DEFAULT FALSE,
  erstellt TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
