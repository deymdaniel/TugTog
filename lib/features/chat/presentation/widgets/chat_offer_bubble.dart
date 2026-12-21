import 'dart:async';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tugtog/features/chat/domain/chat_message.dart';
import 'package:tugtog/features/chat/domain/chat_room.dart';
import 'package:tugtog/shared/widgets/bouncing_button.dart';
import 'package:tugtog/core/navigation/app_routes.dart';
import 'package:tugtog/features/chat/data/chat_repository.dart';
import 'package:tugtog/core/theme/app_colors.dart';
import 'package:tugtog/core/theme/app_motion.dart';
import 'package:tugtog/core/utils/haptics_helper.dart';
import 'package:tugtog/core/utils/num_extensions.dart';
import 'package:tugtog/core/utils/date_time_extensions.dart';

class ChatOfferBubble extends StatefulWidget {
  final ChatMessage message;
  final ChatRoom room;
  final bool isMe;
  final String currentUserId;
  final VoidCallback? onOfferUpdated;
  final Future<void> Function(bool accept)? onRespondToOfferOverride;
  final Future<void> Function()? onRetractOfferOverride;

  const ChatOfferBubble({
    super.key,
    required this.message,
    required this.room,
    required this.isMe,
    required this.currentUserId,
    this.onOfferUpdated,
    this.onRespondToOfferOverride,
    this.onRetractOfferOverride,
  });

  @override
  State<ChatOfferBubble> createState() => _ChatOfferBubbleState();
}

class _ChatOfferBubbleState extends State<ChatOfferBubble> {
  Timer? _timer;
  Duration _timeLeft = Duration.zero;
  bool _isExpired = false;

  @override
  void initState() {
    super.initState();
    _checkExpiration();
    if (widget.message.offerStatus == 'accepted') {
      _startTimer();
    }
  }

