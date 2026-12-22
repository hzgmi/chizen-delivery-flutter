import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../core/build_info.dart';
import '../../core/diag.dart';
import '../../core/format.dart';
import '../../data/delivery_service.dart';
import '../../data/firebase_bootstrap.dart';
import '../../state/delivery_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/delivery_widgets.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  Future<void> _refresh(BuildContext context) async {
    final c = DeliveryScope.read(context);
    if (c.refreshing) return;
    final err = await c.refresh();
    if (!context.mounted) return;
    if (err != null) {
      showChzSnack(context, '❌ $err', error: true);
    } else {
      showChzSnack(context, '✅ تم تحديث البيانات والإعدادات');
    }
  }

  Future<void> _logout(BuildContext context) async {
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

  @override
  Widget build(BuildContext context) {
    final c = DeliveryScope.of(context);
    final me = c.me;
    final s = c.stats;
    final store = c.storeConfig;
    final diagPath = Diag.path;
    final platformLabel = FirebaseBootstrap.noEventChannels
        ? 'Windows — سطح المكتب'
        : 'Android — الهاتف';

    return RefreshIndicator(
      color: ChzColors.teal,
      backgroundColor: ChzColors.cardBottom,
      onRefresh: () => _refresh(context),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 34),
        children: [
          PageHeader(
            title: 'الإعدادات والملف الشخصي',
            subtitle: 'بيانات حسابك، معلومات المتجر، حالة التحديث والدعم',
            icon: '⚙️',
            actions: [
              SoftActionButton(
                label: c.refreshing ? 'جارٍ التحديث...' : 'تحديث الآن',
                icon: Icons.refresh_rounded,
                color: ChzColors.tealLight,
                background: const Color(0x2606B6D4),
                busy: c.refreshing,
                onTap: c.refreshing ? null : () => _refresh(context),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // الملف الشخصي
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [
                  ChzColors.teal.withValues(alpha: 0.28),
                  ChzColors.purple.withValues(alpha: 0.2),
                  ChzColors.cardBottom.withValues(alpha: 0.9),
                ],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0x5506B6D4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 27,
                      backgroundColor: ChzColors.teal.withValues(alpha: 0.35),
                      child: Text(
                        initialOf(me?.name ?? 'م'),
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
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
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              ToneBadge(
                                label: me?.roleLabel ?? '',
                                tone: me?.isSuper == true ? 'blue' : 'teal',
                              ),
                              const ToneBadge(label: 'CHIZEN Delivery', tone: 'violet'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0x330A0825),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: ChzColors.borderSoft),
                  ),
                  child: Column(
                    children: [
                      InfoLine(
                        icon: '✉️',
                        label: 'البريد الإلكتروني',
                        value: (me?.email ?? '').isEmpty ? '—' : me!.email,
                      ),
                      InfoLine(
                        icon: '📱',
                        label: 'رقم الهاتف',
                        value: (me?.phone ?? '').isEmpty ? 'غير مسجل' : me!.phone,
                      ),
                      InfoLine(
                        icon: '🆔',
                        label: 'معرّف الحساب',
                        value: (me?.uid ?? '').isEmpty ? '—' : me!.uid,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // العمولة والتقدير
          ChzCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle('العمولة والأرباح'),
                const SizedBox(height: 8),
                InfoLine(
                  icon: '💰',
                  label: 'قيمة العمولة لكل طلب (تقديرية)',
                  value: '${formatMoney(c.commissionRate)} لكل طلب',
                  valueColor: ChzColors.goldLight,
                ),
                InfoLine(
                  icon: '📊',
                  label: 'إجمالي العمولات الفعلية',
                  value: formatMoney(c.actualCommissionTotal),
                  valueColor: ChzColors.greenLight,
                ),
                InfoLine(
                  icon: '💵',
                  label: 'عمولات مستحقة غير مدفوعة',
                  value: formatMoney(c.unpaidCommissionTotal),
                  valueColor: ChzColors.amberLight,
                ),
                InfoLine(
                  icon: '🧾',
                  label: 'سندات بانتظار المحاسب',
                  value: '${s.receiptsPendingCount} سند',
                ),
                const SizedBox(height: 6),
                const Text(
                  'العمولات الفعلية تُسجَّل من المحاسبة عند تأكيد سند التسليم، وتظهر في شاشة الأرباح للقراءة فقط. القيمة أعلاه تُستخدم للتقدير التقريبي.',
                  style: TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: ChzColors.violet,
                    height: 1.55,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // معلومات المتجر
          ChzCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle('معلومات المتجر والدعم'),
                const SizedBox(height: 8),
                InfoLine(
                  icon: '🏪',
                  label: 'اسم المتجر',
                  value: store.storeName,
                ),
                InfoLine(
                  icon: '✨',
                  label: 'الشعار',
                  value: store.slogan,
                ),
                if (store.contactPhone.isNotEmpty)
                  InfoLine(
                    icon: '📞',
                    label: 'هاتف التواصل',
                    value: store.contactPhone,
                    valueColor: ChzColors.tealLight,
                  ),
                if (store.contactWhatsapp.isNotEmpty)
                  InfoLine(
                    icon: '💬',
                    label: 'واتساب',
                    value: store.contactWhatsapp,
                    valueColor: ChzColors.greenLight,
                  ),
                if (store.contactEmail.isNotEmpty)
                  InfoLine(
                    icon: '📧',
                    label: 'البريد الإلكتروني',
                    value: store.contactEmail,
                    valueColor: ChzColors.violetSoft,
                  ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (store.contactPhone.isNotEmpty)
                      SoftActionButton(
                        label: 'اتصال بالمتجر',
                        icon: Icons.call_rounded,
                        color: ChzColors.greenLight,
                        background: const Color(0x2622C55E),
                        onTap: () => openExternal(
                          context,
                          telUrl(store.contactPhone),
                          failMessage: 'تعذر فتح تطبيق الاتصال',
                        ),
                      ),
                    if (store.contactWhatsapp.isNotEmpty)
                      SoftActionButton(
                        label: 'واتساب الدعم',
                        icon: Icons.chat_rounded,
                        color: ChzColors.tealLight,
                        background: const Color(0x2606B6D4),
                        onTap: () => openExternal(
                          context,
                          whatsappUrl(
                            store.contactWhatsapp,
                            text: 'مرحباً، أحتاج مساعدة في تطبيق CHIZEN Delivery',
                          ),
                          failMessage: 'تعذر فتح واتساب',
                        ),
                      ),
                    if (store.contactPhone.isNotEmpty)
                      SoftActionButton(
                        label: 'نسخ رقم المتجر',
                        icon: Icons.copy_rounded,
                        color: ChzColors.violetSoft,
                        onTap: () async {
                          await Clipboard.setData(
                            ClipboardData(text: store.contactPhone),
                          );
                          if (context.mounted) {
                            showChzSnack(context, '✅ تم نسخ رقم المتجر');
                          }
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // حالة التطبيق
          ChzCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle('حالة التطبيق والتحديث'),
                const SizedBox(height: 8),
                InfoLine(
                  icon: '🏷️',
                  label: 'بصمة الإصدار',
                  value: kBuildTag,
                  valueColor: ChzColors.tealLight,
                ),
                InfoLine(
                  icon: '💻',
                  label: 'المنصة',
                  value: platformLabel,
                ),
                InfoLine(
                  icon: '🔄',
                  label: 'آخر تحديث ناجح للبيانات',
                  value: c.lastLoadedAt == null
                      ? '—'
                      : formatDateTime(c.lastLoadedAt),
                ),
                InfoLine(
                  icon: '⏱️',
                  label: 'التحديث التلقائي',
                  value: FirebaseBootstrap.noEventChannels
                      ? 'استقصاء دوري كل ${DeliveryService.pollInterval.inSeconds} ثانية'
                      : 'استماع حي للتغييرات (مع استقصاء احتياطي)',
                ),
                if (diagPath != null && diagPath.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  const Text(
                    '📝 سجل التشخيص (ويندوز):',
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: ChzColors.violet,
                    ),
                  ),
                  const SizedBox(height: 3),
                  SelectableText(
                    diagPath,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: ChzColors.violetSoft,
                    ),
                  ),
                ],
                if (c.dataError != null) ...[
                  const SizedBox(height: 8),
                  InlineError(text: c.dataError!),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // إجراءات الحساب
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              GradientButton(
                label: c.refreshing ? 'جارٍ التحديث...' : 'تحديث البيانات',
                icon: Icons.refresh_rounded,
                gradient: ChzColors.deliveryGradient,
                busy: c.refreshing,
                onPressed: c.refreshing ? null : () => _refresh(context),
              ),
              GradientButton(
                label: 'تسجيل الخروج',
                icon: Icons.logout_rounded,
                gradient: ChzColors.redGradient,
                onPressed: () => _logout(context),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Center(
            child: Text(
              'CHIZEN Delivery · تطبيق مندوب التوصيل المستقل\nيعمل على قاعدة بيانات CHIZEN (cheezan-app)',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: ChzColors.violet,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }

}
