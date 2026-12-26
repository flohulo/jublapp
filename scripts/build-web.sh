#!/usr/bin/env bash
# Baut die Flutter-Web-App nach dist/ (ohne Handbuch).
# Wird von scripts/netlify-build.sh und "npm run dev" verwendet.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

node update-version.js

# Funktionen im Test zeigen nur die Netlify-Testversionen (Deploy-Vorschau und
# Branch-Deploys wie main--...), nie die Produktion oder ein Release.
TEST_FUNKTIONEN=false
case "${CONTEXT:-}" in
  deploy-preview | branch-deploy) TEST_FUNKTIONEN=true ;;
esac

(
  cd app
  flutter pub get
  # Canvaskit/Schriften mitliefern statt von gstatic.com zu laden.
  flutter build web --release --no-web-resources-cdn \
    --dart-define=TEST_FUNKTIONEN="$TEST_FUNKTIONEN"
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
