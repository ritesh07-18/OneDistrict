import 'package:flutter/material.dart';
import 'package:onedistrict/core/theme/app_colors.dart';

/// Labeled status pill with explicit icon + color (works in light & dark).
/// Never relies on colour alone — every state also carries an icon/text.
class StatusChip extends StatelessWidget {
  final String status;
  final IconData? icon;

  const StatusChip({super.key, required this.status, this.icon});

  @override
  Widget build(BuildContext context) {
    final s = status.toLowerCase();
    final (Color color, IconData ic) = _lookup(context, s);
    final label = _label(context, s);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.statusTint(context, color),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon ?? ic, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  String _label(BuildContext context, String s) {
    switch (s) {
      case 'active':
        return 'Active';
      case 'draft':
        return 'Draft';
      case 'inactive':
        return 'Inactive';
      case 'completed':
        return 'Completed';
      case 'cancelled':
        return 'Cancelled';
      case 'pending':
        return 'Pending';
      case 'confirmed':
        return 'Confirmed';
      case 'submitted':
        return 'Paid – Verify';
      case 'verified':
        return 'Verified';
      case 'failed':
        return 'Failed';
      case 'refunded':
        return 'Refunded';
      case 'used':
        return 'Used';
      case 'booking_not_confirmed':
        return 'Payment Pending';
      case 'already_used':
        return 'Already Used';
      case 'accepted':
        return 'Entry Accepted';
      case 'wrong_event':
        return 'Wrong Event';
      case 'invalid':
        return 'Invalid';
      default:
        return s.isEmpty ? 'Unknown' : s[0].toUpperCase() + s.substring(1);
    }
  }

  (Color, IconData) _lookup(BuildContext context, String s) {
    switch (s) {
      case 'active':
      case 'confirmed':
      case 'verified':
      case 'accepted':
        return (AppColors.statusFulfilled(context), Icons.check_circle);
      case 'pending':
      case 'submitted':
      case 'booking_not_confirmed':
        return (AppColors.statusPending(context), Icons.hourglass_top);
      case 'cancelled':
      case 'failed':
      case 'wrong_event':
        return (AppColors.statusCancelled(context), Icons.cancel);
      case 'completed':
      case 'used':
      case 'refunded':
      case 'already_used':
        return (AppColors.statusReviewed(context), Icons.history_toggle_off);
      case 'invalid':
        return (AppColors.statusCancelled(context), Icons.error_outline);
      case 'draft':
      case 'inactive':
      default:
        return (AppColors.statusDefault(context), Icons.remove_circle_outline);
    }
  }
}

/// Placeholder shown in place of a QR code until the booking is
/// admin-confirmed. Keeps the card/ticket layout identical, just without
/// exposing a scannable QR for unverified bookings.
class QrPendingPlaceholder extends StatelessWidget {
  final double size;
  final double iconSize;
  final String label;

  const QrPendingPlaceholder({
    super.key,
    required this.size,
    this.iconSize = 40,
    this.label = 'VERIFY',
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.lock_outline, size: iconSize, color: scheme.onSurfaceVariant),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// [-  n  +] stepper enforcing min, max and available-bounds.
class QuantityStepper extends StatelessWidget {
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;
  final bool compact;

  const QuantityStepper({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final dim = compact ? 30.0 : 38.0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _btn(
          context,
          Icons.remove,
          value <= min,
          dim,
          () => onChanged(value - 1),
        ),
        Container(
          constraints: BoxConstraints(minWidth: compact ? 30 : 40),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            '$value',
            style: TextStyle(
              fontSize: compact ? 16 : 18,
              fontWeight: FontWeight.w800,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
        _btn(
          context,
          Icons.add,
          value >= max,
          dim,
          () => onChanged(value + 1),
        ),
      ],
    );
  }

  Widget _btn(BuildContext context, IconData icon, bool disabled, double size, VoidCallback onTap) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: disabled
          ? scheme.surfaceContainerHighest.withValues(alpha: 0.5)
          : scheme.primary,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: disabled ? null : onTap,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: compact ? 16 : 20,
            color: disabled ? scheme.onSurfaceVariant : scheme.onPrimary,
          ),
        ),
      ),
    );
  }
}