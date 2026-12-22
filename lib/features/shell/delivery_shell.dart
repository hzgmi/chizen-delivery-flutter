import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../state/delivery_controller.dart';
import '../../widgets/common.dart';
import '../earnings/earnings_view.dart';
import '../home/home_view.dart';
import '../notifications/notifications_view.dart';
import '../orders/orders_view.dart';
import '../settings/settings_view.dart';
import 'shell_tabs.dart';

class _NavMeta {
  const _NavMeta({
    required this.tab,
    required this.label,
    required this.shortLabel,
    required this.icon,
    required this.activeIcon,
  });

  final DeliveryTab tab;
  final String label;
  final String shortLabel;
  final IconData icon;
  final IconData activeIcon;
}

const List<_NavMeta> _allNav = [
  _NavMeta(
    tab: DeliveryTab.home,
    label: 'الرئيسية',
    shortLabel: 'الرئيسية',
    icon: Icons.dashboard_outlined,
    activeIcon: Icons.dashboard_rounded,
  ),
  _NavMeta(
    tab: DeliveryTab.orders,
    label: 'الطلبات والتوصيل',
    shortLabel: 'الطلبات',
    icon: Icons.local_shipping_outlined,
    activeIcon: Icons.local_shipping_rounded,
  ),
  _NavMeta(
    tab: DeliveryTab.earnings,
    label: 'الأرباح والعمولات',
    shortLabel: 'الأرباح',
    icon: Icons.account_balance_wallet_outlined,
    activeIcon: Icons.account_balance_wallet_rounded,
  ),
  _NavMeta(
    tab: DeliveryTab.notifications,
    label: 'الإشعارات',
    shortLabel: 'الإشعارات',
    icon: Icons.notifications_none_rounded,
    activeIcon: Icons.notifications_active_rounded,
  ),
  _NavMeta(
    tab: DeliveryTab.settings,
    label: 'الإعدادات',
    shortLabel: 'الإعدادات',
    icon: Icons.settings_outlined,
    activeIcon: Icons.settings_rounded,
  ),
];

String _tabTitle(DeliveryTab tab) {
  switch (tab) {
    case DeliveryTab.home:
      return 'لوحة المندوب';
    case DeliveryTab.orders:
      return 'إدارة الطلبات والتوصيل';
    case DeliveryTab.earnings:
      return 'الأرباح والعمولات';
    case DeliveryTab.notifications:
      return 'الإشعارات';
    case DeliveryTab.settings:
      return 'الإعدادات والملف الشخصي';
  }
}

class DeliveryShell extends StatefulWidget {
  const DeliveryShell({super.key});

  @override
  State<DeliveryShell> createState() => _DeliveryShellState();
}

class _DeliveryShellState extends State<DeliveryShell> {
  DeliveryTab _tab = DeliveryTab.home;

  void _go(DeliveryTab tab, [String? orderTab]) {
    final c = DeliveryScope.read(context);
    if (orderTab != null) {
      c.setTab(orderTab);
    }
    if (_tab == tab) {
      if (orderTab != null) setState(() {});
      return;
    }
    setState(() => _tab = tab);
  }

  void _openOrder(String orderId) {
    final c = DeliveryScope.read(context);
    final order = c.orderById(orderId);
    if (order == null) {
      showChzSnack(
        context,
        '⚠️ الطلب غير موجود ضمن القائمة المحمّلة حالياً',
        error: true,
      );
      return;
    }
    c.setTab('all');
    c.setStageFilter('all');
    c.setPaymentFilter('all');
    c.setDateFilter('all');
    c.setSearchQuery(order.shortId);
    setState(() => _tab = DeliveryTab.orders);
  }

  Future<void> _refresh() async {
    final c = DeliveryScope.read(context);
    if (c.refreshing) return;
    final err = await c.refresh();
    if (!mounted) return;
    if (err != null) {
      showChzSnack(context, '❌ $err', error: true);
    } else {
      showChzSnack(context, '✅ تم تحديث البيانات');
    }
  }

  Future<void> _logout() async {
    final c = DeliveryScope.read(context);
    final ok = await showConfirmDialog(
      context,
      title: 'تسجيل الخروج',
      message: 'هل تريد تسجيل الخروج من تطبيق CHIZEN Delivery؟',
      confirmLabel: 'تسجيل الخروج',
      danger: true,
    );
    if (!ok) return;
    await c.signOut();
  }

