import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/delivery_service.dart';
import '../../data/models.dart';
import '../../state/delivery_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/delivery_widgets.dart';
import 'receipt_utils.dart';

// ───────────────────────── OTP issued (بعد بدء التوصيل) ─────────────────────────

Future<void> showOtpIssuedDialog(
  BuildContext context,
  DeliveryOrder order,
  String otp,
) {
  return showChzDialog<void>(
    context,
    title: 'رمز التسليم للعميل',
    child: _OtpIssuedBody(order: order, otp: otp),
  );
}

class _OtpIssuedBody extends StatelessWidget {
  const _OtpIssuedBody({required this.order, required this.otp});

  final DeliveryOrder order;
  final String otp;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'بدأ توصيل الطلب #${order.shortId} للعميل ${order.customerName}. '
          'أُرسل الرمز للعميل عبر الإشعارات، ويمكنك إبلاغه به عند الوصول:',
          style: const TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 12.5,
            height: 1.6,
            color: ChzColors.violetSoft,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                ChzColors.teal.withValues(alpha: 0.22),
                ChzColors.purple.withValues(alpha: 0.18),
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0x6606B6D4)),
          ),
          child: Column(
            children: [
              const Text(
                'رمز التسليم (OTP)',
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: ChzColors.tealLight,
                ),
              ),
              const SizedBox(height: 6),
              SelectableText(
                otp,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 8,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        InfoLine(
          icon: '💰',
          label: 'المطلوب تحصيله عند التسليم',
          value: order.isPaid
              ? 'مدفوع مسبقاً — لا يوجد مبلغ للتحصيل'
              : formatMoney(order.amountToCollect),
          valueColor: order.isPaid ? ChzColors.greenLight : ChzColors.amberLight,
        ),
        const SizedBox(height: 10),
        GradientButton(
          label: 'نسخ الرمز',
          icon: Icons.copy_rounded,
          gradient: ChzColors.deliveryGradient,
          expand: true,
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: otp));
            if (context.mounted) {
              showChzSnack(context, '✅ تم نسخ رمز التسليم');
            }
          },
        ),
        const SizedBox(height: 8),
        const Text(
          'لا تؤكد التسليم إلا بعد استلام الرمز الصحيح من العميل وإدخاله في زر «تأكيد التسليم».',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: ChzColors.violet,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}

// ───────────────────────── OTP entry (تأكيد التسليم) ─────────────────────────

Future<DeliveryActionResult?> showDeliverOtpDialog(
  BuildContext context,
  DeliveryOrder order,
) {
  return showChzDialog<DeliveryActionResult>(
    context,
    title: 'تأكيد التسليم للعميل — #${order.shortId}',
    child: _DeliverOtpForm(order: order),
  );
}

class _DeliverOtpForm extends StatefulWidget {
  const _DeliverOtpForm({required this.order});

  final DeliveryOrder order;

  @override
  State<_DeliverOtpForm> createState() => _DeliverOtpFormState();
}

