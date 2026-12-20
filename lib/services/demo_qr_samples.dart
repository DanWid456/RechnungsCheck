class DemoQrSample {
  const DemoQrSample({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.payload,
  });

  final String title;
  final String subtitle;
  final String badge;
  final String payload;
}

class DemoQrSamples {
  static const List<DemoQrSample> samples = [
    DemoQrSample(
      title: '1. Echte Schweizer QR-Rechnung',
      subtitle: 'Swisscom (Schweiz) AG · Bern · CHF 89.90',
      badge: 'Normaler Test',
      payload: 'SPC\n'
          '0200\n'
          '1\n'
          'CH9300762011623852957\n'
          'S\n'
          'Swisscom (Schweiz) AG\n'
          'Alte Tiefenaustrasse\n'
          '6\n'
          '3048\n'
          'Worblaufen\n'
          'CH\n'
          '\n'
          '\n'
          '\n'
          '\n'
          '\n'
          '\n'
          '\n'
          '89.90\n'
          'CHF\n'
          'S\n'
          'Anna Muster\n'
          'Bahnhofstrasse\n'
          '12\n'
          '3001\n'
          'Bern\n'
          'CH\n'
          'NON\n'
          '\n'
          'Abo-Rechnung Dezember\n'
          'EPD',
    ),
    DemoQrSample(
      title: '2. Betrugs-Simulation (Geänderte IBAN!)',
      subtitle: 'Gleiche Firma «Swisscom», aber fremde Kontonummer im QR-Code',
      badge: 'Alarm-Test',
      payload: 'SPC\n'
          '0200\n'
          '1\n'
          'CH5800791123000889012\n'
          'S\n'
          'Swisscom (Schweiz) AG\n'
          'Alte Tiefenaustrasse\n'
          '6\n'
          '3048\n'
          'Worblaufen\n'
          'CH\n'
          '\n'
          '\n'
          '\n'
          '\n'
          '\n'
          '\n'
          '\n'
          '89.90\n'
          'CHF\n'
          'S\n'
          'Anna Muster\n'
          'Bahnhofstrasse\n'
          '12\n'
          '3001\n'
          'Bern\n'
          'CH\n'
          'NON\n'
          '\n'
          'Abo-Rechnung Dezember\n'
          'EPD',
    ),
    DemoQrSample(
      title: '3. Warnung: Ausländische IBAN bei CH-Adresse',
      subtitle: 'Zürcher Adresse, aber deutsche IBAN versteckt im QR-Code',
      badge: 'Betrugsmuster',
      payload: 'SPC\n'
          '0200\n'
          '1\n'
          'DE89370400440532013000\n'
          'S\n'
          'Elektrizitätswerk Beispiel AG\n'
          'Bahnhofstrasse\n'
          '10\n'
          '8001\n'
          'Zürich\n'
          'CH\n'
          '\n'
          '\n'
          '\n'
          '\n'
          '\n'
          '\n'
          '\n'
          '245.00\n'
          'CHF\n'
          '\n'
          '\n'
          '\n'
          '\n'
          '\n'
          '\n'
          '\n'
          'NON\n'
          '\n'
          'Stromrechnung Q4\n'
          'EPD',
    ),
    DemoQrSample(
      title: '4. Europäischer GiroCode (SEPA)',
      subtitle: 'Stadtwerke Konstanz GmbH · EUR 64.50',
      badge: 'SEPA',
      payload: 'BCD\n'
          '002\n'
          '1\n'
          'SCT\n'
          'COBADEFFXXX\n'
          'Stadtwerke Konstanz GmbH\n'
          'DE89370400440532013000\n'
          'EUR64.50\n'
          '\n'
          '\n'
          'Kundennummer 482910\n',
    ),
  ];
}
