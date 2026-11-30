# Haushaltsbuch

Eine einfache Android-App, die ein Haushaltsbuch aus Papier ersetzt. Alle Daten bleiben auf dem Handy, es gibt kein Konto und keinen Server.

## Was die App kann

- **Kassenzettel erfassen**: Datum, Geschäft, Betrag, Kategorie und wofür. Einnahmen (Gehalt, Rente, Erstattung, Sonstiges) lassen sich ebenfalls eintragen.
- **Übersicht pro Monat**: Durch Wischen oder mit den Pfeilen blättern. Lange auf einen Eintrag drücken, um ihn zu ändern oder zu löschen.
- **Kategorien** mit Symbol, Farbe und einem weichen Monatsbudget, das nur anzeigt und nichts sperrt.
- **Statistik**: Monat und Jahr mit Vergleich zum Vormonat und Vorjahr, Balken pro Monat und ein Kuchendiagramm nach Kategorien.
- **Auslagen**: Geld, das man für andere ausgelegt hat. „Erledigt“ speichert Datum und Uhrzeit, erledigte Posten lassen sich entfernen.
- **Gemeinsam teilen**: Für Urlaube oder Ausflüge mit Freunden. Personen werden einmal mit ihrem Haushalt gespeichert. Pro Ausgabe wählt man, wer bezahlt hat und wer dabei war. Die App rechnet nach Köpfen aus, welcher Haushalt wem wie viel zahlt, und übernimmt das in die Auslagen.
- **Einstellungen** (Zahnrad oben rechts): Hell, dunkel oder wie das System, sechs Farbschemata, installierte und verfügbare Version, Update und Datensicherung.

## Installieren

1. Auf dem Handy die neueste `haushaltsbuch.apk` unter [Releases](../../releases/latest) herunterladen.
2. Die Datei öffnen. Android fragt beim ersten Mal, ob der Browser Apps installieren darf. Das einmal erlauben.
3. „Installieren“ tippen.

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
