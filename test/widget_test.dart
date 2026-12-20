import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rechnungs_check/app.dart';
import 'package:rechnungs_check/screens/verification_result_screen.dart';
import 'package:rechnungs_check/state/app_controller.dart';

import 'test_qr_samples.dart';

void main() {
  testWidgets(
      'Streamlined HomeScreen, per-item history delete, auto-save on confirm, IBAN alarm, and smaller font toggle',
      (WidgetTester tester) async {
    final controller = AppController(enablePersistence: false);
    await controller.initialize();

    await tester.pumpWidget(RechnungsCheckApp(controller: controller));
    await tester.pumpAndSettle();

    // Startseite: aufgeräumt ohne Demo-Button, ohne Erklärungssatz, ohne Empfänger-Zählerkarte
    expect(find.text('Rechnungs-Check'), findsOneWidget);
    expect(find.text('QR-Rechnung scannen'), findsOneWidget);
    expect(find.text('Beispiel-Rechnung testen'), findsNothing);
    expect(find.textContaining('Sehen Sie sofort'), findsNothing);
    expect(find.textContaining('geprüfte Empfänger'), findsNothing);

    // 1. Scan simulieren (Swisscom)
    final scan1 = await controller.inspectQrPayload(
      TestQrSamples.samples[0].payload,
    );
    expect(scan1.result, isNotNull);
    await tester.pumpAndSettle();

    // Verlaufseintrag erscheint auf Startseite mit eigenem Lösch-Button
    final homeScrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Letzte Prüfungen'),
      300,
      scrollable: homeScrollable,
    );
    expect(find.text('Letzte Prüfungen'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byTooltip('Eintrag löschen'),
      300,
      scrollable: homeScrollable,
    );
    expect(find.text('Swisscom (Schweiz) AG'), findsOneWidget);
    expect(find.byTooltip('Eintrag löschen'), findsOneWidget);

    // Ergebnis-Screen über den echten Navigator öffnen und Rechnung bestätigen
    final navigator = Navigator.of(
      tester.element(find.text('Rechnungs-Check')),
    );
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => VerificationResultScreen(
          controller: controller,
          result: scan1.result!,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final resultScrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    final check1 = find.text(
      'Name und Adresse stimmen mit dem Briefkopf der Rechnung überein.',
    );
    await tester.scrollUntilVisible(check1, 300, scrollable: resultScrollable);
    await tester.tap(check1);
    await tester.pumpAndSettle();

    final check2 = find.textContaining('Betrag (CHF 89.90) und Kontonummer');
    await tester.scrollUntilVisible(check2, 300, scrollable: resultScrollable);
    await tester.tap(check2);
    await tester.pumpAndSettle();

    final confirmBtn = find.text('Rechnung bestätigen');
    await tester.scrollUntilVisible(
      confirmBtn,
      300,
      scrollable: resultScrollable,
    );
    await tester.tap(confirmBtn);
    await tester.pumpAndSettle();

    // Nach dem Bestätigen kehrt der Navigator sauber zur Startseite zurück
    // und der Empfänger wurde automatisch im Hintergrund zur IBAN gespeichert.
    expect(find.text('Rechnungs-Check'), findsOneWidget);
    expect(controller.recipients.length, 1);
    expect(controller.recipients.first.name, 'Swisscom (Schweiz) AG');

    // 2. Zweiter Scan mit geänderter IBAN -> Betrugs-Alarm!
    final scan2 = await controller.inspectQrPayload(
      TestQrSamples.samples[1].payload,
    );
    expect(scan2.result, isNotNull);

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

    // Zurück zur Startseite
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
