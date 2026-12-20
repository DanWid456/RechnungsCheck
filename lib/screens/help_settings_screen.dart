import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';
import '../theme/app_theme.dart';

class HelpSettingsScreen extends StatelessWidget {
  const HelpSettingsScreen({
    super.key,
    required this.controller,
  });

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hilfe & Einstellungen'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
        children: [
          // Einstellungen für Anzeige & Bedienung
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Anzeige & Bedienung',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: controller.compactText,
                    onChanged: (value) => controller.setCompactText(value),
                    title: const Text(
                      'Kleinere Schrift',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    subtitle: const Text(
                      'Standardmässig nutzt die App grosse, gut lesbare Schrift. Aktivieren Sie diese Option für eine kompaktere Darstellung.',
                      style: TextStyle(fontSize: 15),
                    ),
                  ),
                  const Divider(height: 20),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: controller.hapticWarnings,
                    onChanged: (value) => controller.setHapticWarnings(value),
                    title: const Text(
                      'Spürbare Warnung bei Alarm',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    subtitle: const Text(
                      'Vibriert zusätzlich, wenn eine geänderte IBAN entdeckt wird.',
                      style: TextStyle(fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Datenschutz & Offline-Garantie
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.verifiedGreenBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppColors.verifiedGreenBorder,
                width: 1.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.shield_rounded,
                      size: 30,
                      color: AppColors.verifiedGreen,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Datenschutz & 100 % Lokal',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.verifiedGreen,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  '• Kein Bankzugang und kein E-Banking nötig.\n'
                  '• Bestätigte Empfänger (Name, Adresse & IBAN) werden lokal auf Ihrem Smartphone gespeichert und können im Adressbuch jederzeit gelöscht werden.\n'
                  '• Die Bank-Erkennung (Name, Sitz/Adresse, BIC & Land) arbeitet mit einem integrierten Offline-Bankenverzeichnis für die Schweiz, Liechtenstein, Deutschland, Österreich und 16 weitere europäische Länder.\n'
                  '• Nur wenn Sie bei einer unbekannten Auslands-Bank aktiv auf «Bank-Ort & Details online abfragen (anonym)» tippen, wird ausschliesslich der Bankcode ohne Kontonummer abgefragt.',
                  style: TextStyle(
                    fontSize: 15,
                    color: AppColors.textPrimary,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 4 Goldene Regeln gegen Rechnungsbetrug
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '4 goldene Regeln gegen gefälschte Rechnungen',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 14),
                  const _TipItem(
                    icon: Icons.account_balance,
                    title: '1. Empfängerbank & Land genau prüfen',
                    body:
                        'Name und Adresse im QR-Code können kopiert sein – die IBAN verrät jedoch die echte Bank und deren Land. Prüfen Sie, ob Bank und Land zur Firma passen.',
                  ),
                  const SizedBox(height: 12),
                  const _TipItem(
                    icon: Icons.gpp_bad_outlined,
                    title: '2. Alarm bei geänderter IBAN ernst nehmen',
                    body:
                        'Firmen wechseln ihre Kontonummer nur sehr selten. Meldet die App eine neue IBAN, zahlen Sie zuerst nicht ein.',
                  ),
                  const SizedBox(height: 12),
                  const _TipItem(
                    icon: Icons.phone_in_talk_outlined,
                    title: '3. Bekannte Telefonnummer anrufen',
                    body:
                        'Rufen Sie bei Zweifeln niemals die Telefonnummer auf der verdächtigen Rechnung an – nutzen Sie eine frühere Rechnung oder das Telefonbuch.',
                  ),
                  const SizedBox(height: 12),
                  const _TipItem(
                    icon: Icons.public_off,
                    title: '4. Vorsicht bei ausländischen Banken & Online-Konten',
                    body:
                        'Weicht das Land der IBAN vom Land der Firma ab (z. B. Konto in Litauen, Belgien oder Grossbritannien bei lokaler Rechnung), ist höchste Vorsicht geboten.',
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Unterstützte Formate
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Unterstützte QR-Formate & Länder',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '• Schweizer QR-Rechnungen (CH & LI, SIX-Standard SPC 0200 inkl. QR-IBAN)\n'
                    '• Europäische GiroCodes (SEPA / EPC-QR-Code für DE, AT, FR, IT, NL, BE, ES u. v. m.)\n'
                    '• Automatische IBAN-Prüfziffer-Kontrolle (ISO 13616) & Offline-Bankenverzeichnis für 20 europäische Länder.',
                    style: TextStyle(
                      fontSize: 15,
                      color: AppColors.textSecondary,
                      height: 1.5,
                    ),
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

class _TipItem extends StatelessWidget {
  const _TipItem({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.primaryLight,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 24, color: AppColors.primary),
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
              const SizedBox(height: 3),
              Text(
                body,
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
