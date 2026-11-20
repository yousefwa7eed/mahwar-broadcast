import 'package:flutter/material.dart';

/// غلاف الأفاتار القابل للتعديل: يضيف شريط تدرّج سفلي مع أيقونة قلم يظهر
/// بانزلاق ناعم بعد بناء الصفحة (وليس فوراً) — تلميح بصري أن الصورة تُعدّل.
///
/// يزامن ظهور الشريط مع استقرار المسار: أثناء انتقال الصفحة (طيران الـ Hero
/// بين تبويب «حسابي» وصفحة الملف الشخصي) يختفي الشريط، ثم يظهر بانزلاق
/// وتلاشٍ بعد وصول الصورة — فلا يسبق القلمُ الصورةَ في منتصف الشاشة.
class AvatarEditBadge extends StatefulWidget {
  final Widget child;
  final double size;
  final double borderRadius;
  final VoidCallback? onTap;

  const AvatarEditBadge({
    super.key,
    required this.child,
    required this.size,
    required this.borderRadius,
    this.onTap,
  });

  @override
  State<AvatarEditBadge> createState() => _AvatarEditBadgeState();
}

class _AvatarEditBadgeState extends State<AvatarEditBadge> {
  bool _visible = false;
  bool _revealQueued = false;
  ModalRoute<Object?>? _route;

  static const Duration _duration = Duration(milliseconds: 260);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (!identical(route, _route)) {
      _unbindRoute();
      _route = route;
      _route?.animation?.addStatusListener(_onRouteStatus);
      _route?.secondaryAnimation?.addStatusListener(_onRouteStatus);
    }
    _syncVisibility();
  }

  @override
  void dispose() {
    _unbindRoute();
    super.dispose();
  }

  void _unbindRoute() {
    _route?.animation?.removeStatusListener(_onRouteStatus);
    _route?.secondaryAnimation?.removeStatusListener(_onRouteStatus);
  }

  void _onRouteStatus(AnimationStatus _) => _syncVisibility();

  /// المسار مستقر: صفحته اكتمل دخولها، ولا صفحة أخرى تغطيه فوقه.
  bool get _routeSettled {
    final route = _route;
    if (route == null) return true;
    final primary = route.animation;
    final secondary = route.secondaryAnimation;
    return (primary == null || primary.isCompleted) &&
        (secondary == null || secondary.isDismissed);
  }

  void _syncVisibility() {
    if (!mounted) return;
    if (!_routeSettled) {
      if (_visible) setState(() => _visible = false);
      return;
    }
    if (_visible || _revealQueued) return;
    _revealQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revealQueued = false;
      if (mounted && _routeSettled && !_visible) {
        setState(() => _visible = true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            widget.child,
            if (widget.onTap != null)
              PositionedDirectional(
                start: 0,
                end: 0,
                bottom: 0,
                child: IgnorePointer(
                  child: AnimatedSlide(
                    offset: _visible ? Offset.zero : const Offset(0, 0.7),
                    duration: _duration,
                    curve: Curves.easeOutCubic,
                    child: AnimatedOpacity(
                      opacity: _visible ? 1 : 0,
                      duration: _duration,
                      curve: Curves.easeOut,
                      child: Container(
                        height: widget.size * 0.32,
                        alignment: Alignment.bottomCenter,
                        padding: EdgeInsets.only(bottom: widget.size * 0.06),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.vertical(
                            bottom: Radius.circular(widget.borderRadius),
                          ),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.5),
                            ],
                          ),
                        ),
                        child: Icon(
                          Icons.edit_rounded,
                          size: widget.size * 0.2,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}