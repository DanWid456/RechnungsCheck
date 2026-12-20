import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rechnungs_check/app.dart';
import 'package:rechnungs_check/screens/verification_result_screen.dart';
import 'package:rechnungs_check/services/bank_directory_service.dart';
import 'package:rechnungs_check/state/app_controller.dart';

import 'test_qr_samples.dart';

void main() {
  testWidgets(
      'Reopen history entry to confirm later, compact IBAN bank card, IBAN alarm, per-item delete, and smaller font toggle',
      (WidgetTester tester) async {
    final bankDirectory = BankDirectoryService();
    final controller = AppController(
      enablePersistence: false,
      bankDirectory: bankDirectory,
    );
    await controller.initialize();

    await tester.pumpWidget(RechnungsCheckApp(controller: controller));
    await tester.pumpAndSettle();

    // Startseite: aufgeräumt ohne Demo-Button, ohne Erklärungssatz, ohne Empfänger-Zählerkarte
    expect(find.text('Rechnungs-Check'), findsOneWidget);
    expect(find.text('QR-Rechnung scannen'), findsOneWidget);
    expect(find.text('Beispiel-Rechnung testen'), findsNothing);
    expect(find.textContaining('Sehen Sie sofort'), findsNothing);
    expect(find.textContaining('geprüfte Empfänger'), findsNothing);

    // 1. Scan simulieren (Swisscom), aber noch NICHT bestätigen -> erscheint unter «Letzte Prüfungen» als «Offen»
    final scan1 = await controller.inspectQrPayload(
      TestQrSamples.samples[0].payload,
    );
    expect(scan1.result, isNotNull);
    await tester.pumpAndSettle();

    final homeScrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Antippen zum Prüfen & Bestätigen'),
      300,
      scrollable: homeScrollable,
    );
    await tester.drag(homeScrollable, const Offset(0, -150));
    await tester.pumpAndSettle();
    expect(find.text('Swisscom (Schweiz) AG'), findsOneWidget);
    expect(find.text('Offen'), findsOneWidget);
    expect(find.text('Antippen zum Prüfen & Bestätigen'), findsOneWidget);

    // Verlaufseintrag ANKLICKEN -> öffnet die kompakte Prüfansicht erneut, ohne Duplikat im Verlauf!
    await tester.tap(find.text('Antippen zum Prüfen & Bestätigen'));
    await tester.pumpAndSettle();

    expect(find.text('Prüfergebnis'), findsOneWidget);
    // Keine alte ZEFIX-/Adress-Suche mehr vorhanden
    expect(find.textContaining('Online-Gegenprüfung'), findsNothing);
    // Bank-Info aus dem Offline-Verzeichnis ist sichtbar!
    expect(find.textContaining('KONTONUMMER (IBAN) & EMPFÄNGERBANK'), findsOneWidget);

    // Prüfen und Bestätigen: Gelbe Checkliste ohne Pflicht-Häkchen, direkt grüner Bestätigen-Button
    final resultScrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    final confirmBtn = find.text('Rechnung bestätigen');
    await tester.scrollUntilVisible(
      confirmBtn,
      300,
      scrollable: resultScrollable,
    );
    await tester.ensureVisible(confirmBtn);
    await tester.pumpAndSettle();
    expect(find.text('Prüfen und Bestätigen'), findsOneWidget);
    expect(find.text('Name Empfänger ist korrekt?'), findsOneWidget);
    expect(find.text('Bankangaben sind plausibel?'), findsOneWidget);
    expect(find.text('Betrag ist korrekt (oder plausibel)?'), findsOneWidget);
    expect(find.byType(Checkbox), findsNothing);
    await tester.tap(confirmBtn);
    await tester.pumpAndSettle();

    // Zurück auf der Startseite: Empfänger im Adressbuch, Status im Verlauf ist nun «Bestätigt», KEIN Duplikat!
    expect(find.text('Rechnungs-Check'), findsOneWidget);
    expect(controller.recipients.length, 1);
    expect(controller.recipients.first.name, 'Swisscom (Schweiz) AG');
    expect(controller.history.length, 1);
    expect(find.text('Bestätigt'), findsOneWidget);

    // 2. Zweiter Scan mit geänderter IBAN -> Betrugs-Alarm!
    final scan2 = await controller.inspectQrPayload(
      TestQrSamples.samples[1].payload,
    );
    expect(scan2.result, isNotNull);

    final navigator = Navigator.of(
      tester.element(find.text('Rechnungs-Check')),
    );
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => VerificationResultScreen(
          controller: controller,
          result: scan2.result!,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('ACHTUNG! KONTONUMMER GEÄNDERT!'), findsOneWidget);

    navigator.pop();
    await tester.pumpAndSettle();

    // 3. Einzelnes Löschen im Verlauf testen + «Kleinere Schrift» testen
    expect(controller.history.length, 2);
    final homeScrollable2 = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.byTooltip('Eintrag löschen').first,
      300,
      scrollable: homeScrollable2,
    );
    await tester.tap(find.byTooltip('Eintrag löschen').first);
    await tester.pumpAndSettle();
    expect(controller.history.length, 1);

    // Hilfe-Tab öffnen und «Kleinere Schrift» prüfen
    await tester.tap(find.text('Hilfe'));
    await tester.pumpAndSettle();
    expect(find.text('Kleinere Schrift'), findsOneWidget);
    expect(find.text('Sehr grosse Schrift'), findsNothing);
    expect(controller.compactText, isFalse);
    await tester.tap(find.text('Kleinere Schrift'));
    await tester.pumpAndSettle();
    expect(controller.compactText, isTrue);
    expect(controller.textScaleFactor, lessThan(1.0));
  });
}
