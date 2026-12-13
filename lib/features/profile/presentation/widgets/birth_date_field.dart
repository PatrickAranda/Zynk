import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/date_format.dart';

/// Birth date typed as dd/mm/aaaa (slashes are added while typing), with a
/// calendar button as a fallback. Much faster than scrolling through years.
class BirthDateField extends StatefulWidget {
  const BirthDateField({
    super.key,
    required this.value,
    required this.onChanged,
    this.autofocus = false,
  });

  final DateTime? value;

  /// Called with a valid date, or null when the field is cleared.
  final ValueChanged<DateTime?> onChanged;
  final bool autofocus;

  static final firstDate = DateTime(1920);

  @override
  State<BirthDateField> createState() => _BirthDateFieldState();
}

class _BirthDateFieldState extends State<BirthDateField> {
  late final _controller = TextEditingController(
    text: widget.value == null ? '' : EsDate.dmy(widget.value!),
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onText(String text) {
    if (text.isEmpty) {
      setState(() => _error = null);
      widget.onChanged(null);
      return;
    }
    if (text.length < 10) {
      setState(() => _error = null);
      return;
    }
    final date = EsDate.parseDmy(
      text,
      first: BirthDateField.firstDate,
      last: DateTime.now(),
    );
    setState(() => _error = date == null ? 'Fecha no válida' : null);
    if (date != null) widget.onChanged(date);
  }

  Future<void> _openCalendar() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: widget.value ?? DateTime(now.year - 25),
      firstDate: BirthDateField.firstDate,
      lastDate: now,
      initialDatePickerMode: DatePickerMode.year,
    );
    if (picked == null) return;
    _controller.text = EsDate.dmy(picked);
    _onText(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    final date = widget.value;
    final age = date == null ? null : _age(date, DateTime.now());
    return TextField(
      controller: _controller,
      autofocus: widget.autofocus,
      keyboardType: TextInputType.datetime,
      autofillHints: const [AutofillHints.birthday],
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        const _DmyFormatter(),
      ],
      decoration: InputDecoration(
        labelText: 'Fecha de nacimiento',
        hintText: 'dd/mm/aaaa',
        prefixIcon: const Icon(Icons.cake_outlined),
        helperText: age == null || _error != null ? 'Opcional' : '$age años',
        errorText: _error,
        suffixIcon: IconButton(
          tooltip: 'Abrir calendario',
          icon: const Icon(Icons.calendar_month_outlined),
          onPressed: _openCalendar,
        ),
      ),
      onChanged: _onText,
    );
  }

  static int _age(DateTime b, DateTime now) {
    var age = now.year - b.year;
    if (now.month < b.month || (now.month == b.month && now.day < b.day)) {
      age--;
    }
    return age;
  }
}

/// Turns typed digits into dd/mm/aaaa.
class _DmyFormatter extends TextInputFormatter {
  const _DmyFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text;
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length && i < 8; i++) {
      if (i == 2 || i == 4) buffer.write('/');
      buffer.write(digits[i]);
    }
    final text = buffer.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
