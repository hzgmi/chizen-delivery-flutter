import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../state/delivery_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/delivery_widgets.dart';

class EarningsView extends StatefulWidget {
  const EarningsView({super.key, this.onOpenOrder});

  final ValueChanged<String>? onOpenOrder;

  @override
  State<EarningsView> createState() => _EarningsViewState();
}

class _EarningsViewState extends State<EarningsView> {
  int _segment = 0;
  String _commissionFilter = 'all';

  Future<void> _refresh() async {
    final c = DeliveryScope.read(context);
    if (c.refreshing) return;
    final err = await c.refresh();
    if (!mounted) return;
    if (err != null) {
      showChzSnack(context, '❌ $err', error: true);
    } else {
      showChzSnack(context, '✅ تم تحديث العمولات والسندات');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DeliveryScope.of(context);
    final s = c.stats;
    final filteredCommissions = c.commissions.where((x) {
      switch (_commissionFilter) {
        case 'earned':
          return !x.isPaid && !x.isCancelled;
        case 'paid':
          return x.isPaid;
        case 'cancelled':
          return x.isCancelled;
        default:
          return true;
      }
    }).toList();
    final expected = c.expectedCommissionOrders;

    return RefreshIndicator(
      color: ChzColors.gold,
      backgroundColor: ChzColors.cardBottom,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 34),
        children: [
          PageHeader(
            title: 'الأرباح والعمولات',
            subtitle: 'عمولاتك الفعلية المعتمدة من المحاسب + تقدير متوقع للطلبات قيد الاعتماد',
            icon: '💰',
            actions: [
              SoftActionButton(
                label: c.refreshing ? 'جارٍ التحديث...' : 'تحديث',
                icon: Icons.refresh_rounded,
                color: ChzColors.goldLight,
                background: const Color(0x26F59E0B),
                busy: c.refreshing,
                onTap: c.refreshing ? null : _refresh,
              ),
            ],
          ),
          const SizedBox(height: 12),

          // ملاحظة شفافية
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0x1FF59E0B),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: const Color(0x44F59E0B)),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ℹ️', style: TextStyle(fontSize: 15)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'العمولات الفعلية تُنشأ في قاعدة البيانات عند تأكيد المحاسب لسند التسليم، وتظهر هنا للقراءة فقط. '
                    'المبالغ التقديرية إرشادية وقد تختلف عن العمولة المعتمدة.',
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: ChzColors.amberLight,
                      height: 1.55,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          SectionTitle('ملخص الأرباح'),
          const SizedBox(height: 10),
          ResponsiveGrid(
            minItemWidth: 155,
            maxColumns: 3,
            children: [
              KpiCard(
                icon: '💰',
                value: formatMoney(c.actualCommissionTotal),
                label: 'إجمالي العمولات الفعلية',
                trend: '${c.commissions.where((x) => !x.isCancelled).length} عمولة مسجلة',
                accent: ChzColors.gold,
                accent2: const Color(0xFFD97706),
                valueColor: ChzColors.goldLight,
              ),
              KpiCard(
                icon: '⏳',
                value: formatMoney(c.unpaidCommissionTotal),
                label: 'مستحقة غير مدفوعة',
                trend: 'تُصرف بعد اعتماد المحاسب',
                accent: ChzColors.amber,
                accent2: ChzColors.red,
              ),
              KpiCard(
                icon: '✅',
                value: formatMoney(c.paidCommissionTotal),
                label: 'عمولات مدفوعة',
                trend: 'تم صرفها من المحاسبة',
                accent: ChzColors.green,
                accent2: ChzColors.teal,
                valueColor: ChzColors.greenLight,
              ),
              KpiCard(
                icon: '📅',
                value: formatMoney(c.monthCommissionTotal),
                label: 'عمولات هذا الشهر',
                trend: 'من بداية الشهر الميلادي',
                accent: ChzColors.purple,
                accent2: ChzColors.pink,
              ),
              KpiCard(
                icon: '🎯',
                value: formatMoney(c.expectedCommissionTotal),
                label: 'عمولة تقديرية متوقعة',
                trend:
                    '${expected.length} طلب × ${formatMoney(c.commissionRate)}',
                accent: ChzColors.cyan,
                accent2: ChzColors.blue,
                valueColor: ChzColors.tealLight,
              ),
              KpiCard(
                icon: '🧾',
                value: '${s.receiptsPendingCount}',
                label: 'سندات قيد مراجعة المحاسب',
                trend: 'من أصل ${c.receipts.length} سند',
                accent: ChzColors.blue,
                accent2: ChzColors.teal,
              ),
            ],
          ),
          const SizedBox(height: 18),

          // التبويبات الداخلية
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChipPill(
                  label: '💰 العمولات الفعلية (${c.commissions.length})',
                  active: _segment == 0,
                  onTap: () => setState(() => _segment = 0),
                ),
                const SizedBox(width: 8),
                ChipPill(
                  label: '🎯 تقدير متوقع (${expected.length})',
                  active: _segment == 1,
                  onTap: () => setState(() => _segment = 1),
                ),
                const SizedBox(width: 8),
                ChipPill(
                  label: '🧾 السندات (${c.receipts.length})',
                  active: _segment == 2,
                  onTap: () => setState(() => _segment = 2),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (_segment == 0) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _MiniFilter(
                  label: 'الكل',
                  active: _commissionFilter == 'all',
                  onTap: () => setState(() => _commissionFilter = 'all'),
                ),
                _MiniFilter(
                  label: 'مستحقة',
                  active: _commissionFilter == 'earned',
                  onTap: () => setState(() => _commissionFilter = 'earned'),
                ),
                _MiniFilter(
                  label: 'مدفوعة',
                  active: _commissionFilter == 'paid',
                  onTap: () => setState(() => _commissionFilter = 'paid'),
                ),
                _MiniFilter(
                  label: 'ملغاة',
                  active: _commissionFilter == 'cancelled',
                  onTap: () => setState(() => _commissionFilter = 'cancelled'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (filteredCommissions.isEmpty)
              const EmptyState(
                icon: '💰',
                text: 'لا توجد عمولات فعلية مطابقة.\nتُضاف العمولة تلقائياً عند تأكيد المحاسب لسند التسليم.',
              )
            else
              for (final com in filteredCommissions) ...[
                _CommissionCard(
                  record: com,
                  onOpenOrder: widget.onOpenOrder,
                ),
                const SizedBox(height: 9),
              ],
          ] else if (_segment == 1) ...[
            if (expected.isEmpty)
              const EmptyState(
                icon: '🎯',
                text: 'لا توجد تسليمات بانتظار اعتماد العمولات حالياً.\nستظهر هنا التسليمات التي لم تُنشأ لها عمولة فعلية بعد.',
              )
            else
              for (final order in expected) ...[
                _ExpectedCommissionCard(
                  order: order,
                  rate: c.commissionRate,
                  onOpenOrder: widget.onOpenOrder,
                ),
                const SizedBox(height: 9),
              ],
          ] else ...[
            if (c.receipts.isEmpty)
              const EmptyState(
                icon: '🧾',
                text: 'لا توجد سندات تسليم بعد.\nأرسل سند التسليم للمحاسب من بطاقة الطلب بعد تأكيد التسليم.',
              )
            else
              for (final r in c.receipts) ...[
                _ReceiptCard(
                  record: r,
                  showManager: c.isSuper,
                  onOpenOrder: widget.onOpenOrder,
                ),
                const SizedBox(height: 9),
              ],
          ],
        ],
      ),
    );
  }
}

