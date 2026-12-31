import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';

final cipher = AesGcm.with256bits();
const maxBytes = 24000000;
Future<void> send(
  Socket sock,
  SecretKey key,
  String message,
  String role,
) async {
  final box = await cipher.encrypt(
    utf8.encode(message),
    secretKey: key,
    aad: utf8.encode(role),
  );
  final bytes = box.concatenation();
  if (bytes.length > maxBytes) throw Exception('Shop too large');
  sock.add((ByteData(4)..setUint32(0, bytes.length)).buffer.asUint8List());
  sock.add(bytes);
  await sock.flush();
}

Future<String> receive(Socket sock, SecretKey key, String role) async {
  final buffer = BytesBuilder(copy: false);
  int? size;
  await for (final bytes in sock.timeout(const Duration(seconds: 20))) {
    buffer.add(bytes);
    if (size == null && buffer.length >= 4) {
      final all = buffer.takeBytes();
      size = ByteData.sublistView(all).getUint32(0);
      if (size > maxBytes || size < 28) throw const FormatException();
      buffer.add(all.sublist(4));
    }
    if (size != null && buffer.length >= size) {
      final box = SecretBox.fromConcatenation(
        buffer.takeBytes(),
        nonceLength: 12,
        macLength: 16,
      );
      return utf8.decode(
        await cipher.decrypt(box, secretKey: key, aad: utf8.encode(role)),
      );
    }
  }
  throw const FormatException();
}

bool local(InternetAddress addr) {
  if (addr.type != InternetAddressType.IPv4) return false;
  final b = addr.rawAddress;
  return b[0] == 10 ||
      b[0] == 192 && b[1] == 168 ||
      b[0] == 172 && b[1] >= 16 && b[1] <= 31;
}
