import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Transition styles aligned with the Swiss Minimalist Design System.
enum SwissTransitionType {
  editorialSlide,
  modalSlideUp,
  revealFadeScale,
}

/// AestheticPageWrapper provides a clean, subtle entrance animation (fade + slide-up)
/// for screens and tabs.
class AestheticPageWrapper extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final double slideOffset;
  final bool showTopTrim;

  const AestheticPageWrapper({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 340),
    this.slideOffset = 14.0,
    this.showTopTrim = false,
  });

  @override
  State<AestheticPageWrapper> createState() => _AestheticPageWrapperState();
}

class _AestheticPageWrapperState extends State<AestheticPageWrapper>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );

    _slideAnimation = Tween<Offset>(
      begin: Offset(0, widget.slideOffset / 100),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    ));

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: widget.child,
      ),
    );
  }
}

/// AestheticPageRoute provides context-aware Swiss Minimalist page transitions:
/// - [SwissTransitionType.editorialSlide]: crisp horizontal slide + subtle parallax
/// - [SwissTransitionType.modalSlideUp]: bottom-up sheet reveal for Scanner / Forms
/// - [SwissTransitionType.revealFadeScale]: clean fade + subtle scale for Splash / Success
class AestheticPageRoute<T> extends PageRouteBuilder<T> {
  final Widget page;
  final SwissTransitionType type;

  AestheticPageRoute({
    required this.page,
    this.type = SwissTransitionType.editorialSlide,
  }) : super(
          pageBuilder: (context, animation, secondaryAnimation) => page,
          transitionDuration: Duration(
            milliseconds: type == SwissTransitionType.revealFadeScale ? 320 : 340,
          ),
          reverseTransitionDuration: const Duration(milliseconds: 280),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );

            switch (type) {
              case SwissTransitionType.modalSlideUp:
                final slideUp = Tween<Offset>(
                  begin: const Offset(0, 0.14),
                  end: Offset.zero,
                ).animate(curved);
                final scale = Tween<double>(begin: 0.985, end: 1.0).animate(curved);
                return FadeTransition(
                  opacity: curved,
                  child: SlideTransition(
                    position: slideUp,
                    child: ScaleTransition(scale: scale, child: child),
                  ),
                );

              case SwissTransitionType.revealFadeScale:
                final scale = Tween<double>(begin: 0.96, end: 1.0).animate(curved);
                return FadeTransition(
                  opacity: curved,
                  child: ScaleTransition(scale: scale, child: child),
                );

              case SwissTransitionType.editorialSlide:
                final slideIn = Tween<Offset>(
                  begin: const Offset(0.16, 0),
                  end: Offset.zero,
                ).animate(curved);
                final parallaxOut = Tween<Offset>(
                  begin: Offset.zero,
                  end: const Offset(-0.05, 0),
                ).animate(CurvedAnimation(
                  parent: secondaryAnimation,
                  curve: Curves.easeOutCubic,
                ));
                return SlideTransition(
                  position: parallaxOut,
                  child: FadeTransition(
                    opacity: curved,
                    child: SlideTransition(
                      position: slideIn,
                      child: child,
                    ),
                  ),
                );
            }
          },
        );
}

/// SwissPressable adds a subtle tactile spring scale (0.97) + haptic tap feedback
/// without altering layout geometry.
class SwissPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final double pressedScale;
  final bool enableHaptic;

  const SwissPressable({
    super.key,
    required this.child,
    required this.onTap,
    this.pressedScale = 0.975,
    this.enableHaptic = true,
  });

  @override
  State<SwissPressable> createState() => _SwissPressableState();
}

class _SwissPressableState extends State<SwissPressable> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: () {
        if (widget.enableHaptic) {
          HapticFeedback.lightImpact();
        }
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _isPressed ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// SwissStaggerItem animates list cards with a subtle staggered fade + upward glide.
class SwissStaggerItem extends StatefulWidget {
  final int index;
  final Widget child;

  const SwissStaggerItem({
    super.key,
    required this.index,
    required this.child,
  });

  @override
  State<SwissStaggerItem> createState() => _SwissStaggerItemState();
}

class _SwissStaggerItemState extends State<SwissStaggerItem> {
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    final delayMs = (widget.index.clamp(0, 5)) * 40;
    if (delayMs == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _visible = true);
      });
    } else {
      Future.delayed(Duration(milliseconds: delayMs), () {
        if (mounted) setState(() => _visible = true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: _visible ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      child: AnimatedSlide(
        offset: _visible ? Offset.zero : const Offset(0, 0.04),
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}
