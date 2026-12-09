-- Leiterplanung im Google Sheet: je Semester ein Link zum Sheet. Die Termine
-- und eingetragenen Leitenden stehen im Sheet, die früheren Tabellen entfallen
-- (siehe backend/functions/planung.mjs).
DROP TABLE IF EXISTS planung_eintrag;
DROP TABLE IF EXISTS planung_termin;

CREATE TABLE planung_semester (
  id SERIAL PRIMARY KEY,
  name TEXT NOT NULL,
  sheet_id TEXT NOT NULL,
  erstellt TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
