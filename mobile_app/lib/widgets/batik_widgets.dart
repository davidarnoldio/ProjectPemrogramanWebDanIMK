import 'package:flutter/material.dart';

/// Clean Academic UI surface widgets for UG Attendance Mobile.
/// Preserves existing widget names/signatures for full compatibility across screens.

/// Subtle horizontal academic accent divider
class BatikRibbonTrim extends StatelessWidget {
  final double height;
  final BorderRadius? borderRadius;

  const BatikRibbonTrim({
    super.key,
    this.height = 3.0,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.zero,
      child: Container(
        width: double.infinity,
        height: height,
        color: const Color(0xFF581C87),
      ),
    );
  }
}

/// Clean academic primary surface card
class BatikCardContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius? borderRadius;
  final double batikOpacity;
  final List<Color>? gradientColors;

  const BatikCardContainer({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.borderRadius,
    this.batikOpacity = 0.0,
    this.gradientColors,
  });

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? BorderRadius.circular(18);
    final baseColor = (gradientColors != null && gradientColors!.isNotEmpty)
        ? gradientColors!.first
        : const Color(0xFF581C87);

    return Container(
      decoration: BoxDecoration(
        color: baseColor,
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Padding(
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}

/// Minimal academic badge
class BatikHeritageBadge extends StatelessWidget {
  final String label;

  const BatikHeritageBadge({
    super.key,
    this.label = "PORTAL AKADEMIK",
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF3E8FF),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE9D5FF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: Color(0xFF581C87),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: Color(0xFF581C87),
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

/// Clean academic full-screen background (crisp alabaster in light mode, deep academic purple in dark mode)
class BatikPageBackground extends StatelessWidget {
  final Widget child;
  final bool showAmbientOrbs;
  final double? batikOpacity;
  final bool isLight;

  const BatikPageBackground({
    super.key,
    required this.child,
    this.showAmbientOrbs = false,
    this.batikOpacity,
    this.isLight = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: isLight ? const Color(0xFFF8FAFC) : const Color(0xFF2E1065),
      child: child,
    );
  }
}
