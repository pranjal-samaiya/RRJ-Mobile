import 'sold.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';
import 'shop.dart';
import 'silver.dart';
import 'pricing_labels.dart';
import 'home.dart';
import 'manage_categories.dart';
import 'file_sync_stub.dart' if (dart.library.js_interop) 'file_sync.dart';
import 'showroom.dart';
import 'pair_stub.dart' if (dart.library.io) 'pair.dart';

enum Mode { home, sell, manage }

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) Hive.init((await getApplicationDocumentsDirectory()).path);
  final box = await Hive.openBox<String>('rrj1');
  final saved = box.get('shop');
  final shop = saved == null ? Shop() : Shop.load(saved);
  if (saved == null || !saved.contains('"device":')) {
    await box.put('shop', shop.save());
  }
  runApp(RRJ(shop, (data) => box.put('shop', data)));
}

String cash(num value) => NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
).format(value);
const plum = Color(0xff172d32);

class RRJ extends StatelessWidget {
  final Shop shop;
  final Future<void> Function(String) write;
  const RRJ(this.shop, this.write, {super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'RRJ Showroom',
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: plum, primary: plum),
      scaffoldBackgroundColor: const Color(0xfffaf9f6),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: Color(0xffdbe9e6),
        height: 68,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: plum,
        foregroundColor: Colors.white,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    ),
    home: Counter(shop, write),
  );
}

class Counter extends StatefulWidget {
  final Shop shop;
  final Future<void> Function(String) write;
  const Counter(this.shop, this.write, {super.key});
  @override
  State<Counter> createState() => _Counter();
}

