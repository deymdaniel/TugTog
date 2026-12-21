// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/utils/haptics_helper.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/features/chat/data/chat_repository.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';

class OfferDialogSheet extends StatefulWidget {
  const OfferDialogSheet({
    super.key,
    required this.listingPriceCents,
    required this.roomId,
    this.onSendOfferOverride,
  });

  final int listingPriceCents;
  final String roomId;
  final Future<void> Function(int amountCents)? onSendOfferOverride;

  @override
  State<OfferDialogSheet> createState() => OfferDialogSheetState();
}

class OfferDialogSheetState extends State<OfferDialogSheet> {
  final TextEditingController _controller = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final minOfferCents = (widget.listingPriceCents * 0.7).ceil();

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF18181B) : Colors.white,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Make an Offer',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Listing Price:',
                    style: TextStyle(
                      color: isDark ? Colors.white60 : Colors.black54,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    (widget.listingPriceCents / 100).humanizedCurrency('PHP'),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: isDark ? Colors.white : Colors.black87,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Minimum Offer (70%):',
                    style: TextStyle(
                      color: isDark ? Colors.white60 : Colors.black54,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    (minOfferCents / 100).humanizedCurrency('PHP'),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: isDark ? AppColors.darkPrimary : AppColors.primary,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _controller,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                ],
                decoration: InputDecoration(
                  labelText: 'YOUR OFFER AMOUNT (₱)',
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white70 : Colors.black87,
                    fontSize: 13,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: isDark ? Colors.white30 : Colors.black26,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: isDark ? Colors.white24 : Colors.black12,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: isDark ? AppColors.darkPrimary : AppColors.primary,
                      width: 1.5,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter an offer amount';
                  }
                  final amount = double.tryParse(value);
                  if (amount == null || amount <= 0) {
                    return 'Please enter a valid amount';
                  }
                  final cents = (amount * 100).round();
                  if (cents < minOfferCents) {
                    return 'Offer must be at least ${(minOfferCents / 100).humanizedCurrency('PHP')}';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              BouncingButton(
                backgroundColor: isDark
                    ? AppColors.darkPrimary
                    : AppColors.primary,
                onPressed: () async {
                  if (_formKey.currentState?.validate() ?? false) {
                    final amount = double.parse(_controller.text);
                    final cents = (amount * 100).round();
                    final messenger = ScaffoldMessenger.of(context);

                    // Close bottom sheet
                    Navigator.pop(context);

                    try {
                      if (widget.onSendOfferOverride != null) {
                        await widget.onSendOfferOverride!(cents);
                      } else {
                        await ChatRepository.instance.sendOffer(
                          widget.roomId,
                          cents,
                        );
                      }
                    } catch (e) {
                      HapticsHelper.error();
                      messenger.showSnackBar(
                        SnackBar(content: Text('Failed to send offer: $e')),
                      );
                    }
                  }
                },
                child: const Text('Submit Offer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
