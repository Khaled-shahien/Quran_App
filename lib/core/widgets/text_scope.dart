import 'package:flutter/material.dart';

/// Gives [builder] a text controller that lives as long as the dialog or
/// sheet around it is drawn. Disposing one as soon as `showDialog` returns is
/// too early: the closing animation still builds the field.
class TextScope extends StatefulWidget {
  const TextScope({super.key, this.initial = '', required this.builder});

  final String initial;
  final Widget Function(BuildContext context, TextEditingController text)
  builder;

  @override
  State<TextScope> createState() => _TextScopeState();
}

class _TextScopeState extends State<TextScope> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _text);
}
