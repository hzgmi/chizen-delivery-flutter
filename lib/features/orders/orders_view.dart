import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/delivery_service.dart';
import '../../data/models.dart';
import '../../state/delivery_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/delivery_widgets.dart';
import 'order_dialogs.dart';

class _TabSpec {
  const _TabSpec(this.key, this.label, this.icon);

  final String key;
  final String label;
  final String icon;
}

const List<_TabSpec> _orderTabs = [
  _TabSpec('available', 'المتاحة', '📥'),
  _TabSpec('mine', 'مهامي', '🧰'),
  _TabSpec('transit', 'في الطريق', '🚚'),
  _TabSpec('done', 'تم التسليم', '✅'),
  _TabSpec('all', 'الكل', '🗂️'),
];

class OrdersView extends StatefulWidget {
  const OrdersView({super.key});

  @override
  State<OrdersView> createState() => _OrdersViewState();
}

class _OrdersViewState extends State<OrdersView> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _searchInitialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final c = DeliveryScope.of(context);
    if (!_searchInitialized) {
      _searchCtrl.text = c.searchQuery;
      _searchInitialized = true;
    } else if (_searchCtrl.text != c.searchQuery) {
      _searchCtrl.value = TextEditingValue(
        text: c.searchQuery,
        selection: TextSelection.collapsed(offset: c.searchQuery.length),
      );
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final c = DeliveryScope.read(context);
    if (c.refreshing) return;
    final err = await c.refresh();
    if (!mounted) return;
    if (err != null) {
      showChzSnack(context, '❌ $err', error: true);
    } else {
      showChzSnack(context, '✅ تم تحديث الطلبات');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DeliveryScope.of(context);
    final visible = c.visibleOrders;
    final totalInTab = c.countForTab(c.filterTab);

    return RefreshIndicator(
      color: ChzColors.teal,
      backgroundColor: ChzColors.cardBottom,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 34),
        children: [
          PageHeader(
            title: 'الطلبات والتوصيل',
            subtitle: 'اقبل المهام، استلم من المصدر، ابدأ التوصيل برمز OTP، وأكّد التسليم والسند',
            icon: '🚚',
            actions: [
              SoftActionButton(
                label: c.refreshing ? 'جارٍ التحديث...' : 'تحديث',
                icon: Icons.refresh_rounded,
                color: ChzColors.tealLight,
                background: const Color(0x2606B6D4),
                busy: c.refreshing,
                onTap: c.refreshing ? null : _refresh,
              ),
            ],
          ),
          const SizedBox(height: 14),

          // تبويبات الطلبات
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final t in _orderTabs) ...[
                  ChipPill(
                    label: '${t.icon} ${t.label} (${c.countForTab(t.key)})',
                    active: c.filterTab == t.key,
                    onTap: () => c.setTab(t.key),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          // البحث
          TextField(
            controller: _searchCtrl,
            onChanged: c.setSearchQuery,
            style: chzInputStyle,
            textInputAction: TextInputAction.search,
            decoration: chzInput(
              hint: 'ابحث برقم الطلب، العميل، الهاتف، العنوان، المنتج، المصدر...',
              label: 'بحث',
              prefixIcon: const Padding(
                padding: EdgeInsetsDirectional.only(start: 12, end: 6),
                child: Icon(Icons.search_rounded, color: ChzColors.tealLight, size: 20),
              ),
              suffixIcon: c.searchQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'مسح البحث',
                      onPressed: () => c.setSearchQuery(''),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: ChzColors.violet,
                        size: 18,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 10),

          // الفلاتر المتقدمة
          ChzCard(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.tune_rounded, size: 17, color: ChzColors.tealLight),
                    const SizedBox(width: 7),
                    const Expanded(
                      child: Text(
                        'فلترة متقدمة',
                        style: TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    if (c.hasActiveFilters)
                      TextButton(
                        onPressed: c.clearFilters,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          minimumSize: const Size(0, 28),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'مسح الفلاتر',
                          style: TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: ChzColors.amberLight,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final w = constraints.maxWidth < 430
                        ? (constraints.maxWidth - 10) / 2
                        : 178.0;
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        SizedBox(
                          width: w,
                          child: _FilterDropdown(
                            label: 'المرحلة',
                            value: c.filterStage,
                            items: const [
                              ('all', 'كل المراحل'),
                              ('awaiting', 'بانتظار الأقسام'),
                              ('preparing', 'قيد التجهيز'),
                              ('ready', 'جاهز للاستلام'),
                              ('picked_up', 'تم الاستلام'),
                              ('on_the_way', 'في الطريق'),
                              ('delivered', 'تم التسليم'),
                              ('return', 'إرجاع'),
                            ],
                            onChanged: c.setStageFilter,
                          ),
                        ),
                        SizedBox(
                          width: w,
                          child: _FilterDropdown(
                            label: 'الدفع',
                            value: c.filterPayment,
                            items: const [
                              ('all', 'كل طرق الدفع'),
                              ('paid', 'مدفوع مسبقاً'),
                              ('cod', 'دفع عند الاستلام'),
                            ],
                            onChanged: c.setPaymentFilter,
                          ),
                        ),
                        SizedBox(
                          width: w,
                          child: _FilterDropdown(
                            label: 'التاريخ',
                            value: c.filterDate,
                            items: const [
                              ('all', 'كل التواريخ'),
                              ('today', 'اليوم'),
                              ('week', 'هذا الأسبوع'),
                              ('month', 'هذا الشهر'),
                            ],
                            onChanged: c.setDateFilter,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: Text(
                  'عرض ${visible.length} من ${totalInTab} طلب'
                  '${c.hasActiveFilters ? ' (بعد الفلاتر)' : ''}',
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: ChzColors.violet,
                  ),
                ),
              ),
              if (c.activeFiltersCount > 0)
                MiniPill(
                  icon: '🔎',
                  label: 'فلاتر نشطة: ${c.activeFiltersCount}',
                  color: ChzColors.tealLight,
                  background: const Color(0x2606B6D4),
                ),
            ],
          ),
          const SizedBox(height: 8),

          if (visible.isEmpty)
            EmptyState(
              icon: c.hasActiveFilters ? '🔍' : '📭',
              text: c.hasActiveFilters
                  ? 'لا توجد طلبات مطابقة للبحث أو الفلاتر الحالية.\nجرّب مسح الفلاتر أو تعديل كلمة البحث.'
                  : _emptyTextForTab(c.filterTab),
            )
          else
            for (final order in visible) ...[
              OrderCard(key: ValueKey(order.id), order: order),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }

  String _emptyTextForTab(String tab) {
    switch (tab) {
      case 'available':
        return 'لا توجد طلبات متاحة للقبول حالياً.\nستظهر هنا الطلبات غير المسندة التي أكدت أقسامها.';
      case 'mine':
        return 'لا توجد مهام نشطة مسندة إليك حالياً.\nابدأ بقبول مهمة من تبويب «المتاحة».';
      case 'transit':
        return 'لا توجد طلبات في الطريق حالياً.\nابدأ التوصيل من تبويب «مهامي» بعد استلام الطلب من المصدر.';
      case 'done':
        return 'لا توجد تسليمات مسجّلة بعد.\nستظهر هنا تسليماتك بعد تأكيد رمز OTP.';
      default:
        return 'لا توجد طلبات ضمن نطاق صلاحياتك حالياً.';
    }
  }
}

class _FilterDropdown extends StatelessWidget {
  const _FilterDropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<(String, String)> items;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      value: value,
      isExpanded: true,
      dropdownColor: const Color(0xFF1A1230),
      iconEnabledColor: ChzColors.tealLight,
      style: const TextStyle(
        fontFamily: 'Tajawal',
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
      decoration: InputDecoration(
        labelText: label,
        contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      ),
      items: [
        for (final it in items)
          DropdownMenuItem<String>(
            value: it.$1,
            child: Text(
              it.$2,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
      ],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}

// ───────────────────────── order card ─────────────────────────

class OrderCard extends StatefulWidget {
  const OrderCard({super.key, required this.order});

  final DeliveryOrder order;

  @override
  State<OrderCard> createState() => _OrderCardState();
}

class _OrderCardState extends State<OrderCard> {
  bool _showItems = false;

  DeliveryOrder get order => widget.order;

  void _showResult(DeliveryActionResult res, {String fallback = 'تمت العملية'}) {
    if (!mounted) return;
    if (res.isOk) {
      showChzSnack(context, '✅ ${res.message ?? fallback}');
    } else {
      showChzSnack(context, '❌ ${res.error ?? 'تعذرت العملية'}', error: true);
    }
  }

  Future<void> _accept() async {
    final c = DeliveryScope.read(context);
    final ok = await showConfirmDialog(
      context,
      title: 'قبول مهمة التوصيل',
      message: 'هل تريد قبول الطلب #${order.shortId}؟\n\n'
          'العميل: ${order.customerName}\n'
          'العنوان: ${order.deliveryAddress}\n'
          'المبلغ: ${formatMoney(order.total)}${order.isPaid ? ' (مدفوع)' : ' (تحصيل COD)'}',
      confirmLabel: 'قبول المهمة',
    );
    if (!ok || !mounted) return;
    final res = await c.acceptOrder(order);
    _showResult(res, fallback: 'تم قبول المهمة');
  }

  Future<void> _pickup() async {
    final c = DeliveryScope.read(context);
    final sources = order.suppliers.map((s) => s.name).join('، ');
    final ok = await showConfirmDialog(
      context,
      title: 'تأكيد الاستلام من المصدر',
      message: 'هل استلمت الطلب #${order.shortId} فعلياً من المصدر؟\n\n'
          'المصدر: ${sources.isEmpty ? order.pickupPointName : sources}\n'
          'عدد المنتجات: ${order.itemCount}\n'
          'سيُسجَّل الطلب كـ «تم الاستلام من المصدر» ثم تبدأ التوصيل.',
      confirmLabel: 'نعم، استلمت الطلب',
    );
    if (!ok || !mounted) return;
    final res = await c.pickupOrder(order);
    _showResult(res, fallback: 'تم تأكيد الاستلام');
  }

  Future<void> _startDelivery() async {
    final c = DeliveryScope.read(context);
    final ok = await showConfirmDialog(
      context,
      title: 'بدء التوصيل للعميل',
      message: 'سيبدأ توصيل الطلب #${order.shortId} إلى العميل ${order.customerName}، '
          'وسيُولَّد رمز تسليم (OTP) من 6 أرقام ويُرسل للعميل.\n\n'
          '${order.isPaid ? 'الطلب مدفوع مسبقاً.' : 'المطلوب تحصيله عند التسليم: ${formatMoney(order.amountToCollect)} (COD).'}\n\n'
          'هل أنت في الطريق الآن؟',
      confirmLabel: 'بدء التوصيل',
    );
    if (!ok || !mounted) return;
    final res = await c.startDelivery(order);
    if (!mounted) return;
    if (!res.isOk) {
      showChzSnack(context, '❌ ${res.error ?? 'تعذر بدء التوصيل'}', error: true);
      return;
    }
    final otp = res.otp ?? '';
    if (otp.isNotEmpty) {
      await showOtpIssuedDialog(context, order, otp);
    } else {
      showChzSnack(context, '✅ ${res.message ?? 'بدأ التوصيل'}');
    }
  }

  Future<void> _deliver() async {
    final c = DeliveryScope.read(context);
    if (order.deliveryOTP.isEmpty) {
      final gen = await c.ensureOtp(order);
      if (!mounted) return;
      if (!gen.isOk) {
        showChzSnack(context, '❌ ${gen.error ?? 'تعذر توليد رمز التسليم'}', error: true);
        return;
      }
      final otp = gen.otp ?? '';
      if (otp.isNotEmpty) {
        await showOtpIssuedDialog(context, order, otp);
      } else {
        showChzSnack(context, '✅ ${gen.message ?? 'تم توليد رمز التسليم'}');
      }
      return;
    }
    final res = await showDeliverOtpDialog(context, order);
    if (!mounted || res == null) return;
    _showResult(res, fallback: 'تم التسليم بنجاح');
  }

  Future<void> _return() async {
    final res = await showReturnReasonDialog(context, order);
    if (!mounted || res == null) return;
    _showResult(res, fallback: 'تم تسجيل الإرجاع');
  }

  Future<void> _openReceipt() async {
    final c = DeliveryScope.read(context);
    await showReceiptDialog(context, order, c.me?.name ?? '');
  }

  Future<void> _sendToAccountant() async {
    final c = DeliveryScope.read(context);
    final ok = await showConfirmDialog(
      context,
      title: 'إرسال السند للمحاسب',
      message: 'سيُنشأ سند تسليم للطلب #${order.shortId} بمبلغ ${formatMoney(order.total)} '
          'ويُرسل للمحاسبة لمراجعة التسليم واعتماد العمولة.\n\nهل تريد الإرسال؟',
      confirmLabel: 'إرسال للمحاسب',
    );
    if (!ok || !mounted) return;
    final res = await c.sendToAccountant(order);
    _showResult(res, fallback: 'تم إرسال السند للمحاسب');
  }

  Future<void> _call(String phone) async {
    if (phone.trim().isEmpty) {
      showChzSnack(context, '⚠️ لا يوجد رقم هاتف متاح', error: true);
      return;
    }
    await openExternal(
      context,
      telUrl(phone),
      failMessage: 'تعذر فتح تطبيق الاتصال',
    );
  }

  Future<void> _whatsapp(String phone, String text) async {
    if (phone.trim().isEmpty) {
      showChzSnack(context, '⚠️ لا يوجد رقم واتساب متاح', error: true);
      return;
    }
    await openExternal(
      context,
      whatsappUrl(phone, text: text),
      failMessage: 'تعذر فتح واتساب',
    );
  }

  Future<void> _map(String query) async {
    await openExternal(
      context,
      mapsUrl(query),
      failMessage: 'تعذر فتح الخرائط',
    );
  }

  Future<void> _copyOtp(String otp) async {
    await Clipboard.setData(ClipboardData(text: otp));
    if (mounted) showChzSnack(context, '✅ تم نسخ رمز التسليم');
  }

  Widget _contactButtons({
    required String phone,
    String? address,
    required String waText,
  }) {
    final hasPhone = phone.trim().isNotEmpty;
    final addr = (address ?? '').trim();
    final hasAddress = addr.isNotEmpty;
    if (!hasPhone && !hasAddress) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasPhone) ...[
          ChzIconButton(
            icon: Icons.call_rounded,
            tooltip: 'اتصال',
            size: 31,
            iconSize: 15,
            color: ChzColors.greenLight,
            background: const Color(0x2622C55E),
            borderColor: const Color(0x4422C55E),
            onTap: () => _call(phone),
          ),
          const SizedBox(width: 4),
          ChzIconButton(
            icon: Icons.chat_rounded,
            tooltip: 'واتساب',
            size: 31,
            iconSize: 15,
            color: ChzColors.tealLight,
            background: const Color(0x2606B6D4),
            borderColor: const Color(0x4406B6D4),
            onTap: () => _whatsapp(phone, waText),
          ),
        ],
        if (hasAddress) ...[
          if (hasPhone) const SizedBox(width: 4),
          ChzIconButton(
            icon: Icons.map_rounded,
            tooltip: 'فتح في الخرائط',
            size: 31,
            iconSize: 15,
            color: ChzColors.amberLight,
            background: const Color(0x26F59E0B),
            borderColor: const Color(0x44F59E0B),
            onTap: () => _map(addr),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = DeliveryScope.of(context);
    final o = order;
    final uid = c.uid;
    final mine = o.isMine(uid);
    final otherAssigned = c.isSuper && o.deliveryMgrId.isNotEmpty && !mine;
    final readyToStart = mine && o.canStartDelivery;
    final inWay = mine && o.canDeliver;
    final canReturnNow = mine && o.canReturn;
    final canPickupNow = mine && o.canPickup;
    final unassigned = o.deliveryMgrId.isEmpty;

    final acceptBusy = c.isBusy('accept:${o.id}');
    final pickupBusy = c.isBusy('pickup:${o.id}');
    final startBusy = c.isBusy('start:${o.id}');
    final otpBusy = c.isBusy('otp:${o.id}');
    final deliverBusy = c.isBusy('deliver:${o.id}');
    final returnBusy = c.isBusy('return:${o.id}');
    final sendBusy = c.isBusy('send:${o.id}');

    final actions = <Widget>[];
    if (unassigned) {
      if (o.canAccept) {
        actions.add(
          GradientButton(
            label: 'قبول المهمة',
            icon: Icons.assignment_turned_in_rounded,
            gradient: ChzColors.deliveryGradient,
            fontSize: 12,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            busy: acceptBusy,
            onPressed: acceptBusy ? null : _accept,
          ),
        );
      } else if (o.pendingDeptKeys.isNotEmpty) {
        actions.add(
          MiniPill(
            icon: '⏳',
            label: 'بانتظار تأكيد: ${o.pendingDeptKeys.map(deptName).join('، ')}',
            color: ChzColors.amberLight,
            background: const Color(0x26F59E0B),
          ),
        );
      } else {
        actions.add(
          const MiniPill(
            icon: '⏳',
            label: 'غير جاهز للقبول بعد',
            color: ChzColors.amberLight,
            background: Color(0x26F59E0B),
          ),
        );
      }
    } else if (mine) {
      if (canPickupNow) {
        actions.add(
          GradientButton(
            label: 'استلمت من المصدر',
            icon: Icons.inventory_rounded,
            gradient: ChzColors.deliveryGradient,
            fontSize: 12,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            busy: pickupBusy,
            onPressed: pickupBusy ? null : _pickup,
          ),
        );
      }
      if (readyToStart) {
        actions.add(
          GradientButton(
            label: 'بدء التوصيل',
            icon: Icons.local_shipping_rounded,
            gradient: ChzColors.deliveryGradient,
            fontSize: 12,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            busy: startBusy,
            onPressed: startBusy ? null : _startDelivery,
          ),
        );
      }
      if (inWay) {
        actions.add(
          GradientButton(
            label: 'تأكيد التسليم (OTP)',
            icon: Icons.verified_rounded,
            gradient: ChzColors.greenGradient,
            fontSize: 12,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            busy: deliverBusy || otpBusy,
            onPressed: (deliverBusy || otpBusy) ? null : _deliver,
          ),
        );
      }
      if (canReturnNow && !inWay) {
        actions.add(
          SoftActionButton(
            label: 'تعذر التسليم / إرجاع',
            icon: Icons.assignment_return_rounded,
            color: ChzColors.amberLight,
            background: const Color(0x26F59E0B),
            busy: returnBusy,
            onTap: returnBusy ? null : _return,
          ),
        );
      } else if (inWay) {
        actions.add(
          SoftActionButton(
            label: 'تعذر التسليم / إرجاع',
            icon: Icons.assignment_return_rounded,
            color: ChzColors.amberLight,
            background: const Color(0x26F59E0B),
            busy: returnBusy,
            onTap: returnBusy ? null : _return,
          ),
        );
      }
      if (o.isDelivered) {
        actions.add(
          SoftActionButton(
            label: order.receiptSent ? 'عرض السند / PDF' : 'سند التسليم / PDF',
            icon: Icons.description_rounded,
            color: ChzColors.violetSoft,
            background: const Color(0x269B4DFF),
            onTap: _openReceipt,
          ),
        );
        if (!o.receiptSent) {
          actions.add(
            SoftActionButton(
              label: sendBusy ? 'جارٍ الإرسال...' : 'إرسال للمحاسب',
              icon: Icons.send_rounded,
              color: ChzColors.greenLight,
              background: const Color(0x2622C55E),
              busy: sendBusy,
              onTap: sendBusy ? null : _sendToAccountant,
            ),
          );
        }
      }
    }

    return ChzCard(
      padding: const EdgeInsets.all(14),
      borderColor: mine
          ? const Color(0x6606B6D4)
          : (unassigned && o.canAccept
              ? const Color(0x557C3AED)
              : ChzColors.border),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // رأس البطاقة
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: mine ? ChzColors.deliveryGradient : ChzColors.brandGradient,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Text(
                  DlvStage.icon(o.stage),
                  style: const TextStyle(fontSize: 20),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            '#${o.shortId}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          formatAge(o.createdAt),
                          style: const TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: ChzColors.violet,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatDateTime(o.createdAt)} • ${o.itemCount} قطعة',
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
              const SizedBox(width: 6),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatMoney(o.total),
                    style: const TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: ChzColors.goldLight,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    o.isPaid ? 'مدفوع' : 'COD ${formatMoney(o.amountToCollect)}',
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: o.isPaid ? ChzColors.greenLight : ChzColors.amberLight,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 9),

          // شارات الحالة
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ToneBadge(label: o.stageLabel, tone: o.stageTone),
              ToneBadge(label: o.paymentBadgeLabel, tone: o.paymentTone),
              if (mine)
                const ToneBadge(label: 'مهمتي', tone: 'teal'),
              if (otherAssigned)
                ToneBadge(
                  label:
                      'مندوب: ${o.deliveryMgrName.isEmpty ? shortOrderId(o.deliveryMgrId) : o.deliveryMgrName}',
                  tone: 'blue',
                ),
              if (o.receiptSent && o.accountantStatusLabel.isNotEmpty)
                ToneBadge(
                  label: o.accountantStatusLabel,
                  tone: o.receiptConfirmed
                      ? 'green'
                      : (o.receiptDisputed ? 'red' : 'amber'),
                ),
              if (o.returnReason.isNotEmpty)
                const ToneBadge(label: 'يوجد سبب إرجاع', tone: 'amber'),
            ],
          ),
          const SizedBox(height: 10),

          // بيانات العميل
          Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 8, 9),
            decoration: BoxDecoration(
              color: const Color(0x140A0825),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ChzColors.borderSoft),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Text('👤', style: TextStyle(fontSize: 15)),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            o.customerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            o.customerPhone.isEmpty ? 'لا يوجد رقم مسجل' : o.customerPhone,
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: ChzColors.violetSoft,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _contactButtons(
                      phone: o.customerPhone,
                      address: o.deliveryAddress,
                      waText:
                          'مرحباً ${o.customerName}، أنا مندوب CHIZEN بخصوص طلبك #${o.shortId}',
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Text('📍', style: TextStyle(fontSize: 13)),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        o.deliveryAddress,
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: ChzColors.violetSoft,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
                if (o.notes.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Text('📝', style: TextStyle(fontSize: 12)),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          o.notes,
                          style: const TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: ChzColors.amberLight,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),

          // مصادر الاستلام
          if (o.suppliers.isNotEmpty) ...[
            for (final s in o.suppliers) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    const Text('🏪', style: TextStyle(fontSize: 14)),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'المصدر: ${s.name}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          if (s.address.isNotEmpty || s.phone.isNotEmpty)
                            Text(
                              [s.address, s.phone].where((e) => e.isNotEmpty).join(' • '),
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
                    _contactButtons(
                      phone: s.phone,
                      address: s.address.isNotEmpty ? s.address : s.name,
                      waText: 'مرحباً ${s.name}، بخصوص الطلب #${o.shortId}',
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 6),
          ],

          // تنبيه الأقسام
          if (o.pendingDeptKeys.isNotEmpty && unassigned) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0x1FF59E0B),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: const Color(0x44F59E0B)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('⏳', style: TextStyle(fontSize: 14)),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'بانتظار تأكيد الأقسام: ${o.pendingDeptKeys.map(deptName).join('، ')} — '
                      'لا يمكن قبول المهمة قبل تأكيد جميع الأقسام.',
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: ChzColors.amberLight,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (unassigned &&
              o.allDeptsConfirmed &&
              o.categories.isNotEmpty &&
              o.stage == DlvStage.awaitingCategories) ...[
            const MiniPill(
              icon: '✅',
              label: 'جميع الأقسام مؤكدة — الطلب جاهز للقبول',
              color: ChzColors.greenLight,
              background: Color(0x2622C55E),
            ),
            const SizedBox(height: 8),
          ],

          // OTP للطلب في الطريق
          if (mine && o.deliveryOTP.isNotEmpty && !o.isDelivered) ...[
            Container(
              padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
              decoration: BoxDecoration(
                color: const Color(0x2606B6D4),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: const Color(0x5506B6D4)),
              ),
              child: Row(
                children: [
                  const Text('🔐', style: TextStyle(fontSize: 14)),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'رمز التسليم للعميل: ${o.deliveryOTP}',
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: ChzColors.tealLight,
                      ),
                    ),
                  ),
                  ChzIconButton(
                    icon: Icons.copy_rounded,
                    tooltip: 'نسخ الرمز',
                    size: 30,
                    iconSize: 15,
                    color: ChzColors.tealLight,
                    background: const Color(0x2606B6D4),
                    borderColor: const Color(0x4406B6D4),
                    onTap: () => _copyOtp(o.deliveryOTP),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],

          // سبب الإرجاع
          if (o.returnReason.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0x1FF59E0B),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: const Color(0x44F59E0B)),
              ),
              child: Text(
                '↩️ سبب تعذر التسليم/الإرجاع: ${o.returnReason}'
                '${o.returnInitiatedAt != null ? '\n🕒 ${formatDateTime(o.returnInitiatedAt)}' : ''}',
                style: const TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: ChzColors.amberLight,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],

          // ملخص الدفع / COD
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              MiniPill(
                icon: o.isPaid ? '💳' : '💵',
                label: o.isPaid
                    ? o.paymentMethodLabel
                    : (o.codCollected
                        ? 'تم تحصيل COD: ${formatMoney(o.codAmount > 0 ? o.codAmount : o.total)}'
                        : 'مطلوب تحصيل COD: ${formatMoney(o.amountToCollect)}'),
                color: o.isPaid
                    ? ChzColors.greenLight
                    : (o.codCollected ? ChzColors.greenLight : ChzColors.amberLight),
                background: o.isPaid || o.codCollected
                    ? const Color(0x2622C55E)
                    : const Color(0x26F59E0B),
              ),
              if (o.deliveredAt != null)
                MiniPill(
                  icon: '✅',
                  label: 'سُلّم: ${formatDateTime(o.effectiveDeliveredAt)}',
                  color: ChzColors.greenLight,
                  background: const Color(0x2622C55E),
                ),
              if (o.receiptSentAt != null)
                MiniPill(
                  icon: '📄',
                  label: 'أُرسل للمحاسب: ${formatDateTime(o.receiptSentAt)}',
                  color: ChzColors.violetSoft,
                  background: const Color(0x269B4DFF),
                ),
            ],
          ),
          const SizedBox(height: 8),

          // المنتجات (قابلة للطي)
          Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => setState(() => _showItems = !_showItems),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                decoration: BoxDecoration(
                  color: const Color(0x149B4DFF),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: ChzColors.borderSoft),
                ),
                child: Row(
                  children: [
                    const Text('🛒', style: TextStyle(fontSize: 14)),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'المنتجات (${o.items.length} صنف · ${o.itemCount} قطعة) — ${formatMoney(o.itemsTotal > 0 ? o.itemsTotal : o.subtotal)}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: ChzColors.violetSoft,
                        ),
                      ),
                    ),
                    Icon(
                      _showItems
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: ChzColors.violet,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_showItems) ...[
            const SizedBox(height: 6),
            if (o.items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'لا توجد تفاصيل منتجات مسجلة لهذا الطلب.',
                  style: TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: ChzColors.violet,
                  ),
                ),
              )
            else
              for (final it in o.items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${it.name}${it.variant.isNotEmpty ? ' (${it.variant})' : ''}',
                              style: const TextStyle(
                                fontFamily: 'Tajawal',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                height: 1.4,
                              ),
                            ),
                            if (it.supplierName.isNotEmpty)
                              Text(
                                'المصدر: ${it.supplierName}',
                                style: const TextStyle(
                                  fontFamily: 'Tajawal',
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: ChzColors.violet,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '×${it.qty} · ${formatMoney(it.price)}',
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: ChzColors.violetSoft,
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 78,
                        child: Text(
                          formatMoney(it.subtotal),
                          textAlign: TextAlign.left,
                          style: const TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: ChzColors.goldLight,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
          ],

          if (actions.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Divider(height: 1, color: ChzColors.borderSoft),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: actions,
            ),
          ],
        ],
      ),
    );
  }
}
