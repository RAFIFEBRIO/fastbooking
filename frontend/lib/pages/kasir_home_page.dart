import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/receipt.dart';
import '../widgets/responsive.dart';
import 'register_page.dart';

const _green = Color(0xFF17713D);
const _greenBg = Color(0xFFE3F3E9);
const _amber = Color(0xFF8A4B00);
const _amberBg = Color(0xFFFDF0DC);
const _red = Color(0xFF8F1E18);
const _redBg = Color(0xFFFBE7E5);
const _gold = Color(0xFFE8B04A);
const _line = Color(0xFFEADFD3);
const _ink = Color(0xFF2B1E16);
const _holdSeconds = 900; // batas bayar 15 menit

/// Dashboard kasir: memantau reservasi meja dan pesanan datang langsung.
class KasirHomePage extends StatefulWidget {
  const KasirHomePage({super.key});

  @override
  State<KasirHomePage> createState() => _KasirHomePageState();
}

class _KasirHomePageState extends State<KasirHomePage> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;
  String _date = 'today'; // today | all | YYYY-MM-DD
  String _status = 'all'; // all | pending | paid | cancelled
  String _kind = 'all'; // all | reservation | order
  String _query = '';
  Map<String, dynamic>? _selected;
  Map<String, dynamic>? _detail;
  bool _detailLoading = false;
  DateTime _fetchedAt = DateTime.now();
  Timer? _refreshTimer;
  Timer? _tickTimer;

  @override
  void initState() {
    super.initState();
    _load();
    _refreshTimer =
        Timer.periodic(const Duration(seconds: 30), (_) => _load(silent: true));
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final pending = _orders.where((o) => o['status'] == 'pending').toList();
      if (pending.isEmpty) return;
      setState(() {});
      final expired = pending.any((o) => _remaining(o) == 0);
      if (expired && DateTime.now().difference(_fetchedAt).inSeconds >= 5) {
        _load(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _tickTimer?.cancel();
    super.dispose();
  }

  // ---------------------------------------------------------------- data
  List<Map<String, dynamic>> get _orders => ((_data?['orders'] as List?) ?? [])
      .map((e) => Map<String, dynamic>.from(e as Map))
      .toList();

  Map<String, dynamic> get _summary =>
      Map<String, dynamic>.from((_data?['summary'] as Map?) ?? {});

  int _count(String key) => ((_summary[key] as num?) ?? 0).toInt();

  List<Map<String, dynamic>> get _filtered {
    final q = _query.trim().toLowerCase();
    return _orders.where((o) {
      if (_status != 'all' && o['status'] != _status) return false;
      if (_kind != 'all' && o['kind'] != _kind) return false;
      if (q.isNotEmpty) {
        final hay = '${o['code']} ${o['customer_name']}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  int _remaining(Map<String, dynamic> o) {
    final e = o['expires_in'];
    if (e == null) return 0;
    final left = (e as num).toInt() - DateTime.now().difference(_fetchedAt).inSeconds;
    return left < 0 ? 0 : left;
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final d = await ApiService.kasirDashboard(date: _date);
      if (!mounted) return;
      setState(() {
        _data = d;
        _loading = false;
        _error = null;
        _fetchedAt = DateTime.now();
      });
      final sel = _selected;
      if (sel != null) {
        final still = _orders.where((o) => o['kind'] == sel['kind'] && o['id'] == sel['id']);
        if (still.isNotEmpty) {
          _loadDetail(still.first, silent: true);
        } else {
          setState(() {
            _selected = null;
            _detail = null;
          });
        }
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _loadDetail(Map<String, dynamic> o, {bool silent = false}) async {
    if (!silent) {
      setState(() {
        _detailLoading = true;
        _detail = null;
      });
    }
    try {
      final d = await ApiService.kasirOrderDetail(o['kind'] as String, (o['id'] as num).toInt());
      if (!mounted) return;
      final sel = _selected;
      if (sel == null || sel['id'] != o['id'] || sel['kind'] != o['kind']) return;
      setState(() {
        _detail = d;
        _detailLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _detailLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _select(Map<String, dynamic> o, bool wide) async {
    setState(() => _selected = o);
    await _loadDetail(o);
    if (!wide && mounted && _detail != null) {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (_) => SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: _detailBody(_detail!),
        ),
      );
    }
  }

  Future<void> _print(Map<String, dynamic> detail) async {
    try {
      await printReceipt(detail);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal mencetak struk: $e')));
    }
  }

  Future<void> _pickDate(String v) async {
    if (v == 'pick') {
      final d = await showDatePicker(
        context: context,
        initialDate: DateTime.now(),
        firstDate: DateTime(2024),
        lastDate: DateTime(2100),
      );
      if (d == null) return;
      v = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    }
    setState(() {
      _date = v;
      _selected = null;
      _detail = null;
    });
    _load();
  }

  Future<void> _logout() async {
    await context.read<AuthProvider>().logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const RegisterPage()),
      (route) => false,
    );
  }

  // ---------------------------------------------------------------- teks
  String _two(int n) => n.toString().padLeft(2, '0');

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 11) return 'Selamat pagi';
    if (h < 15) return 'Selamat siang';
    if (h < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  String _dateLabel() {
    if (_date == 'today') return 'Hari ini';
    if (_date == 'all') return 'Semua tanggal';
    return _date;
  }

  String _tableText(Map<String, dynamic> o) {
    final name = ((o['table_name'] as String?) ?? '').trim();
    if (name.isEmpty || name == '-') return 'Tanpa nomor meja';
    return name.toLowerCase().startsWith('meja') ? name : 'Meja $name';
  }

  String _subText(Map<String, dynamic> o) {
    final guests = o['guest_count'];
    return guests == null ? _tableText(o) : '${_tableText(o)} · $guests tamu';
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }

  String _methodLabel(String? m) {
    switch (m) {
      case 'qris':
        return 'QRIS';
      case 'ovo':
        return 'OVO';
      case 'gopay':
        return 'GoPay';
      case 'transfer':
        return 'transfer';
      default:
        return m ?? '-';
    }
  }

  // ---------------------------------------------------------------- widget kecil
  Widget _statusChip(String status) {
    late final String label;
    late final Color fg;
    late final Color bg;
    switch (status) {
      case 'paid':
        label = 'Lunas';
        fg = _green;
        bg = _greenBg;
        break;
      case 'pending':
        label = 'Menunggu bayar';
        fg = _amber;
        bg = _amberBg;
        break;
      default:
        label = 'Dibatalkan';
        fg = _red;
        bg = _redBg;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(color: fg, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
      ]),
    );
  }

  Widget _kindPill(String kind) {
    final res = kind == 'reservation';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: res ? const Color(0xFFF3E8DF) : const Color(0xFFE6EEF4),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(res ? 'Reservasi meja' : 'Datang langsung',
          style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: res ? AppColors.brown : const Color(0xFF2F4A5E))),
    );
  }

  Widget _avatar(String name) => Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: const BoxDecoration(color: _line, shape: BoxShape.circle),
        child: Text(_initials(name),
            style: const TextStyle(color: AppColors.brown, fontWeight: FontWeight.w700, fontSize: 13)),
      );

  Widget _pill(String label, bool on, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: on ? AppColors.brown : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: on ? AppColors.brown : const Color(0xFFE2D4C4)),
          ),
          child: Text(label,
              style: TextStyle(
                  fontWeight: FontWeight.w600, fontSize: 13, color: on ? Colors.white : _ink)),
        ),
      );

  Widget _tile(String label, String value, {Color? valueColor}) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0x1FFFFFFF),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0x2EFFFFFF)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: Color(0xFFE6D9CB), fontSize: 13)),
          const SizedBox(height: 6),
          Text(value, style: heading(26).copyWith(color: valueColor ?? Colors.white)),
        ]),
      );

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 92, child: Text(k, style: const TextStyle(color: AppColors.textMuted, fontSize: 13))),
          Expanded(child: Text(v, textAlign: TextAlign.right, style: const TextStyle(fontSize: 14))),
        ]),
      );

  Widget _step(IconData icon, Color color, String title, String? sub) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              if (sub != null) Text(sub, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
            ]),
          ),
        ]),
      );

  // ---------------------------------------------------------------- hero
  Widget _hero(bool wide, String name) {
    final total = _count('total');
    final segs = <Widget>[];
    void seg(int n, Color c) {
      if (n > 0) {
        if (segs.isNotEmpty) segs.add(const SizedBox(width: 3));
        segs.add(Expanded(flex: n, child: Container(color: c)));
      }
    }
    seg(_count('paid'), const Color(0xFF6FCB93));
    seg(_count('pending'), const Color(0xFFF4C874));
    seg(_count('cancelled'), const Color(0xFFF29A93));

    final tiles = <Widget>[
      _tile('Menunggu bayar', '${_count('pending')}', valueColor: const Color(0xFFF4C874)),
      _tile('Sudah lunas', '${_count('paid')}'),
      _tile('Reservasi meja', '${_count('reservations')}'),
      _tile('Pendapatan lunas', rupiah(_summary['revenue'] ?? 0)),
    ];

    return Container(
      padding: EdgeInsets.all(wide ? 28 : 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.brown, Color(0xFF34231A)],
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(
          spacing: 16,
          runSpacing: 14,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(_greeting(), style: const TextStyle(color: _gold, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text('Halo, $name', style: heading(wide ? 32 : 26).copyWith(color: Colors.white)),
              const SizedBox(height: 6),
              Text('Diperbarui ${_two(_fetchedAt.hour)}:${_two(_fetchedAt.minute)} · otomatis tiap 30 detik',
                  style: const TextStyle(color: Color(0xFFE6D9CB), fontSize: 13)),
            ]),
            Row(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(
                width: wide ? 260 : 180,
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Cari kode atau nama',
                    hintStyle: const TextStyle(color: Color(0xCCFFFFFF)),
                    prefixIcon: const Icon(Icons.search, color: Color(0xCCFFFFFF)),
                    filled: true,
                    fillColor: const Color(0x1FFFFFFF),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Segarkan',
                onPressed: () => _load(),
                icon: const Icon(Icons.refresh, color: _gold),
              ),
              IconButton(
                tooltip: 'Keluar',
                onPressed: _logout,
                icon: const Icon(Icons.logout, color: Colors.white),
              ),
            ]),
          ],
        ),
        const SizedBox(height: 20),
        LayoutBuilder(builder: (context, c) {
          final n = wide ? 4 : 2;
          final w = (c.maxWidth - 12 * (n - 1)) / n;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: tiles.map((t) => SizedBox(width: w, child: t)).toList(),
          );
        }),
        if (total > 0) ...[
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(height: 10, child: Row(children: segs)),
          ),
          const SizedBox(height: 8),
          Text('Lunas ${_count('paid')} · Menunggu ${_count('pending')} · Dibatalkan ${_count('cancelled')} · $total pesanan',
              style: const TextStyle(color: Color(0xFFE6D9CB), fontSize: 12)),
        ],
      ]),
    );
  }

  // ---------------------------------------------------------------- perlu perhatian
  Widget _attention() {
    final pending = _orders.where((o) => o['status'] == 'pending').toList();
    if (pending.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Perlu perhatian', style: heading(20)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 14,
          runSpacing: 14,
          children: pending.map((o) {
            final left = _remaining(o);
            return SizedBox(
              width: 300,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  color: Colors.white,
                  child: IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Container(width: 5, color: _gold),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                              Text('${o['code']}', style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: .4)),
                              Text(rupiah(o['total_amount']), style: const TextStyle(fontWeight: FontWeight.w600)),
                            ]),
                            Text('${o['customer_name']} · ${_subText(o)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                            const SizedBox(height: 10),
                            Text(mmss(left), style: heading(28)),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: (left / _holdSeconds).clamp(0.0, 1.0).toDouble(),
                                minHeight: 7,
                                backgroundColor: const Color(0xFFF1E8DD),
                                valueColor: const AlwaysStoppedAnimation<Color>(_gold),
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text('Batal otomatis jika tidak dibayar',
                                style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                          ]),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ]),
    );
  }

  // ---------------------------------------------------------------- filter
  Widget _filters() {
    final statusTabs = <List<String>>[
      ['all', 'Semua · ${_count('total')}'],
      ['pending', 'Menunggu bayar · ${_count('pending')}'],
      ['paid', 'Lunas · ${_count('paid')}'],
      ['cancelled', 'Dibatalkan · ${_count('cancelled')}'],
    ];
    final kindTabs = <List<String>>[
      ['all', 'Semua jenis'],
      ['reservation', 'Reservasi meja'],
      ['order', 'Datang langsung'],
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 14),
      child: Wrap(
        spacing: 24,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in statusTabs) _pill(t[1], _status == t[0], () => setState(() => _status = t[0])),
          ]),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            for (final t in kindTabs) _pill(t[1], _kind == t[0], () => setState(() => _kind = t[0])),
            PopupMenuButton<String>(
              onSelected: _pickDate,
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'today', child: Text('Hari ini')),
                PopupMenuItem(value: 'all', child: Text('Semua tanggal')),
                PopupMenuItem(value: 'pick', child: Text('Pilih tanggal...')),
              ],
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFFE2D4C4)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.event, size: 16, color: AppColors.brown),
                  const SizedBox(width: 6),
                  Text(_dateLabel(), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const Icon(Icons.arrow_drop_down, size: 18, color: AppColors.brown),
                ]),
              ),
            ),
          ]),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- daftar
  Widget _orderRow(Map<String, dynamic> o, bool wide) {
    final status = o['status'] as String;
    final sel = _selected != null && _selected!['id'] == o['id'] && _selected!['kind'] == o['kind'];
    final name = (o['customer_name'] as String?) ?? '-';
    final edge = status == 'pending' ? _gold : (sel ? AppColors.brown : Colors.transparent);

    final Widget content = wide
        ? Row(children: [
            SizedBox(width: 56, child: Text('${o['time_label']}', style: const TextStyle(fontWeight: FontWeight.w600))),
            Expanded(
              flex: 3,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${o['code']}', style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: .4)),
                const SizedBox(height: 4),
                _kindPill(o['kind'] as String),
              ]),
            ),
            Expanded(
              flex: 4,
              child: Row(children: [
                _avatar(name),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(_subText(o),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  ]),
                ),
              ]),
            ),
            SizedBox(width: 110, child: Text(rupiah(o['total_amount']))),
            SizedBox(
              width: 150,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _statusChip(status),
                  if (status == 'pending')
                    Text('sisa ${mmss(_remaining(o))}',
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                ]),
              ),
            ),
          ])
        : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _avatar(name),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('${o['code']}', style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: .4)),
                  _statusChip(status),
                ]),
                const SizedBox(height: 4),
                Text('$name · ${_subText(o)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                const SizedBox(height: 6),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  _kindPill(o['kind'] as String),
                  Text('${o['time_label']} · ${rupiah(o['total_amount'])}',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                ]),
              ]),
            ),
          ]);

    return InkWell(
      onTap: () => _select(o, wide),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: sel ? const Color(0xFFF7F2EB) : Colors.white,
          border: Border(
            bottom: const BorderSide(color: Color(0xFFF1E8DD)),
            left: BorderSide(color: edge, width: 4),
          ),
        ),
        child: content,
      ),
    );
  }

  Widget _list(bool wide) {
    final rows = _filtered;
    Widget body;
    if (_loading && _data == null) {
      body = const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
    } else if (_error != null && _data == null) {
      body = Padding(
        padding: const EdgeInsets.all(32),
        child: Column(children: [
          Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: _red)),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: () => _load(), child: const Text('Coba lagi')),
        ]),
      );
    } else if (rows.isEmpty) {
      body = const Padding(
        padding: EdgeInsets.all(40),
        child: Center(
          child: Text('Belum ada pesanan yang cocok.', style: TextStyle(color: AppColors.textMuted)),
        ),
      );
    } else {
      body = Column(children: [
        if (wide)
          Container(
            color: const Color(0xFFFBF8F4),
            padding: const EdgeInsets.fromLTRB(18, 12, 14, 12),
            child: const Row(children: [
              SizedBox(width: 56, child: Text('Jam', style: _head)),
              Expanded(flex: 3, child: Text('Pesanan', style: _head)),
              Expanded(flex: 4, child: Text('Pelanggan', style: _head)),
              SizedBox(width: 110, child: Text('Total', style: _head)),
              SizedBox(width: 150, child: Text('Status', style: _head)),
            ]),
          ),
        for (final o in rows) _orderRow(o, wide),
      ]);
    }
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      clipBehavior: Clip.antiAlias,
      child: body,
    );
  }

  static const _head = TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textMuted);

  // ---------------------------------------------------------------- detail
  Widget _detailBody(Map<String, dynamic> d) {
    final o = Map<String, dynamic>.from(d['order'] as Map);
    final items = (d['items'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final status = o['status'] as String;
    final isRes = o['kind'] == 'reservation';
    final notes = ((o['notes'] as String?) ?? '').trim();

    final steps = <Widget>[
      _step(Icons.check_circle, _green, 'Pesanan dibuat', '${o['created_time']}'),
    ];
    if (status == 'paid') {
      steps.add(_step(Icons.check_circle, _green, 'Dibayar dengan ${_methodLabel(o['payment_method'] as String?)}',
          o['paid_time'] == null ? null : '${o['paid_time']}'));
    } else if (status == 'pending') {
      steps.add(_step(Icons.radio_button_unchecked, _gold, 'Menunggu pembayaran', 'Sisa ${mmss(_remaining(o))}'));
    } else {
      steps.add(_step(Icons.cancel, _red, 'Dibatalkan', 'Tidak dibayar dalam 15 menit'));
    }
    if (isRes && status != 'cancelled') {
      steps.add(_step(Icons.radio_button_unchecked, AppColors.textMuted, 'Tamu tiba', 'Dijadwalkan ${o['reservation_time']}'));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Detail pesanan', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
            const SizedBox(height: 4),
            Text('${o['code']}', style: heading(22)),
          ]),
        ),
        _statusChip(status),
      ]),
      const SizedBox(height: 18),
      ...steps,
      const Divider(height: 28, color: _line),
      _kv('Jenis', isRes ? 'Reservasi meja' : 'Datang langsung'),
      _kv('Meja', _tableText(o)),
      if (isRes) _kv('Jadwal', '${o['reservation_date']} · ${o['reservation_time']}'),
      if (isRes) _kv('Tamu', '${o['guest_count']} orang'),
      _kv('Pelanggan', '${o['customer_name'] ?? '-'}'),
      if (o['customer_phone'] != null) _kv('Telepon', '${o['customer_phone']}'),
      if (notes.isNotEmpty) _kv('Catatan', notes),
      const Divider(height: 28, color: _line),
      const Text('Menu dipesan', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
      const SizedBox(height: 10),
      for (final i in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Expanded(child: Text('${i['quantity']} × ${i['name']}')),
              Text(rupiah((i['price'] as num) * (i['quantity'] as num))),
            ]),
            if (((i['note'] as String?) ?? '').trim().isNotEmpty)
              Text('${i['note']}', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
          ]),
        ),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: const Color(0xFFFBF8F4), borderRadius: BorderRadius.circular(12)),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Subtotal', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
            Text(rupiah(d['subtotal'])),
          ]),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Pajak dan layanan 15%', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
            Text(rupiah(d['fee'])),
          ]),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Total', style: heading(18)),
            Text(rupiah(o['total_amount']), style: heading(18)),
          ]),
        ]),
      ),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: status == 'paid' ? () => _print(d) : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.brown,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            icon: const Icon(Icons.print, size: 16),
            label: const Text('Cetak struk'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: '${o['code']}'));
              if (!mounted) return;
              ScaffoldMessenger.of(context)
                  .showSnackBar(const SnackBar(content: Text('Kode disalin')));
            },
            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Salin kode'),
          ),
        ),
      ]),
      if (status != 'paid')
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('Struk hanya bisa dicetak untuk pesanan yang sudah lunas.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
        ),
    ]);
  }

  Widget _detailPanel() {
    Widget child;
    if (_selected == null) {
      child = const Padding(
        padding: EdgeInsets.all(32),
        child: Center(
          child: Text('Pilih satu pesanan untuk melihat detailnya.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted)),
        ),
      );
    } else if (_detailLoading || _detail == null) {
      child = const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
    } else {
      child = Padding(padding: const EdgeInsets.all(22), child: _detailBody(_detail!));
    }
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      child: child,
    );
  }

  // ---------------------------------------------------------------- build
  @override
  Widget build(BuildContext context) {
    final name = (context.watch<AuthProvider>().user?['full_name'] as String?) ?? 'Kasir';
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth >= Responsive.desktop;
          return SingleChildScrollView(
            padding: EdgeInsets.all(wide ? 28 : 14),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1280),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _hero(wide, name),
                  _attention(),
                  _filters(),
                  if (_error != null && _data != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(_error!, style: const TextStyle(color: _red)),
                    ),
                  wide
                      ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(child: _list(true)),
                          const SizedBox(width: 20),
                          SizedBox(width: 350, child: _detailPanel()),
                        ])
                      : _list(false),
                ]),
              ),
            ),
          );
        }),
      ),
    );
  }
}