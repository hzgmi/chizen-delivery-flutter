import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../state/delivery_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/delivery_widgets.dart';
import '../shell/shell_tabs.dart';

class HomeView extends StatelessWidget {
  const HomeView({super.key, required this.onNavigate});

  final DeliveryNavigate onNavigate;

  Future<void> _refresh(BuildContext context) async {
    final c = DeliveryScope.read(context);
    if (c.refreshing) return;
    final err = await c.refresh();
    if (!context.mounted) return;
    if (err != null) {
      showChzSnack(context, '❌ $err', error: true);
    } else {
      showChzSnack(context, '✅ تم تحديث البيانات');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DeliveryScope.of(context);
    final s = c.stats;
    final me = c.me;
    final active = <DeliveryOrder>[...c.myActiveOrders, ...c.transitOrders];
    final unread = c.unreadNotifications;

    return RefreshIndicator(
      color: ChzColors.teal,
      backgroundColor: ChzColors.cardBottom,
      onRefresh: () => _refresh(context),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 34),
        children: [
          // بطاقة الترحيب
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [
                  ChzColors.teal.withValues(alpha: 0.34),
                  ChzColors.purple.withValues(alpha: 0.22),
                  ChzColors.cardBottom.withValues(alpha: 0.85),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0x5506B6D4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'أهلاً ${me?.name ?? 'المندوب'} 👋',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${me?.roleLabel ?? 'مندوب التوصيل'} • ${formatDateFull(DateTime.now())}',
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: ChzColors.violetSoft,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ChzIconButton(
                      icon: Icons.refresh_rounded,
                      tooltip: 'تحديث البيانات',
                      color: ChzColors.tealLight,
                      background: const Color(0x2606B6D4),
                      borderColor: const Color(0x5506B6D4),
                      onTap: c.refreshing ? null : () => _refresh(context),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    MiniPill(
                      icon: '📥',
                      label: 'جاهز للقبول: ${s.readyToAcceptCount}',
                      color: ChzColors.tealLight,
                      background: const Color(0x2606B6D4),
                    ),
                    MiniPill(
                      icon: '🚚',
                      label: 'في الطريق: ${s.transitCount}',
                      color: ChzColors.violetSoft,
                      background: const Color(0x269B4DFF),
                    ),
                    MiniPill(
                      icon: '💰',
                      label: 'عمولات الشهر: ${formatMoney(s.monthCommissionTotal)}',
                      color: ChzColors.greenLight,
                      background: const Color(0x2622C55E),
                    ),
                    if (s.returnPendingCount > 0)
                      MiniPill(
                        icon: '↩️',
                        label: 'إرجاع معلق: ${s.returnPendingCount}',
                        color: ChzColors.amberLight,
                        background: const Color(0x26F59E0B),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          const SectionTitle('ملخص الأداء والإحصائيات'),
          const SizedBox(height: 10),
          ResponsiveGrid(
            minItemWidth: 155,
            maxColumns: 4,
            children: [
              KpiCard(
                icon: '✅',
                value: '${s.deliveredToday}',
                label: 'تسليمات اليوم',
                trend: 'هذا الأسبوع: ${s.deliveredWeek}',
                accent: ChzColors.teal,
                accent2: ChzColors.green,
              ),
              KpiCard(
                icon: '🚚',
                value: '${s.myActiveCount + s.transitCount}',
                label: 'مهامي قيد التنفيذ',
                trend: 'في الطريق الآن: ${s.transitCount}',
                accent: ChzColors.purple,
                accent2: ChzColors.cyan,
              ),
              KpiCard(
                icon: '📦',
                value: '${s.availableCount}',
                label: 'طلبات متاحة',
                trend: 'جاهزة للقبول: ${s.readyToAcceptCount}',
                accent: ChzColors.blue,
                accent2: ChzColors.teal,
              ),
              KpiCard(
                icon: '⏳',
                value: '${s.waitingDeptsCount}',
                label: 'بانتظار تأكيد الأقسام',
                trend: 'غير متاحة للقبول بعد',
                accent: ChzColors.amber,
                accent2: const Color(0xFFD97706),
              ),
              KpiCard(
                icon: '💵',
                value: formatMoney(s.codToday),
                label: 'COD محصل اليوم',
                trend: 'مطلوب تحصيله حالياً: ${formatMoney(s.codOutstanding)}',
                accent: ChzColors.green,
                accent2: ChzColors.teal,
              ),
              KpiCard(
                icon: '💰',
                value: formatMoney(s.monthCommissionTotal),
                label: 'عمولات الشهر',
                trend: 'غير مدفوع: ${formatMoney(s.unpaidCommissionTotal)}',
                accent: ChzColors.gold,
                accent2: const Color(0xFFD97706),
                valueColor: ChzColors.goldLight,
              ),
              KpiCard(
                icon: '🧾',
                value: '${s.receiptsPendingCount}',
                label: 'سندات بانتظار المحاسب',
                trend: 'إجمالي التسليمات: ${s.deliveredTotal}',
                accent: ChzColors.pink,
                accent2: ChzColors.purple,
              ),
              KpiCard(
                icon: '🎯',
                value: formatMoney(s.expectedCommissionToday),
                label: 'عمولة متوقعة اليوم',
                trend: 'تقديرية حتى تأكيد المحاسب',
                accent: ChzColors.cyan,
                accent2: ChzColors.blue,
              ),
            ],
          ),
          const SizedBox(height: 18),

          const SectionTitle('إجراءات سريعة'),
          const SizedBox(height: 10),
          ResponsiveGrid(
            minItemWidth: 160,
            maxColumns: 3,
            children: [
              _QuickAction(
                icon: '📥',
                title: 'الطلبات المتاحة',
                subtitle: 'استعرض الطلبات الجاهزة للقبول',
                badge: s.readyToAcceptCount,
                color: ChzColors.tealLight,
                background: const Color(0x2606B6D4),
                onTap: () => onNavigate(DeliveryTab.orders, 'available'),
              ),
              _QuickAction(
                icon: '🧰',
                title: 'مهامي الحالية',
                subtitle: 'المهام المسندة إليك',
                badge: s.myActiveCount,
                color: ChzColors.violetSoft,
                background: const Color(0x269B4DFF),
                onTap: () => onNavigate(DeliveryTab.orders, 'mine'),
              ),
              _QuickAction(
                icon: '🛣️',
                title: 'في الطريق',
                subtitle: 'طلبات بانتظار تأكيد التسليم',
                badge: s.transitCount,
                color: ChzColors.amberLight,
                background: const Color(0x26F59E0B),
                onTap: () => onNavigate(DeliveryTab.orders, 'transit'),
              ),
              _QuickAction(
                icon: '🏁',
                title: 'سجل التسليمات',
                subtitle: 'أرشيف التسليمات السابقة',
                badge: s.deliveredTotal,
                color: ChzColors.greenLight,
                background: const Color(0x2622C55E),
                onTap: () => onNavigate(DeliveryTab.orders, 'done'),
              ),
              _QuickAction(
                icon: '💰',
                title: 'الأرباح والعمولات',
                subtitle: 'العمولات الفعلية والتقديرية',
                badge: s.receiptsPendingCount,
                color: ChzColors.goldLight,
                background: const Color(0x26F59E0B),
                onTap: () => onNavigate(DeliveryTab.earnings),
              ),
              _QuickAction(
                icon: '🔔',
                title: 'الإشعارات',
                subtitle: 'تحديثات الطلبات والمهام',
                badge: unread,
                color: ChzColors.pink,
                background: const Color(0x26EC4899),
                onTap: () => onNavigate(DeliveryTab.notifications),
              ),
            ],
          ),
          const SizedBox(height: 18),

          SectionTitle(
            'مهامي النشطة',
            trailing: TextButton(
              onPressed: () => onNavigate(DeliveryTab.orders, 'mine'),
              child: const Text(
                'عرض الكل',
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: ChzColors.tealLight,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (active.isEmpty)
            const SectionEmpty(
              icon: '🛵',
              text: 'لا توجد مهام نشطة حالياً — ابدأ بقبول مهمة من الطلبات المتاحة.',
            )
          else
            for (final o in active.take(4)) ...[
              _ActiveOrderTile(
                order: o,
                onTap: () => onNavigate(
                  DeliveryTab.orders,
                  o.stage == DlvStage.onTheWay ? 'transit' : 'mine',
                ),
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.color,
    required this.background,
    required this.onTap,
  });

  final String icon;
  final String title;
  final String subtitle;
  final int badge;
  final Color color;
  final Color background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: ChzColors.darkGradient,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(icon, style: const TextStyle(fontSize: 21)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Tajawal',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          if (badge > 0) ...[
                            const SizedBox(width: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Text(
                                badge > 99 ? '99+' : '$badge',
                                style: TextStyle(
                                  fontFamily: 'Tajawal',
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w900,
                                  color: color,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: ChzColors.violet,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActiveOrderTile extends StatelessWidget {
  const _ActiveOrderTile({required this.order, required this.onTap});

  final DeliveryOrder order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: ChzColors.darkGradient,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: ChzColors.borderSoft),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: ChzColors.deliveryGradient,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text(
                    DlvStage.icon(order.stage),
                    style: const TextStyle(fontSize: 18),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '#${order.shortId} · ${order.customerName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${order.stageLabel} • ${formatMoney(order.total)}'
                        '${order.isPaid ? '' : ' • COD'}',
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
                const SizedBox(width: 8),
                ToneBadge(label: order.stageLabel, tone: _tone(order.stageTone)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _tone(String raw) {
    if (raw == 'pink') return 'teal';
    if (raw == 'gray') return 'blue';
    return raw;
  }
}
