import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/format.dart';
import '../../data/delivery_service.dart' show friendlyError;
import '../../data/models.dart';

String _orDash(String value) {
  final v = value.trim();
  return v.isEmpty ? '—' : v;
}

/// النص الكامل لسند التسليم — يُستخدم للعرض والنسخ كبديل دائم عن PDF.
String buildReceiptText(DeliveryOrder order, String managerName) {
  final sb = StringBuffer();
  sb.writeln('══════════════════════');
  sb.writeln('   CHIZEN — سند تسليم');
  sb.writeln('══════════════════════');
  sb.writeln('');
  sb.writeln('رقم الطلب: #${order.shortId}');
  sb.writeln('العميل: ${_orDash(order.customerName)}');
  sb.writeln('الهاتف: ${_orDash(order.customerPhone)}');
  sb.writeln('التسليم إلى: ${_orDash(order.deliveryAddress)}');
  sb.writeln('المصدر: ${_orDash(order.pickupPointName)}');
  sb.writeln('المندوب: ${_orDash(managerName)}');
  sb.writeln('تاريخ التسليم: ${formatDateTimeFull(order.effectiveDeliveredAt)}');
  sb.writeln('');
  sb.writeln('── المنتجات (${order.items.length}) ──');
  if (order.items.isEmpty) {
    sb.writeln('لا توجد تفاصيل منتجات');
  } else {
    for (final it in order.items) {
      final variant = it.variant.isNotEmpty ? ' (${it.variant})' : '';
      sb.writeln(
        '• ${_orDash(it.name)}$variant × ${it.qty} = ${formatMoney(it.subtotal)}',
      );
      if (it.supplierName.isNotEmpty) {
        sb.writeln('   المصدر: ${it.supplierName}');
      }
    }
  }
  sb.writeln('');
  sb.writeln('المجموع الفرعي: ${formatMoney(order.subtotal)}');
  if (order.shipping > 0) {
    sb.writeln('التوصيل: ${formatMoney(order.shipping)}');
  }
  if (order.discount > 0) {
    sb.writeln('الخصم: -${formatMoney(order.discount)}');
  }
  sb.writeln('الإجمالي: ${formatMoney(order.total)}');
  sb.writeln('طريقة الدفع: ${order.paymentMethodLabel}');
  if (!order.isPaid) {
    sb.writeln(
      order.codCollected
          ? 'المبلغ المحصل (COD): ${formatMoney(order.codAmount > 0 ? order.codAmount : order.total)}'
          : 'المطلوب تحصيله (COD): ${formatMoney(order.amountToCollect)}',
    );
  }
  if (order.deliveryOTP.isNotEmpty) {
    sb.writeln('رمز التسليم (OTP): ${order.deliveryOTP}');
  }
  if (order.receiptSent) {
    sb.writeln('حالة السند: ${order.accountantStatusLabel}');
  }
  if (order.returnReason.isNotEmpty) {
    sb.writeln('سبب الإرجاع: ${order.returnReason}');
  }
  sb.writeln('');
  sb.writeln('══════════════════════');
  sb.writeln('   شكراً لثقتك بـ CHIZEN');
  sb.writeln('══════════════════════');
  return sb.toString();
}

