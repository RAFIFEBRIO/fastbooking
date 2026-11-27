import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../config.dart';
import '../models/booking_draft.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/anim.dart';
import '../widgets/common.dart';
import 'flow_helpers.dart';
import 'history_page.dart';

class SuccessPage extends StatefulWidget {
  /// Isi salah satu: reservationId (reservasi meja) atau orderId (datang langsung)
  final int? reservationId;
  final int? orderId;
  final String method; // kosong jika tanpa pembayaran
  const SuccessPage({super.key, this.reservationId, this.orderId, this.method = ''})
      : assert(reservationId != null || orderId != null);

  @override
  State<SuccessPage> createState() => _SuccessPageState();
}

class _SuccessPageState extends State<SuccessPage> {
  late Future<Map<String, dynamic>> _future;

  bool get _isOrder => widget.orderId != null;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() => _isOrder
      ? ApiService.getOrder(widget.orderId!)
      : ApiService.getReservation(widget.reservationId!);

  void _retry() => setState(() => _future = _load());

  String _hm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}.${d.minute.toString().padLeft(2, '0')}';

  Widget _body(Map<String, dynamic> res) {
    final paid = toNum(res['total_amount']) > 0;
    final items = List<dynamic>.from(res['items'] as List);

    late final String place;
    late final String detail;
    late final String code;
    late final String hint;
    late final String codeLabel;

    if (_isOrder) {
      final label = '${res['table_label'] ?? ''}'.trim();
      final c = (DateTime.tryParse('${res['created_at']}') ?? DateTime.now()).toLocal();
      place = label.isEmpty ? 'Datang langsung' : 'Meja $label';
      detail = 'Makan di tempat · ${dayShort(c)}, ${c.day} ${monthShort(c)} · ${_hm(c)}';
      code = '${res['order_code']}';
      hint = 'Tunjukkan QR ini kepada pelayan untuk memproses pesanan Anda.';
      codeLabel = 'KODE PESANAN';
    } else {
      final d = DateTime.tryParse('${res['reservation_date']}') ?? DateTime.now();
      final time = '${res['reservation_time']}'.replaceAll(':', '.');
      place = '${res['table_name']}';
      detail =
          '${res['area']} · ${dayShort(d)}, ${d.day} ${monthShort(d)} · $time · ${res['guest_count']} tamu';
      code = '${res['booking_code']}';
      hint = 'Tunjukkan QR ini kepada pelayan saat tiba.';
      codeLabel = 'KODE BOOKING';
    }

    return Stack(
      children: [
        Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
                child: Column(
                  children: [
                    const _CheckBadge(),
                    const SizedBox(height: 14),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 500),
                      child: Text(paid ? 'Pembayaran Berhasil' : 'Reservasi Berhasil',
                          textAlign: TextAlign.center, style: heading(30)),
                    ),
                    const SizedBox(height: 6),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 600),
                      child: Text(hint,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.textMuted)),
                    ),
                    const SizedBox(height: 22),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 720),
                      offset: const Offset(0, 0.12),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withAlpha(24),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: QrImageView(
                                data: 'FASTBOOKING|$code',
                                size: 200,
                                backgroundColor: Colors.white,
                                eyeStyle: const QrEyeStyle(
                                  eyeShape: QrEyeShape.square,
                                  color: AppColors.brownDark,
                                ),
                                dataModuleStyle: const QrDataModuleStyle(
                                  dataModuleShape: QrDataModuleShape.square,
                                  color: AppColors.brownDark,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(place, textAlign: TextAlign.center, style: heading(34)),
                            const SizedBox(height: 4),
                            Text(detail,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: AppColors.textMuted)),
                            const SizedBox(height: 12),
                            Text('$codeLabel · $code',
                                style: const TextStyle(
                                    letterSpacing: 1.4,
                                    fontSize: 13,
                                    color: AppColors.textMuted)),
                          ],
                        ),
                      ),
                    ),
                    if (items.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 880),
                        child: Row(
                          children: [
                            Expanded(child: Text('Pesanan Anda', style: heading(22))),
                            Text(rupiah(res['total_amount']),
                                style: const TextStyle(
                                    fontSize: 17, fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (var i = 0; i < items.length; i++)
                        FadeSlideIn(
                          delay: Duration(milliseconds: 940 + i * 70),
                          child: _itemRow(Map<String, dynamic>.from(items[i] as Map)),
                        ),
                      if (widget.method.isNotEmpty) ...[
                        const Divider(height: 24, color: AppColors.border),
                        Row(
                          children: [
                            const Expanded(
                              child: Text('Metode pembayaran',
                                  style: TextStyle(color: AppColors.textMuted)),
                            ),
                            Text(widget.method,
                                style: const TextStyle(fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
            FadeSlideIn(
              delay: const Duration(milliseconds: 1000),
              offset: const Offset(0, 0.4),
              child: Container(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 14),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PrimaryButton(
                      label: 'Lihat Pesanan',
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const HistoryPage()),
                      ),
                    ),
                    TextButton(
                      onPressed: () => goHome(context),
                      child: const Text('Kembali ke Beranda',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, color: AppColors.brownDark)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        // Konfeti di atas layar
        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 380,
          child: IgnorePointer(child: _Confetti()),
        ),
      ],
    );
  }

  Widget _itemRow(Map<String, dynamic> i) {
    final path = AppConfig.menuItemImage('${i['category_name']}', '${i['image_url']}');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.asset(
              path,
              width: 48,
              height: 48,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                width: 48,
                height: 48,
                color: AppColors.cream,
                child: const Icon(Icons.restaurant, size: 20, color: AppColors.brown),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text('${i['name']}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ),
          Text('${toNum(i['quantity']).toInt()}×',
              style: const TextStyle(color: AppColors.textMuted)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${snap.error}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppColors.red)),
                        TextButton(onPressed: _retry, child: const Text('Coba lagi')),
                        TextButton(
                          onPressed: () => goHome(context),
                          child: const Text('Kembali ke Beranda'),
                        ),
                      ],
                    ),
                  );
                }
                return _body(snap.data!);
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Lingkaran dengan centang yang membal, riak, dan garis centang yang tergambar
class _CheckBadge extends StatefulWidget {
  const _CheckBadge();

  @override
  State<_CheckBadge> createState() => _CheckBadgeState();
}

class _CheckBadgeState extends State<_CheckBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
      ..forward();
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
      builder: (context, _) {
        final t = _c.value;
        final pop = Curves.elasticOut.transform((t / 0.55).clamp(0.0, 1.0).toDouble());
        final ring = Curves.easeOut.transform(((t - 0.1) / 0.9).clamp(0.0, 1.0).toDouble());
        final check = Curves.easeOutCubic.transform(((t - 0.45) / 0.45).clamp(0.0, 1.0).toDouble());
        return SizedBox(
          width: 130,
          height: 130,
          child: CustomPaint(painter: _CheckPainter(pop, ring, check)),
        );
      },
    );
  }
}

