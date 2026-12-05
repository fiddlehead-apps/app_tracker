# App Store Connect – Sola Tracker / Sola Tracker

Texte zum Einfügen in App Store Connect. Zeichenlimits sind geprüft (Name/Untertitel 30, Werbetext 170, Keywords 100 Bytes, Beschreibung 4000).

## Allgemein

| Feld             | Wert                                                                 |
| ---------------- | -------------------------------------------------------------------- |
| Bundle-ID        | `eu.fiddlehead.sola.tracker`                                         |
| SKU              | `eu.fiddlehead.sola.tracker`                                         |
| Plattformen      | iPhone, iPad (das Projekt erlaubt iPad, siehe Hinweise), Apple Watch |
| Primärsprache    | Deutsch (weitere: Englisch)                                          |
| Kategorie        | Gesundheit und Fitness (Health & Fitness)                            |
| Zweite Kategorie | Produktivität (Productivity)                                         |
| Preis            | Kostenlos                                                            |
| Copyright        | 2026 Christoph Schneider                                             |
| Support-URL      | https://fiddlehead.eu/sola-tracker/support/                          |
| Marketing-URL    | https://fiddlehead.eu/sola-tracker/                                  |
| Datenschutz-URL  | https://fiddlehead.eu/sola-tracker/privacy/                          |
| Verschlüsselung  | Im Info.plist erledigt (`ITSAppUsesNonExemptEncryption = NO`)        |

## App-Datenschutz

Datenschutzangaben: „Daten werden nicht erfasst“ („Data Not Collected“). Die App schickt nichts an eigene Server; iCloud-Sync (nur wenn eingeschaltet) läuft über die private iCloud-Datenbank der Nutzerin bzw. des Nutzers, darauf hast du keinen Zugriff – das zählt bei Apple nicht als Datenerfassung durch dich.

## Altersfreigabe

Fast alle Fragen „Nein/Keine“. Einzige Grauzone: Es gibt Vorlagen „Alkohol“ und „Medikamente“ zum Mitzählen. Apple fragt nach „Alkohol, Tabak oder Drogen (Konsum oder Bezüge)“. Antwortest du „Selten/leicht“, wird die App 13+ statt 4+. Ein reiner Zähler ohne Bewerbung von Alkohol wird meist mit „Keine“ beantwortet – deine Entscheidung.

## Texte, Screenshots, Prüfungshinweise

Die Texte liegen als einzelne Dateien im fastlane-Format, eine Datei pro Feld und Sprache. Sie sind die einzige Quelle: hier ändern, dann hochladen.

| Was | Datei |
| --- | --- |
| Name (30 Zeichen) | `metadata/<sprache>/name.txt` |
| Untertitel (30) | `metadata/<sprache>/subtitle.txt` |
| Werbetext (170) | `metadata/<sprache>/promotional_text.txt` |
| Keywords (100 Bytes) | `metadata/<sprache>/keywords.txt` |
| Beschreibung (4000) | `metadata/<sprache>/description.txt` |
| Support-, Marketing-, Datenschutz-URL | `metadata/<sprache>/support_url.txt`, `marketing_url.txt`, `privacy_url.txt` |
| Neu in dieser Version (ab 1.1) | `metadata/<sprache>/release_notes.txt` (anlegen) |
| Copyright, Kategorien, Rechte an Inhalten | `metadata/copyright.txt`, `primary_category.txt`, `secondary_category.txt`, `content_rights.txt` |
| Hinweise für die Prüfung | `metadata/review_information/notes.txt` |
| Kontakt für die Prüfung | `metadata/review_information/first_name.txt`, `last_name.txt`, `email_address.txt`; die Telefonnummer steht bewusst nicht im Repo (öffentlich), sondern in `ASC_REVIEW_PHONE` (siehe unten) |

`<sprache>` ist `de-DE` (Primärsprache) oder `en-US`. Keine Anmeldung nötig (`review_information/demo_required.txt`).

