import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'home_page.dart';
import 'register_page.dart';

double _iv(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0).toDouble();

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> with TickerProviderStateMixin {
  late final AnimationController _logoCtrl;
  late final AnimationController _textCtrl;
  late final Animation<double> _hello;
  late final Animation<double> _selamat;
  late final Animation<double> _di;
  late final Animation<double> _kenneth;
  late final Animation<double> _underline;

  Future<void>? _loading;
  bool _welcome = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();

    _logoCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 3000));
    _textCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 4600));

    Animation<double> line(double a, double b) => CurvedAnimation(
          parent: _textCtrl,
          curve: Interval(a, b, curve: Curves.easeInOut),
        );
    _hello = line(0.00, 0.17);
    _selamat = line(0.17, 0.46);
    _di = line(0.46, 0.56);
    _kenneth = line(0.56, 0.84);
    _underline = line(0.84, 1.00);

    _loading = context.read<AuthProvider>().load();
    _run();
  }

  Future<void> _run() async {
    await _logoCtrl.forward();
    if (!mounted || _done) return;
    setState(() => _welcome = true);
    await _textCtrl.forward();
    await Future.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    _next();
  }

  /// Pindah ke halaman berikutnya (dipanggil otomatis atau saat layar diketuk)
  Future<void> _next() async {
    if (_done) return;
    _done = true;
    await _loading;
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 700),
        pageBuilder: (_, __, ___) =>
            auth.isLoggedIn ? const HomePage() : const RegisterPage(),
        transitionsBuilder: (_, animation, __, child) {
          final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _logoCtrl.dispose();
    _textCtrl.dispose();
    super.dispose();
  }

  /// Kilau cahaya yang menyapu logo dari kiri ke kanan
  Widget _shine(Widget child, double p) {
    if (p <= 0 || p >= 1) return child;
    final c = -0.3 + 1.6 * p;
    double s(double v) => v.clamp(0.0, 1.0).toDouble();
    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (rect) => LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Colors.white.withAlpha(0),
          Colors.white.withAlpha(180),
          Colors.white.withAlpha(0),
        ],
        stops: [s(c - 0.18), s(c), s(c + 0.18)],
      ).createShader(rect),
      child: child,
    );
  }

  Widget _logoStage() {
    return AnimatedBuilder(
      animation: _logoCtrl,
      builder: (context, _) {
        final t = _logoCtrl.value;
        final pop = Curves.elasticOut.transform(_iv(t, 0.05, 0.52));
        final fadeIn = Curves.easeOut.transform(_iv(t, 0.0, 0.25));
        final fadeOut = 1 - Curves.easeIn.transform(_iv(t, 0.88, 1.0));
        final lift = Curves.easeInOut.transform(_iv(t, 0.88, 1.0));
        final scale = (0.35 + 0.65 * pop) * (1 + 0.08 * lift);
        final shine = _iv(t, 0.52, 0.82);
        final opacity = (fadeIn * fadeOut).clamp(0.0, 1.0);

        return Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size.infinite,
              painter: _RipplePainter(progress: _iv(t, 0.0, 0.9), color: AppColors.brown),
            ),
            Opacity(
              opacity: opacity,
              child: Transform.scale(
                scale: 0.6 + 0.4 * pop.clamp(0.0, 1.2),
                child: Container(
                  width: 340,
                  height: 340,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [Color(0x33C9A27C), Color(0x00C9A27C)],
                    ),
                  ),
                ),
              ),
            ),
            Opacity(
              opacity: opacity,
              child: Transform.scale(
                scale: scale,
                child: _shine(const AppLogo(width: 260), shine),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _welcomeStage() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _WriteOn(animation: _hello, child: Text('hello', style: script(40))),
          _WriteOn(animation: _selamat, child: Text('Selamat datang', style: script(50))),
          _WriteOn(animation: _di, child: Text('di', style: script(40))),
          _WriteOn(animation: _kenneth, child: Text('Kenneth Resto', style: script(50))),
          const SizedBox(height: 8),
          AnimatedBuilder(
            animation: _underline,
            builder: (context, _) => CustomPaint(
              size: const Size(230, 16),
              painter: _UnderlinePainter(_underline.value),
            ),
          ),
          const SizedBox(height: 48),
          FadeTransition(
            opacity: _underline,
            child: const Text(
              'Ketuk untuk melanjutkan',
              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _next,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.1),
                  radius: 1.0,
                  colors: [Color(0xFFFBF6EF), Colors.white],
                ),
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 500),
              child: _welcome
                  ? KeyedSubtree(key: const ValueKey('welcome'), child: _welcomeStage())
                  : KeyedSubtree(key: const ValueKey('logo'), child: _logoStage()),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gelombang riak yang melebar dari tengah layar
class _RipplePainter extends CustomPainter {
  final double progress;
  final Color color;
  _RipplePainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = math.min(size.width, size.height) * 0.75;
    for (var i = 0; i < 3; i++) {
      final p = ((progress * 1.6) - i * 0.28).clamp(0.0, 1.0).toDouble();
      if (p <= 0 || p >= 1) continue;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = color.withAlpha(((1 - p) * 70).round());
      canvas.drawCircle(center, 70 + maxR * Curves.easeOut.transform(p), paint);
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) => old.progress != progress;
}

/// Garis lengkung yang tergambar di bawah "Kenneth Resto"
class _UnderlinePainter extends CustomPainter {
  final double t;
  _UnderlinePainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final path = Path()
      ..moveTo(0, size.height * 0.6)
      ..quadraticBezierTo(size.width * 0.25, size.height * 1.3, size.width * 0.5, size.height * 0.5)
      ..quadraticBezierTo(size.width * 0.75, -size.height * 0.2, size.width, size.height * 0.5);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = AppColors.brownDark;
    for (final m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * t), paint);
    }
  }

  @override
  bool shouldRepaint(_UnderlinePainter old) => old.t != t;
}

/// Efek "ditulis": teks terungkap dari kiri ke kanan dengan tepi yang lembut
class _WriteOn extends StatelessWidget {
  final Animation<double> animation;
  final Widget child;
  const _WriteOn({required this.animation, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, c) {
        final t = animation.value;
        if (t <= 0) return Opacity(opacity: 0, child: c);
        final a = (t * 1.25 - 0.25).clamp(0.0, 1.0).toDouble();
        final b = (t * 1.25).clamp(0.0, 1.0).toDouble();
        return ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) => LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: const [Colors.black, Colors.black, Colors.transparent],
            stops: [0.0, a, b],
          ).createShader(rect),
          child: c,
        );
      },
    );
  }
}