import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rechnungs_check/app.dart';
import 'package:rechnungs_check/state/app_controller.dart';

void main() {
  testWidgets('Full senior workflow: scan demo, save recipient, trigger IBAN alarm',
      (WidgetTester tester) async {
    final controller = AppController(enablePersistence: false);
    await controller.initialize();

    await tester.pumpWidget(RechnungsCheckApp(controller: controller));
    await tester.pumpAndSettle();

    // Startseite sichtbar
    expect(find.text('Rechnungs-Check'), findsOneWidget);
    expect(find.text('QR-Rechnung scannen'), findsOneWidget);

    // 1. Beispiel-Rechnung 1 (Swisscom) öffnen
    await tester.tap(find.text('Beispiel-Rechnung testen'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('1. Echte Schweizer QR-Rechnung'));
    await tester.pumpAndSettle();

    // Prüfergebnis zeigt Neuer Empfänger + Swisscom
    expect(find.text('Neuer Empfänger'), findsOneWidget);
    expect(find.text('Swisscom (Schweiz) AG'), findsOneWidget);

    // Sichtprüfung abhaken und speichern
    final resultScrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    final check1 = find.text(
      'Name und Adresse stimmen mit dem Briefkopf der Rechnung überein.',
    );
    await tester.scrollUntilVisible(
      check1,
      300,
      scrollable: resultScrollable,
    );
    await tester.tap(check1);
    await tester.pumpAndSettle();

    final check2 = find.textContaining('Betrag (CHF 89.90) und Kontonummer');
    await tester.scrollUntilVisible(
      check2,
      300,
      scrollable: resultScrollable,
    );
    await tester.tap(check2);
    await tester.pumpAndSettle();

    final saveBtn = find.text('Geprüft & im Adressbuch speichern');
    await tester.scrollUntilVisible(
      saveBtn,
      300,
      scrollable: resultScrollable,
    );
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    // Zurück auf Startseite: 1 geprüfter Empfänger
    expect(find.text('1 geprüfter Empfänger'), findsOneWidget);

    // 2. Betrugs-Simulation (gleiche Firma, geänderte IBAN) testen
    await tester.tap(find.text('Beispiel-Rechnung testen'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('2. Betrugs-Simulation (Geänderte IBAN!)'));
    await tester.pumpAndSettle();

    // Roter IBAN-Betrugsalarm muss sofort erscheinen!
    expect(find.text('ACHTUNG! KONTONUMMER GEÄNDERT!'), findsOneWidget);
    expect(find.text('KONTONUMMERN-VERGLEICH'), findsOneWidget);
  });
}
