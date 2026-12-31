import 'visual.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'shop.dart';

import 'pricing_labels.dart';

class SellHome extends StatefulWidget {
  final Shop shop;
  final Future<void> Function() save;
  final VoidCallback openQuote;
  final Widget Function() catalogue;
  const SellHome({
    super.key,
    required this.shop,
    required this.save,

    required this.openQuote,
    required this.catalogue,
  });
  @override
  State<SellHome> createState() => _SellHome();
}

class _SellHome extends State<SellHome> {
  String page = 'Silver';
  Shop get shop => widget.shop;
  bool get current =>
      shop.date == DateFormat('yyyy-MM-dd').format(DateTime.now()) &&
      shop.rates['Silver']! > 0;
  void go(String next) => setState(() => page = next);
  List<RowData> items(String type) => shop.products
      .where((p) => p['silverType'] == type && p['deleted'] != true)
      .toList();
  Future<void> sell(RowData p) async {
    final fixed = p['fixed'] != null;

    if (!mounted) return;
    if (!fixed && !current) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Go to Home → Edit rates to set today’s silver rate.'),
        ),
      );
      return;
    }
    final rate = fixed ? 0.0 : shop.rates['Silver']!;
    String input = '';
    final line = await showModalBottomSheet<RowData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, refresh) {
          final grams = double.tryParse(input) ?? 0.0;
          final valid =
              fixed ||
              RegExp(r'^\d+(\.\d{0,3})?$').hasMatch(input) &&
                  grams > 0 &&
                  grams <= 1000000;
          final selected = {...p, 'grams': grams, 'rate': rate};
          final adjusted = grams * (1 + p['margin'] / 100);
          final extra = p['extra'] * (p['basis'] == 'gram' ? grams : 1);
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              22,
              24,
              22,
              MediaQuery.viewInsetsOf(c).bottom + 32,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    if (p['photo'] != null) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox.square(
                          dimension: 80,
                          child: PiecePhoto(photo: p['photo']),
                        ),
                      ),
                      const SizedBox(width: 14),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(page),
                          Text(
                            p['name'],
                            style: Theme.of(c).textTheme.headlineMedium,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (!fixed)
                  TextField(
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Weight per piece',
                      suffixText: 'g',
                      errorText: !valid && input.isNotEmpty
                          ? 'Enter positive grams with up to 3 decimals'
                          : null,
                    ),
                    onChanged: (v) => refresh(() => input = v.trim()),
                  ),
                const SizedBox(height: 18),
                Text(
                  valid ? money(silverPrice(selected)) : '—',
                  style: Theme.of(c).textTheme.headlineLarge,
                ),
                Text('Estimate before tax · One piece'),
                const Divider(height: 28),
                Text(rule(p)),
                if (valid && !fixed) ...[
                  Text(
                    '${numText(grams)} g + ${numText(p["margin"])}% = ${numText(adjusted)} g',
                  ),
                  Text(
                    '${numText(adjusted)} g × ₹${numText(rate)}/g = ${money(adjusted * rate)}',
                  ),
                  if (p['basis'] != 'none')
                    Text(
                      'Extra · ${p["basis"] == "gram" ? "${numText(grams)} g" : "1 piece"} × ${money(p["extra"])} = ${money(extra)}',
                    ),
                ],
                if (valid && (p['discount'] ?? 0) > 0)
                  Text(
                    'Before discount ${money(silverBase(selected))} · Save ${money(silverBase(selected) - silverPrice(selected))}',
                  ),
                const SizedBox(height: 22),
                FilledButton(
                  onPressed: valid ? () => Navigator.pop(c, selected) : null,
                  child: const Text('Add to quote'),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (line == null || !mounted) return;
    if (!fixed && (!current || rate != shop.rates['Silver'])) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Rate changed. Reopen the category.')),
      );
      return;
    }
    shop.add(line);
    await widget.save();
    if (mounted) widget.openQuote();
  }

  @override
  Widget build(BuildContext context) {
    final home = page == 'Silver', designs = page == 'All designs';
    return Column(
      children: [
        if (!home)
          ListTile(
            leading: const Icon(Icons.arrow_back),
            title: Text('Silver'),
            onTap: () => go('Silver'),
          ),
        Expanded(
          child: designs
              ? widget.catalogue()
              : ListView(
                  key: ValueKey(page),
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
                  children: [
                    Text(
                      home ? 'Silver' : page,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 20),
                    if (home) ...[
                      for (final (i, type) in silverTypes.indexed)
                        CollectionRow(
                          type,
                          items(type).isEmpty
                              ? 'No categories yet'
                              : '${items(type).length} available',
                          typeAssets[i],
                          () => go(type),
                          photo: cover(items(type)),
                        ),
                      CollectionRow(
                        'All designs',
                        'Individual silver pieces',
                        'pearl',
                        () => go('All designs'),
                      ),
                    ] else ...[
                      if (items(page).isEmpty)
                        const Text(
                          'No categories yet. Go to Home → Manage Categories to add one.',
                        ),
                      CategoryGrid(
                        items(page),
                        sell,
                        (p) => p['fixed'] == null
                            ? 'By weight'
                            : money(silverPrice(p)),
                      ),
                    ],
                    const Divider(height: 36),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Silver rate today'),
                      subtitle: Text(
                        current
                            ? '₹${numText(shop.rates["Silver"]!)}/g'
                            : 'Set today’s rate from Home',
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
