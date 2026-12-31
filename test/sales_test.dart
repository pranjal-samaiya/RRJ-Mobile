import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_pos_inventory/main.dart';
import 'package:mini_pos_inventory/shop.dart';
import 'package:intl/intl.dart';

void main() {
  Shop example() {
    final a = Shop()..date = DateFormat('yyyy-MM-dd').format(DateTime.now());
    a.rates['Silver'] = 8000;
    a.add({...a.products.first, 'metal': 'Silver'});
    a.rates['Silver'] = 9000;
    return a;
  }

  test('saved quote revisions, sales and repeated sync', () {
    final a = example()..freeze();
    final old = a.exchange();
    final b = Shop()..merge(old);
    final q = a.quotes.single;
    a.updatePrice(q, a.repriced(Shop.rows(q['lines'])));
    b.merge(a.exchange());
    b.merge(old);
    expect(Shop.rows(b.quotes.single['lines']).first['rate'], 9000);
    a.sell(q);
    a.rates['Silver'] = 9500;
    b.merge(a.exchange());
    b.merge(a.exchange());
    b.merge(old);
    expect(b.quotes, isEmpty);
    expect(b.sales, hasLength(1));
    expect(Shop.load(b.save()).sales.single['amount'], 32175);
  });
  testWidgets(
    'saved quotes can be sold at original price without affecting the cart',
    (t) async {
      t.view.physicalSize = const Size(375, 812);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final shop = example()..freeze();
      shop.add({...shop.products.first, 'metal': 'Silver'});
      await t.pumpWidget(RRJ(shop, (_) async {}));
      for (final name in ['Sell', 'Saved']) {
        await t.tap(find.text(name));
        await t.pumpAndSettle();
      }
      await t.tap(find.byType(ExpansionTile));
      await t.pumpAndSettle();
      for (final name in ['Mark as sold', 'Confirm sale']) {
        final f = find.text(name);
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }
      expect(shop.sales.single['amount'], 28600);
      expect(shop.quotes, isEmpty);
      expect(shop.cart, hasLength(1));
    },
  );
  testWidgets('review a changed rate, keep it or update and complete sale', (
    t,
  ) async {
    final shop = example();
    await t.pumpWidget(RRJ(shop, (_) async {}));
    Future<void> tap(String name) async {
      final target = find.text(name);
      await t.ensureVisible(target);
      await t.pumpAndSettle();
      await t.tap(target);
      await t.pumpAndSettle();
    }

    await tap('Sell');
    await tap('Quote');
    await tap('Price changed · Review');
    await tap('Keep original');
    expect(total(shop.cart), 28600);
    await tap('Price changed · Review');
    await tap('Update price');
    expect(total(shop.cart), 32175);
    await tap('Mark as sold');
    await tap('Confirm sale');
    expect(shop.cart, isEmpty);
    expect(shop.sales.single['amount'], 32175);
  });
}
