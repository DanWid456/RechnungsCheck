import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rechnungs_check/app.dart';
import 'package:rechnungs_check/models/verification_result.dart';
import 'package:rechnungs_check/screens/verification_result_screen.dart';
import 'package:rechnungs_check/services/bank_directory_service.dart';
import 'package:rechnungs_check/state/app_controller.dart';

import 'test_qr_samples.dart';

void main() {
  testWidgets(
      '4th tab Erfasst, duplicate detection (red exact / yellow <=25d / none >25d / reset on delete), simplified known-recipient checklist, IBAN alarm, and smaller font toggle',
      (WidgetTester tester) async {
    final bankDirectory = BankDirectoryService();
    final controller = AppController(
      enablePersistence: false,
      bankDirectory: bankDirectory,
    );
    await controller.initialize();

    await tester.pumpWidget(RechnungsCheckApp(controller: controller));
    await tester.pumpAndSettle();

    // Startseite: aufgeräumt, 4 Tabs inkl. «Erfasst», keine «Letzte Prüfungen» mehr auf Home
    expect(find.text('Rechnungs-Check'), findsOneWidget);
    expect(find.text('QR-Rechnung scannen'), findsOneWidget);
    expect(find.text('Letzte Prüfungen'), findsNothing);
    expect(find.text('Erfasst'), findsOneWidget);
    expect(find.text('Adressbuch'), findsOneWidget);
    expect(find.text('Hilfe'), findsOneWidget);

    // 1. Scan simulieren (CSS mit QRR-Referenz), noch NICHT bestätigen -> erscheint unter Tab «Erfasst» als «Offen»
    final day0 = DateTime(2026, 6, 1, 10, 0);
    final qrrPayload = TestQrSamples.samples[4].payload;
    final scan1 = await controller.inspectQrPayload(qrrPayload, now: day0);
    expect(scan1.result, isNotNull);
    expect(scan1.result!.duplicateBill, isNull);
    await tester.pumpAndSettle();

    // Zum 4. Tab «Erfasst» wechseln
    await tester.tap(find.text('Erfasst'));
    await tester.pumpAndSettle();
    expect(find.text('CSS Kranken-Versicherung AG'), findsOneWidget);
    expect(find.text('Offen'), findsOneWidget);
    expect(find.text('Antippen zum Prüfen & Bestätigen'), findsOneWidget);

    // Eintrag antippen -> Prüfergebnis öffnet sich, neuer Empfänger mit 3 Checklistenpunkten
    await tester.tap(find.text('Antippen zum Prüfen & Bestätigen'));
    await tester.pumpAndSettle();
    expect(find.text('Prüfergebnis'), findsOneWidget);
    expect(find.textContaining('KONTONUMMER (IBAN) & EMPFÄNGERBANK'), findsOneWidget);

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
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Zurück in «Erfasst»: Eintrag ist jetzt «Bestätigt», kein Duplikat angelegt
    expect(controller.recipients.length, 1);
    expect(controller.history.length, 1);
    expect(controller.history.first.isConfirmed, isTrue);
    expect(find.text('Bestätigt'), findsOneWidget);

    // 2. EXAKT dieselbe Rechnung (mit gleicher QRR-Referenz) erneut scannen (sogar > 25 Tage später!)
    // -> Rot/Hellrot Warnung, «Kurz-Kontrolle» entfällt, «Zurück»-Button erscheint, kein zweiter Eintrag in «Erfasst»!
    final scanExactDup = await controller.inspectQrPayload(
      qrrPayload,
      now: day0.add(const Duration(days: 40)),
    );
    expect(scanExactDup.result, isNotNull);
    expect(scanExactDup.result!.status, VerificationStatus.verifiedMatch);
    expect(scanExactDup.result!.isExactDuplicate, isTrue);
    expect(controller.history.length, 1);

    final navigator = Navigator.of(
      tester.element(find.text('Adressbuch')),
    );
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => VerificationResultScreen(
          controller: controller,
          result: scanExactDup.result!,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bekannter & geprüfter Empfänger'), findsOneWidget);
    expect(
      find.text('Achtung, diese Rechnung wurde bereits erfasst'),
      findsOneWidget,
    );
    expect(find.textContaining('Kurz-Kontrolle'), findsNothing);
    expect(find.text('Rechnung bestätigen'), findsNothing);

    final dupScrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Zurück'),
      300,
      scrollable: dupScrollable,
    );
    await tester.ensureVisible(find.text('Zurück'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zurück'));
    await tester.pumpAndSettle();

    // 3. Eintrag in «Erfasst» LÖSCHEN -> gilt wie noch nie da gewesen!
    await tester.tap(find.byTooltip('Eintrag löschen').first);
    await tester.pumpAndSettle();
    expect(controller.history, isEmpty);

    // Dieselbe Rechnung jetzt nochmals scannen -> KEINE Doppelwarnung!
    // Und da Empfänger im Adressbuch bekannt ist, entfällt «Name Empfänger ist korrekt?»!
    final scanAfterDelete = await controller.inspectQrPayload(qrrPayload);
    expect(scanAfterDelete.result, isNotNull);
    expect(scanAfterDelete.result!.status, VerificationStatus.verifiedMatch);
    expect(scanAfterDelete.result!.duplicateBill, isNull);

    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => VerificationResultScreen(
          controller: controller,
          result: scanAfterDelete.result!,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final knownScrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Rechnung bestätigen'),
      300,
      scrollable: knownScrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('Betrag ist korrekt (oder plausibel)?'), findsOneWidget);
    expect(find.text('Name Empfänger ist korrekt?'), findsNothing);

    navigator.pop();
    await tester.pumpAndSettle();

    // 4. Rechnung OHNE Referenznummer (Swisscom Sample 0): 25-Tage-Regel prüfen!
    final noRefPayload = TestQrSamples.samples[0].payload;
    final sNoRef1 = await controller.inspectQrPayload(noRefPayload, now: day0);
    await controller.saveVerifiedRecipient(
      sNoRef1.result!.scannedData,
      historyEntryId: sNoRef1.result!.historyEntryId,
      confirmedAt: day0,
    );

    // 10 Tage später (<= 25 Tage) -> GELBE Warnung (possibleRecentDuplicate)
    final sNoRefDay10 = await controller.inspectQrPayload(
      noRefPayload,
      now: day0.add(const Duration(days: 10)),
    );
    expect(sNoRefDay10.result!.isPossibleRecentDuplicate, isTrue);
    expect(sNoRefDay10.result!.isExactDuplicate, isFalse);

    // 26 Tage später (> 25 Tage) -> KEINE Warnung
    final sNoRefDay26 = await controller.inspectQrPayload(
      noRefPayload,
      now: day0.add(const Duration(days: 26)),
    );
    expect(sNoRefDay26.result!.duplicateBill, isNull);

    // 5. Geänderte IBAN für bekannten Empfänger (Swisscom Sample 1) -> Betrugs-Alarm!
    final scanAlarm = await controller.inspectQrPayload(
      TestQrSamples.samples[1].payload,
    );
    expect(scanAlarm.result!.status, VerificationStatus.ibanMismatchAlarm);

    // 6. Hilfe-Tab öffnen und «Kleinere Schrift» prüfen
    await tester.tap(find.text('Hilfe'));
    await tester.pumpAndSettle();
    expect(find.text('Kleinere Schrift'), findsOneWidget);
    expect(controller.compactText, isFalse);
    await tester.tap(find.text('Kleinere Schrift'));
    await tester.pumpAndSettle();
    expect(controller.compactText, isTrue);
    expect(controller.textScaleFactor, lessThan(1.0));
  });
}