class _Counter extends State<Counter> {
  Shop get s => widget.shop;
  Mode mode = Mode.home;
  void choose(Mode next) => setState(() {
    mode = next;
    tab = 0;
  });
  int tab = 0;
  bool recording = false;
  String get today => DateFormat('yyyy-MM-dd').format(DateTime.now());
  void message(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
  Future<void> save() async {
    setState(() {});
    try {
      await widget.write(s.save());
    } catch (_) {
      if (mounted) message('Not saved. Check free space and try again.');
      rethrow;
    }
  }

  Future<void> editor({RowData? product, bool rates = false}) async {
    const metal = 'Silver';
    final fields = rates
        ? {
            for (final m in const ['Silver'])
              m: s.date != today || s.rates[m] == 0
                  ? ''
                  : s.rates[m].toString(),
          }
        : {
            'Weight (g)': product!['grams'].toString(),
            'Making (%)': product['making'].toString(),
          };
    final key = GlobalKey<FormState>();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => StatefulBuilder(
        builder: (c, refresh) {
          final rate = s.rates[metal]!;
          final grams = double.tryParse(fields['Weight (g)'] ?? '') ?? 0;
          final making = double.tryParse(fields['Making (%)'] ?? '') ?? 0;
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              22,
              24,
              22,
              MediaQuery.viewInsetsOf(c).bottom + 32,
            ),
            child: Form(
              key: key,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    rates ? 'Silver rate · ₹ per gram' : product!['name'],
                    style: Theme.of(c).textTheme.headlineSmall,
                  ),
                  if (rates)
                    const Text(
                      'Existing quotes keep their prices until you approve an update.',
                    ),
                  for (final k in fields.keys)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: TextFormField(
                        initialValue: fields[k],
                        decoration: InputDecoration(labelText: k),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (v) => refresh(() => fields[k] = v.trim()),
                        validator: (v) {
                          final t = v!.trim();
                          if (rates && t.isEmpty) {
                            return 'Enter today’s silver rate';
                          }
                          final x = double.tryParse(t);
                          if (x == null ||
                              !x.isFinite ||
                              x < 0 ||
                              x > 1000000 ||
                              (x == 0 && k != 'Making (%)') ||
                              !RegExp(r'^\d+(\.\d{1,3})?$').hasMatch(t)) {
                            return 'Enter a valid amount (up to 3 decimals)';
                          }
                          return null;
                        },
                      ),
                    ),
                  if (product != null &&
                      grams.isFinite &&
                      making.isFinite &&
                      grams >= 0 &&
                      grams <= 1000000 &&
                      making >= 0 &&
                      making <= 1000000)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        '$metal  ·  ${cash(rate)}/g\nMetal ${cash(grams * rate)}  +  making ${cash(amount(grams, rate, making) - grams * rate)}\n${cash(amount(grams, rate, making))}  before tax',
                        style: const TextStyle(fontSize: 17, height: 1.7),
                      ),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () {
                      if (key.currentState!.validate()) Navigator.pop(c, true);
                    },
                    child: Text(rates ? 'Save rates' : 'Add to quote'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (ok != true || !mounted) return;
    if (rates) {
      for (final m in const ['Silver']) {
        s.rates[m] = double.tryParse(fields[m]!) ?? 0;
      }
      s.date = today;
    } else {
      final p = {
        ...product!,
        'grams': double.parse(fields['Weight (g)']!),
        'making': double.parse(fields['Making (%)']!),
      };
      s.add(p);
      message('Added to quote');
    }
    await save();
  }

  String summary(List<RowData> lines) => [
    tab == 3 ? 'RRJ · Sale before tax' : 'RRJ · Estimate before tax',
    for (final p in lines)
      if (p.containsKey('silverType'))
        "${p['qty']} × ${p['name']} · ${silverDetail(p)} = ${cash(total([p]))}"
      else
        "${p['qty']} × ${p['name']} · ${p['metal']} · ${p['grams']}g at ${cash(p['rate'])}/g + ${p['making']}% making = ${cash(total([p]))}",
    'Total ${cash(total(lines))}',
  ].join('\n');
  Future<void> confirmRemoval({bool draft = false, RowData? quote}) async {
    final action = draft
        ? 'Clear quote'
        : quote == null
        ? 'Delete all quotes'
        : 'Delete';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          draft
              ? 'Clear current quote?'
              : quote == null
              ? 'Delete all ${s.quotes.length} saved quotes?'
              : 'Delete this saved quote?',
        ),
        content: Text(
          draft
              ? 'All items will be removed. Saved quotes will stay unchanged.'
              : '${quote == null ? "" : "${cash(total(Shop.rows(quote['lines'])))} · ${DateFormat('d MMM yyyy, h:mm a').format(DateTime.parse(quote['time']))}\n\n"}This deletes saved data on this device only. Your current quote will stay unchanged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(c).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(c, true),
            child: Text(action),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    if (draft) {
      s.cart.clear();
    } else {
      s.deleteSaved(quote);
    }
    await save();
  }

  Widget priceNotice(List<RowData> lines, RowData? q) {
    final updated = s.repriced(lines);
    final changed = [
      for (int i = 0; i < lines.length; i++)
        if (lines[i]['rate'] != updated[i]['rate']) i,
    ];
    if (changed.isEmpty || s.date != today) return const SizedBox.shrink();
    return Card(
      color: const Color(0xffffefd2),
      child: ListTile(
        title: const Text(
          'Price changed · Review',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text('${cash(total(lines))} → ${cash(total(updated))}'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          final yes = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              scrollable: true,
              title: const Text('Update quotation price?'),
              content: Text(
                [
                  'Only the listed rates will change.',
                  for (final i in changed)
                    "${lines[i]['name']} · ₹${lines[i]['rate']} → ₹${updated[i]['rate']}/g",
                  'Total: ${cash(total(lines))} → ${cash(total(updated))}',
                ].join('\n\n'),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Keep original'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Update price'),
                ),
              ],
            ),
          );
          if (yes == true && mounted) {
            s.updatePrice(q, updated);
            await save();
          }
        },
      ),
    );
  }

  Future<void> completeSale(RowData? q) async {
    final lines = q == null ? s.cart : Shop.rows(q['lines']);
    final different =
        s.date == today &&
        s
            .repriced(lines)
            .asMap()
            .entries
            .any((e) => e.value['rate'] != lines[e.key]['rate']);
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Record this sale?'),
        content: Text(
          '${different ? "Rates changed. This uses the original quote. Cancel and review to update it first.\n\n" : ""}Record ${cash(total(lines))} before tax in today’s sales? The sale price will be final.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Confirm sale'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    if (recording) return;
    setState(() => recording = true);
    final staged = Shop.load(s.save());
    staged.sell(
      q == null ? null : staged.quotes.firstWhere((v) => v['id'] == q['id']),
    );
    try {
      await widget.write(staged.save());
    } catch (_) {
      if (mounted) {
        setState(() => recording = false);
        message('Sale not saved. Please try again.');
      }
      return;
    }
    s.sales = staged.sales;
    s.quotes = staged.quotes;
    s.cart = staged.cart;
    if (mounted) {
      setState(() {
        recording = false;
        tab = 3;
      });
    }
  }

  Widget receipt(
    List<RowData> lines, {
    bool edit = false,
    RowData? quote,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, p) in lines.indexed)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        "${p['qty']} × ${p['name']}   ·   ${cash(total([p]))}",
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                        ),
                      ),
                    ),
                    if (edit)
                      IconButton(
                        tooltip: 'Delete item',
                        color: Theme.of(context).colorScheme.error,
                        onPressed: () {
                          lines.removeAt(i);
                          save();
                        },
                        icon: const Icon(Icons.delete_outline),
                      ),
                  ],
                ),
                Text(
                  p.containsKey("silverType")
                      ? silverDetail(p)
                      : "${p['metal']} · ${p['grams']} g × ${cash(p['rate'])}/g\nMaking ${p['making']}% per piece",
                ),
                if (edit)
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Remove one',
                        onPressed: () {
                          if (p['qty'] == 1) {
                            lines.removeAt(i);
                          } else {
                            p['qty']--;
                          }
                          save();
                        },
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      Text("${p['qty']}"),
                      IconButton(
                        tooltip: 'Add one',
                        onPressed: () {
                          p['qty']++;
                          save();
                        },
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Text(
          'Before tax   ${cash(total(lines))}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
      if (edit || quote != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: FilledButton.icon(
            onPressed: () => completeSale(quote),
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('Mark as sold'),
          ),
        ),
      if (edit)
        OutlinedButton(
          onPressed: () {
            s.freeze();
            tab = 2;
            save();
          },
          child: const Text('Save quotation'),
        ),
      TextButton.icon(
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: summary(lines)));
          if (mounted) message(tab == 3 ? 'Sale copied' : 'Quotation copied');
        },
        icon: const Icon(Icons.copy),
        label: const Text('Copy for WhatsApp'),
      ),
    ],
  );
  @override
  Widget build(BuildContext context) => AbsorbPointer(
    absorbing: recording,
    child: Scaffold(
      appBar: AppBar(
        leading: mode == Mode.home
            ? null
            : IconButton(
                tooltip: 'Home',
                icon: const Icon(Icons.home_outlined),
                onPressed: () => choose(Mode.home),
              ),
        title: Text(switch (mode) {
          Mode.home => 'RRJ Showroom',
          Mode.sell => 'Sell',
          Mode.manage => 'Manage Categories',
        }, style: const TextStyle(fontSize: 18)),
        actions: mode != Mode.home
            ? null
            : [
                if (kIsWeb)
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    icon: const Icon(Icons.sync),
                    label: const Text('Sync'),
                    onPressed: () => fileSync(context, s, widget.write, () {
                      if (mounted) setState(() {});
                    }),
                  ),
                if (!kIsWeb)
                  IconButton(
                    tooltip: 'Exchange designs and quotes',
                    icon: const Icon(Icons.qr_code_2),
                    onPressed: () => pair(context, s, save),
                  ),
                IconButton(
                  tooltip: 'Edit rates',
                  icon: const Text(
                    'Rates',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: () => editor(rates: true),
                ),
              ],
      ),
      body: SafeArea(
        child: mode == Mode.home
            ? ShowroomHome(
                onSell: () => choose(Mode.sell),
                onManage: () => choose(Mode.manage),
              )
            : mode == Mode.manage
            ? ManageCategories(shop: s, save: save)
            : tab == 0
            ? SellHome(
                shop: s,
                save: save,

                openQuote: () => setState(() => tab = 1),
                catalogue: () => Showroom(
                  products: s.products
                      .where(
                        (p) =>
                            !p.containsKey("silverType") &&
                            p["metal"] == "Silver",
                      )
                      .toList(),
                  rates: s.date == today
                      ? Map.fromEntries(
                          s.rates.entries.where(
                            (e) => e.key == "Silver" && e.value > 0,
                          ),
                        )
                      : {},

                  onSelect: (p) async {
                    if (s.date != today || s.rates[p['metal']] == 0) {
                      message('Go to Home → Edit rates to set today’s rate.');
                      return;
                    }
                    if (mounted &&
                        s.date == today &&
                        s.rates[p['metal']]! > 0) {
                      editor(product: p);
                    }
                  },
                ),
              )
            : tab == 3
            ? SoldView(sales: s.sales, receipt: (lines) => receipt(lines))
            : ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tab == 1 ? 'Current quote' : 'Saved quotes',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      if (tab == 1 ? s.cart.isNotEmpty : s.quotes.isNotEmpty)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: Theme.of(
                              context,
                            ).colorScheme.error,
                          ),
                          onPressed: () => confirmRemoval(draft: tab == 1),
                          icon: const Icon(Icons.delete_outline),
                          label: Text(tab == 1 ? 'Clear all' : 'Delete all'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (tab == 1)
                    if (s.cart.isEmpty)
                      const Text('Choose a piece from Sell to begin.')
                    else ...[
                      priceNotice(s.cart, null),
                      receipt(s.cart, edit: true),
                    ],
                  if (tab == 2 && s.quotes.isNotEmpty)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Pending quotes. Tap a quote to review it or mark it as sold.',
                      ),
                    ),
                  if (tab == 2)
                    if (s.quotes.isEmpty)
                      const Text('Save a quote to finish the sale later.')
                    else
                      for (final q in s.quotes) ...[
                        priceNotice(Shop.rows(q['lines']), q),
                        Card(
                          key: ValueKey(q['id']),
                          child: ExpansionTile(
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.expand_more),
                                IconButton(
                                  tooltip: 'Delete quote',
                                  color: Theme.of(context).colorScheme.error,
                                  onPressed: () => confirmRemoval(quote: q),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                              ],
                            ),
                            title: Text(cash(total(Shop.rows(q['lines'])))),
                            subtitle: Text(
                              DateFormat(
                                'd MMM yyyy · h:mm a',
                              ).format(DateTime.parse(q['time'])),
                            ),
                            childrenPadding: const EdgeInsets.all(12),
                            children: [
                              receipt(Shop.rows(q['lines']), quote: q),
                            ],
                          ),
                        ),
                      ],
                ],
              ),
      ),
      bottomNavigationBar: mode != Mode.sell
          ? null
          : NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: (i) => setState(() => tab = i),
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.diamond_outlined),
                  label: 'Browse',
                ),
                NavigationDestination(
                  icon: Badge.count(
                    count: s.cart.length,
                    isLabelVisible: s.cart.isNotEmpty,
                    child: const Icon(Icons.shopping_bag_outlined),
                  ),
                  label: 'Quote',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.bookmark_outline),
                  label: 'Saved',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.receipt_long_outlined),
                  label: 'Sold',
                ),
              ],
            ),
    ),
  );
}
