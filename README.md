# Haushaltsbuch

Eine einfache App für Android und iPhone, die ein Haushaltsbuch aus Papier ersetzt. Die Daten liegen auf dem Handy. Wer das Buch zu zweit führen möchte, kann es über eine gemeinsame Datei in Google Drive abgleichen. Einen eigenen Server gibt es nicht.

## Was die App kann

- **Kassenzettel erfassen**: Datum, Geschäft, Betrag, Kategorie und wofür. Einnahmen (Gehalt, Rente, Erstattung, Sonstiges) lassen sich ebenfalls eintragen.
- **Übersicht pro Monat**: Durch Wischen oder mit den Pfeilen blättern. Lange auf einen Eintrag drücken, um ihn zu ändern oder zu löschen.
- **Kategorien** mit Symbol, Farbe und einem weichen Monatsbudget, das nur anzeigt und nichts sperrt.
- **Statistik**: Monat und Jahr mit Vergleich zum Vormonat und Vorjahr, Balken pro Monat und ein Kuchendiagramm nach Kategorien.
- **Auslagen**: Geld, das man für andere ausgelegt hat. „Erledigt“ speichert Datum und Uhrzeit, erledigte Posten lassen sich entfernen.
- **Gemeinsam teilen**: Für Urlaube oder Ausflüge mit Freunden. Personen werden einmal mit ihrem Haushalt gespeichert. Pro Ausgabe wählt man, wer bezahlt hat und wer dabei war. Die App rechnet nach Köpfen aus, welcher Haushalt wem wie viel zahlt, und übernimmt das in die Auslagen.
- **Gemeinsames Buch**: Zwei Handys (auch Android und iPhone gemischt) führen dasselbe Buch. Die Daten liegen als Datei im Google Drive von einem der beiden und werden automatisch abgeglichen, auch wenn beide gleichzeitig etwas eintragen.
- **Einstellungen** (Zahnrad oben rechts): Hell, dunkel oder wie das System, sechs Farbschemata, installierte und verfügbare Version, Update und Datensicherung.

## Installieren

**Android:**

1. Auf dem Handy die neueste `haushaltsbuch.apk` unter [Releases](../../releases/latest) herunterladen.
2. Die Datei öffnen. Android fragt beim ersten Mal, ob der Browser Apps installieren darf. Das einmal erlauben.
3. „Installieren“ tippen.

**iPhone:** Die App kommt über Apples App „TestFlight“. Wer eingeladen ist, installiert TestFlight aus dem App Store, nimmt die Einladung an und tippt bei „Haushaltsbuch“ auf „Installieren“. Updates kommen dort automatisch.

## Updates

Die App schaut beim Start nach einer neuen Version und bietet sie an. In den Einstellungen gibt es dazu „Nach Updates suchen“. Die neue APK wird im Browser geladen, danach öffnen und „Installieren“ tippen. Die Daten bleiben erhalten.

## Datensicherung

In den Einstellungen „Sicherung speichern“ antippen und die Datei zum Beispiel in Google Drive oder per E-Mail ablegen. Mit „Sicherung laden“ holt man sie zurück, etwa auf ein neues Handy.

## Für Entwickler

Flutter-App (`lib/`), Tests in `test/`.

```bash
flutter pub get
flutter test
flutter build apk --release
```

### Neue Version veröffentlichen

1. `version:` in `pubspec.yaml` erhöhen, z. B. auf `1.0.1+2`.
2. Die Änderung nach `main` bringen (Pull Request zusammenführen).
3. GitHub Actions baut die APK, signiert sie und legt sie als Release `v1.0.1` ab, sobald es diese Version noch nicht gibt. Die App findet sie dann von selbst.

Ein Tag `v…` von Hand zu pushen geht weiterhin.

### iPhone-Version und gemeinsames Buch

Die einmalige Einrichtung bei Google und Apple steht in [docs/einrichtung-iphone-und-abgleich.md](docs/einrichtung-iphone-und-abgleich.md). GitHub Actions baut die iPhone-App auf einem Mac (`.github/workflows/ios.yml`) und lädt sie zu TestFlight hoch: bei jeder Änderung auf `main`, von Hand und einmal im Monat, weil TestFlight-Versionen nach 90 Tagen ablaufen.

Der Abgleich (`lib/sync/`) holt die gemeinsame Datei, führt sie je Datensatz mit dem eigenen Stand und dem Stand des letzten Abgleichs zusammen und lädt das Ergebnis wieder hoch. Farbschema und Hell/Dunkel bleiben je Handy.

| Variable (Actions › Variables) | Inhalt |
| --- | --- |
| `HB_GOOGLE_WEB_CLIENT_ID` | OAuth-Client „Webanwendung“ (für Android) |
| `HB_GOOGLE_IOS_CLIENT_ID` | OAuth-Client „iOS“ |
| `APPLE_TEAM_ID` | Team-ID des Apple-Developer-Kontos |

| Secret | Inhalt |
| --- | --- |
| `APPSTORE_KEY_ID` | Schlüssel-ID des App-Store-Connect-API-Schlüssels |
| `APPSTORE_ISSUER_ID` | Issuer-ID |
| `APPSTORE_KEY_P8` | Inhalt der `.p8`-Datei |

### Signaturschlüssel

Alle Versionen müssen mit demselben Schlüssel signiert sein, sonst lässt Android kein Update zu. Der Schlüssel liegt **nicht** im Repo, sondern als Secrets in den GitHub-Einstellungen (Settings › Secrets and variables › Actions):

| Secret | Inhalt |
| --- | --- |
| `HB_KEYSTORE_BASE64` | Keystore-Datei als Base64 |
| `HB_KEYSTORE_PASSWORD` | Passwort des Keystores |
| `HB_KEY_ALIAS` | `haushaltsbuch` |
| `HB_KEY_PASSWORD` | Passwort des Schlüssels |

Ohne diese Secrets baut GitHub nur eine Test-APK. Ein Release bricht dann bewusst ab. Lokal liest der Build die Werte aus `android/key.properties`, die von Git ignoriert wird.

---

© 2026 Werkbank Südharz · [www.werkbank-suedharz.de](https://www.werkbank-suedharz.de)
