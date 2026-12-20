import 'package:material_ui/material_ui.dart';

import '../models/scan_history_entry.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'address_book_screen.dart';
import 'captured_bills_screen.dart';
import 'help_settings_screen.dart';
import 'home_screen.dart';
import 'scanner_screen.dart';
import 'verification_result_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.controller,
  });

  final AppController controller;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;

  Future<void> _openScanner() async {
    final scannedPayload = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => const ScannerScreen(),
      ),
    );
    if (scannedPayload == null || !mounted) return;
    await _inspectPayload(scannedPayload);
  }

  Future<void> _inspectPayload(String rawPayload) async {
    final inspection = await widget.controller.inspectQrPayload(rawPayload);
    if (!mounted) return;

    if (inspection.error != null || inspection.result == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.alarmRed,
          content: Text(
            inspection.error ?? 'Der QR-Code konnte nicht gelesen werden.',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
      );
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => VerificationResultScreen(
          controller: widget.controller,
          result: inspection.result!,
        ),
      ),
    );
  }

  Future<void> _openHistoryEntry(ScanHistoryEntry entry) async {
    final reopened = await widget.controller.reopenHistoryEntry(entry);
    if (!mounted) return;

    if (reopened.error != null || reopened.result == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.warningAmber,
          content: Text(
            reopened.error ?? 'Eintrag konnte nicht geöffnet werden.',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
      );
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => VerificationResultScreen(
          controller: widget.controller,
          result: reopened.result!,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final screens = [
          HomeScreen(
            controller: widget.controller,
            onStartScan: _openScanner,
          ),
          CapturedBillsScreen(
            controller: widget.controller,
            onStartScan: _openScanner,
            onOpenHistoryEntry: _openHistoryEntry,
          ),
          AddressBookScreen(
            controller: widget.controller,
            onStartScan: _openScanner,
          ),
          HelpSettingsScreen(
            controller: widget.controller,
          ),
        ];

        return Scaffold(
          body: IndexedStack(
            index: _selectedIndex,
            children: screens,
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) {
              setState(() => _selectedIndex = index);
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.qr_code_scanner_outlined),
                selectedIcon: Icon(Icons.qr_code_scanner),
                label: 'Prüfen',
              ),
              NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long),
                label: 'Erfasst',
              ),
              NavigationDestination(
                icon: Icon(Icons.contacts_outlined),
                selectedIcon: Icon(Icons.contacts),
                label: 'Adressbuch',
              ),
              NavigationDestination(
                icon: Icon(Icons.help_outline_rounded),
                selectedIcon: Icon(Icons.help_rounded),
                label: 'Hilfe',
              ),
            ],
          ),
        );
      },
    );
  }
}