Future<Uint8List> buildReceiptPdf(
  DeliveryOrder order,
  String managerName,
) async {
  final regularData = await rootBundle.load('assets/fonts/Tajawal-Regular.ttf');
  final boldData = await rootBundle.load('assets/fonts/Tajawal-Bold.ttf');
  final extraData =
      await rootBundle.load('assets/fonts/Tajawal-ExtraBold.ttf');
  final regular = pw.Font.ttf(regularData);
  final bold = pw.Font.ttf(boldData);
  final extra = pw.Font.ttf(extraData);

  final doc = pw.Document();
  const rtl = pw.TextDirection.rtl;

  pw.TextStyle style({
    pw.Font? font,
    double size = 10,
    PdfColor color = PdfColors.grey800,
  }) =>
      pw.TextStyle(font: font ?? regular, fontSize: size, color: color);

  pw.Widget infoLine(String label, String value) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2.2),
        child: pw.Text(
          '$label: $value',
          textDirection: rtl,
          textAlign: pw.TextAlign.right,
          style: style(size: 10.5),
        ),
      );

  pw.Widget cell(
    String text, {
    bool header = false,
    bool right = false,
    bool boldCell = false,
  }) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
        child: pw.Text(
          text,
          textDirection: rtl,
          textAlign: right ? pw.TextAlign.right : pw.TextAlign.center,
          style: style(
            font: header || boldCell ? bold : regular,
            size: header ? 10 : 9.5,
            color: header ? PdfColors.white : PdfColors.grey800,
          ),
        ),
      );

  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: PdfColors.deepPurple),
      children: [
        cell('الإجمالي', header: true),
        cell('السعر', header: true),
        cell('الكمية', header: true),
        cell('المنتج', header: true, right: true),
      ],
    ),
  ];
  if (order.items.isEmpty) {
    rows.add(pw.TableRow(children: [
      cell('—'),
      cell('—'),
      cell('—'),
      cell('لا توجد تفاصيل منتجات', right: true),
    ]));
  } else {
    for (final it in order.items) {
      final name = it.variant.isEmpty
          ? _orDash(it.name)
          : '${_orDash(it.name)}\n${it.variant}';
      rows.add(pw.TableRow(children: [
        cell(formatMoney(it.subtotal)),
        cell(formatMoney(it.price)),
        cell('×${it.qty}'),
        cell(name, right: true),
      ]));
    }
  }

  final deliveredAt = formatDateTimeFull(order.effectiveDeliveredAt);
  final generatedAt = formatDateTimeFull(DateTime.now());

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(26, 26, 26, 30),
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
      footer: (ctx) => pw.Align(
        alignment: pw.Alignment.centerLeft,
        child: pw.Text(
          'CHIZEN · #${order.shortId} · ${ctx.pageNumber}/${ctx.pagesCount}',
          style: style(size: 8, color: PdfColors.grey600),
        ),
      ),
      build: (ctx) => [
        pw.Center(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text(
                'CHIZEN',
                style: pw.TextStyle(
                  font: extra,
                  fontSize: 30,
                  color: PdfColors.deepPurple,
                  letterSpacing: 1.6,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'سند تسليم طلب',
                textDirection: rtl,
                style: style(font: bold, size: 14),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'رقم الطلب: #${order.shortId}',
                textDirection: rtl,
                style: style(size: 10, color: PdfColors.grey600),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 10),
        pw.Divider(color: PdfColors.grey300),
        pw.SizedBox(height: 10),
        pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            color: PdfColors.grey100,
            borderRadius: pw.BorderRadius.circular(8),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              infoLine('العميل', _orDash(order.customerName)),
              infoLine('الهاتف', _orDash(order.customerPhone)),
              infoLine('التسليم إلى', _orDash(order.deliveryAddress)),
              infoLine('المصدر', _orDash(order.pickupPointName)),
              infoLine('المندوب', _orDash(managerName)),
              infoLine('تاريخ التسليم', deliveredAt),
              infoLine('طريقة الدفع', order.paymentMethodLabel),
            ],
          ),
        ),
        pw.SizedBox(height: 12),
        pw.Text(
          'المنتجات (${order.items.length})',
          textDirection: rtl,
          textAlign: pw.TextAlign.right,
          style: style(font: bold, size: 12, color: PdfColors.deepPurple),
        ),
        pw.SizedBox(height: 6),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
          columnWidths: const {
            0: pw.FlexColumnWidth(1.3),
            1: pw.FlexColumnWidth(1.1),
            2: pw.FlexColumnWidth(0.8),
            3: pw.FlexColumnWidth(3.8),
          },
          children: rows,
        ),
        pw.SizedBox(height: 12),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: pw.BoxDecoration(
            color: PdfColors.grey200,
            border: pw.Border.all(color: PdfColors.grey600, width: 1),
            borderRadius: pw.BorderRadius.circular(8),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Text(
                'الإجمالي: ${formatMoney(order.total)}',
                textDirection: rtl,
                textAlign: pw.TextAlign.right,
                style: style(
                  font: bold,
                  size: 14,
                  color: PdfColors.grey800,
                ),
              ),
              if (!order.isPaid)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 3),
                  child: pw.Text(
                    order.codCollected
                        ? 'المبلغ المحصل (COD): ${formatMoney(order.codAmount > 0 ? order.codAmount : order.total)}'
                        : 'المطلوب تحصيله (COD): ${formatMoney(order.amountToCollect)}',
                    textDirection: rtl,
                    textAlign: pw.TextAlign.right,
                    style: style(
                      font: bold,
                      size: 10,
                      color: PdfColors.grey800,
                    ),
                  ),
                ),
            ],
          ),
        ),
        pw.SizedBox(height: 16),
        pw.Center(
          child: pw.Text(
            'شكراً لثقتك في CHIZEN',
            textDirection: rtl,
            style: style(font: bold, size: 11, color: PdfColors.grey600),
          ),
        ),
        pw.SizedBox(height: 3),
        pw.Center(
          child: pw.Text(
            'تم الإنشاء: $generatedAt',
            textDirection: rtl,
            style: style(size: 8, color: PdfColors.grey600),
          ),
        ),
      ],
    ),
  );
  return doc.save();
}

/// يفتح حوار الطباعة / حفظ PDF. يعيد رسالة الخطأ أو null عند النجاح.
Future<String?> printOrderReceipt(
  DeliveryOrder order,
  String managerName,
) async {
  try {
    await Printing.layoutPdf(
      onLayout: (format) async => buildReceiptPdf(order, managerName),
    );
    return null;
  } catch (e) {
    return 'تعذر توليد/طباعة PDF: ${friendlyError(e)}';
  }
}
