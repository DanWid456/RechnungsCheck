import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';
import '../theme/app_theme.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.onStartScan,
  });

  final AppController controller;
  final VoidCallback onStartScan;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.verified_user, size: 28),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Rechnungs-Check',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
        children: [
          // Haupt-Aktionskarte
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.primary, width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.verifiedGreenBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.lock,
                        size: 16,
                        color: AppColors.verifiedGreen,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Sicher & ohne E-Banking',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.verifiedGreen,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'QR-Rechnung vor dem Bezahlen prüfen',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 20),
                Semantics(
                  button: true,
                  label: 'QR-Rechnung jetzt mit Kamera scannen',
                  child: FilledButton.icon(
                    onPressed: onStartScan,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(double.infinity, 68),
                      backgroundColor: AppColors.primary,
                      textStyle: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    icon: const Icon(Icons.qr_code_scanner, size: 30),
                    label: const Text('QR-Rechnung scannen'),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // So einfach funktioniert es
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'So einfach funktioniert es',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 14),
                  const _StepRow(
                    number: '1',
                    title: 'QR-Code scannen',
                    description:
                        'Kamera über den Zahlteil halten – Empfänger, IBAN, Bank (inkl. Sitz) und Betrag erscheinen klar lesbar.',
                  ),
                  const SizedBox(height: 12),
                  const _StepRow(
                    number: '2',
                    title: 'Vergleichen & Bestätigen',
                    description:
                        'Angaben und Empfängerbank mit dem Briefkopf vergleichen. Bestätigte Empfänger und Rechnungen werden lokal gemerkt.',
                  ),
                  const SizedBox(height: 12),
                  const _StepRow(
                    number: '3',
                    title: 'Automatische Warnung',
                    description:
                        'Ändert sich bei einer bekannten Firma die Kontonummer oder wurde eine Rechnung bereits erfasst, schlägt die App sofort Alarm.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.number,
    required this.title,
    required this.description,
  });

  final String number;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.primary,
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 17,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: const TextStyle(
                  fontSize: 15,
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
