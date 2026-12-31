import 'package:intl/intl.dart';
import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import 'shop.dart';

@JS('rrjNearby')
external JSPromise<JSAny?> _nearby(JSFunction read, JSFunction merge);

const _plum = Color(0xFF172D32);

Future<void> fileSync(
  BuildContext context,
  Shop shop,
  Future<void> Function(String) write,
  VoidCallback refresh,
) async {
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => _FileSyncPage(shop: shop, write: write, refresh: refresh),
    ),
  );
}

class _FileSyncPage extends StatefulWidget {
  const _FileSyncPage({
    required this.shop,
    required this.write,
    required this.refresh,
  });

  final Shop shop;
  final Future<void> Function(String) write;
  final VoidCallback refresh;

  @override
  State<_FileSyncPage> createState() => _FileSyncPageState();
}

class _FileSyncPageState extends State<_FileSyncPage> {
  bool busy = false;
  bool includeRates = false;
  String? message;

  Future<void> nearby() async {
    Future<JSString> receive(JSString raw) async {
      try {
        if (!mounted) return 'closed'.toJS;
        final incoming = Shop.load(raw.toDart);
        final staged = Shop.load(widget.shop.save());
        staged.merge(incoming.syncFile());
        final sender = jsonDecode(raw.toDart)['sender'] as String;
        staged.lastImport =
            '$sender · ${DateFormat("d MMM, h:mm a").format(DateTime.now())}';
        await widget.write(staged.save());
        widget.shop.products = staged.products;
        widget.shop.sales = staged.sales;
        widget.shop.quotes = staged.quotes;
        widget.shop.lastImport = staged.lastImport;
        widget.refresh();
        return 'ok'.toJS;
      } catch (_) {
        return 'error'.toJS;
      }
    }

    try {
      await _nearby(
        (() => widget.shop.syncFile().toJS).toJS,
        ((JSString data) => receive(data).toJS).toJS,
      ).toDart;
    } catch (_) {
      message = 'Nearby sync unavailable. Use LocalSend below.';
    }
    if (mounted) setState(() {});
  }

