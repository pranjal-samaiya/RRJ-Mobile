import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'core/models/app_models.dart';
import 'core/utils/money_calculator.dart';

typedef RowData = Map<String, dynamic>;
const metals = ['22K Gold', '20K Gold', 'Silver'];
String id() => const Uuid().v4();
double amount(double grams, double rate, double making) {
  final metal = MoneyCalculator.round2(grams * rate);
  return MoneyCalculator.round2(
    metal + MoneyCalculator.round2(metal * making / 100),
  );
}

const silverTypes = ['Normal Silver', '925 Silver', 'Rhodium Polished Silver'];
double silverPrice(RowData p) {
  final paise = (silverBase(p) * 100).round();
  final bp = ((p['discount'] ?? 0) * 100).round();
  return ((BigInt.from(paise) * BigInt.from(10000 - bp) + BigInt.from(5000)) ~/
              BigInt.from(10000))
          .toDouble() /
      100;
}

double silverBase(RowData p) {
  if (p['fixed'] != null) return (p['fixed'] as num).toDouble();
  // Milligrams, thousandths of a rupee and hundredths of a percent.
  BigInt scaled(num n, int scale) => BigInt.from((n * scale).round());
  final w = scaled(p['grams'], 1000);
  final metal =
      w *
      scaled(p['rate'], 1000) *
      (BigInt.from(10000) + scaled(p['margin'], 100));
  final extra =
      scaled(p['extra'], 100) *
      (p['basis'] == 'gram' ? w : BigInt.from(1000)) *
      BigInt.from(100000);
  final divisor = BigInt.from(100000000);
  return ((metal + extra + divisor ~/ BigInt.two) ~/ divisor).toDouble() / 100;
}

CartItem cartItem(RowData p, int index) => CartItem(
  productId: index,
  name: p['name'],
  sku: p['metal'],
  barcode: null,
  cost: 0,
  price: p.containsKey('silverType')
      ? silverPrice(p)
      : amount(p['grams'], p['rate'], p['making']),
  qty: p['qty'],
);
double total(List<RowData> lines) {
  final totals = <double>[];
  for (final (i, p) in lines.indexed) {
    final item = cartItem(p, i);
    totals.add(
      MoneyCalculator.lineTotal(
        unitPrice: item.price,
        qty: item.qty,
        itemDiscount: item.discount,
      ),
    );
  }
  return MoneyCalculator.subtotal(totals);
}

class Shop {
  List<RowData> products = [], cart = [], quotes = [];
  Map<String, double> rates = {for (final m in metals) m: 0.0};
  String date = '';
  Shop() {
    for (final (i, n) in [
      'Lotus ring',
      'Temple pendant',
      'Classic bangle',
      'Silver anklet',
      'Pearl drops',
      'Silver chain',
    ].indexed) {
      products.add({
        'id': 'sample$i',
        'name': n,
        'metal': metals[[0, 0, 1, 2, 1, 2][i]],
        'grams': [3.25, 6.8, 12.5, 24.0, 4.1, 16.0][i],
        'making': 10.0,
      });
    }
  }
  static List<RowData> rows(dynamic data) => List<RowData>.from(data);
  String device = 'Phone ${id().substring(0, 5).toUpperCase()}';
  String? lastImport;
  String syncFile() {
    bool silver(RowData record) =>
        rows(record['lines']).every((p) => p['metal'] == 'Silver');
    return jsonEncode({
      'sender': device,
      'sentAt': DateTime.now().toUtc().toIso8601String(),
      'products': products.where((p) => p['metal'] == 'Silver').toList(),
      'quotes': quotes.where(silver).toList(),
      'sales': sales.where(silver).toList(),
      'cart': [],
      'rates': {'Silver': rates['Silver']},
      'date': date,
    });
  }

  List<RowData> sales = [];
  List<RowData> repriced(List<RowData> lines) => [
    for (final p in lines)
      if (p['metal'] == 'Silver' &&
          p['fixed'] == null &&
          (rates[p['metal']] ?? 0) > 0 &&
          rates[p['metal']] != p['rate'])
        {...p, 'rate': rates[p['metal']]}
      else
        p,
  ];
  void updatePrice(RowData? q, List<RowData> lines) {
    if (q == null) {
      cart = lines;
      return;
    }
    q['lines'] = lines;
    q['history'] = [...?q['history'] as List?, id()];
  }