  @override
  void didUpdateWidget(covariant ChatOfferBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    _checkExpiration();
    if (widget.message.offerStatus == 'accepted') {
      _startTimer();
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _checkExpiration() {
    final expiresAt = widget.message.offerExpiresAt;
    if (expiresAt != null) {
      final difference = expiresAt.difference(DateTime.now());
      setState(() {
        _timeLeft = difference;
        _isExpired = difference.isNegative;
      });
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      _checkExpiration();
      if (_isExpired) {
        timer.cancel();
        if (widget.onOfferUpdated != null) {
          widget.onOfferUpdated!();
        }
      }
    });
  }

  String _formatDuration(Duration duration) {
    if (duration.isNegative) return 'Expired';
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  Future<void> _respondToOffer(bool accept) async {
    HapticFeedback.mediumImpact();
    try {
      if (widget.onRespondToOfferOverride != null) {
        await widget.onRespondToOfferOverride!(accept);
      } else {
        await ChatRepository.instance.respondToOffer(widget.message.id, accept);
      }
      if (widget.onOfferUpdated != null) {
        widget.onOfferUpdated!();
      }
    } catch (e) {
      if (mounted) {
        HapticsHelper.error();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to update offer: $e')));
      }
    }
  }

  Future<void> _retractOffer() async {
    HapticFeedback.mediumImpact();
    try {
      if (widget.onRetractOfferOverride != null) {
        await widget.onRetractOfferOverride!();
      } else {
        await ChatRepository.instance.retractOffer(widget.message.id);
      }
      if (widget.onOfferUpdated != null) {
        widget.onOfferUpdated!();
      }
    } catch (e) {
      if (mounted) {
        HapticsHelper.error();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to retract offer: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final offerAmount = widget.message.offerAmountCents ?? 0;
    final formattedPrice = (offerAmount / 100).humanizedCurrency('PHP');

    final status = _isExpired
        ? 'expired'
        : (widget.message.offerStatus ?? 'pending');
    final isSeller = widget.currentUserId == widget.room.sellerId;
    final isBuyer = widget.currentUserId == widget.room.buyerId;

    // Conforming to DESIGN.md concentric corner scale (parent = 16.0, child = 8.0)
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      constraints: const BoxConstraints(maxWidth: 316),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF27272A) : const Color(0xFFF4F4F5),
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(
          color: isDark ? Colors.white12 : Colors.black12,
          width: 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: AnimatedSize(
          duration: disableAnimations ? Duration.zero : AppMotion.normal,
          curve: AppMotion.easeOut,
          alignment: Alignment.topCenter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header Row
              Row(
                children: [
                  Icon(
                    LucideIcons.tag,
                    size: 16,
                    color: isDark ? AppColors.darkPrimary : AppColors.primary,
                  ),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text(
                      'SPECIAL OFFER',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 11,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedSwitcher(
                    duration: AppMotion.fast,
                    switchInCurve: AppMotion.easeOut,
                    switchOutCurve: AppMotion.easeOut,
                    child: KeyedSubtree(
                      key: ValueKey<String>(status),
                      child: _buildStatusBadge(status, isDark),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 12),

            // Inner Content Box (Concentric inner corner radius: 16 - 8 = 8)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              decoration: BoxDecoration(
                color: isDark ? Colors.black26 : Colors.white,
                borderRadius: BorderRadius.circular(8.0),
                border: Border.all(
                  color: isDark
                      ? Colors.white10
                      : Colors.black.withValues(alpha: 0.05),
                  width: 0.5,
                ),
              ),
              child: Column(
                children: [
                  Text(
                    formattedPrice,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: isDark ? AppColors.darkPrimary : AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.message.content,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                  ),
                ],
              ),
            ),

            // Expiry/Countdown section
            if (status == 'accepted' &&
                widget.message.offerExpiresAt != null) ...[
              const SizedBox(height: 8),
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      LucideIcons.clock,
                      size: 12,
                      color: isDark ? Colors.white60 : Colors.black54,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Expires in: ${_formatDuration(_timeLeft)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: isDark ? Colors.white60 : Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Action Buttons
            if (status == 'pending') ...[
              if (isSeller) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: BouncingButton(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        backgroundColor: Colors.redAccent,
                        borderRadius: 10,
                        onPressed: () => _respondToOffer(false),
                        child: const Text(
                          'Decline',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: BouncingButton(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        backgroundColor: isDark
                            ? AppColors.darkPrimary
                            : AppColors.primary,
                        borderRadius: 10,
                        onPressed: () => _respondToOffer(true),
                        child: const Text(
                          'Accept',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              ] else if (isBuyer) ...[
                const SizedBox(height: 12),
                BouncingButton(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  backgroundColor: isDark
                      ? Colors.white10
                      : Colors.black.withValues(alpha: 0.05),
                  foregroundColor: isDark ? Colors.white70 : Colors.black87,
                  borderRadius: 10,
                  onPressed: _retractOffer,
                  child: const Text(
                    'Retract Offer',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ],

            if (status == 'accepted' && isBuyer && !_isExpired) ...[
              const SizedBox(height: 12),
              BouncingButton(
                padding: const EdgeInsets.symmetric(vertical: 12),
                backgroundColor: isDark
                    ? AppColors.darkPrimary
                    : AppColors.primary,
                borderRadius: 10,
                onPressed: () {
                  HapticFeedback.lightImpact();
                  Navigator.pushNamed<void>(
                    context,
                    AppRoutes.checkout,
                    arguments: CheckoutRouteArgs(
                      listing: widget.room.listing!,
                      offerPriceCents: offerAmount,
                    ),
                  );
                },
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.shoppingCart, size: 14),
                    SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Buy Now at Offer Price',
                        style: TextStyle(fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.bottomRight,
              child: Text(
                widget.message.createdAt.formattedTime,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? Colors.white60 : Colors.black54,
                ),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status, bool isDark) {
    Color bgColor;
    Color textColor;
    String label = status.toUpperCase();

    switch (status) {
      case 'pending':
        bgColor = Colors.amber.withValues(alpha: 0.15);
        textColor = isDark ? Colors.amber.shade300 : Colors.amber.shade800;
        break;
      case 'accepted':
        bgColor = Colors.green.withValues(alpha: 0.15);
        textColor = isDark ? Colors.green.shade300 : Colors.green.shade800;
        break;
      case 'declined':
        bgColor = Colors.red.withValues(alpha: 0.15);
        textColor = isDark ? Colors.red.shade300 : Colors.red.shade700;
        break;
      case 'expired':
        bgColor = isDark
            ? Colors.white10
            : Colors.black.withValues(alpha: 0.05);
        textColor = isDark
            ? AppColors.darkTextSecondary
            : AppColors.textSecondary;
        break;
      case 'retracted':
        bgColor = isDark
            ? Colors.white10
            : Colors.black.withValues(alpha: 0.05);
        textColor = isDark
            ? AppColors.darkTextSecondary
            : AppColors.textSecondary;
        break;
      default:
        bgColor = Colors.transparent;
        textColor = isDark
            ? AppColors.darkTextSecondary
            : AppColors.textSecondary;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontWeight: FontWeight.bold,
          fontSize: 11,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
