import 'package:flutter/material.dart';
import 'package:ug_attendance_mobile/theme/swiss_theme.dart';

/// Swiss Minimalist surface helpers for UG Attendance Mobile.
/// Preserves existing class names/constructors for full compatibility across screens.

/// Thin Swiss editorial accent bar
class BatikRibbonTrim extends StatelessWidget {
  final double height;
  final BorderRadius? borderRadius;

  const BatikRibbonTrim({
    super.key,
    this.height = 2.0,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.zero,
      child: Container(
        width: double.infinity,
        height: height,
        color: SwissColors.primaryPurple,
      ),
    );
  }
}

/// Clean Swiss primary accent card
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
    final radius = borderRadius ?? BorderRadius.circular(16);
    final baseColor = (gradientColors != null && gradientColors!.isNotEmpty)
        ? gradientColors!.first
        : SwissColors.primaryPurple;

    return Container(
      decoration: BoxDecoration(
        color: baseColor,
        borderRadius: radius,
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

/// Minimal editorial badge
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
        color: SwissColors.purpleTint,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: SwissColors.purpleBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: SwissColors.primaryPurple,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: SwissColors.primaryPurple,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// Clean Swiss Minimalist page canvas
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
      color: isLight ? SwissColors.background : SwissColors.primaryPurple,
      child: child,
    );
  }
}
