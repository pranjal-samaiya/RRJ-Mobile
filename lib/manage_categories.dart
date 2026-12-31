import 'visual.dart';
import 'package:flutter/material.dart';
import 'shop.dart';
import 'pricing_labels.dart' show rule;
import 'category_form.dart';

class ManageCategories extends StatefulWidget {
  final Shop shop;
  final Future<void> Function() save;
  const ManageCategories({super.key, required this.shop, required this.save});
  @override
  State<ManageCategories> createState() => _ManageCategories();
}

class _ManageCategories extends State<ManageCategories> {
  String page = 'Silver';
  Shop get shop => widget.shop;
  void go(String next) => setState(() => page = next);
  List<RowData> items(String type) => shop.products
      .where((p) => p['silverType'] == type && p['deleted'] != true)
      .toList();
  Future<void> create([RowData? old]) async {
    final type = page;
    final result = await createCategory(
      context,
      type,
      items(
        type,
      ).where((p) => p != old).map((p) => p['name'] as String).toList(),
      initial: old,
    );
    if (result == null || !mounted) return;
    if (old != null) {
      shop.revise(old, result);
    } else {
      shop.products.insert(0, {
        ...result,
        'id': id(),
        'silverType': type,
        'metal': 'Silver',
      });
    }
    await widget.save();
  }

  Future<void> remove(RowData p) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Delete ${p["name"]}?'),
        content: const Text(
          'This removes the category from Sell. Your current and saved quotes stay unchanged. The deletion will be included in your next export.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete category'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      shop.revise(p, {'deleted': true});
      await widget.save();
    }
  }

  Widget menu(RowData category) => PopupMenuButton<String>(
    tooltip: 'Manage ${category["name"]}',
    icon: const Icon(Icons.more_vert),
    onSelected: (action) =>
        action == 'edit' ? create(category) : remove(category),
    itemBuilder: (_) => [
      const PopupMenuItem(value: 'edit', child: Text('Edit')),
      const PopupMenuItem(value: 'delete', child: Text('Delete')),
    ],
  );
  @override
  Widget build(BuildContext context) {
    final root = page == 'Silver';
    return ListView(
      key: ValueKey(page),
      padding: const EdgeInsets.all(18),
      children: [
        if (!root)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.arrow_back),
            title: Text('Silver'),
            onTap: () => go('Silver'),
          ),
        Text(page, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 16),
        if (root) ...[
          for (final (i, type) in silverTypes.indexed)
            CollectionRow(
              type,
              '${items(type).length} categories',
              typeAssets[i],
              () => go(type),
              photo: cover(items(type)),
            ),
        ] else ...[
          FilledButton.icon(
            onPressed: create,
            icon: const Icon(Icons.add),
            label: const Text('Add category'),
          ),
          const SizedBox(height: 18),
          CategoryGrid(
            items(page),
            create,
            (p) =>
                rule(p) +
                ((p['taxPercent'] ?? 0) > 0
                    ? ' · Tax ${p["taxPercent"]}% (stored only)'
                    : ''),
            menu: menu,
          ),
        ],
      ],
    );
  }
}
