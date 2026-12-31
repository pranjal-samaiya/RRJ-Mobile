import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

/// A jewellery-first catalogue screen for browsing and selecting pieces.
///
/// Pricing is intentionally omitted: the parent owns the sale calculation.
class Showroom extends StatefulWidget {
  const Showroom({
    super.key,

    required this.products,
    required this.rates,
    required this.onSelect,
  });

  final List<Map<String, dynamic>> products;
  final Map<String, double> rates;
  final void Function(Map<String, dynamic>) onSelect;

  @override
  State<Showroom> createState() => _ShowroomState();
}

class _ShowroomState extends State<Showroom> {
  int _kind(String name) {
    final n = name.toLowerCase();
    if (n.contains('earring') || n.contains('drops')) return 2;
    if (n.contains('ring')) return 1;
    if (n.contains('bangle') || n.contains('anklet')) return 3;
    return 0;
  }

  final _search = TextEditingController();

  static const _ivory = Color(0xFFFAF9F6);
  static const _plum = Color(0xFF172D32);
  static const _brass = Color(0xFF916B37);
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final visible = widget.products.where((p) {
      final metal = (p['metal'] ?? '').toString();
      final name = (p['name'] ?? '').toString().toLowerCase();
      return metal == 'Silver' &&
          (query.isEmpty ||
              name.contains(query) ||
              metal.toLowerCase().contains(query));
    }).toList();

