import 'dart:convert';
import 'package:flutter/material.dart';
import 'shop.dart';

const ink = Color(0xff172d32);
const brass = Color(0xff916b37);
String? cover(List<RowData> items) {
  for (final p in items) {
    if (p['photo'] is String && p['photo'].isNotEmpty) return p['photo'];
  }
  return null;
}

class PiecePhoto extends StatelessWidget {
  final String? photo, asset;
  const PiecePhoto({super.key, this.photo, this.asset});
  @override
  Widget build(BuildContext context) {
    Widget fallback() => asset != null
        ? Image.asset('imagery/$asset.jpg', fit: BoxFit.cover)
        : const ColoredBox(
            color: Color(0xffe8eeec),
            child: Center(
              child: Icon(
                Icons.diamond_outlined,
                size: 46,
                color: Color(0xff597375),
              ),
            ),
          );
    if (photo == null || photo!.isEmpty) return fallback();
    try {
      return Image.memory(
        base64Decode(photo!),
        fit: BoxFit.cover,
        cacheWidth: 650,
        errorBuilder: (_, e, st) => fallback(),
      );
    } catch (_) {
      return fallback();
    }
  }
}

class CollectionRow extends StatelessWidget {
  final String title, detail, asset;
  final String? photo;
  final VoidCallback onTap;
  const CollectionRow(
    this.title,
    this.detail,
    this.asset,
    this.onTap, {
    super.key,
    this.photo,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Color(0xffe0e4e1)),
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            SizedBox(
              width: MediaQuery.sizeOf(context).width < 360 ? 88 : 112,
              height: 114,
              child: PiecePhoto(asset: asset, photo: photo),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: ink,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      detail,
                      style: const TextStyle(
                        color: Color(0xff536366),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(right: 10),
              child: Icon(Icons.chevron_right, color: ink),
            ),
          ],
        ),
      ),
    ),
  );
}

class CategoryGrid extends StatelessWidget {
  final List<RowData> entries;
  final void Function(RowData) choose;
  final Widget Function(RowData)? menu;
  final String Function(RowData) detail;
  const CategoryGrid(
    this.entries,
    this.choose,
    this.detail, {
    super.key,
    this.menu,
  });
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (c, box) {
      final columns =
          (box.maxWidth /
                  (MediaQuery.textScalerOf(c).scale(16) > 21 ? 240 : 156))
              .floor()
              .clamp(1, 5);
      final width = entries.length == 1
          ? box.maxWidth.clamp(0.0, 410.0).toDouble()
          : (box.maxWidth - 14 * (columns - 1)) / columns;
      return Wrap(
        spacing: 14,
        runSpacing: 16,
        children: [
          for (final p in entries)
            SizedBox(
              width: width,
              child: Material(
                color: Colors.white,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                  side: const BorderSide(color: Color(0xffe0e4e1)),
                ),
                child: InkWell(
                  onTap: () => choose(p),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Stack(
                        children: [
                          AspectRatio(
                            aspectRatio: entries.length == 1 ? 1.55 : 1.12,
                            child: PiecePhoto(photo: p['photo']),
                          ),
                          if (menu != null)
                            Positioned(
                              top: 6,
                              right: 6,
                              child: Material(
                                color: Colors.white,
                                shape: const CircleBorder(),
                                child: menu!(p),
                              ),
                            ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                        child: Text(
                          p['name'],
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                            color: ink,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                        child: Text(
                          detail(p),
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xff4a6062),
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

const typeAssets = ['pearl', 'ring', 'earrings'];
