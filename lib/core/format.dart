const List<String> _arMonths = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

const List<String> _arWeekdays = [
  'الإثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

/// تنسيق الأعداد بفواصل الآلاف (123,456).
String formatInt(num? n) {
  final v = (n ?? 0).round();
  final negative = v < 0;
  final s = v.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return '${negative ? '-' : ''}$buf';
}

/// تنسيق المبالغ: أعداد صحيحة بفواصل، والكسور بخانتين عشريتين عند الحاجة.
String formatAmount(num? n) {
  final v = n ?? 0;
  if ((v - v.roundToDouble()).abs() < 0.005) return formatInt(v);
  final fixed = v.toStringAsFixed(2);
  final parts = fixed.split('.');
  return '${formatInt(int.parse(parts[0]))}.${parts[1]}';
}

String formatMoney(num? n) => '${formatAmount(n)} ر.ي';

String formatMoneyShort(num? n) => '${formatAmount(n)} ر';

String formatPlain(num? n) => formatAmount(n);

String formatDate(DateTime? d) {
  if (d == null) return '—';
  final local = d.toLocal();
  return '${local.day} ${_arMonths[local.month - 1]}';
}

String formatDateFull(DateTime? d) {
  if (d == null) return '—';
  final local = d.toLocal();
  final wd = _arWeekdays[(local.weekday - 1) % 7];
  return '$wd ${local.day} ${_arMonths[local.month - 1]} ${local.year}';
}

String formatTime(DateTime? d) {
  if (d == null) return '—';
  final local = d.toLocal();
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '$hh:$mm';
}

String formatDateTime(DateTime? d) {
  if (d == null) return '—';
  return '${formatDate(d)} · ${formatTime(d)}';
}

String formatDateTimeFull(DateTime? d) {
  if (d == null) return '—';
  return '${formatDateFull(d)} · ${formatTime(d)}';
}

/// الوقت النسبي المختصر لعمر الطلب.
String formatAge(DateTime? d, {DateTime? now}) {
  if (d == null) return '—';
  final diff = (now ?? DateTime.now()).difference(d.toLocal());
  if (diff.isNegative || diff.inSeconds < 60) return 'الآن';
  if (diff.inMinutes < 60) return 'قبل ${diff.inMinutes} دقيقة';
  if (diff.inHours < 24) return 'قبل ${diff.inHours} ساعة';
  if (diff.inDays == 1) return 'أمس';
  if (diff.inDays < 30) return 'قبل ${diff.inDays} يوم';
  return formatDate(d);
}

String last6(String id) => id.length <= 6 ? id : id.substring(id.length - 6);

/// رقم الطلب المختصر بحروف كبيرة (#A1B2C3).
String shortOrderId(String id) => last6(id).toUpperCase();

String initialOf(String s) {
  final t = s.trim();
  if (t.isEmpty) return '?';
  return t.substring(0, 1).toUpperCase();
}

/// تاريخ بداية اليوم المحلي.
DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

/// بداية الأسبوع (السبت في اليمن) — يُستخدم لإحصائيات الأسبوع.
DateTime startOfWeek(DateTime d) {
  final day = startOfDay(d);
  // weekday: 1=الإثنين ... 6=السبت 7=الأحد. بداية الأسبوع يوم السبت.
  final back = (day.weekday + 1) % 7;
  return day.subtract(Duration(days: back));
}

/// تحويل رقم الهاتف اليمني إلى صيغة واتساب الدولية (967...).
String normalizeYemenPhone(String raw) {
  var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return '';
  if (digits.startsWith('00967')) digits = digits.substring(5);
  if (digits.startsWith('967')) {
    // قد يأتي 9670xxxxxxxx — نحذف الصفر بعد المفتاح.
    final rest = digits.substring(3);
    if (rest.startsWith('0')) digits = '967${rest.substring(1)}';
    return digits;
  }
  if (digits.startsWith('0')) digits = digits.substring(1);
  if (digits.length == 9 && digits.startsWith('7')) return '967$digits';
  if (digits.length == 8) return '967$digits';
  return digits;
}

String waNumber(String raw) => normalizeYemenPhone(raw);

/// رابط واتساب مع رسالة اختيارية.
String whatsappUrl(String rawPhone, {String text = ''}) {
  final n = waNumber(rawPhone);
  final base = 'https://wa.me/$n';
  if (text.trim().isEmpty) return base;
  return '$base?text=${Uri.encodeComponent(text)}';
}

String telUrl(String rawPhone) {
  final digits = rawPhone.replaceAll(RegExp(r'[^0-9+]'), '');
  return 'tel:$digits';
}

String mapsUrl(String query) {
  final q = query.trim();
  if (q.isEmpty) return 'https://www.google.com/maps';
  return 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(q)}';
}