class _DeliverOtpFormState extends State<_DeliverOtpForm> {
  final TextEditingController _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final code = _code.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (code.length != 6) {
      setState(() => _error = 'أدخل رمز التسليم المكوّن من 6 أرقام');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final res = await DeliveryScope.read(context).deliverOrder(widget.order, code);
    if (!mounted) return;
    setState(() => _busy = false);
    if (res.isOk) {
      Navigator.of(context).pop(res);
    } else {
      setState(() => _error = res.error ?? 'تعذر تأكيد التسليم');
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final isCod = !order.isPaid;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0x149B4DFF),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: ChzColors.borderSoft),
          ),
          child: Column(
            children: [
              InfoLine(icon: '👤', label: 'العميل', value: order.customerName),
              InfoLine(
                icon: '📱',
                label: 'الهاتف',
                value: order.customerPhone.isEmpty ? '—' : order.customerPhone,
              ),
              InfoLine(
                icon: '💳',
                label: 'الدفع',
                value: isCod
                    ? '${order.paymentMethodLabel} — حصّل ${formatMoney(order.amountToCollect)}'
                    : order.paymentMethodLabel,
                valueColor: isCod ? ChzColors.amberLight : ChzColors.greenLight,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (_error != null) InlineError(text: _error!),
        TextField(
          controller: _code,
          autofocus: true,
          enabled: !_busy,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          style: const TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 26,
            fontWeight: FontWeight.w900,
            letterSpacing: 8,
            color: Colors.white,
          ),
          onSubmitted: (_) => _submit(),
          decoration: chzInput(
            hint: '••••••',
            label: 'رمز التسليم من العميل (6 أرقام)',
          ),
        ),
        const SizedBox(height: 6),
        Text(
          isCod
              ? 'بعد التحقق الصحيح سيُسجَّل التسليم وتحصيل مبلغ ${formatMoney(order.amountToCollect)} (COD) تلقائياً.'
              : 'بعد التحقق الصحيح سيُسجَّل الطلب كمُسلَّم للعميل.',
          style: const TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: ChzColors.violet,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: GradientButton(
                label: _busy ? 'جارٍ التحقق...' : 'تأكيد التسليم',
                icon: Icons.verified_rounded,
                gradient: ChzColors.deliveryGradient,
                expand: true,
                busy: _busy,
                onPressed: _busy ? null : _submit,
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: _busy ? null : () => Navigator.of(context).pop(),
              child: const Text(
                'إلغاء',
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: ChzColors.violet,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ───────────────────────── return reason (تعذر التسليم) ─────────────────────────

Future<DeliveryActionResult?> showReturnReasonDialog(
  BuildContext context,
  DeliveryOrder order,
) {
  return showChzDialog<DeliveryActionResult>(
    context,
    title: 'تعذر التسليم / إرجاع — #${order.shortId}',
    child: _ReturnReasonForm(order: order),
  );
}

class _ReturnReasonForm extends StatefulWidget {
  const _ReturnReasonForm({required this.order});

  final DeliveryOrder order;

  @override
  State<_ReturnReasonForm> createState() => _ReturnReasonFormState();
}

class _ReturnReasonFormState extends State<_ReturnReasonForm> {
  String _selected = kReturnReasons.first;
  final TextEditingController _custom = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final reason = _selected == 'سبب آخر'
        ? _custom.text.trim()
        : _selected.trim();
    if (reason.isEmpty) {
      setState(() => _error = 'اكتب سبب تعذر التسليم');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final res =
        await DeliveryScope.read(context).returnOrder(widget.order, reason);
    if (!mounted) return;
    setState(() => _busy = false);
    if (res.isOk) {
      Navigator.of(context).pop(res);
    } else {
      setState(() => _error = res.error ?? 'تعذر تسجيل الإرجاع');
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'اختر سبب تعذر التسليم للطلب #${order.shortId} — العميل ${order.customerName}. '
          'سيُسجَّل الطلب كإرجاع معلق ويُبلغ العميل والإدارة بالسبب.',
          style: const TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: ChzColors.violetSoft,
            height: 1.55,
          ),
        ),
        const SizedBox(height: 10),
        if (_error != null) InlineError(text: _error!),
        Container(
          decoration: BoxDecoration(
            color: const Color(0x140A0825),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: ChzColors.borderSoft),
          ),
          child: Column(
            children: [
              for (final reason in kReturnReasons)
                RadioListTile<String>(
                  value: reason,
                  groupValue: _selected,
                  dense: true,
                  activeColor: ChzColors.tealLight,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  title: Text(
                    reason,
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 12.5,
                      fontWeight: _selected == reason
                          ? FontWeight.w900
                          : FontWeight.w600,
                      color: _selected == reason
                          ? Colors.white
                          : ChzColors.violetSoft,
                    ),
                  ),
                  onChanged: _busy
                      ? null
                      : (v) {
                          if (v != null) setState(() => _selected = v);
                        },
                ),
            ],
          ),
        ),
        if (_selected == 'سبب آخر') ...[
          const SizedBox(height: 10),
          TextField(
            controller: _custom,
            enabled: !_busy,
            maxLines: 2,
            style: chzInputStyle,
            decoration: chzInput(
              hint: 'اكتب سبب تعذر التسليم بالتفصيل...',
              label: 'السبب المخصص',
            ),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: GradientButton(
                label: _busy ? 'جارٍ التسجيل...' : 'تسجيل تعذر التسليم',
                icon: Icons.assignment_return_rounded,
                gradient: ChzColors.amberGradient,
                expand: true,
                busy: _busy,
                onPressed: _busy ? null : _submit,
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: _busy ? null : () => Navigator.of(context).pop(),
              child: const Text(
                'إلغاء',
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: ChzColors.violet,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ───────────────────────── delivery receipt (سند التسليم) ─────────────────────────

/// يعرض سند التسليم النصي مع أزرار النسخ والطباعة/PDF والإرسال للمحاسب.
/// يعيد `true` إذا أُرسل السند للمحاسب أثناء بقاء الحوار.
Future<bool?> showReceiptDialog(
  BuildContext context,
  DeliveryOrder order,
  String managerName,
) {
  return showChzDialog<bool>(
    context,
    title: 'سند التسليم — #${order.shortId}',
    maxWidth: 640,
    child: _ReceiptBody(order: order, managerName: managerName),
  );
}

class _ReceiptBody extends StatefulWidget {
  const _ReceiptBody({required this.order, required this.managerName});

  final DeliveryOrder order;
  final String managerName;

  @override
  State<_ReceiptBody> createState() => _ReceiptBodyState();
}

class _ReceiptBodyState extends State<_ReceiptBody> {
  bool _printing = false;
  bool _sending = false;

  Future<void> _copy() async {
    final text = buildReceiptText(widget.order, widget.managerName);
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) showChzSnack(context, '✅ تم نسخ نص السند');
  }

  Future<void> _print() async {
    if (_printing) return;
    setState(() => _printing = true);
    final err = await printOrderReceipt(widget.order, widget.managerName);
    if (!mounted) return;
    setState(() => _printing = false);
    if (err != null) {
      showChzSnack(
        context,
        '⚠️ $err — يمكنك نسخ نص السند واستخدامه كبديل',
        error: true,
        duration: const Duration(seconds: 5),
      );
    } else {
      showChzSnack(context, '✅ تم تجهيز السند للطباعة / الحفظ PDF');
    }
  }

  Future<void> _send() async {
    if (_sending) return;
    final ok = await showConfirmDialog(
      context,
      title: 'إرسال السند للمحاسب',
      message:
          'سيُنشأ سند للطلب #${widget.order.shortId} بمبلغ ${formatMoney(widget.order.total)} '
          'ويُرسل للمحاسبة لمراجعة التسليم واعتماد العمولة.\n\nهل تريد المتابعة؟',
      confirmLabel: 'إرسال للمحاسب',
    );
    if (!ok || !mounted) return;
    setState(() => _sending = true);
    final res =
        await DeliveryScope.read(context).sendToAccountant(widget.order);
    if (!mounted) return;
    setState(() => _sending = false);
    if (res.isOk) {
      showChzSnack(context, '✅ ${res.message ?? 'تم إرسال السند للمحاسب'}');
      Navigator.of(context).pop(true);
    } else {
      showChzSnack(context, '❌ ${res.error ?? 'تعذر إرسال السند'}', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final text = buildReceiptText(order, widget.managerName);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ToneBadge(label: order.stageLabel, tone: order.stageTone),
            ToneBadge(label: order.paymentBadgeLabel, tone: order.paymentTone),
            if (order.receiptConfirmed)
              const ToneBadge(label: '✅ السند مؤكد', tone: 'green')
            else if (order.receiptPending)
              const ToneBadge(label: '⏳ السند قيد المراجعة', tone: 'amber')
            else if (order.receiptDisputed)
              const ToneBadge(label: '⚠️ اعتراض على السند', tone: 'red'),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xE60A0825),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: ChzColors.borderSoft),
          ),
          child: SelectableText(
            text,
            textDirection: TextDirection.rtl,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: ChzColors.violetSoft,
              height: 1.75,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            SoftActionButton(
              label: 'نسخ النص',
              icon: Icons.copy_rounded,
              color: ChzColors.violetSoft,
              onTap: _copy,
            ),
            SoftActionButton(
              label: _printing ? 'جارٍ تجهيز PDF...' : 'طباعة / حفظ PDF',
              icon: Icons.picture_as_pdf_rounded,
              color: ChzColors.tealLight,
              background: const Color(0x2606B6D4),
              busy: _printing,
              onTap: _printing ? null : _print,
            ),
            if (!order.receiptSent)
              SoftActionButton(
                label: _sending ? 'جارٍ الإرسال...' : 'إرسال للمحاسب',
                icon: Icons.send_rounded,
                color: ChzColors.greenLight,
                background: const Color(0x2622C55E),
                busy: _sending,
                onTap: _sending ? null : _send,
              ),
          ],
        ),
        if (order.receiptDisputed && order.accountantReviewStatus.isNotEmpty) ...[
          const SizedBox(height: 10),
          const Text(
            '⚠️ يوجد اعتراض من المحاسب على هذا السند — راجع الإدارة قبل إعادة الإرسال.',
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: ChzColors.redLight,
              height: 1.5,
            ),
          ),
        ],
        if (!order.isPaid) ...[
          const SizedBox(height: 10),
          Text(
            order.codCollected
                ? '✅ تم تحصيل ${formatMoney(order.codAmount > 0 ? order.codAmount : order.total)} نقداً (COD).'
                : '💵 مطلوب تحصيل ${formatMoney(order.amountToCollect)} نقداً عند التسليم (COD).',
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: order.codCollected
                  ? ChzColors.greenLight
                  : ChzColors.amberLight,
              height: 1.5,
            ),
          ),
        ],
      ],
    );
  }
}
