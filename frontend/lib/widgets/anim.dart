import 'dart:async';
import 'package:flutter/material.dart';
import '../theme.dart';

/// Muncul dengan efek pudar dan naik. Dipakai untuk muncul bertahap (stagger).
/// State dipertahankan saat di dalam daftar yang bisa digulir, jadi tidak
/// memutar ulang animasi setiap kali digulir.
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final Duration duration;
  final Offset offset;
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 520),
    this.offset = const Offset(0, 0.10),
  });

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late final AnimationController _c;
  late final Animation<double> _curve;
  Timer? _timer;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.duration);
    _curve = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    if (widget.delay == Duration.zero) {
      _c.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FadeTransition(
      opacity: _curve,
      child: SlideTransition(
        position: Tween<Offset>(begin: widget.offset, end: Offset.zero).animate(_curve),
        child: widget.child,
      ),
    );
  }
}

/// Muncul dengan efek membal. Ganti `key` supaya animasinya diputar ulang.
class PopIn extends StatelessWidget {
  final Widget child;
  final Duration duration;
  final double from;
  const PopIn({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 520),
    this.from = 0.4,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: from, end: 1.0),
      duration: duration,
      curve: Curves.elasticOut,
      builder: (_, v, c) => Transform.scale(scale: v, child: c),
      child: child,
    );
  }
}

/// Mengecil saat ditekan dan sedikit membesar saat kursor di atasnya.
/// Hanya memberi efek visual, ketukannya tetap ditangani widget di dalamnya.
class PressScale extends StatefulWidget {
  final Widget child;
  final double pressedScale;
  final double hoverScale;
  final bool enabled;
  const PressScale({
    super.key,
    required this.child,
    this.pressedScale = 0.96,
    this.hoverScale = 1.0,
    this.enabled = true,
  });

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;
  bool _hover = false;
  double _travel = 0;

  void _set(VoidCallback f) {
    if (mounted) setState(f);
  }

  double get _scale {
    if (!widget.enabled) return 1;
    if (_down) return widget.pressedScale;
    if (_hover) return widget.hoverScale;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => _set(() => _hover = true),
      onExit: (_) => _set(() => _hover = false),
      child: Listener(
        onPointerDown: (_) {
          _travel = 0;
          _set(() => _down = true);
        },
        onPointerMove: (e) {
          if (!_down) return;
          _travel += e.delta.distance;
          if (_travel > 12) _set(() => _down = false);
        },
        onPointerUp: (_) => _set(() => _down = false),
        onPointerCancel: (_) => _set(() => _down = false),
        child: AnimatedScale(
          scale: _scale,
          duration: const Duration(milliseconds: 130),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Kotak kerangka yang berdenyut, dipakai saat data sedang dimuat
class Skeleton extends StatefulWidget {
  final double? width;
  final double height;
  final double radius;
  const Skeleton({super.key, this.width, required this.height, this.radius = 14});

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 950))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: Color.lerp(
            AppColors.cream,
            AppColors.border,
            Curves.easeInOut.transform(_c.value),
          ),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}