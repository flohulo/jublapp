# Verwaltung und Betrieb

[Zurück zum Entwickler-Handbuch](README.md)

Diese Abläufe sind für die Personen, die die App betreuen. Im Anwender-Handbuch kommen sie bewusst nicht vor.

## Admin-Anmeldung

Lager, Schubladen-Codes und Semester der Leiterplanung verwalten nur Admins mit einem Konto bei Netlify Identity.

- **Konto anlegen:** Netlify -> Site -> Identity -> Invite users. Der Einladungs- bzw. Passwort-Link führt über `web-extras/passwort.html`, dort setzt die Person ihr Passwort.
- **In der App:** Auf der Seite **Lager**, **Einkaufsliste** oder **Leiterplanung** fünfmal schnell auf den Titel tippen. Es erscheint die Admin-Anmeldung (E-Mail und Passwort). Die Anmeldung gilt für alle drei Verwaltungen, bleibt nur im Speicher und läuft nach etwa einer Stunde ab; dann erscheint sie bei der nächsten Aktion erneut.
- **Passwort-Manager:** E-Mail und Passwort bilden eine Autofill-Gruppe; im Browser und auf Android können Passwort-Manager sie ausfüllen und nach der Anmeldung speichern. In der Windows-App gibt es kein automatisches Ausfüllen (Flutter unterstützt das unter Windows nicht); Einfügen aus dem Passwort-Manager geht.
- **Abmelden:** In der Verwaltung **Admin abmelden**.

## Lager verwalten

1. Auf **Lager** fünfmal auf den Titel tippen und anmelden. Die Verwaltung zeigt alle Lager, auch die nicht aufgeschalteten.
2. **Lager hinzufügen:** Name und Padlet-Adresse eingeben. Erlaubt sind nur `https`-Adressen auf `padlet.com` (oder einer Unterdomain), weil das Padlet im Web eingebettet wird. Für das Einbetten die Embed-Adresse des Padlets verwenden.
3. Mit dem Schalter ein Lager **aufschalten** oder ausblenden; nur aufgeschaltete Lager sehen die Leitenden.
4. Mit dem Stift bearbeiten, mit dem Papierkorb löschen.

## Schubladen-Codes verwalten

QR-Codes oder NFC-Kleber an Schubladen, mit denen Leitende einen Artikel ohne Tippen auf die Einkaufsliste setzen (nach einer Rückfrage).

1. Auf der **Einkaufsliste** fünfmal auf den Titel tippen und anmelden.
2. **Code hinzufügen:** Artikel und bei Bedarf Menge eingeben. Zwei Einstellungen:
    - **Ohne Anmeldung hinzufügen:** Wer scannt, braucht keinen PIN. Nach dem Bestätigen erscheint nur eine Erfolgsmeldung, die Liste bleibt verborgen. Sinnvoll für Codes, die auch Kinder oder Gäste scannen.
    - **Menge beim Scannen eingeben:** Die Rückfrage zeigt ein Feld „Wie viel?“, vorausgefüllt mit der Menge des Codes. Leer gelassen gilt die Vorgabe.
3. Mit dem **QR-Symbol** den QR-Code anzeigen. **Herunterladen** speichert ein PNG mit dem Code und dem Artikelnamen darunter (im Browser als Download, in der Windows-App im Ordner Downloads; in der Android-App nicht verfügbar, dort einen Screenshot machen oder die Verwaltung im Browser öffnen). **Link kopieren** liefert den Link (`https://jubla-wald-reporting.netlify.app/einkauf?vorlage=<id>`) für einen NFC-Kleber.
4. Mit dem **Stift** Artikel, Menge oder Einstellungen ändern. Der Link enthält nur die Nummer, aufgeklebte Codes bleiben gültig.
5. Mit dem **Papierkorb** löschen. Aufgeklebte Codes mit dieser Nummer melden danach „gibt es nicht mehr“.

Höchstens 200 Codes. Die Liste zeigt hinter der Menge, welche Einstellungen aktiv sind („ohne Anmeldung“, „Menge frei“).

## Leiterplanung verwalten

Die Gruppenstunden und eingetragenen Leitenden stehen je Semester in einem eigenen Google Sheet (Aufbau: [Aufbau](aufbau.md#sheet-der-leiterplanung)). Leitende dürfen im laufenden Semester alles ändern (eintragen, austragen, wechseln, Bemerkung ändern, Termin anlegen); jede Änderung steht im Verlauf (Spalte E) des Sheets. Semester hinzufügen und entfernen geht nur in der Verwaltung.

1. Neues Google Sheet für das Semester anlegen: Zeile 1 Überschriften, ab Zeile 2 je Datum eine Zeile mit Datum (A), Hauptleitung (B), Hilfsleitung (C) und Bemerkung (D); Spalten E (Verlauf) und F (Ausfall) füllt die App. Tage ohne Gruppenstunde (Ferien, Anlässe) nur mit Text in B eintragen.
2. Das Sheet zum **Bearbeiten** für den Service-Account (`GOOGLE_SERVICE_ACCOUNT_EMAIL`) freigeben. Die Verwaltung zeigt die Adresse an.
3. Auf **Leiterplanung** fünfmal auf den Titel tippen und anmelden.
4. **Semester hinzufügen:** Name (z. B. „Frühling 2027“) und Link zum Sheet eingeben. Die App prüft dabei, ob sie das Sheet lesen kann; sonst erscheint „Das Sheet konnte nicht gelesen werden“.
5. Mit dem **Papierkorb** ein Semester aus der App entfernen. Das Sheet bleibt unverändert.

Die Leitenden sehen zuerst das neuste (zuletzt hinzugefügte) Semester und wechseln oben zu älteren. Es erscheinen nur kommende Gruppenstunden. Falsche Daten oder gelöschte Termine korrigiert man direkt im Sheet (die App ändert kein Datum und löscht keine Zeile). Eine Zeile, in der nur ein einzelner Name steht und der im ganzen Semester sonst nie vorkommt, zeigt die App als Hinweis statt als Gruppenstunde; dann die Hilfsleitung oder die Zeile anders eintragen. Zeigt die Leiterplanung einen Fehlercode `sheets_403`, ist das Sheet nicht für den Service-Account freigegeben; `sheets_404` heisst, das Sheet gibt es nicht mehr.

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
