# iPhone-Version und gemeinsames Buch einrichten

Diese Schritte machst du nur einmal, alles im Browser. Einen Mac brauchst du nicht. Rechne mit etwa einer Stunde.

Am Ende gilt:

- Die Nachbarin hat die Android-App, ihr Mann die iPhone-App über TestFlight.
- Beide führen dasselbe Buch. Die Daten liegen als Datei im Google Drive der Nachbarin.

Du sammelst unterwegs sechs Werte. Am besten schreibst du sie dir in eine Notiz:

| Wert | Woher | Wohin in GitHub |
| --- | --- | --- |
| Web-Client-ID | Google, Schritt A5 | Variable `HB_GOOGLE_WEB_CLIENT_ID` |
| iOS-Client-ID | Google, Schritt A7 | Variable `HB_GOOGLE_IOS_CLIENT_ID` |
| Team-ID | Apple, Schritt B1 | Variable `APPLE_TEAM_ID` |
| Schlüssel-ID | Apple, Schritt B4 | Secret `APPSTORE_KEY_ID` |
| Issuer-ID | Apple, Schritt B4 | Secret `APPSTORE_ISSUER_ID` |
| Inhalt der .p8-Datei | Apple, Schritt B4 | Secret `APPSTORE_KEY_P8` |

---

## A. Google: Anmeldung und Zugriff auf Google Drive

Melde dich dafür mit deinem eigenen Google-Konto an. Das Projekt gehört dann dir, die Daten liegen trotzdem im Drive der Nachbarin.

**A1. Projekt anlegen.** Öffne <https://console.cloud.google.com>, oben links auf die Projektauswahl und „Neues Projekt“. Name: `Haushaltsbuch`. Erstellen und das Projekt oben auswählen.

**A2. Google Drive einschalten.** Menü › „APIs und Dienste“ › „Bibliothek“, nach **Google Drive API** suchen und „Aktivieren“ tippen.

**A3. Anmeldeseite einrichten.** Menü › „Google Auth Platform“ (heißt manchmal noch „OAuth-Zustimmungsbildschirm“) › „Jetzt starten“:

- App-Name: `Haushaltsbuch`, Support-E-Mail: deine Adresse
- Zielgruppe: **Extern**
- Kontaktdaten: deine Adresse, Richtlinie bestätigen, „Erstellen“

**A4. Drive-Zugriff erlauben.** Links „Datenzugriff“ › „Bereiche hinzufügen oder entfernen“. Unten bei „Bereiche manuell hinzufügen“ eintragen:

```
https://www.googleapis.com/auth/drive
```

„Zur Tabelle hinzufügen“, „Aktualisieren“, „Speichern“.

**A5. Client für Android (Teil 1, „Webanwendung“).** Links „Clients“ › „Client erstellen“:

- Anwendungstyp: **Webanwendung**, Name: `Haushaltsbuch Web`
- Sonst nichts eintragen, „Erstellen“
- Die **Client-ID** (endet auf `.apps.googleusercontent.com`) notieren

**A6. Client für Android (Teil 2).** Nochmal „Client erstellen“:

- Anwendungstyp: **Android**, Name: `Haushaltsbuch Android`
- Paketname: `de.haushaltsbuch.app`
- SHA-1-Fingerabdruck: steht in GitHub. Öffne im Repo „Actions“ › „Android-App bauen“, den neuesten Lauf, ganz oben in der Zusammenfassung „SHA-1 für Google Cloud“. Den Wert (`AB:CD:…`) hier einfügen.
- „Erstellen“

**A7. Client fürs iPhone.** Nochmal „Client erstellen“:

- Anwendungstyp: **iOS**, Name: `Haushaltsbuch iPhone`
- Bundle-ID: `de.haushaltsbuch.app`
- Die anderen Felder leer lassen, „Erstellen“
- Die **Client-ID** notieren

**A8. Veröffentlichen (wichtig).** Links „Zielgruppe“ › „App veröffentlichen“ › bestätigen. Status muss danach **„In Produktion“** sein.

> Warum? Im Testmodus meldet Google alle nach 7 Tagen ab. „In Produktion“ ohne Überprüfung durch Google ist für bis zu 100 Personen erlaubt. Dafür zeigt Google beim ersten Anmelden den Hinweis „Google hat diese App nicht überprüft“. Dort auf „Erweitert“ und „Weiter zu Haushaltsbuch (unsicher)“ tippen. Die Überprüfung **nicht** beantragen, die ist für große öffentliche Apps gedacht und kostet Geld.

---

## B. Apple: App anlegen und GitHub das Hochladen erlauben

**B1. Team-ID.** Öffne <https://developer.apple.com/account>, unten bei „Mitgliedschaftsdetails“ steht die **Team-ID** (10 Zeichen, z. B. `A1B2C3D4E5`). Notieren.

**B2. App-ID anlegen.** Auf derselben Seite „Zertifikate, IDs und Profile“ › „Identifiers“ › „+“:

- „App IDs“ › „App“ › Weiter
- Beschreibung: `Haushaltsbuch`, Bundle ID: **Explicit** `de.haushaltsbuch.app`
- Keine Häkchen bei den Funktionen nötig, „Continue“ › „Register“

**B3. App in App Store Connect anlegen.** Öffne <https://appstoreconnect.apple.com> › „Apps“ › „+“ › „Neue App“:

- Plattform: iOS
- Name: z. B. `Haushaltsbuch Südharz` (der Name muss im ganzen App Store einmalig sein, „Haushaltsbuch“ allein ist vergeben; er erscheint nur in TestFlight)
- Primäre Sprache: Deutsch
- Bundle-ID: `de.haushaltsbuch.app` auswählen
- SKU: `haushaltsbuch`
- Benutzerzugriff: Uneingeschränkt, „Erstellen“

