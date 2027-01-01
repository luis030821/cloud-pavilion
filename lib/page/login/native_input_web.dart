import 'dart:js_interop';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

/// `<input>` real y siempre presente en el DOM: Flutter web solo crea los suyos
/// al enfocar un campo, y las extensiones (Bitwarden…) no encuentran nada.
class NativeInput extends StatefulWidget {
  const NativeInput({
    super.key,
    required this.controller,
    required this.autocomplete,
    required this.obscure,
    required this.placeholder,
    required this.style,
    this.onSubmitted,
    this.autofocus = false,
    this.label,
  });

  final TextEditingController controller;
  final String autocomplete;
  final bool obscure;
  final String placeholder;
  final TextStyle style;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final String? label; // para lectores de pantalla, si no hay placeholder

  @override
  State<NativeInput> createState() => _NativeInputState();
}

class _NativeInputState extends State<NativeInput> {
  web.HTMLInputElement? _input;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_syncValue);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncValue);
    super.dispose();
  }

  @override
  void didUpdateWidget(NativeInput old) {
    super.didUpdateWidget(old);
    _apply();
  }

  void _syncValue() {
    final input = _input;
    if (input != null && input.value != widget.controller.text) {
      input.value = widget.controller.text;
    }
  }

  void _apply() {
    final input = _input;
    if (input == null) return;
    input.type = widget.obscure
        ? 'password'
        : widget.autocomplete == 'username'
            ? 'email'
            : 'text';
    input.placeholder = widget.placeholder;
    input.ariaLabel = widget.label ?? widget.placeholder;
    final color = widget.style.color!.toARGB32() & 0xFFFFFF;
    input.style
      ..color = '#${color.toRadixString(16).padLeft(6, '0')}'
      ..fontSize = '${widget.style.fontSize}px';
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView.fromTagName(
      tagName: 'input',
      onElementCreated: (element) {
        final input = _input = element as web.HTMLInputElement;
        input.name = input.id = widget.autocomplete;
        input.autocomplete = widget.autocomplete;
        if (widget.autocomplete == 'one-time-code') input.inputMode = 'numeric';
        input.style
          ..width = '100%'
          ..height = '100%'
          ..border = 'none'
          ..outline = 'none'
          ..padding = '0'
          ..background = 'transparent'
          ..fontFamily = 'Roboto, sans-serif';
        input.addEventListener(
            'input',
            ((web.Event _) {
              widget.controller.text = input.value;
            }).toJS);
        input.addEventListener(
            'keydown',
            ((web.KeyboardEvent e) {
              if (e.key == 'Enter') widget.onSubmitted?.call(input.value);
            }).toJS);
        _apply();
        _syncValue();
        // shortcut: espera fija a que el diálogo inserte el elemento y deje de
        // mover el foco; si falla en equipos lentos, reintentar hasta lograrlo
        if (widget.autofocus) {
          Future.delayed(const Duration(milliseconds: 300), () => input.focus());
        }
      },
    );
  }
}
