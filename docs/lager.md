# Lager

Auf der Seite **Lager** findest du die Padlets der Schar. Für jedes Lager gibt es ein eigenes Padlet. Du erreichst die Seite über die Karte **Lager** auf der Übersicht der JUBL(A)PP.

[Lager in der JUBL(A)PP öffnen](https://jubla-wald-reporting.netlify.app/pages/lager)

## So ist die Seite aufgebaut

Die Kopfzeile zeigt den Titel **Lager**. Das **X** führt zurück zur App-Übersicht.

Die Seite listet alle Lager auf, die aufgeschaltet sind. Ist kein Lager aufgeschaltet, steht dort ein Hinweis.

- **Im Browser (Web):** Tippe auf ein Lager. Sein Padlet ist direkt in die Seite eingebettet, du kannst es dort wie auf padlet.com lesen und bedienen. Der Pfeil in der Kopfzeile führt zurück zur Liste. Ist nur ein Lager aufgeschaltet, öffnet sich dessen Padlet sofort.
- **In der Android- und Windows-App:** Tippe auf ein Lager. Sein Padlet öffnet sich im Browser deines Geräts.

Mehr zur Navigation und zum Aufbau der App erfährst du unter [Aufbau und Bedienung](seitenaufbau.md).

## Lager verwalten (für Admins)

Lager legst du an und schaltest du auf einer versteckten Verwaltungsseite auf:

1. Öffne die Seite **Lager** und tippe **fünfmal schnell** auf den Titel in der Kopfzeile.
2. Melde dich mit deinem Admin-Zugang an (E-Mail und Passwort von Netlify Identity).
3. Auf der Verwaltungsseite kannst du:
    - mit **Lager hinzufügen** ein Lager mit Name und Padlet-Adresse anlegen,
    - mit dem **Schalter** ein Lager aufschalten oder wieder ausblenden,
    - ein Lager **bearbeiten** oder **löschen**.

Die Padlet-Adresse muss eine https-Adresse von `padlet.com` sein. Für die Einbettung im Web brauchst du die Einbettungs-Adresse des Padlets (`https://padlet.com/embed/…`), die Padlet unter **Teilen**, **Einbetten** anzeigt. Die Anmeldung gilt nur für die offene Seite und läuft nach etwa einer Stunde ab; die App fragt dann erneut nach den Zugangsdaten.

Passwort setzen oder zurücksetzen: Der Link in der Einladungs- oder Zurücksetzen-Mail von Netlify öffnet die Seite `passwort.html` mit dem Netlify-Dialog. Dort vergibst du dein neues Passwort. Danach meldest du dich wie oben beschrieben in der App an.

### Einrichtung (einmalig, für die technische Betreuung)

- **Netlify Database:** Die Datenbank muss im Netlify-Projekt unter **Data & Storage**, **Database** vorhanden sein. Die Tabelle `lager` kommt aus der Migration `netlify/database/migrations/20261118120000_create_lager.sql`. Netlify wendet sie bei jedem Deploy automatisch an, auf Deploy-Vorschauen in einem eigenen Datenbankzweig und im Produktivbetrieb beim veröffentlichten Deploy. Die Verbindung (`NETLIFY_DB_URL`) setzt Netlify beim Deploy selbst. Netlify Database gibt es nur in Credit-basierten Tarifen.
- **Netlify Identity:** In Netlify unter **Identity** aktivieren und die Admins einladen. Jeder Identity-Nutzer darf Lager verwalten, lade also nur Personen ein, die das dürfen.
