#!/usr/bin/env bash
# Baut die Flutter-Web-App nach dist/ (ohne Handbuch).
# Wird von scripts/netlify-build.sh und "npm run dev" verwendet.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

node update-version.js

(
  cd app
  flutter pub get
  # Canvaskit/Schriften mitliefern statt von gstatic.com zu laden.
  flutter build web --release --no-web-resources-cdn
)

rm -rf dist
mkdir -p dist
cp -R app/build/web/. dist/
node scripts/add-csp-meta.js
# Netlify erkennt die Formulare (Ereignis, Feedback) an dieser Datei.
cp web-extras/forms.html dist/forms.html
# Zwischenseite für Netlify-Identity-Links (Passwort setzen).
cp web-extras/passwort.html dist/passwort.html
echo "Flutter-Web-App nach dist/ gebaut."
