import 'package:flutter_test/flutter_test.dart';
import 'package:mini_pos_inventory/shop.dart';
import 'package:mini_pos_inventory/main.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

void main() {
  testWidgets('create a fixed category and sell without rates', (t) async {
    t.view.physicalSize = const Size(375, 812);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final shop = Shop();
    await t.pumpWidget(RRJ(shop, (_) async {}));
    Future<void> tap(String label) async {
      await t.ensureVisible(find.text(label));
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }

    for (final name in ['Manage Categories', '925 Silver', 'Add category']) {
      await tap(name);
    }
    await t.enterText(find.byType(TextFormField).first, 'Kara');
    await t.enterText(find.byType(TextFormField).last, '750');
    await tap('Save category');
    expect(find.text('Quote'), findsNothing);
    await t.tap(find.byTooltip('Home'));
    await t.pumpAndSettle();
    for (final name in ['Sell', '925 Silver']) {
      await tap(name);
    }
    expect(find.text('Add category'), findsNothing);
    expect(find.byTooltip('Manage Kara'), findsNothing);
    await tap('Kara');
    await tap('Add to quote');
    expect(total(shop.cart), 750);
  });
  testWidgets('only the new silver rate is editable', (t) async {
    final shop = Shop()..date = '2000-01-01';
    shop.rates['Silver'] = 200;
    await t.pumpWidget(RRJ(shop, (_) async {}));
    await t.tap(find.byTooltip('Edit rates'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField).first, '8000');
    await t.tap(find.text('Save rates'));
    await t.pumpAndSettle();
    expect(shop.rates['Silver'], 8000);
  });
  final kara = <String, dynamic>{
    'name': 'Kara',
    'id': 'kara',
    'metal': 'Silver',
    'silverType': silverTypes.first,
    'fixed': null,
    'margin': 10.0,
    'extra': 50.0,
    'basis': 'piece',
  };
  test('discount, revision, deletion and stale imports', () {
    final a = Shop()..products.add(kara);
    a.rates['Silver'] = 200;
    final before = a.exchange();
    a.add({...kara, 'grams': 10.0});
    a.revise(kara, {'discount': 10.0, 'name': 'New Kara'});
    a.add({...a.products.last, 'grams': 10.0});
    expect(a.cart.length, 2);
    expect(total(a.cart), 4275);
    expect(silverPrice({'fixed': 750.0, 'discount': 10.0}), 675);
    a.freeze();
    final b = Shop()
      ..merge(before)
      ..merge(a.exchange());
    expect(b.products.first['name'], 'New Kara');
    a.revise(a.products.last, {'deleted': true});
    b.merge(a.exchange());
    b.merge(before);
    expect(b.products.first['deleted'], true);
    expect(total(Shop.rows(b.quotes.first['lines'])), 4275);
  });
  testWidgets('editing keeps pricing while renaming a category', (t) async {
    final shop = Shop()..products.add(kara);
    await t.pumpWidget(RRJ(shop, (_) async {}));
    for (final name in ['Manage Categories', 'Normal Silver']) {
      await t.tap(find.text(name));
      await t.pumpAndSettle();
    }
    await t.tap(find.byTooltip('Manage Kara'));
    await t.pumpAndSettle();
    await t.tap(find.text('Edit'));
    await t.pumpAndSettle();
    expect(find.text('Kara'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).first, 'Classic Kara');
    await t.pumpAndSettle();
    Scrollable.of(
      t.element(find.byType(TextFormField).first),
    ).position.jumpTo(500);
    await t.pumpAndSettle();
    final button = find.text('Save changes');
    await t.ensureVisible(button);
    await t.pumpAndSettle();
    await t.tap(button);
    await t.pumpAndSettle();
    expect(shop.products.last['name'], 'Classic Kara');
    expect(shop.products.last['extra'], 50);
    expect(shop.products.last['margin'], 10);
  });
  testWidgets('delete category with confirmation', (t) async {
    final shop = Shop()..products.add(kara);
    await t.pumpWidget(RRJ(shop, (_) async {}));
    for (final title in ['Manage Categories', 'Normal Silver']) {
      await t.tap(find.text(title));
      await t.pumpAndSettle();
    }
    await t.tap(find.byTooltip('Manage Kara'));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete category'));
    await t.pumpAndSettle();
    expect(find.text('Kara'), findsNothing);
  });
  test('margin, extras, fixed price, quantity and sync', () {
    final line = {...kara, 'grams': 10.0, 'rate': 200.0};
    expect(silverPrice(line), 2250);
    expect(silverPrice({...line, 'basis': 'gram'}), 2700);
    expect(
      silverPrice({...line, 'basis': 'none', 'extra': 0.0, 'margin': 0.0}),
      2000,
    );
    final a = Shop();
    a.products.add(kara);
    a.rates['Silver'] = 200;
    a.add(line);
    a.add(line);
    a.freeze();
    final fixed = {
      ...kara,
      'id': 'fixed',
      'fixed': 450.0,
      'margin': 0.0,
      'extra': 0.0,
      'basis': 'none',
    };
    a.products.add(fixed);
    a.rates['Silver'] = 0;
    a.add({...fixed, 'grams': 0.0});
    a.freeze();
    final b = Shop()
      ..merge(a.exchange())
      ..merge(a.exchange());
    expect(b.products.length, 8);
    expect(b.quotes.length, 2);
    expect(
      b.quotes.map((q) => total(Shop.rows(q['lines']))),
      unorderedEquals([450, 4500]),
    );
  });
  testWidgets('sell a Kara from Silver', (t) async {
    final shop = Shop()
      ..products.add(kara)
      ..date = DateFormat('yyyy-MM-dd').format(DateTime.now());
    shop.rates['Silver'] = 200;
    await t.pumpWidget(RRJ(shop, (_) async {}));
    for (final title in ['Sell', 'Normal Silver', 'Kara']) {
      await t.tap(find.text(title));
      await t.pumpAndSettle();
    }
    await t.enterText(find.byType(TextField), '10');
    await t.pumpAndSettle();
    expect(find.text('₹2,250.00'), findsOneWidget);
    await t.tap(find.text('Add to quote'));
    await t.pumpAndSettle();
    expect(total(shop.cart), 2250);
  });
}
