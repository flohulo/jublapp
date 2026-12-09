# Datenschutzerklärung

Diese Erklärung beschreibt, welche Personendaten die JUBL(A)PP verarbeitet, wozu und wer sie erhält. Sie gilt für die Web-App, die Android-App und die Windows-App.

## Verantwortliche Stelle

Verantwortlich für die Datenbearbeitung ist:

- Jubla Wald/ZH

Anfragen zum Datenschutz richtest du an diese Adresse.

## Wer die App nutzt

Die App ist für Leitende der Schar gedacht. Der Zugang ist mit einem gemeinsamen PIN geschützt.

## Welche Daten verarbeitet werden

### Anmeldung

- Du gibst den PIN ein. Bei Erfolg setzt der Server ein Cookie (`auth`), das 3 Tage gültig ist. Es enthält eine zufällige Sitzungskennung, die Ablaufzeit und eine Signatur, aber weder deinen Namen noch den PIN.
- Um das Erraten des PIN zu erschweren, zählt der Server falsche Eingaben pro Absender. Dafür wird nur ein **Hash der IP-Adresse** gespeichert, nie die Adresse selbst. Der Zähler gilt 15 Minuten.

### Strikes

Bei einem Strike erfasst die App Datum, deinen Namen als Leiter:in sowie den **Namen der Kinder**, die Anzahl Strikes und, wenn du sie angibst, eine kurze **Begründung**. Die Angaben werden mit Zeitstempel, App-Version und dem Vermerk, ob ein Ausschluss folgt (ab 3 Strikes), in einer Google-Tabelle der Schar gespeichert.

Der Server wertet frühere Einträge aus, um Ausschlüsse und Auffälligkeiten zu erkennen. Erkennt er eine Auffälligkeit, speichert er sie in der Tabelle „Alarme“ mit Datum, Kindername, Anzahl Strikes, Grund und deinem Namen. Zu Ausschlüssen und Auffälligkeiten schickt er E-Mails an die Scharleitung. Darin stehen Kindernamen, Strikes und die Begründung, falls angegeben. Schreibe in die Begründung nur, was für die Strikes nötig ist.

### Rapport

Ein Rapport enthält Datum, Gruppe, die **Namen der Hauptleitung und weiterer Leitender**, die Anzahl Kinder, eine Einschätzung der Gruppendynamik, das Programm und Bemerkungen. Er wird mit Zeitstempel und App-Version in der Tabelle „Reporting“ der Google-Tabelle gespeichert und per E-Mail an die Scharleitung geschickt. Kindernamen gehören nicht in den Rapport.

### Monatlicher Export

Am ersten Tag jedes Monats erstellt der Server ein PDF mit den Einträgen des Vormonats und schickt es per E-Mail an die Scharleitung. Es enthält die Strikes und Alarme mit Kindernamen sowie die Rapporte aus der Tabelle „Reporting“ (Hauptleitung, Anzahl Kinder, Dynamik, Bemerkungen).

Diese Angaben betreffen Kinder. Sie dürfen nur für die Gruppenstunden der Schar verwendet werden.

### Ereignis melden

Eine Ereignismeldung enthält Datum, deinen Namen und deine Funktion, Kategorie, Schweregrad, Ort, Beschreibung, betroffene Personen, Massnahmen und weitere Schritte. Du kannst bis zu zehn **Fotos** anhängen. Die Meldung wird über Netlify Forms übermittelt. Je nach Ereignis können Gesundheitsdaten oder Fotos von Personen enthalten sein. Das sind besonders schützenswerte Personendaten.

Gib nur Angaben und Fotos ein, die für die Meldung nötig sind.

### Meldung

Eine Meldung enthält Datum und Zeit, deinen Namen (ausser du sendest anonym), einen Betreff und deine Nachricht. Sie wird über Netlify Forms übermittelt. Gib nur Angaben ein, die für die Meldung nötig sind.

### Feedback

Beim Feedback gibst du Kategorie und Nachricht ein. Die **E-Mail-Adresse ist freiwillig** und dient nur für Rückfragen. Das Feedback wird über Netlify Forms übermittelt.

### Wetter

Die Wetter-Seite fragt die Prognose für Wald/ZH direkt bei Open-Meteo (`api.open-meteo.com`) ab. Dabei sieht Open-Meteo die IP-Adresse deines Geräts. Dein Standort wird nicht abgefragt, die Koordinaten sind fest hinterlegt.

### Lager

Jedes Lager hat ein eigenes Padlet. Name und Padlet-Adresse der Lager speichert der Server in einer Datenbank bei Netlify (Netlify DB); Personendaten sind darin nicht enthalten.

Im Browser ist das Padlet in die Seite eingebettet. In der Android-App öffnet es sich in einer Ansicht innerhalb der App, in der Windows-App im Browser. In allen Fällen verbindet sich dein Gerät mit Padlet, und es gelten die Datenschutzbestimmungen von Padlet.

### Einkaufsliste

Die Artikel der Einkaufsliste (Artikel, Menge, abgehakt oder nicht) speichert der Server in der Datenbank bei Netlify (Netlify DB). Wer einen Artikel eingetragen hat, wird nicht gespeichert. Alle angemeldeten Leitenden sehen und bearbeiten dieselbe Liste.

