class TestQrSample {
  const TestQrSample({
    required this.title,
    required this.payload,
  });

  final String title;
  final String payload;
}

class TestQrSamples {
  static const List<TestQrSample> samples = [
    TestQrSample(
      title: '1. Echte Schweizer QR-Rechnung',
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
    TestQrSample(
      title: '2. Geänderte IBAN',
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
    TestQrSample(
      title: '3. Ausländische IBAN bei CH-Adresse',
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
    TestQrSample(
      title: '4. Europäischer GiroCode (SEPA)',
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
    TestQrSample(
      title: '5. Schweizer QR-Rechnung mit QRR-Referenz',
      payload: 'SPC\n'
          '0200\n'
          '1\n'
          'CH4431999123000889012\n'
          'S\n'
          'CSS Kranken-Versicherung AG\n'
          'Tribschenstrasse\n'
          '21\n'
          '6002\n'
          'Luzern\n'
          'CH\n'
          '\n'
          '\n'
          '\n'
          '\n'
          '\n'
          '\n'
          '\n'
          '412.50\n'
          'CHF\n'
          'S\n'
          'Anna Muster\n'
          'Bahnhofstrasse\n'
          '12\n'
          '3001\n'
          'Bern\n'
          'CH\n'
          'QRR\n'
          '210000000003139471430009017\n'
          'Prämie Januar\n'
          'EPD',
    ),
  ];
}