**B4. Schlüssel für GitHub.** In App Store Connect › „Benutzer und Zugriff“ › Reiter „Integrationen“ › „App Store Connect API“ › „Team-Schlüssel“ › „+“ (beim ersten Mal „Zugriff anfordern“ bestätigen):

- Name: `GitHub`, Zugriff: **Admin** (nötig, damit Apple die App für GitHub signiert)
- „Generieren“, dann **„API-Schlüssel laden“**. Die Datei `AuthKey_XXXXXXXXXX.p8` gibt es nur **ein einziges Mal**, gut aufheben.
- Die **Schlüssel-ID** (Spalte „Schlüssel-ID“) und oben die **Issuer-ID** notieren.

**B5. Den Mann als Tester einladen.** In App Store Connect › „Benutzer und Zugriff“ › „+“:

- Vorname, Nachname, E-Mail-Adresse seiner **Apple-ID**
- Rolle: **Kundensupport** (reicht für TestFlight), „Einladen“
- Er bekommt eine E-Mail von Apple und muss die Einladung annehmen.

Danach in App Store Connect › „Apps“ › „Haushaltsbuch Südharz“ › Reiter „TestFlight“ › links bei „Interne Tests“ auf „+“:

- Gruppenname: `Familie`, **„Automatische Verteilung aktivieren“** anhaken
- Den Mann als Tester hinzufügen. Dich selbst am besten auch, dann kannst du es vorher ausprobieren.

---

## C. Werte in GitHub eintragen

Öffne <https://github.com/nobbie2009/haushaltsbuch/settings/secrets/actions>.

**Reiter „Variables“** › „New repository variable“, je einmal:

- `HB_GOOGLE_WEB_CLIENT_ID` = Web-Client-ID aus A5
- `HB_GOOGLE_IOS_CLIENT_ID` = iOS-Client-ID aus A7
- `APPLE_TEAM_ID` = Team-ID aus B1

**Reiter „Secrets“** › „New repository secret“, je einmal:

- `APPSTORE_KEY_ID` = Schlüssel-ID aus B4
- `APPSTORE_ISSUER_ID` = Issuer-ID aus B4
- `APPSTORE_KEY_P8` = die `.p8`-Datei mit dem Editor öffnen und **alles** hineinkopieren, auch die Zeilen `-----BEGIN PRIVATE KEY-----` und `-----END PRIVATE KEY-----`

Die Client-IDs sind keine Geheimnisse, deshalb stehen sie bei „Variables“. Der Apple-Schlüssel ist geheim und gehört zu „Secrets“.

---

## D. Erste Versionen bauen

Sag Claude Bescheid, wenn A bis C fertig sind. Dann wird der Pull Request zusammengeführt. GitHub baut danach:

- die Android-App 1.1.0 als Update (die Nachbarin bekommt es wie gewohnt angeboten),
- die iPhone-App und schickt sie an TestFlight. Apple braucht danach 10 bis 30 Minuten, bis sie dort erscheint.

Klappt beim iPhone-Bau etwas nicht, steht die Fehlermeldung unter „Actions“ › „iPhone-App bauen“. Gib sie einfach an Claude weiter.

---

## E. Auf den Handys einrichten

**Nachbarin (Android), zuerst:**

1. Update auf 1.1.0 installieren.
2. Zahnrad oben rechts › „Gemeinsames Buch einrichten“ › **„Neues gemeinsames Buch anlegen“**.
3. Google-Konto wählen. Beim Hinweis „Google hat diese App nicht überprüft“ auf „Erweitert“ › „Weiter zu Haushaltsbuch“.
4. Beim Zugriff auf Google Drive **das Häkchen setzen** und „Weiter“.
5. Dann **„Einladen“** und die Google-Adresse ihres Mannes eintragen.

**Mann (iPhone), danach:**

1. App „TestFlight“ aus dem App Store laden, mit seiner Apple-ID anmelden.
2. In TestFlight bei „Haushaltsbuch“ auf „Installieren“.
3. In der App: Zahnrad › „Gemeinsames Buch einrichten“ › **„Einem gemeinsamen Buch beitreten“**.
4. Mit seinem Google-Konto anmelden, wie oben „Erweitert“ › „Weiter“ und das Drive-Häkchen setzen.

Ab dann gleichen beide Handys automatisch ab: kurz nach jeder Änderung, beim Öffnen der App und alle zwei Minuten, solange sie offen ist. „Jetzt abgleichen“ gibt es zusätzlich unter „Gemeinsames Buch verwalten“.

## Gut zu wissen

- **Gleichzeitig eintragen** geht. Jeder Kassenzettel wird einzeln abgeglichen. Nur wenn beide *denselben* Eintrag ändern, gewinnt die Fassung, die zuerst in Drive war.
- **Ohne Internet** arbeitet die App normal weiter und gleicht ab, sobald sie wieder online ist.
- **TestFlight-Versionen laufen nach 90 Tagen ab.** GitHub baut deshalb jeden Monat automatisch eine neue. Der Mann muss nichts tun, solange in TestFlight „Automatische Updates“ an ist.
- **Datei in Drive nicht löschen oder umbenennen.** Sie heißt „Haushaltsbuch (gemeinsam).json“. Löschen beendet den Abgleich, die Daten auf den Handys bleiben aber erhalten.
- Die Sicherung unter „Datensicherung“ funktioniert weiterhin unabhängig davon.

© Werkbank Südharz · www.werkbank-suedharz.de
