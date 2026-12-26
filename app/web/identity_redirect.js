// Eigene Datei statt Inline-Skript, damit die Content-Security-Policy
// Inline-JavaScript verbieten kann.
if (/^#(recovery|invite|confirmation|email_change)_token=/.test(location.hash)) {
  location.replace('/passwort.html' + location.hash);
}
