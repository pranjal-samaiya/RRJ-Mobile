import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cryptography/cryptography.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'shop.dart';
import 'wire.dart';

Future<void> pair(
  BuildContext context,
  Shop s,
  Future<void> Function() save,
) async {
  await Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => Exchange(s, save)),
  );
}

class Exchange extends StatefulWidget {
  final Shop shop;
  final Future<void> Function() save;
  const Exchange(this.shop, this.save, {super.key});
  @override
  State<Exchange> createState() => _Exchange();
}

class _Exchange extends State<Exchange> {
  ServerSocket? listener;
  Socket? peer;
  bool scanning = false, busy = false;
  String? invite;
  String status =
      'Connect both phones to the same Wi-Fi. Show a code on one and scan it on the other. Only share with a trusted phone.';
  void stop() {
    listener?.close();
    peer?.destroy();
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }

  Future<void> run(String? code) async {
    if (busy) return;
    setState(() {
      scanning = false;
      busy = true;
      status = 'Connecting…';
    });
    try {
      final hosting = code == null;
      late SecretKey key;
      if (hosting) {
        final interfaces = await NetworkInterface.list(
          type: InternetAddressType.IPv4,
        );
        final addresses = interfaces
            .expand((n) => n.addresses)
            .where(local)
            .toList();
        if (addresses.isEmpty || !mounted) throw const FormatException();
        final addr = addresses.length == 1
            ? addresses.single
            : await showDialog<InternetAddress>(
                context: context,
                builder: (c) => SimpleDialog(
                  title: const Text('Choose your Wi-Fi address'),
                  children: [
                    for (final a in addresses)
                      SimpleDialogOption(
                        onPressed: () => Navigator.pop(c, a),
                        child: Text(a.address),
                      ),
                  ],
                ),
              );
        if (addr == null || !mounted) return;
        key = await cipher.newSecretKey();
        listener = await ServerSocket.bind(addr, 0);
        final qr = jsonEncode([
          'rrj1',
          addr.address,
          listener!.port,
          base64Encode(await key.extractBytes()),
        ]);
        if (!mounted) return;
        setState(() {
          invite = qr;
          status = 'Scan within two minutes. Keep this code private.';
        });
        peer = await listener!.first.timeout(const Duration(minutes: 2));
        await listener!.close();
      } else {
        final data = jsonDecode(code);
        if (data[0] != 'rrj1') throw const FormatException();
        final addr = InternetAddress(data[1]);
        if (!local(addr)) throw const FormatException();
        key = SecretKey(base64Decode(data[3]));
        peer = await Socket.connect(
          addr,
          data[2],
          timeout: const Duration(seconds: 10),
        );
      }
      if (!mounted) return;
      setState(() {
        invite = null;
        status = 'Exchanging designs and saved quotes…';
      });
      final socket = peer!;
      final outgoing = widget.shop.exchange();
      if (!hosting) await send(socket, key, outgoing, 'scan');
      final incoming = await receive(socket, key, hosting ? 'scan' : 'show');
      if (!mounted) return;
      widget.shop.merge(incoming);
      await widget.save();
      if (hosting) await send(socket, key, outgoing, 'show');
      await socket.close();
      if (mounted) {
        setState(
          () => status =
              'Exchange complete. Check the catalogue and saved quotes.',
        );
      }
    } on StateError {
      if (mounted) {
        setState(
          () => status =
              'Exchange stopped. A saved record differs on these phones. Neither version was overwritten.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => status =
              'Exchange interrupted. Check Wi-Fi, permissions and the 24 MB transfer limit, then try a fresh code.',
        );
      }
    } finally {
      stop();
      if (mounted) {
        setState(() {
          busy = false;
          invite = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Exchange with a phone')),
    body: scanning
        ? MobileScanner(
            onDetect: (capture) {
              final code = capture.barcodes.firstOrNull?.rawValue;
              if (code != null && scanning) run(code);
            },
          )
        : ListView(
            padding: const EdgeInsets.all(22),
            children: [
              Text(status, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 24),
              if (invite != null)
                Center(
                  child: QrImageView(
                    data: invite!,
                    size: 260,
                    backgroundColor: Colors.white,
                  ),
                ),
              if (!busy) ...[
                FilledButton(
                  onPressed: () => run(null),
                  child: const Text('Show code'),
                ),
                OutlinedButton(
                  onPressed: () => setState(() => scanning = true),
                  child: const Text('Scan code'),
                ),
              ],
              const SizedBox(height: 20),
              const Text(
                'Both devices receive all designs, photos and saved estimates. Rates and unfinished quotes stay on this phone. Repeat to exchange new records.',
              ),
            ],
          ),
  );
}