    return Theme(
      data: Theme.of(context).copyWith(
        scaffoldBackgroundColor: _ivory,
        colorScheme: Theme.of(
          context,
        ).colorScheme.copyWith(primary: _plum, secondary: _brass),
      ),
      child: SafeArea(
        child: Column(
          children: [
            _RateStrip(rates: widget.rates),
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 14),
                    sliver: SliverToBoxAdapter(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'THE COLLECTION',
                                  style: TextStyle(
                                    color: _brass,
                                    fontSize: 10,
                                    letterSpacing: 2.2,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(height: 7),
                                Text(
                                  'Select a design',
                                  style: TextStyle(
                                    color: _plum,
                                    fontSize: 23,
                                    height: 1.1,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    sliver: SliverToBoxAdapter(
                      child: TextField(
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Search designs',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: _plum,
                          ),
                          suffixIcon: _search.text.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.close),
                                  onPressed: () {
                                    _search.clear();
                                    setState(() {});
                                  },
                                ),
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 13,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 7, 20, 24),
                    sliver: visible.isEmpty
                        ? SliverToBoxAdapter(child: _EmptyCatalogue())
                        : SliverLayoutBuilder(
                            builder: (context, constraints) {
                              final wide = constraints.crossAxisExtent >= 620;
                              return SliverGrid(
                                delegate: SliverChildBuilderDelegate(
                                  (context, index) => _PieceCard(
                                    product: visible[index],
                                    index: _kind(visible[index]['name']),
                                    onTap: () =>
                                        widget.onSelect(visible[index]),
                                  ),
                                  childCount: visible.length,
                                ),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: wide ? 3 : 2,
                                      crossAxisSpacing: 13,
                                      mainAxisSpacing: 15,
                                      childAspectRatio: wide ? .76 : .68,
                                    ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RateStrip extends StatelessWidget {
  const _RateStrip({required this.rates});
  final Map<String, double> rates;

  @override
  Widget build(BuildContext context) {
    final items = rates.entries.toList();
    return Material(
      color: const Color(0xFF172D32),
      child: InkWell(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          child: Row(
            children: [
              const Icon(
                Icons.auto_awesome,
                size: 16,
                color: Color(0xFFD7B777),
              ),
              const SizedBox(width: 9),
              const Text(
                'RATES',
                style: TextStyle(
                  color: Color(0xFFD7B777),
                  fontWeight: FontWeight.w800,
                  fontSize: 10,
                  letterSpacing: 1.3,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: items.isEmpty
                    ? const Text(
                        'Set rates from Home',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      )
                    : SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: items
                              .map(
                                (e) => Padding(
                                  padding: const EdgeInsets.only(right: 16),
                                  child: Text(
                                    '${e.key}  ${_rate(e.value)}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _rate(double value) => '₹${value.toStringAsFixed(2)}/g';
}

class _PieceCard extends StatelessWidget {
  const _PieceCard({
    required this.product,
    required this.index,
    required this.onTap,
  });
  final Map<String, dynamic> product;
  final int index;
  final VoidCallback onTap;

  static const _plum = Color(0xFF172D32);
  static const _brass = Color(0xFF916B37);
  static const _backs = [
    Color(0xFFF0E8DA),
    Color(0xFFEDE5E4),
    Color(0xFFE9E9DF),
    Color(0xFFF1E6D9),
  ];

  @override
  Widget build(BuildContext context) {
    final name = (product['name'] ?? 'Untitled piece').toString();
    final metal = (product['metal'] ?? 'Gold').toString();
    final grams = _number(product['grams']);
    final making = _number(product['making']);
    final bytes = _photoBytes(product['photo']);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: _backs[index % _backs.length],
                    child: bytes != null
                        ? Image.memory(
                            bytes,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                _Illustration(index: index, metal: metal),
                          )
                        : _Illustration(index: index, metal: metal),
                  ),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .88),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        metal,
                        style: const TextStyle(
                          fontSize: 9,
                          color: _plum,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .94),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_outward_rounded,
                        color: _plum,
                        size: 17,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _plum,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${grams.toStringAsFixed(2)} g',
                          style: const TextStyle(
                            color: Color(0xFF766E68),
                            fontSize: 10,
                          ),
                        ),
                      ),
                      Text(
                        'Making ${making.toStringAsFixed(0)}%',
                        style: const TextStyle(
                          color: _brass,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _number(dynamic value) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

  Uint8List? _photoBytes(dynamic photo) {
    if (photo is! String || photo.isEmpty) return null;
    try {
      final cleaned = photo.contains(',')
          ? photo.substring(photo.indexOf(',') + 1)
          : photo;
      return base64Decode(cleaned);
    } catch (_) {
      return null;
    }
  }
}

class _Illustration extends StatelessWidget {
  const _Illustration({required this.index, required this.metal});
  final int index;
  final String metal;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _JewelleryPainter(
      index: index,
      silver: metal.toLowerCase().contains('silver'),
    ),
    child: const SizedBox.expand(),
  );
}

class _JewelleryPainter extends CustomPainter {
  const _JewelleryPainter({required this.index, required this.silver});
  final int index;
  final bool silver;

  @override
  void paint(Canvas canvas, Size size) {
    final gold = silver ? const Color(0xFFB9BDC0) : const Color(0xFF916B37);
    final highlight = silver
        ? const Color(0xFFE8EAEB)
        : const Color(0xFFE7C982);
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final cx = size.width / 2;
    final cy = size.height / 2;
    canvas.save();
    canvas.translate(cx, cy);
    canvas.scale(size.width / 150, size.height / 150);
    switch (index % 4) {
      case 0: // Necklace and pendant
        ink
          ..color = gold
          ..strokeWidth = 2.3;
        final chain = Path()
          ..moveTo(-53, -42)
          ..cubicTo(-46, 4, -22, 17, 0, 28)
          ..cubicTo(22, 17, 46, 4, 53, -42);
        canvas.drawPath(chain, ink);
        ink.color = highlight;
        canvas.drawPath(
          Path()
            ..moveTo(-49, -40)
            ..cubicTo(-40, 5, -18, 19, 0, 25),
          ink,
        );
        _gem(canvas, const Offset(0, 40), 17, gold, highlight);
        break;
      case 1: // Ring
        ink
          ..color = gold
          ..strokeWidth = 7;
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(0, 20), width: 67, height: 43),
          ink,
        );
        ink
          ..color = highlight
          ..strokeWidth = 1.5;
        canvas.drawArc(
          Rect.fromCenter(center: const Offset(0, 20), width: 62, height: 39),
          3.3,
          2.3,
          false,
          ink,
        );
        _gem(canvas, const Offset(0, -13), 15, gold, highlight);
        break;
      case 2: // Earrings
        for (final x in [-28.0, 28.0]) {
          ink
            ..color = gold
            ..strokeWidth = 2.3;
          canvas.drawCircle(Offset(x, -32), 7, ink);
          canvas.drawLine(Offset(x, -24), Offset(x, 7), ink);
          _gem(canvas, Offset(x, 25), 12, gold, highlight);
          ink
            ..color = highlight
            ..strokeWidth = 1;
          canvas.drawLine(Offset(x - 3, -36), Offset(x + 2, -38), ink);
        }
        break;
      default: // Bangle
        ink
          ..color = gold
          ..strokeWidth = 9;
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(0, 4), width: 75, height: 105),
          ink,
        );
        ink
          ..color = highlight
          ..strokeWidth = 1.5;
        canvas.drawArc(
          Rect.fromCenter(center: const Offset(0, 4), width: 76, height: 104),
          3.8,
          1.8,
          false,
          ink,
        );
        for (var i = -1; i <= 1; i++) {
          canvas.drawCircle(
            Offset(i * 9.0, -47),
            3.2,
            Paint()..color = highlight,
          );
        }
    }
    canvas.restore();
  }

  void _gem(
    Canvas canvas,
    Offset center,
    double radius,
    Color gold,
    Color light,
  ) {
    final outer = Paint()..color = gold;
    canvas.drawCircle(center, radius, outer);
    final path = Path()
      ..moveTo(center.dx, center.dy - radius * .67)
      ..lineTo(center.dx + radius * .58, center.dy - radius * .2)
      ..lineTo(center.dx + radius * .45, center.dy + radius * .5)
      ..lineTo(center.dx, center.dy + radius * .72)
      ..lineTo(center.dx - radius * .45, center.dy + radius * .5)
      ..lineTo(center.dx - radius * .58, center.dy - radius * .2)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          colors: [light, const Color(0xFFFAF9F6), gold],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    final glint = Paint()
      ..color = Colors.white.withValues(alpha: .8)
      ..strokeWidth = 1.2;
    canvas.drawLine(
      Offset(center.dx - radius * .28, center.dy - radius * .18),
      Offset(center.dx, center.dy - radius * .48),
      glint,
    );
  }

  @override
  bool shouldRepaint(covariant _JewelleryPainter oldDelegate) =>
      oldDelegate.index != index || oldDelegate.silver != silver;
}

class _EmptyCatalogue extends StatelessWidget {
  const _EmptyCatalogue();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 56),
    child: Column(
      children: [
        Container(
          width: 68,
          height: 68,
          decoration: const BoxDecoration(
            color: Color(0xFFEDE5E4),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.search_off_rounded,
            color: Color(0xFF172D32),
            size: 30,
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'No pieces found',
          style: TextStyle(
            color: Color(0xFF172D32),
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          'Try a different search.',
          style: TextStyle(color: Color(0xFF766E68), fontSize: 12),
        ),
      ],
    ),
  );
}
