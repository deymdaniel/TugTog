// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';

class PriceInputSheet extends StatefulWidget {
  const PriceInputSheet({
    super.key,
    required this.title,
    required this.submitLabel,
    this.initialValue,
  });

  final String title;
  final String submitLabel;
  final String? initialValue;

  @override
  State<PriceInputSheet> createState() => PriceInputSheetState();
}

class PriceInputSheetState extends State<PriceInputSheet> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 24,
        right: 24,
        top: 24,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF18181B) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              autofocus: true,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                prefixText: '₱ ',
                filled: true,
                fillColor: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.black.withValues(alpha: 0.03),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
              onSubmitted: (val) => Navigator.pop(context, val),
            ),
            const SizedBox(height: 24),
            BouncingButton(
              onPressed: () => Navigator.pop(context, _controller.text),
              child: Text(widget.submitLabel),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
