import 'package:intl/intl.dart';
import 'shop.dart';

String money(num n) => NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
).format(n);
String numText(num n) => NumberFormat('0.#########', 'en_US').format(n);
String rule(RowData p) =>
    baseRule(p) +
    ((p['discount'] ?? 0) > 0 ? ' · ${numText(p["discount"])}% off' : '');
String baseRule(RowData p) => p['fixed'] != null
    ? '${money(p["fixed"])} per piece'
    : '${numText(p["margin"])}% margin${p["basis"] == "none" ? "" : "  +  ${money(p["extra"])} / ${p["basis"]}"}';
String silverDetail(RowData p) =>
    '${p["silverType"]} · ${rule(p)}${p["fixed"] == null ? "\n${numText(p["grams"])} g at ${money(p["rate"])}/g" : ""}';
