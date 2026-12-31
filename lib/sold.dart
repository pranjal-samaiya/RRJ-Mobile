import 'package:flutter/material.dart';

import 'pricing_labels.dart';
import 'shop.dart';

class SoldView extends StatefulWidget {
  const SoldView({super.key, required this.sales, required this.receipt});

  final List<RowData> sales;
  final Widget Function(List<RowData>) receipt;

  @override
  State<SoldView> createState() => _SoldViewState();
}

class _SoldViewState extends State<SoldView> {
  static const _ink = Color(0xFF23342D);
  static const _muted = Color(0xFF788078);
  static const _paper = Color(0xFFF8F6F0);
  static const _line = Color(0xFFE7E2D7);
  late DateTime _day;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _day = DateTime(now.year, now.month, now.day);
  }

  List<RowData> get _daySales {
    final rows = <({RowData sale, DateTime time})>[];
    for (final sale in widget.sales) {
      final rawTime = sale['time'];
      if (rawTime is! String) continue;
      final parsed = DateTime.tryParse(rawTime);
      if (parsed == null) continue;
      final local = parsed.toLocal();
      if (local.year == _day.year &&
          local.month == _day.month &&
          local.day == _day.day) {
        rows.add((sale: sale, time: local));
      }
    }
    rows.sort((a, b) => b.time.compareTo(a.time));
    return [for (final row in rows) row.sale];
  }

  int _pieces(RowData sale) {
    final rawLines = sale['lines'];
    if (rawLines is! List) return 0;
    var count = 0;
    for (final line in rawLines) {
      if (line is Map) {
        final qty = line['qty'];
        count += qty is num ? qty.toInt() : 1;
      }
    }
    return count;
  }

  double _saleTotal(RowData sale) {
    final rawLines = sale['lines'];
    if (rawLines is! List) return 0;
    try {
      return total(Shop.rows(rawLines));
    } on Object {
      return 0;
    }
  }

  DateTime? _saleTime(RowData sale) {
    final raw = sale['time'];
    if (raw is! String) return null;
    return DateTime.tryParse(raw)?.toLocal();
  }

  String get _dateLabel {
    final today = DateTime.now();
    final isToday =
        _day.year == today.year &&
        _day.month == today.month &&
        _day.day == today.day;
    return isToday ? 'Today' : '${_day.day} ${_month(_day.month)} ${_day.year}';
  }

  String _month(int month) => const [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ][month - 1];

  void _moveDay(int amount) => setState(() {
    _day = _day.add(Duration(days: amount));
  });

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: _ink,
            onPrimary: Colors.white,
            surface: _paper,
            onSurface: _ink,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() => _day = DateTime(picked.year, picked.month, picked.day));
    }
  }

  @override
  Widget build(BuildContext context) {
    final sales = _daySales;
    final pieces = sales.fold<int>(0, (sum, sale) => sum + _pieces(sale));
    final value = sales.fold<double>(0, (sum, sale) => sum + _saleTotal(sale));

    return Scaffold(
      backgroundColor: _paper,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(22, 22, 22, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'SHOWROOM · SALES',
                          style: TextStyle(
                            color: _muted,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 2.1,
                          ),
                        ),
                        const SizedBox(height: 9),
                        const Text(
                          'Sold',
                          style: TextStyle(
                            color: _ink,
                            fontSize: 34,
                            height: 1.05,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -1.2,
                          ),
                        ),
                        const SizedBox(height: 22),
                        _datePickerBar(),
                        const SizedBox(height: 18),
                        _summary(
                          value: value,
                          count: sales.length,
                          pieces: pieces,
                        ),
                        const SizedBox(height: 28),
                        Row(
                          children: [
                            const Text(
                              'Transactions',
                              style: TextStyle(
                                color: _ink,
                                fontSize: 19,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${sales.length} ${sales.length == 1 ? 'sale' : 'sales'}',
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Divider(height: 1, color: _line),
                      ],
                    ),
                  ),
                ),
                if (sales.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _emptyState(),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(22, 0, 22, 28),
                    sliver: SliverList.builder(
                      itemCount: sales.length,
                      itemBuilder: (context, index) => _saleTile(sales[index]),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _datePickerBar() => Container(
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.66),
      border: Border.all(color: _line),
      borderRadius: BorderRadius.circular(15),
    ),
    child: Row(
      children: [
        IconButton(
          tooltip: 'Previous day',
          onPressed: () => _moveDay(-1),
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: _pickDay,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 15,
                    color: _muted,
                  ),
                  const SizedBox(width: 9),
                  Text(
                    _dateLabel,
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 5),
                  const Icon(
                    Icons.expand_more_rounded,
                    size: 18,
                    color: _muted,
                  ),
                ],
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Next day',
          onPressed: () {
            if (_day.isBefore(DateTime.now())) _moveDay(1);
          },
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    ),
  );

  Widget _summary({
    required double value,
    required int count,
    required int pieces,
  }) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: _ink,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'TOTAL SALES VALUE',
          style: TextStyle(
            color: Color(0xFFC1CBBF),
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.8,
          ),
        ),
        const SizedBox(height: 7),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            money(value),
            style: const TextStyle(
              color: Color(0xFFF8F6F0),
              fontSize: 34,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.8,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 9,
          runSpacing: 8,
          children: [
            _statPill('$count ${count == 1 ? 'sale' : 'sales'}'),
            _statPill('$pieces ${pieces == 1 ? 'piece' : 'pieces'}'),
          ],
        ),
      ],
    ),
  );

  Widget _statPill(String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: const TextStyle(color: Color(0xFFE0E5DC), fontSize: 12),
    ),
  );

  Widget _saleTile(RowData sale) {
    final time = _saleTime(sale);
    final rawLines = sale['lines'];
    final lines = rawLines is List ? rawLines : const [];
    final lineRows = <RowData>[
      for (final line in lines)
        if (line is Map) Map<String, dynamic>.from(line),
    ];
    final timeLabel = time == null
        ? 'Time unavailable'
        : '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    final identifier = sale['id'] is String ? sale['id'] as String : '';

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 2),
        childrenPadding: const EdgeInsets.fromLTRB(0, 0, 0, 13),
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: const Color(0xFFE9EDE6),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.receipt_long_outlined, size: 18, color: _ink),
        ),
        title: Text(
          timeLabel,
          style: const TextStyle(
            color: _ink,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          '${_pieces(sale)} ${_pieces(sale) == 1 ? 'piece' : 'pieces'}${identifier.isEmpty ? '' : '  ·  ${identifier.length > 9 ? identifier.substring(0, 9) : identifier}'}',
          style: const TextStyle(color: _muted, fontSize: 12),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              money(_saleTotal(sale)),
              style: const TextStyle(
                color: _ink,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 2),
            const Icon(Icons.keyboard_arrow_down_rounded, color: _muted),
          ],
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [for (final line in lineRows) _lineChip(line)],
              ),
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                backgroundColor: _paper,
                builder: (context) => SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                    child: widget.receipt(lineRows),
                  ),
                ),
              ),
              icon: const Icon(Icons.open_in_new_rounded, size: 17),
              label: const Text('View receipt'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _ink,
                side: const BorderSide(color: _line),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _lineChip(RowData line) {
    final name = line['name'] is String ? line['name'] as String : 'Item';
    final qty = line['qty'] is num ? (line['qty'] as num).toInt() : 1;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.7),
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        '$name  ×$qty',
        style: const TextStyle(color: _ink, fontSize: 12),
      ),
    );
  }

  Widget _emptyState() => Center(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(30, 20, 30, 70),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: const Color(0xFFE9EDE6),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(Icons.receipt_long_outlined, color: _ink),
          ),
          const SizedBox(height: 14),
          const Text(
            'A quiet day',
            style: TextStyle(
              color: _ink,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'No sales were recorded on this date.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _muted, fontSize: 13),
          ),
        ],
      ),
    ),
  );
}
