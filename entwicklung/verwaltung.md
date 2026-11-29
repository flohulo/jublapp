# Verwaltung und Betrieb

[Zurück zum Entwickler-Handbuch](README.md)

Diese Abläufe sind für die Personen, die die App betreuen. Im Anwender-Handbuch kommen sie bewusst nicht vor.

## Admin-Anmeldung

Lager und Schubladen-Codes verwalten nur Admins mit einem Konto bei Netlify Identity.

- **Konto anlegen:** Netlify -> Site -> Identity -> Invite users. Der Einladungs- bzw. Passwort-Link führt über `web-extras/passwort.html`, dort setzt die Person ihr Passwort.
- **In der App:** Auf der Seite **Lager** oder **Einkaufsliste** fünfmal schnell auf den Titel tippen. Es erscheint die Admin-Anmeldung (E-Mail und Passwort). Die Anmeldung gilt für beide Verwaltungen, bleibt nur im Speicher und läuft nach etwa einer Stunde ab; dann erscheint sie bei der nächsten Aktion erneut.
- **Abmelden:** In der Verwaltung **Admin abmelden**.

## Lager verwalten

1. Auf **Lager** fünfmal auf den Titel tippen und anmelden. Die Verwaltung zeigt alle Lager, auch die nicht aufgeschalteten.
2. **Lager hinzufügen:** Name und Padlet-Adresse eingeben. Erlaubt sind nur `https`-Adressen auf `padlet.com` (oder einer Unterdomain), weil das Padlet im Web eingebettet wird. Für das Einbetten die Embed-Adresse des Padlets verwenden.
3. Mit dem Schalter ein Lager **aufschalten** oder ausblenden; nur aufgeschaltete Lager sehen die Leitenden.
4. Mit dem Stift bearbeiten, mit dem Papierkorb löschen.

## Schubladen-Codes verwalten

QR-Codes oder NFC-Kleber an Schubladen, mit denen Leitende einen Artikel ohne Tippen auf die Einkaufsliste setzen (nach einer Rückfrage).

1. Auf der **Einkaufsliste** fünfmal auf den Titel tippen und anmelden.
2. **Code hinzufügen:** Artikel und bei Bedarf Menge eingeben, speichern.
3. Mit dem **QR-Symbol** den QR-Code anzeigen. Zum Ausdrucken einen Screenshot machen, zum Testen direkt scannen. **Link kopieren** liefert den Link (`https://jubla-wald-reporting.netlify.app/einkauf?vorlage=<id>`) für einen NFC-Kleber (mit einer beliebigen NFC-App beschreiben).
4. Mit dem **Stift** Artikel oder Menge ändern. Der Link enthält nur die Nummer, aufgeklebte Codes bleiben gültig.
5. Mit dem **Papierkorb** löschen. Aufgeklebte Codes mit dieser Nummer melden danach „gibt es nicht mehr“.

Höchstens 200 Codes. Der Link öffnet die Web-App; wer nicht angemeldet ist, gibt zuerst den PIN ein.

## PIN ändern

`PIN` in den Netlify-Umgebungsvariablen ändern und neu deployen. Alle bestehenden Sitzungen werden damit ungültig, alle müssen den neuen PIN eingeben. Nach 5 Fehlversuchen sperrt die App den Login pro Absender für 15 Minuten.

## Google Sheet

- Die Blätter `Strikes`, `Alarme` und `Reporting` (bzw. `SHEET_NAME`) müssen existieren, Zeile 1 mit Überschriften. Spalten: siehe [Aufbau](aufbau.md#google-sheet).
- Das Tabellendokument muss für den Service-Account (`GOOGLE_SERVICE_ACCOUNT_EMAIL`) freigegeben sein.
- Der Monatsexport schickt am 1. jedes Monats ein PDF mit den Einträgen des Vormonats an `SCHARLEITUNG_EMAIL`.

## Formulare (Netlify Forms)

Eingänge von Ereignis, Meldung und Feedback stehen unter Netlify -> Forms. Benachrichtigungen per Mail dort unter Notifications einrichten. Aufbewahrung und Löschung gemäss Datenschutzerklärung.

## Datenbank

- Zustand prüfen: `netlify database status` (zeigt angewendete, offene und „out of order“-Migrationen).
- Deploy-Vorschauen haben eine eigene Datenbank; scheitert eine Vorschau an der Migrationsreihenfolge, die Vorschau-Datenbank zurücksetzen und den Deploy neu starten.
