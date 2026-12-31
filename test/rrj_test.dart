import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_pos_inventory/shop.dart';
import 'package:mini_pos_inventory/main.dart';
import 'package:mini_pos_inventory/wire.dart';

void main() {
  test(
    'local deletion survives reload and stale exchange without deleting on peer',
    () {
      final a = Shop();
      a.rates['22K Gold'] = 8000;
      a.add(a.products.first);
      a.freeze();
      final b = Shop.load(a.save());
      b.deleteSaved(b.quotes.first);
      final restarted = Shop.load(b.save())..merge(a.exchange());
      expect(restarted.quotes, isEmpty);
      a.merge(restarted.exchange());
      expect(a.quotes, hasLength(1));
    },
  );

  test('a conflicting quote also rejects staged designs', () {
    final a = Shop();
    a.rates[metals.first] = 8000;
    a.add(a.products.first);
    a.freeze();
    final b = Shop.load(a.save());
    b.products.add({...b.products.first, 'id': 'extra'});
    b.quotes.first['time'] = '2026-01-01T00:00:00';
    final before = a.save();
    expect(() => a.merge(b.exchange()), throwsStateError);
    expect(a.save(), before);
  });

  test(
    'two independent additions converge and conflicting imports are atomic',
    () {
      final a = Shop(), b = Shop();
      a.products.add({...a.products.first, 'id': 'a'});
      b.products.add({...b.products.first, 'id': 'b'});
      a.merge(b.exchange());
      b.merge(a.exchange());
      expect(a.products.length, 8);
      expect(b.products.length, 8);
      b.products.add({...b.products.first, 'id': 'new'});
      b.products.first['name'] = 'different';
      final before = a.save();
      expect(() => a.merge(b.exchange()), throwsStateError);
      expect(a.save(), before);
    },
  );

  test('rates and quotes persist, frozen quotes stay independent', () {
    final a = Shop();
    a.rates[metals.first] = 8000;
    a.add(a.products.first);
    a.add(a.products.first);
    expect(total(a.cart), 57200);
    a.freeze();
    a.rates[metals.first] = 7000;
    final b = Shop.load(a.save());
    expect(total(Shop.rows(b.quotes.single['lines'])), 57200);
    b.merge(a.exchange());
    expect(b.quotes.length, 1);
    expect(b.products.length, 6);
    expect(b.rates[metals.first], 7000);
  });
  test(
    'encrypted exchange over a real loopback socket',
    () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final key = await cipher.newSecretKey();
      final host = server.first.then((peer) async {
        final incoming = await receive(peer, key, 'scan');
        await send(peer, key, incoming, 'show');
        await peer.close();
        peer.destroy();
      });
      final client = await Socket.connect(server.address, server.port);
      final snapshot = Shop().exchange();
      await send(client, key, snapshot, 'scan');
      expect(await receive(client, key, 'show'), snapshot);
      await host;
      client.destroy();
      await server.close();
    },
    timeout: const Timeout(Duration(seconds: 10)),
  );
  testWidgets('phone catalogue to saved quote', (t) async {
    t.view.physicalSize = const Size(375, 812);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final shop = Shop();
    await t.pumpWidget(RRJ(shop, (_) async {}));
    await t.tap(find.byTooltip('Edit rates'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField).first, '8000');
    await t.tap(find.text('Save rates'));
    await t.pumpAndSettle();
    await t.tap(find.text('Sell'));
    await t.pumpAndSettle();
    await t.tap(find.text('All designs'));
    await t.pumpAndSettle();
    await t.tap(find.text('Silver anklet'));
    await t.pumpAndSettle();
    await t.tap(find.text('Add to quote'));
    await t.pumpAndSettle();
    await t.tap(find.text('Quote'));
    await t.pumpAndSettle();
    await t.tap(find.text('Save quotation'));
    await t.pumpAndSettle();
    expect(find.text('Saved quotes'), findsOneWidget);
    expect(shop.quotes.length, 1);
  });
}
