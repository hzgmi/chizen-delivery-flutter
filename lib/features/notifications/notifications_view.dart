import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../state/delivery_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/delivery_widgets.dart';

class NotificationsView extends StatelessWidget {
  const NotificationsView({super.key, this.onOpenOrder});

  final ValueChanged<String>? onOpenOrder;

  Future<void> _refresh(BuildContext context) async {
    final c = DeliveryScope.read(context);
    if (c.refreshing) return;
    final err = await c.refresh();
    if (!context.mounted) return;
    if (err != null) {
      showChzSnack(context, '❌ $err', error: true);
    } else {
      showChzSnack(context, '✅ تم تحديث الإشعارات');
    }
  }

  Future<void> _markAll(BuildContext context) async {
    final c = DeliveryScope.read(context);
    final err = await c.markAllNotificationsRead();
    if (!context.mounted) return;
    if (err != null) {
      showChzSnack(context, '❌ $err', error: true);
    } else {
      showChzSnack(context, '✅ تم تعليم جميع الإشعارات كمقروءة');
    }
  }

  Future<void> _tapNotice(BuildContext context, NoticeRecord n) async {
    final c = DeliveryScope.read(context);
    if (!n.read) {
      final err = await c.markNotificationRead(n.id);
      if (err != null && context.mounted) {
        showChzSnack(context, '⚠️ $err', error: true);
      }
    }
    if (!context.mounted) return;
    if (n.orderId.isNotEmpty) {
      onOpenOrder?.call(n.orderId);
    } else {
      showChzSnack(context, 'ℹ️ ${n.title}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DeliveryScope.of(context);
    final notices = c.notifications;
    final unread = c.unreadNotifications;

    return RefreshIndicator(
      color: ChzColors.teal,
      backgroundColor: ChzColors.cardBottom,
      onRefresh: () => _refresh(context),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 34),
        children: [
          PageHeader(
            title: 'الإشعارات',
            subtitle: unread > 0
                ? 'لديك $unread إشعار غير مقروء من أصل ${notices.length}'
                : 'جميع الإشعارات مقروءة (${notices.length})',
            icon: '🔔',
            actions: [
              SoftActionButton(
                label: c.refreshing ? 'جارٍ التحديث...' : 'تحديث',
                icon: Icons.refresh_rounded,
                color: ChzColors.tealLight,
                background: const Color(0x2606B6D4),
                busy: c.refreshing,
                onTap: c.refreshing ? null : () => _refresh(context),
              ),
              if (unread > 0)
                SoftActionButton(
                  label: 'تعليم الكل كمقروء',
                  icon: Icons.done_all_rounded,
                  color: ChzColors.greenLight,
                  background: const Color(0x2622C55E),
                  onTap: () => _markAll(context),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (notices.isEmpty)
            const EmptyState(
              icon: '🔔',
              text: 'لا توجد إشعارات حالياً.\nستصلك هنا تحديثات المهام والعملاء والعمولات.',
            )
          else
            for (final n in notices) ...[
              _NoticeCard(
                notice: n,
                onTap: () => _tapNotice(context, n),
              ),
              const SizedBox(height: 9),
            ],
        ],
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.notice, required this.onTap});

  final NoticeRecord notice;
  final VoidCallback onTap;

  Color _accentFor(String tone) {
    switch (tone) {
      case 'green':
        return ChzColors.greenLight;
      case 'red':
        return ChzColors.redLight;
      case 'blue':
        return ChzColors.blueLight;
      case 'amber':
        return ChzColors.amberLight;
      default:
        return ChzColors.violetSoft;
    }
  }

  String _typeLabel(String type) {
    switch (type) {
      case 'order':
        return 'طلب';
      case 'commission':
        return 'عمولة';
      case 'receipt':
        return 'سند';
      case 'warning':
        return 'تنبيه';
      default:
        return 'إشعار';
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = notice;
    final color = _accentFor(n.tone);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(15),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: n.read ? ChzColors.darkGradient : ChzColors.cardGradient,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: n.read
                ? ChzColors.borderSoft
                : color.withValues(alpha: 0.55),
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(n.icon, style: const TextStyle(fontSize: 19)),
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
                              n.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Tajawal',
                                fontSize: 12.5,
                                fontWeight: n.read
                                    ? FontWeight.w700
                                    : FontWeight.w900,
                                color: Colors.white,
                                height: 1.35,
                              ),
                            ),
                          ),
                          if (!n.read) ...[
                            const SizedBox(width: 6),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: color.withValues(alpha: 0.6),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (n.body.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          n.body,
                          style: const TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: ChzColors.violetSoft,
                            height: 1.55,
                          ),
                        ),
                      ],
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          MiniPill(
                            label: _typeLabel(n.type),
                            color: color,
                            background: color.withValues(alpha: 0.14),
                          ),
                          Text(
                            formatDateTime(n.createdAt),
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: ChzColors.violet,
                            ),
                          ),
                          if (n.orderId.isNotEmpty)
                            Text(
                              'عرض الطلب #${shortOrderId(n.orderId)} ↗',
                              style: const TextStyle(
                                fontFamily: 'Tajawal',
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: ChzColors.tealLight,
                              ),
                            ),
                        ],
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