  void sell(RowData? q) {
    final lines = q == null ? cart : rows(q['lines']);
    if (lines.isEmpty || (q != null && !quotes.contains(q))) return;
    sales.insert(0, {
      'id': q?['id'] ?? id(),
      'time': DateTime.now().toUtc().toIso8601String(),
      'lines': [
        for (final line in lines) {...line},
      ],
      'amount': total(lines),
    });
    if (q == null) {
      cart = [];
    } else {
      quotes.remove(q);
    }
  }

  final _deletedQuotes = <String>{};
  void deleteSaved(RowData? quote) {
    if (quote == null) {
      _deletedQuotes.addAll(quotes.map((q) => q['id'] as String));
      quotes.clear();
    } else {
      _deletedQuotes.add(quote['id']);
      quotes.remove(quote);
    }
  }

  Shop.load(String data) {
    final d = jsonDecode(data);
    _deletedQuotes.addAll(List<String>.from(d['deletedQuotes'] ?? []));
    device = d['device'] ?? device;
    lastImport = d['lastImport'];
    products = rows(d['products']);
    quotes = rows(d['quotes']);
    sales = rows(d['sales'] ?? []);
    cart = rows(d['cart']);
    rates = Map<String, double>.from(d['rates']);
    date = d['date'];
  }
  String save() => jsonEncode({
    'device': device,
    'lastImport': lastImport,
    'products': products,
    'quotes': quotes,
    'sales': sales,
    'deletedQuotes': _deletedQuotes.toList(),
    'cart': cart,
    'rates': rates,
    'date': date,
  });
  String exchange() =>
      jsonEncode({'products': products, 'quotes': quotes, 'sales': sales});
  void merge(String payload) {
    final d = jsonDecode(payload);
    final incoming = rows(d['products']), saved = rows(d['quotes']);
    void validatePiece(RowData p, {bool line = false}) {
      bool valid(dynamic n) => n is num && n.isFinite && n >= 0 && n <= 1000000;
      if (p.containsKey('silverType')) {
        if (p.containsKey('taxPercent')) {
          final tax = p['taxPercent'];
          if (!valid(tax) || tax > 100) {
            throw const FormatException('Invalid tax percentage');
          }
          p['taxPercent'] = tax.toDouble();
        }
        final photo = p['photo'];
        if (photo != null &&
            (photo is! String ||
                photo.length > 2800000 ||
                base64Decode(photo).length > 2097152)) {
          throw const FormatException('Invalid category image');
        }
        final discount = p['discount'] ?? 0;
        if (!valid(discount) ||
            discount > 100 ||
            (p.containsKey('deleted') && p['deleted'] is! bool)) {
          throw const FormatException();
        }
        if (p.containsKey('discount')) p['discount'] = discount.toDouble();
        if (p.containsKey('history')) List<String>.from(p['history']);
        final fixed = p['fixed'] != null;
        if (!silverTypes.contains(p['silverType']) ||
            p['metal'] != 'Silver' ||
            p['name'] is! String ||
            p['name'].trim().isEmpty ||
            !valid(p['margin']) ||
            !valid(p['extra']) ||
            !['none', 'piece', 'gram'].contains(p['basis']) ||
            (p['basis'] == 'none' && p['extra'] != 0) ||
            (fixed &&
                (!valid(p['fixed']) ||
                    p['fixed'] == 0 ||
                    p['margin'] != 0 ||
                    p['extra'] != 0)) ||
            (line &&
                (p['qty'] is! int ||
                    p['qty'] < 1 ||
                    !valid(p['grams']) ||
                    !valid(p['rate']) ||
                    (!fixed && (p['grams'] == 0 || p['rate'] == 0))))) {
          throw const FormatException();
        }
        for (final k in [
          'margin',
          'extra',
          if (fixed) 'fixed',
          if (line) 'rate',
          if (line) 'grams',
        ]) {
          p[k] = (p[k] as num).toDouble();
        }
        return;
      }
      if (p['name'] is! String ||
          !metals.contains(p['metal']) ||
          !valid(p['grams']) ||
          p['grams'] == 0 ||
          !valid(p['making'])) {
        throw const FormatException();
      }
      if (p['photo'] != null) base64Decode(p['photo']);
      if (line &&
          (!valid(p['rate']) ||
              p['rate'] == 0 ||
              p['qty'] is! int ||
              p['qty'] < 1)) {
        throw const FormatException();
      }
      for (final k in ['grams', 'making', if (line) 'rate']) {
        p[k] = (p[k] as num).toDouble();
      }
    }

    for (final p in incoming) {
      validatePiece(p);
    }
    final incomingSales = rows(d['sales'] ?? []);
    for (final q in [...saved, ...incomingSales]) {
      DateTime.parse(q['time']);
      final lines = rows(q['lines']);
      if (lines.isEmpty) throw const FormatException();
      for (final p in lines) {
        validatePiece(p, line: true);
      }
    }
    for (final sale in incomingSales) {
      if (sale['amount'] != total(rows(sale['lines']))) {
        throw const FormatException('Invalid sale total');
      }
    }
    // Only categories and unsold quotes can have newer revisions.
    List<RowData> combine(List<RowData> list, List<RowData> extra) {
      final known = {for (final p in list) p['id']: p};
      final fresh = <RowData>[];
      for (final p in extra) {
        final id = p['id'];
        if (id is! String || id.isEmpty) throw const FormatException();
        if (known.containsKey(id)) {
          final previous = known[id]!;
          if (identical(list, quotes) ||
              identical(list, products) &&
                  previous['silverType'] != null &&
                  previous['silverType'] == p['silverType']) {
            final old = List<String>.from(previous['history'] ?? []);
            final next = List<String>.from(p['history'] ?? []);
            final common = old.length < next.length ? old.length : next.length;
            if (listEquals(
              old.take(common).toList(),
              next.take(common).toList(),
            )) {
              if (next.length > old.length) {
                known[id] = p;
                continue;
              }
              if (next.length < old.length) continue;
            }
          }
          if (!mapEquals(_canonical(previous), _canonical(p))) {
            throw StateError('Conflicting record');
          }
        } else {
          known[id] = p;
          fresh.add(p);
        }
      }
      return [
        for (final item in [...fresh, ...list]) known[item['id']]!,
      ];
    }

    final updated = combine(products, incoming);
    final mergedSales = combine(sales, incomingSales);
    final soldIds = mergedSales.map((v) => v['id']).toSet();
    final history = combine(
      quotes,
      saved
          .where(
            (q) =>
                !soldIds.contains(q['id']) && !_deletedQuotes.contains(q['id']),
          )
          .toList(),
    );
    products = updated;
    sales = mergedSales;
    quotes = history.where((q) => !soldIds.contains(q['id'])).toList();
  }

  Map<String, String> _canonical(RowData p) =>
      p.map((k, v) => MapEntry(k, jsonEncode(v)));

  void revise(RowData old, RowData changes) {
    final i = products.indexOf(old);
    if (i < 0) throw StateError('Category no longer available');
    products[i] = {
      ...old,
      ...changes,
      'history': [...?old['history'] as List?, id()],
    };
  }

  void add(RowData p) {
    final line = {...p}..remove('photo');
    line['rate'] = p['fixed'] != null ? 0.0 : rates[p['metal']];
    line['qty'] = 1;
    final idx = cart.indexWhere(
      (e) =>
          e['id'] == line['id'] &&
          listEquals(e['history'] as List?, line['history'] as List?) &&
          e['rate'] == line['rate'] &&
          e['grams'] == line['grams'] &&
          e['making'] == line['making'],
    );
    if (idx < 0) {
      cart.add(line);
    } else {
      cart[idx]['qty']++;
    }
  }

  void freeze() {
    if (cart.isEmpty) return;
    quotes.insert(0, {
      'id': id(),
      'time': DateTime.now().toIso8601String(),
      'lines': cart,
    });
    cart = [];
  }
}
