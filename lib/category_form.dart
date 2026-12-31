import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

const _ivory = Color(0xFFFAF9F6);
const _ink = Color(0xFF172D32);
const _brass = Color(0xFF916B37);
const _maxPhotoBytes = 2 * 1024 * 1024;

/// Opens a full-screen form for creating a category and returns its pricing
/// settings, or `null` when the form is dismissed.
Future<Map<String, dynamic>?> createCategory(
  BuildContext context,
  String silverType,
  List<String> existingNames, {
  Map<String, dynamic>? initial,
}) => Navigator.of(context).push<Map<String, dynamic>>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => _CategoryForm(
      silverType: silverType,
      existingNames: existingNames,
      initial: initial,
    ),
  ),
);

class _CategoryForm extends StatefulWidget {
  const _CategoryForm({
    required this.silverType,
    required this.existingNames,
    this.initial,
  });

  final String silverType;
  final List<String> existingNames;
  final Map<String, dynamic>? initial;

  @override
  State<_CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends State<_CategoryForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _fixed = TextEditingController();
  final _margin = TextEditingController();
  final _extra = TextEditingController();
  final _discount = TextEditingController();
  final _tax = TextEditingController();
  late bool _isFixed;
  late bool _hasMargin;
  late bool _hasExtra;
  late bool _hasDiscount;
  late bool _hasTax;
  late String _basis;
  String? _photo;
  bool _pickingPhoto = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _name.text = (initial?['name'] ?? '').toString();
    _fixed.text = _initialNumber(initial?['fixed']);
    _margin.text = _initialNumber(initial?['margin']);
    _extra.text = _initialNumber(initial?['extra']);
    _discount.text = _initialNumber(initial?['discount']);
    _tax.text = _initialNumber(initial?['taxPercent']);
    _isFixed = initial == null || initial['fixed'] != null;
    _hasMargin = _enabled(initial?['margin']);
    _hasExtra = _enabled(initial?['extra']);
    _hasDiscount = _enabled(initial?['discount']);
    _hasTax = _enabled(initial?['taxPercent']);
    _basis = initial?['basis'] == 'gram' ? 'gram' : 'piece';
    _photo = initial?['photo'] as String?;
  }

  String _initialNumber(dynamic value) =>
      value == null || value == 0 ? '' : value.toString();

  bool _enabled(dynamic value) =>
      value != null && (double.tryParse(value.toString()) ?? 0) != 0;

  @override
  void dispose() {
    _name.dispose();
    _fixed.dispose();
    _margin.dispose();
    _extra.dispose();
    _discount.dispose();
    _tax.dispose();
    super.dispose();
  }

  String? _amountError(String? value, {bool required = true}) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return required ? 'Enter an amount' : null;
    final number = double.tryParse(text);
    if (number == null || !number.isFinite || number <= 0 || number > 1000000) {
      return 'Enter a value above 0 and at most 1,000,000';
    }
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(text)) {
      return 'Use at most two decimal places';
    }
    return null;
  }

  double _number(TextEditingController controller) =>
      double.tryParse(controller.text.trim()) ?? 0;

  Future<void> _pickPhoto() async {
    if (_pickingPhoto) return;
    setState(() => _pickingPhoto = true);
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 900,
        maxHeight: 900,
        imageQuality: 78,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.length > _maxPhotoBytes) {
        _showPhotoMessage('Photo is too large. Choose an image under 2 MB.');
        return;
      }
      final image = await decodeImageFromList(bytes);
      image.dispose();
      if (mounted) setState(() => _photo = base64Encode(bytes));
    } catch (_) {
      if (mounted) _showPhotoMessage('Could not load photo. Please try again.');
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  void _showPhotoMessage(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Uint8List? _photoBytes() {
    final photo = _photo;
    if (photo == null || photo.isEmpty) return null;
    try {
      final encoded = photo.contains(',')
          ? photo.substring(photo.indexOf(',') + 1)
          : photo;
      return base64Decode(encoded);
    } catch (_) {
      return null;
    }
  }

  String? _discountError(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Enter a discount percentage';
    final number = double.tryParse(text);
    if (number == null || !number.isFinite || number <= 0 || number > 100) {
      return 'Enter a percentage above 0 and at most 100';
    }
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(text)) {
      return 'Use at most two decimal places';
    }
    return null;
  }

  String? _taxError(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Enter a tax percentage';
    final number = double.tryParse(text);
    if (number == null || !number.isFinite || number < 0 || number > 100) {
      return 'Enter a percentage from 0 to 100';
    }
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(text)) {
      return 'Use at most two decimal places';
    }
    return null;
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final name = _name.text.trim();
    Navigator.of(context).pop(<String, dynamic>{
      'name': name,
      'fixed': _isFixed ? _number(_fixed) : null,
      'margin': !_isFixed && _hasMargin ? _number(_margin) : 0.0,
      'basis': !_isFixed && _hasExtra ? _basis : 'none',
      'extra': !_isFixed && _hasExtra ? _number(_extra) : 0.0,
      'discount': _hasDiscount ? _number(_discount) : 0.0,
      'taxPercent': _hasTax ? _number(_tax) : 0.0,
      'photo': _photo,
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        scaffoldBackgroundColor: _ivory,
        colorScheme: theme.colorScheme.copyWith(
          primary: _ink,
          secondary: _brass,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 15,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE8E0D5)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE8E0D5)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _ink, width: 1.5),
          ),
        ),
      ),
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: _ivory,
          foregroundColor: _ink,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: Text(
            widget.initial == null ? 'New category' : 'Edit category',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
                  children: [
                    _section('01', widget.silverType),
                    const SizedBox(height: 10),
                    _photoControl(),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Name',
                        hintText: 'e.g. Classic ring',
                      ),
                      validator: (value) {
                        final name = (value ?? '').trim();
                        if (name.isEmpty) return 'Enter a category name';
                        if (widget.existingNames.any((n) {
                          final normalized = n.trim().toLowerCase();
                          final initialName = (widget.initial?['name'] ?? '')
                              .toString()
                              .trim()
                              .toLowerCase();
                          return normalized != initialName &&
                              normalized == name.toLowerCase();
                        })) {
                          return 'This category already exists';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),
                    _section('02', 'Base price'),
                    const SizedBox(height: 10),
                    _choiceRow<bool>(
                      value: _isFixed,
                      options: const [
                        (true, 'Fixed per piece'),
                        (false, 'By weight'),
                      ],
                      onChanged: (v) => setState(() => _isFixed = v),
                    ),
                    if (_isFixed) ...[
                      const SizedBox(height: 12),
                      _moneyField(
                        _fixed,
                        label: 'Fixed amount per piece',
                        required: true,
                      ),
                    ],
                    const SizedBox(height: 22),
                    if (!_isFixed) ...[
                      _section('03', 'Margin'),
                      const SizedBox(height: 10),
                      _yesNo(
                        _hasMargin,
                        (v) => setState(() => _hasMargin = v),
                        'Add a margin?',
                      ),
                      if (_hasMargin) ...[
                        const SizedBox(height: 12),
                        _moneyField(
                          _margin,
                          label: 'Margin percentage',
                          suffix: '%',
                        ),
                      ],
                      const SizedBox(height: 22),
                      _section('04', 'Additional charge'),
                      const SizedBox(height: 10),
                      _yesNo(
                        _hasExtra,
                        (v) => setState(() => _hasExtra = v),
                        'Add an additional charge?',
                      ),
                      if (_hasExtra) ...[
                        const SizedBox(height: 12),
                        _choiceRow<String>(
                          value: _basis,
                          options: const [
                            ('piece', 'Per piece'),
                            ('gram', 'Per gram'),
                          ],
                          onChanged: (v) => setState(() => _basis = v),
                        ),
                        const SizedBox(height: 12),
                        _moneyField(
                          _extra,
                          label: _basis == 'piece'
                              ? 'Charge per piece'
                              : 'Charge per gram',
                        ),
                      ],
                    ],
                    const SizedBox(height: 22),
                    _section(_isFixed ? '03' : '05', 'Discount'),
                    const SizedBox(height: 10),
                    _yesNo(
                      _hasDiscount,
                      (v) => setState(() => _hasDiscount = v),
                      'Apply a discount?',
                    ),
                    if (_hasDiscount) ...[
                      const SizedBox(height: 12),
                      _percentageField(_discount, label: 'Discount percentage'),
                      const SizedBox(height: 7),
                      const Text(
                        'Discount is applied after additional charges and before tax.',
                        style: TextStyle(color: Colors.black54, fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 22),
                    _section(_isFixed ? '04' : '06', 'Tax'),
                    const SizedBox(height: 10),
                    _yesNo(
                      _hasTax,
                      (v) => setState(() => _hasTax = v),
                      'Store a tax percentage?',
                    ),
                    if (_hasTax) ...[
                      const SizedBox(height: 12),
                      _percentageField(
                        _tax,
                        label: 'Tax percentage (stored only)',
                        validator: _taxError,
                      ),
                      const SizedBox(height: 7),
                      const Text(
                        'Stored for reference only. Tax is not applied to totals.',
                        style: TextStyle(color: Colors.black54, fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 28),
                    SizedBox(
                      height: 54,
                      child: FilledButton.icon(
                        onPressed: _pickingPhoto ? null : _save,
                        style: FilledButton.styleFrom(
                          backgroundColor: _ink,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        icon: const Icon(Icons.check_rounded),
                        label: Text(
                          widget.initial == null
                              ? 'Save category'
                              : 'Save changes',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _photoControl() {
    final bytes = _photoBytes();
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE8E4DD)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: SizedBox(
              width: 54,
              height: 54,
              child: bytes == null
                  ? const ColoredBox(
                      color: Color(0xFFF1EFEA),
                      child: Icon(Icons.photo_outlined, color: _brass),
                    )
                  : Image.memory(
                      bytes,
                      fit: BoxFit.cover,
                      errorBuilder: (_, e, st) =>
                          const Icon(Icons.broken_image_outlined),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              bytes == null ? 'Category photo' : 'Photo added',
              style: const TextStyle(color: _ink, fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: _pickingPhoto ? null : _pickPhoto,
            child: Text(
              _pickingPhoto
                  ? 'Loading…'
                  : bytes == null
                  ? 'Add'
                  : 'Replace',
            ),
          ),
          if (bytes != null)
            IconButton(
              tooltip: 'Remove photo',
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() => _photo = null),
              icon: const Icon(Icons.close_rounded),
            ),
        ],
      ),
    );
  }

  Widget _section(String number, String title) => Row(
    children: [
      Container(
        width: 27,
        height: 27,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _ink.withValues(alpha: .09),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          number,
          style: const TextStyle(
            color: _ink,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      const SizedBox(width: 9),
      Text(
        title,
        style: const TextStyle(
          color: _ink,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );

  Widget _moneyField(
    TextEditingController controller, {
    required String label,
    String? suffix,
    bool required = true,
  }) => TextFormField(
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [
      FilteringTextInputFormatter.allow(RegExp(r'^\d{0,7}(?:\.\d{0,2})?')),
    ],
    decoration: InputDecoration(
      labelText: label,
      suffixText: suffix,
      prefixText: suffix == null ? '₹ ' : null,
    ),
    validator: (value) => _amountError(value, required: required),
  );

  Widget _percentageField(
    TextEditingController controller, {
    required String label,
    FormFieldValidator<String>? validator,
  }) => TextFormField(
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [
      FilteringTextInputFormatter.allow(RegExp(r'^\d{0,3}(?:\.\d{0,2})?')),
    ],
    decoration: InputDecoration(labelText: label, suffixText: '%'),
    validator: validator ?? _discountError,
  );

  Widget _yesNo(bool value, ValueChanged<bool> onChanged, String label) =>
      Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE8E0D5)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Switch.adaptive(
              value: value,
              activeThumbColor: _ink,
              onChanged: onChanged,
            ),
          ],
        ),
      );

  Widget _choiceRow<T>({
    required T value,
    required List<(T, String)> options,
    required ValueChanged<T> onChanged,
  }) => Row(
    children: [
      for (var i = 0; i < options.length; i++) ...[
        if (i > 0) const SizedBox(width: 9),
        Expanded(
          child: _ChoiceCard<T>(
            value: options[i].$1,
            label: options[i].$2,
            selected: value == options[i].$1,
            onChanged: onChanged,
          ),
        ),
      ],
    ],
  );
}

class _ChoiceCard<T> extends StatelessWidget {
  const _ChoiceCard({
    required this.value,
    required this.label,
    required this.selected,
    required this.onChanged,
  });
  final T value;
  final String label;
  final bool selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => onChanged(value),
    borderRadius: BorderRadius.circular(14),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
      decoration: BoxDecoration(
        color: selected ? _ink : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: selected ? _ink : const Color(0xFFE8E0D5)),
      ),
      child: Row(
        children: [
          Icon(
            selected ? Icons.radio_button_checked : Icons.radio_button_off,
            size: 18,
            color: selected ? Colors.white : _ink.withValues(alpha: .5),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : _ink,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