class _CheckPainter extends CustomPainter {
  final double pop;
  final double ring;
  final double check;
  _CheckPainter(this.pop, this.ring, this.check);

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);

    // Riak yang melebar dan memudar
    if (ring > 0 && ring < 1) {
      canvas.drawCircle(
        c,
        46 + 18 * ring,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = AppColors.brown.withAlpha(((1 - ring) * 90).round()),
      );
    }

    // Lingkaran krem lalu lingkaran cokelat
    canvas.drawCircle(c, 48 * pop.clamp(0.0, 1.2), Paint()..color = AppColors.cream);
    canvas.drawCircle(c, 34 * pop.clamp(0.0, 1.2), Paint()..color = AppColors.brown);

    // Garis centang yang tergambar bertahap
    if (check > 0) {
      final p1 = c + const Offset(-14, 1);
      final p2 = c + const Offset(-4, 11);
      final p3 = c + const Offset(15, -10);
      final len1 = (p2 - p1).distance;
      final len2 = (p3 - p2).distance;
      final drawn = (len1 + len2) * check;

      final path = Path()..moveTo(p1.dx, p1.dy);
      if (drawn <= len1) {
        final f = drawn / len1;
        path.lineTo(p1.dx + (p2.dx - p1.dx) * f, p1.dy + (p2.dy - p1.dy) * f);
      } else {
        path.lineTo(p2.dx, p2.dy);
        final f = (drawn - len1) / len2;
        path.lineTo(p2.dx + (p3.dx - p2.dx) * f, p2.dy + (p3.dy - p2.dy) * f);
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(_CheckPainter old) =>
      old.pop != pop || old.ring != ring || old.check != check;
}

class _Particle {
  final double angle;
  final double speed;
  final double size;
  final double spin;
  final Color color;
  const _Particle(this.angle, this.speed, this.size, this.spin, this.color);
}

/// Letupan konfeti singkat dari atas layar
class _Confetti extends StatefulWidget {
  const _Confetti();

  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final List<_Particle> _particles;

  @override
  void initState() {
    super.initState();
    final rnd = math.Random(7);
    const colors = [
      AppColors.brown,
      Color(0xFFC9A27C),
      AppColors.green,
      Color(0xFFE8B84B),
      Color(0xFFD9805F),
    ];
    _particles = List.generate(
      38,
      (i) => _Particle(
        -math.pi * (0.1 + 0.8 * rnd.nextDouble()),
        200 + 260 * rnd.nextDouble(),
        5 + 6 * rnd.nextDouble(),
        (rnd.nextDouble() - 0.5) * 12,
        colors[rnd.nextInt(colors.length)],
      ),
    );
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))
      ..forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _ConfettiPainter(_c, _particles));
  }
}

class _ConfettiPainter extends CustomPainter {
  final Animation<double> anim;
  final List<_Particle> particles;
  _ConfettiPainter(this.anim, this.particles) : super(repaint: anim);

  @override
  void paint(Canvas canvas, Size size) {
    final t = anim.value;
    final origin = Offset(size.width / 2, 92);
    final fade = 1 - ((t - 0.6) / 0.4).clamp(0.0, 1.0).toDouble();
    if (fade <= 0) return;

    for (final p in particles) {
      final dx = math.cos(p.angle) * p.speed * t;
      final dy = math.sin(p.angle) * p.speed * t + 420 * t * t;
      canvas.save();
      canvas.translate(origin.dx + dx, origin.dy + dy);
      canvas.rotate(p.spin * t);
      final paint = Paint()..color = p.color.withAlpha((fade * 255).round());
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.6),
          const Radius.circular(1.5),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => true;
}