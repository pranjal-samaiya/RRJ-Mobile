import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_pos_inventory/shop.dart';

void main() {
  test(
    'three silver phones round trip tax, categories, estimates and sales',
    () {
      final phones = [Shop(), Shop(), Shop()];
      for (final (i, s) in phones.indexed) {
        final p = {
          'id': 'p$i',
          'name': 'Kara $i',
          'fixed': 500.0,
          'silverType': silverTypes.first,
          'metal': 'Silver',
          'basis': 'none',
          'margin': 0.0,
          'extra': 0.0,
          'taxPercent': 3.0,
          'grams': 0.0,
        };
        s.products.add(p);
        s.add(p);
        s.freeze();
        s.add(p);
        s.sell(null);
        s.add(p);
        expect(total(s.cart), 500);
        expect(s.syncFile(), isNot(contains('Gold')));
        expect(jsonDecode(s.syncFile())['cart'], isEmpty);
      }
      final hub = phones.first;
      for (final phone in phones.skip(1)) {
        hub.merge(phone.syncFile());
      }
      for (final phone in phones) {
        phone.merge(hub.syncFile());
        phone.merge(hub.syncFile());
        expect(phone.sales.length, 3);
        expect(phone.quotes.length, 3);
        expect(phone.cart.length, 1);
        expect(phone.products.where((p) => p['taxPercent'] == 3).length, 3);
        expect(
          phone.sales.fold<num>(0, (n, p) => n + (p['amount'] as num)),
          1500,
        );
        expect(Shop.load(phone.save()).device, phone.device);
      }
    },
  );
}
