import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mini_pos_inventory/shop.dart';

void main() {
  test(
    'photo edits and removal survive offline storage and duplicate imports',
    () {
      String photo(String name) =>
          base64Encode(File('imagery/$name.jpg').readAsBytesSync());
      final a = Shop(), b = Shop();
      a.products.add({
        'id': 'j',
        'name': 'Jhumka',
        'metal': 'Silver',
        'silverType': silverTypes.first,
        'fixed': 750.0,
        'basis': 'none',
        'margin': 0.0,
        'extra': 0.0,
        'photo': photo('earrings'),
      });
      for (final value in [photo('earrings'), photo('ring'), null]) {
        a.revise(a.products.last, {'photo': value});
        final data = Shop.load(a.save()).exchange();
        b.merge(data);
        b.merge(data);
        expect(
          b.products.singleWhere((p) => p['id'] == 'j')['photo'] == value,
          true,
        );
      }
    },
  );

  test('parallel edits conflict without overwriting a local rule', () {
    final p = <String, dynamic>{
      'name': 'Kara',
      'metal': 'Silver',
      'silverType': silverTypes.first,
      'id': 'k',
      'fixed': 100.0,
      'basis': 'none',
      'margin': 0.0,
      'extra': 0.0,
    };
    final left = Shop()..products.add(p);
    final right = Shop.load(left.save());
    left.revise(p, {'discount': 10.0});
    right.revise(right.products.last, {'discount': 20.0});
    expect(() => left.merge(right.exchange()), throwsStateError);
    expect(silverPrice(left.products.last), 90);
  });
}