Für die Schubladen-Codes (QR-Code oder NFC-Kleber) speichert der Server nur Artikel, Menge und zwei Einstellungen (ohne Anmeldung, Menge frei eingeben) in derselben Datenbank. Bei Codes ohne Anmeldung kann jede Person mit dem Link den Artikel auf die Liste setzen; sie sieht dabei die Liste nicht und es wird nichts über sie gespeichert. Der Code enthält einen Link mit einer Nummer, aber keine Personendaten. Die QR-Codes erzeugt die App selbst auf dem Gerät, ohne fremden Dienst.

### Leiterplanung

Die Leiterplanung liest die Termine (Datum, Bemerkung) und die **Namen der eingetragenen Haupt- und Hilfsleitungen** aus einem Google Sheet pro Semester. Wenn du dich einträgst, austrägst, die Leitung wechselst, eine Bemerkung änderst oder einen Termin anlegst, ändert die App dieses Sheet und hält im Verlauf Zeitpunkt, deinen Namen und den Grund fest. In der Datenbank bei Netlify (Netlify DB) liegen nur Name und Link der Semester. Alle angemeldeten Leitenden sehen die Planung; das Sheet selbst sehen nur die Personen, denen es freigegeben ist.

### Links

Telefonnummern und E-Mail-Adressen öffnen sich erst nach deiner Bestätigung in der Telefon- oder Mail-App deines Geräts.

### Update-Prüfung

Beim Start prüft die App, ob eine neuere Version verfügbar ist. Im Browser liest sie dazu die Datei `version.json` von unserem eigenen Hosting. In der Android- und Windows-App fragt sie das neueste Release bei GitHub (`api.github.com`) ab. Dabei werden keine Personendaten der App übermittelt; GitHub sieht technisch bedingt die IP-Adresse. Dasselbe geschieht, wenn du in der Windows-App im Alt-Menü **Version prüfen** wählst. Wenn du ein Update mit **Später** wegklickst, merkt sich die App das nur auf deinem Gerät.

### Auf deinem Gerät gespeichert

- In der Android- und Windows-App wird das Sitzungstoken lokal gespeichert, damit du angemeldet bleibst. Beim Abmelden wird es gelöscht.
- Im Browser merkt sich die App nur, ob du angemeldet bist; das Cookie selbst ist für die App nicht lesbar.
- Die gewählte Sprache bleibt ebenfalls nur auf deinem Gerät.

### Fehlerberichte

Release-Versionen der App melden Fehler an GlitchTip (`app.glitchtip.com`). Ein Bericht enthält die Fehlermeldung, den Fehlertyp, die App-Version, die Plattform und beim Formular-Versand den Namen des Formulars und den HTTP-Status. Es werden keine Formularinhalte gesendet. Der Anbieter sieht technisch bedingt die IP-Adresse.

## Wer die Daten erhält

Die App nutzt folgende Dienstleister. Sie bearbeiten Daten in unserem Auftrag oder stellen den Dienst bereit:

| Anbieter | Zweck | Daten |
| --- | --- | --- |
| Netlify | Hosting, Funktionen, Formulare, Datenbank für Lager, Einkaufsliste und Semester der Leiterplanung, Zähler gegen PIN-Raten | alle übermittelten Eingaben, Verbindungsdaten |
| Google (Sheets, Gmail) | Speicherung der Strikes, Alarme, Rapporte und der Leiterplanung, Versand von E-Mails und Monatsexport an die Scharleitung | Strike-, Alarm- und Rapport-Einträge, Namen in der Leiterplanung, E-Mail-Inhalte |
| GlitchTip | Fehlerberichte | technische Fehlerdaten |
| Open-Meteo | Wetterdaten | IP-Adresse des Geräts |
| GitHub | Update-Prüfung der Android- und Windows-App | IP-Adresse des Geräts |
| Padlet | Pinnwand für das Lager | IP-Adresse und Nutzung der eingebetteten Seite |

Einige dieser Anbieter haben ihren Sitz oder ihre Server ausserhalb der Schweiz, auch in den USA. `[Angaben zu Auftragsbearbeitungsverträgen und Garantien für den Datenexport ergänzen]`

## Wie lange Daten gespeichert werden

- Cookie: 3 Tage oder bis zum Abmelden.
- Zähler gegen PIN-Raten: 15 Minuten.
- Strikes, Alarme, Rapporte, Ereignisse und Feedback: `[Aufbewahrungsdauer festlegen, z. B. bis Ende des Scharjahres plus x Monate]`. Danach sollten die Einträge in der Google-Tabelle und in Netlify Forms gelöscht werden. Monatsexporte liegen zusätzlich im Postfach der Scharleitung und sollten nach derselben Frist gelöscht werden.

## Deine Rechte

Du kannst Auskunft über deine Daten verlangen sowie Berichtigung, Löschung und Einschränkung der Bearbeitung. Betroffen sind auch Eltern und Kinder, deren Namen erfasst wurden. Wende dich dafür an die verantwortliche Stelle. Du kannst dich zudem bei der Datenschutzbehörde beschweren, in der Schweiz beim Eidgenössischen Datenschutz- und Öffentlichkeitsbeauftragten (EDÖB).

## Datensicherheit

Die Verbindung zur App und zum Server ist verschlüsselt (HTTPS). Das Login-Cookie ist mit `HttpOnly`, `Secure` und `SameSite=Lax` gesetzt. Daten sind nur nach der Anmeldung mit PIN zugänglich. Teile den PIN nur mit Leitenden deiner Schar.

## Änderungen

Wir passen diese Erklärung an, wenn sich die App ändert. Die aktuelle Fassung steht im Handbuch.

Stand: 20.11.2026

[Zurück zur Startseite](index.md)

---

[Startseite](index.md) · [Alle Funktionen](funktionen.md)
