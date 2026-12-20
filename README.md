# Rechnungs-Check: Sicher bezahlen ohne E-Banking

Schützen Sie sich zuverlässig vor gefälschten Rechnungen und manipulierten QR-Codes – ganz ohne Online-Banking oder komplizierte Einstellungen.

## Funktionen
- **QR-Rechnung scannen:** Erkennt Schweizer QR-Rechnungen (`SPC 0200`, CH/LI) sowie europäische GiroCodes (SEPA / `BCD`) und zeigt Empfänger, Adresse, IBAN und Betrag sofort in grosser, gut lesbarer Schrift.
- **Offline-IBAN- & Bank-Prüfung:** Prüft ISO-13616-Mod-97-Prüfziffer, erkennt QR-IBANs, ordnet bekannte Schweizer Banken offline zu und warnt bei ausländischen Konten trotz Schweizer Adresse.
- **Optionale Online-Gegenprüfung:** Auf ausdrücklichen Knopfdruck prüft die App öffentlich, ob Adresse (`geo.admin.ch`) und Firma (`ZEFIX`) in der Schweiz existieren – **IBAN, Betrag und Referenz werden niemals übertragen**.
- **Sichtprüfung & persönliches Adressbuch:** Alle geprüften Empfänger bleiben 100 % lokal auf dem Smartphone gespeichert.
- **Automatische Warnung bei Abweichungen:** Ändert sich bei einer bekannten Firma die Kontonummer (IBAN), schlägt die App sofort Alarm. Auch bei bekannten Empfängern bleibt die bewusste Kontrolle erhalten.
- **Seniorenfreundlich:** Hoher Kontrast, grosse Schrift (mit Umschalter *Sehr grosse Schrift*), klare Schritt-für-Schritt-Führung und integrierte Beispiel-Rechnungen zum Üben.

## Entwicklung (Flutter – Android & iOS)
```bash
flutter pub get
flutter analyze
flutter test
flutter run
```