class _MiniFilter extends StatelessWidget {
  const _MiniFilter({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? const Color(0x3306B6D4) : Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? ChzColors.teal : ChzColors.borderSoft,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: active ? ChzColors.tealLight : ChzColors.violet,
            ),
          ),
        ),
      ),
    );
  }
}

class _CommissionCard extends StatelessWidget {
  const _CommissionCard({required this.record, this.onOpenOrder});

  final CommissionRecord record;
  final ValueChanged<String>? onOpenOrder;

  @override
  Widget build(BuildContext context) {
    final com = record;
    final positive = !com.isCancelled;
    return ChzCard(
      padding: const EdgeInsets.all(13),
      borderColor: com.isPaid
          ? const Color(0x5522C55E)
          : (com.isCancelled ? const Color(0x44EF4444) : ChzColors.borderSoft),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0x26F59E0B),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Text('💰', style: TextStyle(fontSize: 18)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'عمولة الطلب #${com.orderNumber}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        'المستفيد: ${com.employeeName.isEmpty ? (com.employeeId.length > 6 ? shortOrderId(com.employeeId) : com.employeeId) : com.employeeName}',
                        if (com.type.isNotEmpty) _typeLabel(com.type),
                        if (com.sortAt != null) formatDateTime(com.sortAt),
                      ].join(' • '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: ChzColors.violet,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatMoney(com.amount),
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: positive ? ChzColors.goldLight : ChzColors.redLight,
                    ),
                  ),
                  const SizedBox(height: 3),
                  ToneBadge(label: com.statusLabel, tone: com.statusTone),
                ],
              ),
            ],
          ),
          if (com.isPaid && com.paidAt != null) ...[
            const SizedBox(height: 6),
            Text(
              'تاريخ الصرف: ${formatDateTime(com.paidAt)}',
              style: const TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: ChzColors.greenLight,
              ),
            ),
          ],
          if (com.orderId.isNotEmpty && onOpenOrder != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: SoftActionButton(
                label: 'عرض الطلب',
                icon: Icons.open_in_new_rounded,
                color: ChzColors.tealLight,
                background: const Color(0x2606B6D4),
                onTap: () => onOpenOrder!(com.orderId),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _typeLabel(String type) {
    switch (type) {
      case 'delivery':
      case 'delivery_mgr':
      case 'delivery_commission':
        return 'عمولة توصيل';
      case 'referral':
        return 'عمولة إحالة';
      default:
        return type;
    }
  }
}

class _ExpectedCommissionCard extends StatelessWidget {
  const _ExpectedCommissionCard({
    required this.order,
    required this.rate,
    this.onOpenOrder,
  });

  final DeliveryOrder order;
  final double rate;
  final ValueChanged<String>? onOpenOrder;

  @override
  Widget build(BuildContext context) {
    return ChzCard(
      padding: const EdgeInsets.all(13),
      borderColor: const Color(0x4406B6D4),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0x2606B6D4),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Text('🎯', style: TextStyle(fontSize: 18)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'طلب #${order.shortId} • ${order.customerName}',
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
                  'سُلّم: ${formatDateTime(order.effectiveDeliveredAt)}${order.receiptSent ? ' • السند: ${order.accountantStatusLabel}' : ' • لم يُرسل السند بعد'}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: ChzColors.violet,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'قيمة تقديرية — تُعتمد عند تأكيد المحاسب',
                  style: TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: ChzColors.amberLight,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '+${formatMoney(rate)}',
                style: const TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: ChzColors.tealLight,
                ),
              ),
              if (onOpenOrder != null && order.id.isNotEmpty) ...[
                const SizedBox(height: 5),
                ChzIconButton(
                  icon: Icons.open_in_new_rounded,
                  tooltip: 'عرض الطلب',
                  size: 30,
                  iconSize: 14,
                  color: ChzColors.tealLight,
                  background: const Color(0x2606B6D4),
                  borderColor: const Color(0x4406B6D4),
                  onTap: () => onOpenOrder!(order.id),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard({
    required this.record,
    required this.showManager,
    this.onOpenOrder,
  });

  final ReceiptRecord record;
  final bool showManager;
  final ValueChanged<String>? onOpenOrder;

  @override
  Widget build(BuildContext context) {
    final r = record;
    return ChzCard(
      padding: const EdgeInsets.all(13),
      borderColor: r.isConfirmed
          ? const Color(0x5522C55E)
          : (r.isDisputed ? const Color(0x55EF4444) : ChzColors.borderSoft),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0x269B4DFF),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Text('🧾', style: TextStyle(fontSize: 18)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'سند الطلب #${r.orderNumber}',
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
                      [
                        'أُرسل: ${formatDateTime(r.sentAt)}',
                        if (showManager && r.deliveryMgrName.isNotEmpty)
                          'المندوب: ${r.deliveryMgrName}',
                      ].join(' • '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: ChzColors.violet,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatMoney(r.total),
                    style: const TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: ChzColors.goldLight,
                    ),
                  ),
                  const SizedBox(height: 3),
                  ToneBadge(label: r.statusLabel, tone: r.statusTone),
                ],
              ),
            ],
          ),
          if (r.confirmedAt != null) ...[
            const SizedBox(height: 6),
            Text(
              'تاريخ التأكيد: ${formatDateTime(r.confirmedAt)}',
              style: const TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: ChzColors.greenLight,
              ),
            ),
          ],
          if (r.disputeReason.isNotEmpty) ...[
            const SizedBox(height: 7),
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: const Color(0x26EF4444),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0x55EF4444)),
              ),
              child: Text(
                '⚠️ سبب الاعتراض: ${r.disputeReason}',
                style: const TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: ChzColors.redLight,
                  height: 1.45,
                ),
              ),
            ),
          ],
          if (r.orderId.isNotEmpty && onOpenOrder != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: SoftActionButton(
                label: 'عرض الطلب',
                icon: Icons.open_in_new_rounded,
                color: ChzColors.tealLight,
                background: const Color(0x2606B6D4),
                onTap: () => onOpenOrder!(r.orderId),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
