import 'package:flutter/material.dart';
import '../theme.dart';
import '../widgets/anim.dart';
import '../widgets/common.dart';
import '../widgets/responsive.dart';
import 'account_tab.dart';
import 'beranda_tab.dart';
import 'menu_tab.dart';
import 'notifications_tab.dart';

class _NavData {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _NavData(this.icon, this.activeIcon, this.label);
}

const _navItems = [
  _NavData(Icons.home_outlined, Icons.home, 'Beranda'),
  _NavData(Icons.menu, Icons.menu, 'Menu'),
  _NavData(Icons.notifications_none, Icons.notifications, 'Notifikasi'),
  _NavData(Icons.person_outline, Icons.person, 'Akun'),
];

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      BerandaTab(onOpenNotifications: () => setState(() => _index = 2)),
      MenuTab(onGoHome: () => setState(() => _index = 0)),
      NotificationsTab(active: _index == 2),
      AccountTab(active: _index == 3),
    ];

    // IndexedStack menjaga state tiap tab, _TabFade memberi efek saat tab dibuka
    final body = IndexedStack(
      index: _index,
      children: [
        for (var i = 0; i < pages.length; i++) _TabFade(active: _index == i, child: pages[i]),
      ],
    );

    // Desktop: menu samping di kiri
    if (Responsive.isDesktop(context)) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: Row(
          children: [
            _SideNav(
              selected: _index,
              onSelect: (i) => setState(() => _index = i),
            ),
            const VerticalDivider(width: 1, color: AppColors.border),
            Expanded(child: body),
          ],
        ),
      );
    }

    // Android / layar sempit: menu di bawah
    return Scaffold(
      backgroundColor: Colors.white,
      body: body,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              for (var i = 0; i < _navItems.length; i++)
                _BottomItem(
                  data: _navItems[i],
                  selected: _index == i,
                  onTap: () => setState(() => _index = i),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Isi tab memudar dan naik sedikit setiap kali tab dibuka
class _TabFade extends StatefulWidget {
  final bool active;
  final Widget child;
  const _TabFade({required this.active, required this.child});

  @override
  State<_TabFade> createState() => _TabFadeState();
}

class _TabFadeState extends State<_TabFade> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _curve;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
      value: widget.active ? 1 : 0,
    );
    _curve = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  }

  @override
  void didUpdateWidget(covariant _TabFade old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _curve,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.02), end: Offset.zero).animate(_curve),
        child: widget.child,
      ),
    );
  }
}

class _BottomItem extends StatelessWidget {
  final _NavData data;
  final bool selected;
  final VoidCallback onTap;
  const _BottomItem({required this.data, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.brownDark : AppColors.textMuted;
    return Expanded(
      child: PressScale(
        pressedScale: 0.92,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  padding: EdgeInsets.symmetric(horizontal: selected ? 22 : 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.cream : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: AnimatedScale(
                    scale: selected ? 1.12 : 1.0,
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutBack,
                    child: Icon(selected ? data.activeIcon : data.icon, size: 26, color: color),
                  ),
                ),
                const SizedBox(height: 2),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 200),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                    color: color,
                  ),
                  child: Text(data.label),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SideNav extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onSelect;
  const _SideNav({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 250,
      color: AppColors.creamSoft,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 28),
            const Center(child: AppLogo(width: 170)),
            const SizedBox(height: 32),
            for (var i = 0; i < _navItems.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                child: PressScale(
                  pressedScale: 0.97,
                  hoverScale: 1.02,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => onSelect(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOut,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: selected == i ? AppColors.cream : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            AnimatedScale(
                              scale: selected == i ? 1.12 : 1.0,
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOutBack,
                              child: Icon(
                                selected == i ? _navItems[i].activeIcon : _navItems[i].icon,
                                size: 26,
                                color: selected == i ? AppColors.brown : AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(width: 14),
                            AnimatedDefaultTextStyle(
                              duration: const Duration(milliseconds: 200),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: selected == i ? FontWeight.w800 : FontWeight.w500,
                                color:
                                    selected == i ? AppColors.brownDark : AppColors.textMuted,
                              ),
                              child: Text(_navItems[i].label),
                            ),
                          ],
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