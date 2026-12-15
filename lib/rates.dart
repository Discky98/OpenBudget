import 'dart:convert';
import 'dart:io';

const currencies = {
  'KES': 'Kenyan shilling',
  'UGX': 'Ugandan shilling',
  'TZS': 'Tanzanian shilling',
  'RWF': 'Rwandan franc',
  'BIF': 'Burundian franc',
  'SSP': 'South Sudanese pound',
  'SOS': 'Somali shilling',
  'CDF': 'Congolese franc',
  'ETB': 'Ethiopian birr',
  'DJF': 'Djiboutian franc',
  'ERN': 'Eritrean nakfa',
  'USD': 'US dollar',
  'EUR': 'Euro',
  'AOA': 'Angolan kwanza',
  'BWP': 'Botswana pula',
  'CVE': 'Cabo Verde escudo',
  'DZD': 'Algerian dinar',
  'EGP': 'Egyptian pound',
  'GHS': 'Ghanaian cedi',
  'GMD': 'Gambian dalasi',
  'GNF': 'Guinean franc',
  'KMF': 'Comorian franc',
  'LRD': 'Liberian dollar',
  'LSL': 'Lesotho loti',
  'LYD': 'Libyan dinar',
  'MAD': 'Moroccan dirham',
  'MGA': 'Malagasy ariary',
  'MRU': 'Mauritanian ouguiya',
  'MUR': 'Mauritian rupee',
  'MWK': 'Malawian kwacha',
  'MZN': 'Mozambican metical',
  'NAD': 'Namibian dollar',
  'NGN': 'Nigerian naira',
  'SCR': 'Seychellois rupee',
  'SDG': 'Sudanese pound',
  'SHP': 'Saint Helena pound',
  'SLE': 'Sierra Leonean leone',
  'STN': 'São Tomé and Príncipe dobra',
  'SZL': 'Eswatini lilangeni',
  'TND': 'Tunisian dinar',
  'XAF': 'Central African CFA franc',
  'XOF': 'West African CFA franc',
  'ZAR': 'South African rand',
  'ZMW': 'Zambian kwacha',
  'ZWG': 'Zimbabwe Gold',
  'GBP': 'British pound',
  'INR': 'Indian rupee',
  'CAD': 'Canadian dollar',
  'AUD': 'Australian dollar',
};

// Currency API by Fawaz Ahmed. USD-based snapshot for first launch offline.
const initialRates = Rates('2026-12-14', {
  "KES": 130.1852225,
  "UGX": 4331.53814149,
  "TZS": 2689.89746786,
  "RWF": 1478.94316666,
  "BIF": 3010.08724865,
  "SSP": 6038.44180707,
  "SOS": 571.50468816,
  "CDF": 2308.60374954,
  "ETB": 161.44366558,
  "DJF": 178.21944096,
  "ERN": 15,
  "USD": 1,
  "EUR": 0.92969038,
  "AOA": 920.24861378,
  "BWP": 14.28565181,
  "CVE": 102.51695827,
  "DZD": 138.78955219,
  "EGP": 54.31752218,
  "GHS": 11.92018847,
  "GMD": 74.6308163,
  "GNF": 8907.21850008,
  "KMF": 457.37768476,
  "LRD": 161.64685182,
  "LSL": 17.58611253,
  "LYD": 6.51481286,
  "MAD": 10.23427381,
  "MGA": 4621.71053239,
  "MRU": 40.99900355,
  "MUR": 46.84687612,
  "MWK": 1735.00690039,
  "MZN": 64.00609753,
  "NAD": 17.58611253,
  "NGN": 1379.76641335,
  "SCR": 14.64495352,
  "SDG": 600.224918,
  "SHP": 0.77648609,
  "SLE": 23.34513242,
  "STN": 22.87372275,
  "SZL": 17.58611253,
  "TND": 3.0927745,
  "XAF": 609.83691301,
  "XOF": 609.83691301,
  "ZAR": 17.58611253,
  "ZMW": 21.71627053,
  "ZWG": 26.62839891,
  "GBP": 0.77648609,
  "INR": 92.16564811,
  "CAD": 1.44150924,
  "AUD": 1.54182093,
});

class Rates {
  final String date;
  final Map<String, double> values;
  const Rates(this.date, this.values);
  String encode() => jsonEncode({'date': date, 'usd': values});
  factory Rates.parse(String s) {
    final data = jsonDecode(s);
    final date = data['date'] as String;
    if (DateTime.tryParse(date) == null || date.length != 10) {
      throw const FormatException('Invalid date');
    }
    final table = data['usd'] as Map;
    final values = <String, double>{};
    for (final code in currencies.keys) {
      final n = table[code] ?? table[code.toLowerCase()];
      if (n is! num || !n.isFinite || n <= 0) {
        throw const FormatException('Invalid exchange rate');
      }
      values[code] = n.toDouble();
    }
    if (values['USD'] != 1) {
      throw const FormatException('Invalid base');
    }
    return Rates(date, values);
  }
  static Rates cached(String? source) {
    try {
      return source == null ? initialRates : Rates.parse(source);
    } catch (_) {
      return initialRates;
    }
  }

  // Project original cents to millionths for totals. Never persist converted amounts.
  int project(int cents, String from, String to) {
    if (from == to) return cents * 10000;
    final value = (cents * 10000.0 * values[to]! / values[from]!).round();
    return value == 0 ? cents.sign : value;
  }

  static Future<Rates> fetch() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final request = await client.getUrl(
        Uri.parse(
          'https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@latest/v1/currencies/usd.json',
        ),
      );
      final response = await request.close().timeout(
        const Duration(seconds: 8),
      );
      if (response.statusCode != 200) {
        throw const FormatException('Unavailable');
      }
      return Rates.parse(
        await utf8.decoder
            .bind(response)
            .join()
            .timeout(const Duration(seconds: 6)),
      );
    } finally {
      client.close(force: true);
    }
  }
}
