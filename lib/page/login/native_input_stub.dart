import 'package:flutter/widgets.dart';

class NativeInput extends StatelessWidget {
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
  Widget build(BuildContext context) => throw UnsupportedError('solo web');
}
