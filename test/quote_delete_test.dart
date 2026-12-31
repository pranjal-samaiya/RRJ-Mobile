import 'package:flutter_test/flutter_test.dart';
import 'package:mini_pos_inventory/main.dart';
import 'package:mini_pos_inventory/shop.dart';

void main() {
  RowData item(String id, String name) => {
    'id': id,
    'name': name,
    'metal': 'Silver',
    'silverType': silverTypes.first,
    'grams': 0.0,
    'fixed': 125.0,
    'basis': 'none',
    'margin': 0.0,
    'extra': 0.0,
  };

  Future<void> openSell(WidgetTester tester, Shop shop) async {
    await tester.pumpWidget(RRJ(shop, (_) async {}));
    await tester.tap(find.text('Sell'));
    await tester.pumpAndSettle();
  }

  testWidgets('Delete item removes a whole multi-quantity quote line', (
    tester,
  ) async {
    final shop = Shop();
    final product = item('multi', 'Multi quantity piece');
    shop.products.add(product);
    shop
      ..add(product)
      ..add(product);

    await openSell(tester, shop);
    await tester.tap(find.text('Quote'));
    await tester.pumpAndSettle();
    expect(shop.cart, hasLength(1));
    expect(shop.cart.single['qty'], 2);

    await tester.tap(find.byTooltip('Delete item'));
    await tester.pumpAndSettle();

    expect(shop.cart, isEmpty);
  });

  testWidgets('Clear quote confirmation empties only the current cart', (
    tester,
  ) async {
    final shop = Shop();
    final saved = item('saved', 'Saved piece');
    final current = item('current', 'Current piece');
    shop.products.addAll([saved, current]);
    shop
      ..add(saved)
      ..freeze()
      ..add(current);

    await openSell(tester, shop);
    await tester.tap(find.text('Quote'));
    await tester.pumpAndSettle();
    expect(shop.cart, hasLength(1));
    expect(shop.quotes, hasLength(1));

    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();
    expect(find.text('Clear quote'), findsOneWidget);
    await tester.tap(find.text('Clear quote'));
    await tester.pumpAndSettle();

    expect(shop.cart, isEmpty);
    expect(shop.quotes, hasLength(1));
    expect(Shop.rows(shop.quotes.single['lines']).single['id'], 'saved');
  });

  testWidgets(
    'Delete quote confirmation removes only the selected saved quote',
    (tester) async {
      final shop = Shop();
      final first = item('first', 'First saved piece');
      final second = item('second', 'Second saved piece');
      final current = item('current', 'Current piece');
      shop.products.addAll([first, second, current]);
      shop
        ..add(first)
        ..freeze()
        ..add(second)
        ..freeze()
        ..add(current);

      await openSell(tester, shop);
      await tester.tap(find.text('Saved'));
      await tester.pumpAndSettle();
      expect(shop.quotes, hasLength(2));

      await tester.tap(find.byTooltip('Delete quote').first);
      await tester.pumpAndSettle();
      expect(find.text('Delete'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(shop.quotes, hasLength(1));
      expect(Shop.rows(shop.quotes.single['lines']).single['id'], 'first');
      expect(shop.cart, hasLength(1));
      expect(shop.cart.single['id'], 'current');
    },
  );

  testWidgets('Delete all quotes confirmation removes saved quotes only', (
    tester,
  ) async {
    final shop = Shop();
    final first = item('first', 'First saved piece');
    final second = item('second', 'Second saved piece');
    final current = item('current', 'Current piece');
    shop.products.addAll([first, second, current]);
    shop
      ..add(first)
      ..freeze()
      ..add(second)
      ..freeze()
      ..add(current);

    await openSell(tester, shop);
    await tester.tap(find.text('Saved'));
    await tester.pumpAndSettle();
    expect(shop.quotes, hasLength(2));

    await tester.tap(find.text('Delete all'));
    await tester.pumpAndSettle();
    expect(find.text('Delete all quotes'), findsOneWidget);
    await tester.tap(find.text('Delete all quotes'));
    await tester.pumpAndSettle();

    expect(shop.quotes, isEmpty);
    expect(shop.cart, hasLength(1));
    expect(shop.cart.single['id'], 'current');
  });
}