Screenshots: `screenshots/<sprache>/`, je Gerät in der Reihenfolge der Dateinamen. Größen: iPhone 6,9" (1320 × 2868), iPad 13" (2064 × 2752), Apple Watch Ultra (422 × 514). Entstanden im Simulator mit Demodaten: Debug-Build mit dem Startargument `-demoData YES` (siehe `DemoData.swift`; im Release-Build nicht enthalten). Alle Namen und Bilder sind erfunden.

### Hochladen mit fastlane

Einmalig:

1. `brew install fastlane`
2. In App Store Connect unter Benutzer und Zugriff → Integrationen → App Store Connect API einen Schlüssel mit der Rolle „App Manager“ anlegen. Die `.p8`-Datei nach `~/.appstoreconnect/` legen, **nie ins Repo** (es ist öffentlich; `*.p8` steht in `.gitignore`).
3. In `~/.zshrc`: `export ASC_KEY_ID=…`, `export ASC_ISSUER_ID=…` und `export ASC_REVIEW_PHONE="+49 …"` (Telefonnummer für die App-Prüfung; siehe `fastlane/Fastfile`).

Dann im Repo:

```bash
fastlane check                        # Zeichenlimits, Screenshot-Größen, kein Alphakanal (offline)
fastlane status                       # Versionen, Zustand, zugewiesener Build, letzte Uploads
fastlane metadata                     # Texte und Screenshots für die Version aus dem Xcode-Projekt
fastlane metadata screenshots:false   # nur Texte
fastlane build                        # ./build.sh --testflight: Archiv mit iCloud, Upload, Buildnummer = Datum und Uhrzeit
fastlane select_build build:<nummer>  # Build der Version zuweisen (wartet auf die Verarbeitung)
```

`metadata` lädt keinen Build hoch, und nichts davon reicht zur Prüfung ein. Die Fastfile ist in allen Sola-Apps dieselbe; nur die Einstellungen oben unterscheiden sich. Vorhandene Screenshots der Version werden ersetzt. Nicht über die API: App-Datenschutz („Daten werden nicht erfasst“) und EU-Händlerstatus – die bleiben in App Store Connect.

## Vor dem Einreichen

Erledigt:

- [x] Postanschrift in der Datenschutzerklärung auf fiddlehead.eu.
- [x] CloudKit-Schema auf Production deployt (Container `iCloud.eu.fiddlehead.sola.tracker`).
- [x] In TestFlight getestet (Build 1.0 (202611281632)).
- [x] Release-Build **1.0 (202611291355)** hochgeladen, gebaut aus `main` (Commit `389a376`). Gleicher Stand wie der TestFlight-Build, nur der deutsche Face-ID-Text sagt jetzt „ausgeblendeten Tracker“.
- [x] iPhone, iPad und Apple Watch (`TARGETED_DEVICE_FAMILY = 1,2`); fiddlehead.eu nennt alle drei.

In App Store Connect, Version 1.0:

1. **Business:** EU-Händlerstatus (DSA) angeben, sonst erscheint die App in der EU nicht.
2. **App-Informationen:** Name, Untertitel, Kategorien, Datenschutz-URL (siehe oben), für Deutsch und Englisch.
3. **App-Datenschutz:** „Daten werden nicht erfasst“.
4. **Altersfreigabe:** Fragebogen ausfüllen (siehe „Altersfreigabe“ oben).
5. **Preise und Verfügbarkeit:** kostenlos, alle Länder.
6. **Version 1.0**, je Sprache: Texte und Screenshots aus `metadata/` und `screenshots/` (oder `fastlane metadata`, siehe oben).
7. **Build:** 1.0 (202611291355) auswählen, sobald die Verarbeitung fertig ist. Exportvorschriften sind über `ITSAppUsesNonExemptEncryption = NO` erledigt.
8. **App-Prüfung:** Hinweise aus `metadata/review_information/notes.txt` einfügen, Kontakt angeben, keine Anmeldung.
9. **Veröffentlichung:** manuell oder automatisch nach der Freigabe wählen, dann „Zur Prüfung einreichen“.

Nach der Freigabe:

- App-Store-Link auf fiddlehead.eu eintragen (`appstore:` in `_data/apps.yml`, Eintrag `sola-tracker`).
- Release taggen: `git tag v1.0 389a376 && git push origin v1.0`.
