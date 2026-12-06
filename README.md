# Diabetes-Tagebuch (Diabetiker-App)

Flutter-App für Android und iOS. Ziel: der schnellste und freundlichste
Diabetes-Begleiter. Grundlage ist die Marktanalyse im Projekt.

## Grundprinzipien

- **Daten nur auf dem Gerät.** Keine Accounts, kein Server, keine Werbung.
  Daten verlassen das Gerät nur, wenn der Nutzer selbst teilt (PDF, CSV,
  Sicherung). Zusätzlich greifen die System-Sicherungen von Android
  (Auto Backup) und iOS (iCloud-Backup).
- **Bezahlung nur über die Stores.** Monatsabo, Jahresabo oder einmaliger
  Lifetime-Kauf über Google Play bzw. den App Store (`in_app_purchase`).
- **Kein Medizinprodukt.** Keine Dosisempfehlungen, kein Bolusrechner.
- **Schnelle Eingabe.** Ein Eintrag in wenigen Sekunden; zuletzt genutzte
  Werte lassen sich mit einem Tipp erneut speichern; tägliche Tabletten oder
  Basal-Insulin werden als Routine mit einem Tipp bestätigt.
- **Dezente Gamification.** Nachsichtige Serie (ein Schontag wird überbrückt),
  positiver Wochenrückblick, komplett abschaltbar.

## Funktionen (MVP)

| Bereich | Kostenlos | Pro |
| --- | --- | --- |
| Blutzucker, Insulin, KH, Medikamente, Notizen erfassen | ✓ | ✓ |
| Routinen (Ein-Tipp-Bestätigung) | bis 2 | unbegrenzt |
| Verlauf mit Kurve (14 Tage) | ✓ | ✓ |
| Statistik: Zeit im Zielbereich, Mittelwert, GMI | 7 und 14 Tage | zusätzlich 30 und 90 Tage |
| Arztbericht als PDF | – | ✓ |
| CSV-Export und JSON-Sicherung | ✓ | ✓ |
| mg/dl oder mmol/l, eigener Zielbereich | ✓ | ✓ |
| Blutzuckermessgerät per Bluetooth (z. B. Accu-Chek) | ✓ | ✓ |

## Aufbau

```
lib/
  domain/     Modelle und reine Rechenlogik (Statistik, Serie, Einheiten)
  data/       SQLite (sqflite), Einstellungen, Sicherung/CSV
  purchase/   Store-Käufe (Abo + Lifetime)
  state/      DiaryController (ChangeNotifier, provider)
  report/     PDF-Arztbericht
  ui/         Bildschirme: Heute, Verlauf, Statistik, Mehr, Paywall, Routinen
```

## Entwicklung

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

## Blutzuckermessgerät (Bluetooth)

Werte werden über das standardisierte Bluetooth **Glucose Profile** (Service
`0x1808`) übernommen, das u. a. Accu-Chek Guide/Instant, Contour Next One und
OneTouch Verio Reflect unterstützen. Ablauf: koppeln (PIN am Messgerät),
gespeicherte Werte über den Record Access Control Point (`0x2A52`) abrufen,
Kontrolllösungs-Messungen verwerfen, Duplikate über einen Quellschlüssel
(`meter:<gerät>:<sequenz>:<zeit>`) vermeiden. Beim nächsten Abruf werden nur
neue Werte angefragt. CGM-Sensoren (Libre, Dexcom) nutzen proprietäre
Verfahren und sind nicht enthalten.

Bibliothek: [`universal_ble`](https://pub.dev/packages/universal_ble)
(BSD-3-Clause).

## Store-Einrichtung

Diese Produkt-IDs in der Google Play Console und in App Store Connect anlegen:

| ID | Art |
| --- | --- |
| `pro_monthly` | Auto-renewable Abo, 1 Monat |
| `pro_yearly` | Auto-renewable Abo, 1 Jahr |
| `pro_lifetime` | Einmalkauf (non-consumable) |

iOS: In Xcode die Capability „In-App Purchase“ aktivieren.
Die Paket-ID `de.diabetikerapp.diabetiker_app` ist ein Platzhalter und sollte
vor der ersten Veröffentlichung final festgelegt werden.

## Bekannte Grenzen

- Ohne eigenen Server werden Käufe nicht serverseitig geprüft. Die
  Freischaltung wird aus den vom Store gemeldeten Käufen abgeleitet und lokal
  zwischengespeichert. Abgelaufene Abos werden dadurch noch nicht zuverlässig
  erkannt (offener Punkt, siehe unten).
- Import einer Sicherung ist vorbereitet (`Backup.decode`), aber noch ohne
  Oberfläche.

## Nächste Schritte

1. Abo-Ablauf erkennen (Android: `queryPastPurchases`, iOS: StoreKit 2
   Transaktionen), lokal ohne Server.
2. Sensordaten (Libre, Dexcom) über Health Connect / Apple Health importieren.
3. Erinnerungen für Routinen als lokale Benachrichtigungen.
4. Sicherung wieder einspielen (Dateiauswahl).
5. KI-Fotoschätzung der Kohlenhydrate (auf dem Gerät, um das
   Datenschutzversprechen zu halten).

## Auf dem Android-Handy testen

Bei jedem Push auf `main` baut GitHub Actions eine Test-APK und stellt sie
unter [Releases → Test-Build](../../releases/tag/test-build) bereit.

1. Den Link auf dem Handy öffnen und `diabetes-tagebuch.apk` herunterladen.
2. Datei öffnen und dem Browser bzw. Dateimanager erlauben, Apps zu
   installieren („Unbekannte Apps installieren“).
3. Installieren. Updates einfach erneut herunterladen und drüber installieren.

Pro-Käufe funktionieren in dieser Test-APK nicht, weil sie nicht über
Google Play installiert ist. Dafür später einen internen Test-Track in der
Play Console nutzen.