  Widget _pageFor(DeliveryTab tab) {
    switch (tab) {
      case DeliveryTab.home:
        return HomeView(onNavigate: _go);
      case DeliveryTab.orders:
        return const OrdersView();
      case DeliveryTab.earnings:
        return EarningsView(onOpenOrder: _openOrder);
      case DeliveryTab.notifications:
        return NotificationsView(onOpenOrder: _openOrder);
      case DeliveryTab.settings:
        return const SettingsView();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DeliveryScope.of(context);
    final narrow = MediaQuery.of(context).size.width < 900;
    final s = c.stats;
    final badges = <DeliveryTab, int>{
      DeliveryTab.orders: s.readyToAcceptCount + s.myActiveCount + s.transitCount,
      DeliveryTab.earnings: s.receiptsPendingCount,
      DeliveryTab.notifications: c.unreadNotifications,
    };

    final content = IndexedStack(
      index: _tab.index,
      children: [for (final n in _allNav) _pageFor(n.tab)],
    );

    if (!narrow) {
      return Scaffold(
        backgroundColor: ChzColors.bg,
        body: Container(
          decoration: const BoxDecoration(gradient: ChzColors.scaffoldGradient),
          child: SafeArea(
            child: Row(
              children: [
                _Sidebar(
                  current: _tab,
                  badges: badges,
                  onSelect: _go,
                  onRefresh: _refresh,
                  onLogout: _logout,
                ),
                Expanded(child: content),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: ChzColors.bg,
      body: Container(
        decoration: const BoxDecoration(gradient: ChzColors.scaffoldGradient),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _MobileHeader(
                title: _tabTitle(_tab),
                subtitle: '${c.me?.name ?? 'المندوب'} • ${c.me?.roleLabel ?? ''}',
                refreshing: c.refreshing,
                unread: c.unreadNotifications,
                onRefresh: _refresh,
                onNotifications: () => _go(DeliveryTab.notifications),
                onSettings: () => _go(DeliveryTab.settings),
              ),
              Expanded(child: content),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _MobileBottomBar(
        current: _tab,
        badges: badges,
        onSelect: _go,
      ),
    );
  }
}

// ───────────────────────── sidebar (wide) ─────────────────────────

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.current,
    required this.badges,
    required this.onSelect,
    required this.onRefresh,
    required this.onLogout,
  });

  final DeliveryTab current;
  final Map<DeliveryTab, int> badges;
  final void Function(DeliveryTab tab, [String? orderTab]) onSelect;
  final VoidCallback onRefresh;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final c = DeliveryScope.of(context);
    final me = c.me;
    return Container(
      width: 246,
      decoration: BoxDecoration(
        color: ChzColors.layer.withValues(alpha: 0.84),
        border: const BorderDirectional(
          end: BorderSide(color: ChzColors.borderSoft),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
            child: Row(
              children: [
                const ChzLogo(size: 42, radius: 12, withShadow: true),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      ChzGradientText(
                        'CHIZEN',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2,
                        ),
                      ),
                      Text(
                        'DELIVERY',
                        style: TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 9.5,
                          letterSpacing: 3.4,
                          color: ChzColors.tealLight,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Divider(height: 1, color: ChzColors.borderSoft),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              children: [
                for (final n in _allNav)
                  _SidebarItem(
                    meta: n,
                    active: current == n.tab,
                    badge: badges[n.tab] ?? 0,
                    onTap: () => onSelect(n.tab),
                  ),
                const SizedBox(height: 12),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0x1406B6D4),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: const Color(0x3306B6D4)),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '💡 تذكير سريع',
                        style: TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          color: ChzColors.tealLight,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'أكّد استلام الطلب من المصدر ثم ابدأ التوصيل ليصل رمز OTP للعميل، وأدخله عند التسليم لإغلاق المهمة.',
                        style: TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: ChzColors.violetSoft,
                          height: 1.55,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: ChzColors.darkGradient,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: ChzColors.borderSoft),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 17,
                        backgroundColor: ChzColors.teal.withValues(alpha: 0.3),
                        child: Text(
                          initialOf(me?.name ?? 'م'),
                          style: const TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              me?.name ?? 'المندوب',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Tajawal',
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              me?.roleLabel ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Tajawal',
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: ChzColors.tealLight,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: GradientButton(
                        label: c.refreshing ? 'تحديث...' : 'تحديث',
                        icon: Icons.refresh_rounded,
                        gradient: ChzColors.deliveryGradient,
                        fontSize: 11.5,
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        busy: c.refreshing,
                        onPressed: c.refreshing ? null : onRefresh,
                      ),
                    ),
                    const SizedBox(width: 6),
                    ChzIconButton(
                      icon: Icons.logout_rounded,
                      tooltip: 'تسجيل الخروج',
                      color: ChzColors.redLight,
                      background: const Color(0x26EF4444),
                      borderColor: const Color(0x55EF4444),
                      onTap: onLogout,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.meta,
    required this.active,
    required this.onTap,
    this.badge = 0,
  });

  final _NavMeta meta;
  final bool active;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: active ? ChzColors.deliveryGradient : null,
            color: active ? null : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              child: Row(
                children: [
                  Icon(
                    active ? meta.activeIcon : meta.icon,
                    size: 19,
                    color: active ? Colors.white : ChzColors.violet,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      meta.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 13,
                        fontWeight: active ? FontWeight.w900 : FontWeight.w700,
                        color: active ? Colors.white : ChzColors.violetSoft,
                      ),
                    ),
                  ),
                  if (badge > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: active ? Colors.white.withValues(alpha: 0.25) : ChzColors.teal,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        badge > 99 ? '99+' : '$badge',
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── mobile header & bottom bar ─────────────────────────

class _MobileHeader extends StatelessWidget {
  const _MobileHeader({
    required this.title,
    required this.subtitle,
    required this.refreshing,
    required this.unread,
    required this.onRefresh,
    required this.onNotifications,
    required this.onSettings,
  });

  final String title;
  final String subtitle;
  final bool refreshing;
  final int unread;
  final VoidCallback onRefresh;
  final VoidCallback onNotifications;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
      decoration: const BoxDecoration(
        color: Color(0x66100C2E),
        border: Border(bottom: BorderSide(color: ChzColors.borderSoft)),
      ),
      child: Row(
        children: [
          const ChzLogo(size: 36, radius: 10, withShadow: true),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: ChzColors.violet,
                  ),
                ),
              ],
            ),
          ),
          Stack(
            clipBehavior: Clip.none,
            children: [
              ChzIconButton(
                icon: Icons.notifications_none_rounded,
                tooltip: 'الإشعارات',
                size: 34,
                iconSize: 18,
                color: ChzColors.tealLight,
                background: const Color(0x2606B6D4),
                borderColor: const Color(0x5506B6D4),
                onTap: onNotifications,
              ),
              if (unread > 0)
                PositionedDirectional(
                  top: -4,
                  end: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: ChzColors.red,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      unread > 9 ? '9+' : '$unread',
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 8.5,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        height: 1.2,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 6),
          ChzIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'تحديث البيانات',
            color: ChzColors.goldLight,
            background: const Color(0x26F59E0B),
            borderColor: const Color(0x55F59E0B),
            size: 34,
            iconSize: 17,
            onTap: refreshing ? null : onRefresh,
          ),
          const SizedBox(width: 6),
          ChzIconButton(
            icon: Icons.settings_outlined,
            tooltip: 'الإعدادات',
            size: 34,
            iconSize: 17,
            onTap: onSettings,
          ),
        ],
      ),
    );
  }
}

class _MobileBottomBar extends StatelessWidget {
  const _MobileBottomBar({
    required this.current,
    required this.badges,
    required this.onSelect,
  });

  final DeliveryTab current;
  final Map<DeliveryTab, int> badges;
  final void Function(DeliveryTab tab, [String? orderTab]) onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF15102F), Color(0xFF0C0924)],
        ),
        border: Border(top: BorderSide(color: ChzColors.borderSoft)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: [
              for (final n in _allNav)
                Expanded(
                  child: _BottomItem(
                    meta: n,
                    active: current == n.tab,
                    badge: badges[n.tab] ?? 0,
                    onTap: () => onSelect(n.tab),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomItem extends StatelessWidget {
  const _BottomItem({
    required this.meta,
    required this.active,
    required this.onTap,
    this.badge = 0,
  });

  final _NavMeta meta;
  final bool active;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final color = active ? ChzColors.tealLight : ChzColors.violet;
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(active ? meta.activeIcon : meta.icon, size: 21, color: color),
              if (badge > 0)
                PositionedDirectional(
                  top: -5,
                  end: -9,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: ChzColors.red,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      badge > 9 ? '9+' : '$badge',
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 8.5,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        height: 1.2,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            meta.shortLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 9.5,
              fontWeight: active ? FontWeight.w900 : FontWeight.w700,
              color: active ? Colors.white : ChzColors.violet,
            ),
          ),
          const SizedBox(height: 2),
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: active ? 16 : 0,
            height: 2.5,
            decoration: BoxDecoration(
              gradient: ChzColors.deliveryGradient,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }
}