  Future<void> export({required bool share}) async {
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final text = widget.shop.syncFile();
      final file = web.File(
        [text.toJS].toJS,
        'RRJ-${DateFormat('yyyyMMdd-HHmmss').format(DateTime.now())}.json',
        web.FilePropertyBag(type: 'application/json'),
      );
      if (share &&
          web.window.navigator.canShare(web.ShareData(files: [file].toJS))) {
        await web.window.navigator
            .share(web.ShareData(files: [file].toJS))
            .toDart;
        if (mounted) {
          setState(
            () => message =
                'Share sheet closed. Confirm receipt on the other phone.',
          );
        }
      } else {
        _download(file);
        if (mounted) {
          setState(() => message = 'Backup downloaded to this device.');
        }
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => message =
              'Sharing unavailable or cancelled. Try Download backup and open the file in LocalSend.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _download(web.File file) {
    final url = web.URL.createObjectURL(file);
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
    anchor.href = url;
    anchor.download =
        'RRJ-${DateFormat('yyyyMMdd-HHmmss').format(DateTime.now())}.json';
    anchor.click();
    Future.delayed(
      const Duration(seconds: 30),
      () => web.URL.revokeObjectURL(url),
    );
  }

  Future<void> importFile() async {
    final input = web.document.createElement('input') as web.HTMLInputElement;
    input.type = 'file';
    input.accept = '.json,application/json';
    final selected = input.onChange.first;
    input.click();
    await selected;
    final files = input.files;
    if (files == null || files.length == 0) return;
    try {
      final source = await files.item(0)!.text().toDart;
      if (!mounted) return;
      await _previewImport(source.toDart);
    } catch (_) {
      if (mounted) {
        setState(
          () => message =
              'Could not read the file. Save it to Files and try again.',
        );
      }
    }
  }

  Future<void> _previewImport(String source) async {
    includeRates = false;
    String sender = 'Older RRJ file';
    String sent = '';
    late Shop incoming;
    late Shop proposed;
    try {
      final meta = jsonDecode(source);
      if (meta['sender'] is String) sender = meta['sender'];
      if (meta['sentAt'] != null) {
        sent = DateFormat(
          'd MMM, h:mm a',
        ).format(DateTime.parse(meta['sentAt']).toLocal());
      }
      incoming = Shop.load(Shop.load(source).syncFile());
      proposed = Shop.load(widget.shop.save());
      proposed.merge(incoming.exchange());
    } on Object catch (e) {
      setState(
        () =>
            message = 'This backup is invalid or conflicts with this shop: $e',
      );
      return;
    }

    final knownProducts = widget.shop.products.map((p) => p['id']).toSet();
    final knownQuotes = widget.shop.quotes.map((p) => p['id']).toSet();
    final addProducts = incoming.products
        .where((p) => p['deleted'] != true && !knownProducts.contains(p['id']))
        .length;
    final changed = proposed.products
        .where(
          (p) =>
              p['history'] != null &&
              knownProducts.contains(p['id']) &&
              jsonEncode(p['history']) !=
                  jsonEncode(
                    widget.shop.products.firstWhere(
                      (q) => q['id'] == p['id'],
                    )['history'],
                  ),
        )
        .toList();
    final removed = changed.where((p) => p['deleted'] == true).length;
    final addQuotes = proposed.quotes
        .where((p) => !knownQuotes.contains(p['id']))
        .length;
    final newSales = proposed.sales.length - widget.shop.sales.length;
    final updates = proposed.quotes
        .where(
          (q) =>
              knownQuotes.contains(q['id']) &&
              jsonEncode(q['history']) !=
                  jsonEncode(
                    widget.shop.quotes.firstWhere(
                      (old) => old['id'] == q['id'],
                    )['history'],
                  ),
        )
        .length;
    final adopt = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          scrollable: true,
          title: Text('From $sender $sent'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$addProducts new designs or categories and $addQuotes saved quotes will be added.',
              ),
              const Text(
                "Silver only. Gold and mixed-metal records are excluded.",
              ),
              if (newSales > 0 || updates > 0)
                Text('New sales: $newSales · Updated quotes: $updates'),
              if (changed.isNotEmpty)
                Text(
                  'Category updates: ${changed.length - removed} · Deletions: $removed',
                ),
              const SizedBox(height: 12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: includeRates,
                onChanged: !_validRates(incoming.rates, incoming.date)
                    ? null
                    : (value) =>
                          updateDialog(() => includeRates = value ?? false),
                title: Text(
                  _validRates(incoming.rates, incoming.date)
                      ? 'Use silver rate ₹${incoming.rates['Silver']}/g · ${incoming.date}'
                      : 'Keep this phone’s silver rate',
                ),
                subtitle: Text(
                  _validRates(incoming.rates, incoming.date)
                      ? 'Optional. Your current quote stays unchanged.'
                      : 'Only today’s positive rate can be imported.',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Import'),
            ),
          ],
        ),
      ),
    );
    if (adopt != true || !mounted) return;

    if (includeRates && !_validRates(incoming.rates, incoming.date)) {
      setState(
        () => message =
            'The backup date or rates are invalid. Nothing was imported.',
      );
      return;
    }
    setState(() {
      busy = true;
      message = null;
    });
    try {
      if (includeRates) {
        proposed.rates['Silver'] = incoming.rates['Silver']!;
        proposed.date = incoming.date;
      }
      proposed.lastImport =
          '$sender · ${DateFormat("d MMM, h:mm a").format(DateTime.now())}';
      await widget.write(proposed.save());
      widget.shop.lastImport = proposed.lastImport;
      widget.shop.products = proposed.products;
      widget.shop.quotes = proposed.quotes;
      widget.shop.sales = proposed.sales;
      if (includeRates) {
        widget.shop.rates = proposed.rates;
        widget.shop.date = proposed.date;
      }
      widget.refresh();
      if (mounted) {
        setState(() => message = 'Import complete. Your cart was preserved.');
      }
    } catch (e) {
      if (mounted) setState(() => message = 'Import could not be saved: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  bool _validRates(Map<String, double> rates, String date) {
    final rate = rates['Silver'];
    return date == DateFormat('yyyy-MM-dd').format(DateTime.now()) &&
        rate != null &&
        rate.isFinite &&
        rate > 0 &&
        rate <= 1000000;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFFAF9F6),
    appBar: AppBar(
      title: const Text('Sync devices'),
      backgroundColor: const Color(0xFFFAF9F6),
      foregroundColor: _plum,
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: _plum,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.sync_alt_rounded, color: Colors.white, size: 30),
              SizedBox(height: 12),
              Text(
                widget.shop.device,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Last import: ${widget.shop.lastImport ?? 'None'}\n\nOpen Nearby sync on both phones. Pair once per connection, then tap Sync now. Rates and drafts stay on each phone.',
                style: TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: busy ? null : nearby,
          icon: const Icon(Icons.qr_code_scanner),
          label: const Text('Nearby sync'),
        ),
        const SizedBox(height: 24),
        Text(
          'File transfer · LocalSend',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        _section(
          icon: Icons.outbox_rounded,
          title: 'Send silver records',
          detail:
              'Includes photos, pricing, tax settings, saved quotes and sales. Drafts and any quote or sale containing gold stay on this phone. Only share this unencrypted file with trusted phones.',
          child: FilledButton.icon(
            onPressed: busy ? null : () => export(share: true),
            icon: const Icon(Icons.ios_share_rounded),
            label: const Text('Send with LocalSend'),
          ),
          secondary: TextButton.icon(
            onPressed: busy ? null : () => export(share: false),
            icon: const Icon(Icons.download_rounded),
            label: const Text('Download backup'),
          ),
        ),
        const SizedBox(height: 14),
        _section(
          icon: Icons.move_to_inbox_rounded,
          title: 'Import from another phone',
          detail:
              '1. Receive the JSON file in LocalSend.  2. Choose it below.  3. Review what will be added.',
          child: OutlinedButton.icon(
            onPressed: busy ? null : importFile,
            icon: const Icon(Icons.upload_file_rounded),
            label: const Text('Choose backup file'),
          ),
        ),
        if (busy) ...[
          const SizedBox(height: 18),
          const Center(child: CircularProgressIndicator(color: _plum)),
        ],
        if (message != null) ...[
          const SizedBox(height: 18),
          Text(
            message!,
            style: TextStyle(
              color:
                  message!.startsWith('Could') ||
                      message!.startsWith('This') ||
                      message!.startsWith('The backup')
                  ? Colors.red.shade700
                  : _plum,
            ),
          ),
        ],
      ],
    ),
  );

  Widget _section({
    required IconData icon,
    required String title,
    required String detail,
    required Widget child,
    Widget? secondary,
  }) => Card(
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: const BorderSide(color: Color(0xFFE9DDE4)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: _plum),
              const SizedBox(width: 9),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            detail,
            style: const TextStyle(color: Color(0xFF625A60), height: 1.45),
          ),
          const SizedBox(height: 14),
          child,
          if (secondary != null) secondary,
        ],
      ),
    ),
  );
}
