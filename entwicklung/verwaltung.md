# Verwaltung und Betrieb

[Zurück zum Entwickler-Handbuch](README.md)

Diese Abläufe sind für die Personen, die die App betreuen. Im Anwender-Handbuch kommen sie bewusst nicht vor.

## Admin-Anmeldung

Lager, Schubladen-Codes und Gruppenstunden der Leiterplanung verwalten nur Admins mit einem Konto bei Netlify Identity.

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

Leitende dürfen sich nur ein- und austragen. Gruppenstunden anlegen und löschen geht nur in der Verwaltung.

1. Auf **Leiterplanung** fünfmal auf den Titel tippen und anmelden.
2. **Gruppenstunde hinzufügen:** Datum (heute oder später), Gruppe oder Programm und die Zahl benötigter Leitender (1 bis 20) eingeben.
3. Mit dem **Papierkorb** eine Gruppenstunde samt allen Eintragungen löschen.
4. Mit dem **x** am Namen eine einzelne Eintragung entfernen, etwa bei einem Tippfehler oder wenn jemand ausfällt.

Die Verwaltung zeigt wie die Liste der Leitenden nur kommende Gruppenstunden. Vergangene Termine bleiben in der Datenbank und werden nicht aufgeräumt.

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
