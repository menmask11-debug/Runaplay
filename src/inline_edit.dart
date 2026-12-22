import 'package:flutter/material.dart';

/// اسی جگہ پر ایڈٹ: دبائیں، کی بورڈ کھلے، لکھیں اور Done
class InlineEdit extends StatefulWidget {
  final String value;
  final Future<void> Function(String) onSave;
  final Widget Function(Widget? field, VoidCallback start) builder;
  final int maxLength, maxLines;
  final TextInputType? type;
  final TextAlign align;
  const InlineEdit({
    super.key,
    required this.value,
    required this.onSave,
    required this.builder,
    this.maxLength = 30,
    this.maxLines = 1,
    this.type,
    this.align = TextAlign.start,
  });

  @override
  State<InlineEdit> createState() => _InlineEditState();
}

class _InlineEditState extends State<InlineEdit> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _finish();
    });
  }

  void _start() {
    if (_editing) return;
    _text.text = widget.value;
    _text.selection = TextSelection.collapsed(offset: _text.text.length);
    setState(() => _editing = true);
  }

  Future<void> _finish() async {
    if (!_editing || !mounted) return;
    final v = _text.text.trim();
    setState(() => _editing = false);
    if (v != widget.value.trim()) await widget.onSave(v);
  }

  @override
  void dispose() {
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(
        _editing
            ? TextField(
                controller: _text,
                focusNode: _focus,
                autofocus: true,
                maxLength: widget.maxLength,
                minLines: 1,
                maxLines: widget.maxLines,
                keyboardType: widget.type ?? TextInputType.text,
                textInputAction: TextInputAction.done,
                textAlign: widget.align,
                style: const TextStyle(fontSize: 15),
                decoration: const InputDecoration(
                    isDense: true,
                    counterText: '',
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero),
                onSubmitted: (_) => _focus.unfocus(),
                onTapOutside: (_) => _focus.unfocus(),
              )
            : null,
        _start,
      );
}
