import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/models.dart';
import 'format.dart';
import 'image_utils.dart';

const PdfColor _navyPrimary = PdfColor.fromInt(0xFF0B1F3A);
const PdfColor _navyMid = PdfColor.fromInt(0xFF103561);
const PdfColor _navySecondary = PdfColor.fromInt(0xFF163A63);
const PdfColor _invoiceSecondaryBlue = PdfColor.fromInt(0xFF164B85);
const PdfColor _bodyText = PdfColor.fromInt(0xFF4B5563);
const PdfColor _lightText = PdfColor.fromInt(0xFFE2E8F0);
const PdfColor _gridBorder = PdfColor.fromInt(0xFFCBD5E1);
const PdfColor _ruleGrey = PdfColor.fromInt(0xFFD1D5DB);
const PdfColor _mainText = PdfColor.fromInt(0xFF172338);
const PdfColor _lightBg = PdfColor.fromInt(0xFFF4F7FB);
const PdfColor _borderColor = PdfColor.fromInt(0xFFDCE4EF);

class _PdfFonts {
  final pw.Font regular;
  final pw.Font semiBold;
  final pw.Font bold;

  const _PdfFonts(this.regular, this.semiBold, this.bold);
}

_PdfFonts? _cachedFonts;

Future<_PdfFonts> _loadPoppinsFonts() async {
  if (_cachedFonts != null) return _cachedFonts!;
  final regData = await rootBundle.load('assets/fonts/Poppins-Regular.ttf');
  final semiData = await rootBundle.load('assets/fonts/Poppins-SemiBold.ttf');
  final boldData = await rootBundle.load('assets/fonts/Poppins-Bold.ttf');
  _cachedFonts = _PdfFonts(
    pw.Font.ttf(regData),
    pw.Font.ttf(semiData),
    pw.Font.ttf(boldData),
  );
  return _cachedFonts!;
}

void _drawCurvedHeaderCanvas(PdfGraphics canvas, PdfPoint size) {
  final w = size.x;
  final h = size.y;
  double sx(double x) => (x / 800.0) * w;
  // PdfGraphics has origin at bottom-left, so flip SVG Y (0..176 top-down)
  double sy(double y) => h - (y / 176.0) * h;

  // 1. Main deep navy curved shape (#0B1F3A)
  canvas
    ..setFillColor(_navyPrimary)
    ..moveTo(sx(0), sy(0))
    ..lineTo(sx(800), sy(0))
    ..lineTo(sx(800), sy(124))
    ..curveTo(sx(650), sy(154), sx(500), sy(148), sx(340), sy(134))
    ..curveTo(sx(200), sy(122), sx(90), sy(134), sx(0), sy(172))
    ..closePath()
    ..fillPath();

  // 2. Subtle upper sweeping wave (#103561)
  canvas
    ..setFillColor(_navyMid)
    ..moveTo(sx(0), sy(0))
    ..lineTo(sx(620), sy(0))
    ..curveTo(sx(450), sy(52), sx(210), sy(42), sx(0), sy(88))
    ..closePath()
    ..fillPath();

  // 3. Upper secondary ribbon highlight (#164B85)
  canvas
    ..setFillColor(_invoiceSecondaryBlue)
    ..moveTo(sx(0), sy(0))
    ..lineTo(sx(410), sy(0))
    ..curveTo(sx(285), sy(32), sx(125), sy(26), sx(0), sy(60))
    ..closePath()
    ..fillPath();

  // 4. Lower-right wave accent (#164B85)
  canvas
    ..setFillColor(_invoiceSecondaryBlue)
    ..moveTo(sx(340), sy(134))
    ..curveTo(sx(500), sy(148), sx(650), sy(154), sx(800), sy(124))
    ..lineTo(sx(800), sy(98))
    ..curveTo(sx(645), sy(134), sx(495), sy(136), sx(340), sy(134))
    ..closePath()
    ..fillPath();
}

Future<Uint8List> buildInvoicePdfBytes({
  required Invoice invoice,
  required BusinessSettings settings,
  List<InvoiceItem>? itemsOverride,
}) async {
  final fonts = await _loadPoppinsFonts();
  final whiteLogoSource = settings.logoWhiteUrl.trim().isNotEmpty
      ? settings.logoWhiteUrl.trim()
      : settings.logoUrl.trim();
  final whiteLogoBytes =
      await loadAssetPngBytesForPdf(whiteLogoSource, preferWhiteLogo: true);
  final signatureBytes = settings.signatureUrl.trim().isNotEmpty
      ? await loadAssetPngBytesForPdf(settings.signatureUrl.trim())
      : null;
  final qrBytes = settings.showQrOnInvoice && settings.qrCodeUrl.trim().isNotEmpty
      ? await loadAssetPngBytesForPdf(settings.qrCodeUrl.trim())
      : null;

  final whiteLogoImg =
      whiteLogoBytes != null ? pw.MemoryImage(whiteLogoBytes) : null;
  final sigImg = signatureBytes != null ? pw.MemoryImage(signatureBytes) : null;
  final qrImg = qrBytes != null ? pw.MemoryImage(qrBytes) : null;

  final doc = pw.Document(
    theme: pw.ThemeData.withFont(
      base: fonts.regular,
      bold: fonts.bold,
      italic: fonts.regular,
      boldItalic: fonts.bold,
    ),
  );

  final sym = settings.currencySymbol.trim().isNotEmpty
      ? settings.currencySymbol.trim()
      : '₹';
  final lineItems =
      (itemsOverride != null && itemsOverride.isNotEmpty)
          ? itemsOverride
          : invoice.items;
  final isVoided = invoice.status == 'voided';
  final displayBusinessName = normalizeDisplayBusinessName(settings.businessName);
  final fullAddress = invoice.customerPincode.trim().isNotEmpty
      ? '${invoice.customerAddress} - ${invoice.customerPincode.trim()}'
      : invoice.customerAddress;

  final noteParts = <String>[];
  if (isVoided && invoice.voidReason.trim().isNotEmpty) {
    noteParts.add('Void Reason: ${invoice.voidReason.trim()}');
  }
  if (invoice.notes.trim().isNotEmpty) {
    noteParts.add(invoice.notes.trim());
  }
  final noteBody = noteParts.join('  |  ');
  final showBankBlock =
      settings.showBankDetailsOnInvoice && hasConfiguredBankDetails(settings);

  const pageMarginH = 38.0;

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.only(bottom: 32),
      header: (ctx) {
        if (ctx.pageNumber <= 1) return pw.SizedBox();
        return pw.Container(
          width: double.infinity,
          height: 7,
          margin: const pw.EdgeInsets.only(bottom: 20),
          color: _navyPrimary,
        );
      },
      footer: (ctx) {
        return pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: pageMarginH),
          child: pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              'Thank You!',
              style: pw.TextStyle(
                font: fonts.bold,
                fontSize: 17.5,
                color: _navyPrimary,
              ),
            ),
          ),
        );
      },
      build: (ctx) {
        final widgets = <pw.Widget>[];

        // 1. Curved Navy Header Banner (Page 1 top full-bleed)
        widgets.add(
          pw.SizedBox(
            width: PdfPageFormat.a4.width,
            height: 126,
            child: pw.Stack(
              children: [
                pw.Positioned.fill(
                  child: pw.CustomPaint(
                    size: PdfPoint(PdfPageFormat.a4.width, 126),
                    painter: _drawCurvedHeaderCanvas,
                  ),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.fromLTRB(38, 22, 38, 30),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.center,
                        children: [
                          if (whiteLogoImg != null) ...[
                            pw.Image(
                              whiteLogoImg,
                              height: 40,
                              fit: pw.BoxFit.contain,
                            ),
                            pw.SizedBox(width: 12),
                          ],
                          pw.Text(
                            'NETZONE INVOICE',
                            style: pw.TextStyle(
                              font: fonts.bold,
                              fontSize: 16,
                              color: PdfColors.white,
                            ),
                          ),
                        ],
                      ),
                      pw.Text(
                        'NO: ${invoice.invoiceNumber}',
                        style: pw.TextStyle(
                          font: fonts.bold,
                          fontSize: 11.5,
                          color: PdfColors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

        // Inner Body Container
        widgets.add(
          pw.Padding(
            padding: const pw.EdgeInsets.fromLTRB(pageMarginH, 10, pageMarginH, 10),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                if (isVoided)
                  pw.Container(
                    width: double.infinity,
                    margin: const pw.EdgeInsets.only(bottom: 12),
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: pw.BoxDecoration(
                      color: _lightBg,
                      border: pw.Border.all(color: _navyPrimary, width: 0.8),
                    ),
                    child: pw.Text(
                      'VOIDED INVOICE — EXCLUDED FROM ACTIVE SALES & REPORTS',
                      style: pw.TextStyle(
                        font: fonts.bold,
                        fontSize: 8.5,
                        color: _navyPrimary,
                      ),
                    ),
                  ),

                // 2. Bill To & From
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'Bill To:',
                            style: pw.TextStyle(
                              font: fonts.bold,
                              fontSize: 10,
                              color: _navyPrimary,
                            ),
                          ),
                          pw.SizedBox(height: 3),
                          pw.Text(
                            invoice.customerName,
                            style: pw.TextStyle(
                              font: fonts.bold,
                              fontSize: 10.5,
                              color: _navyPrimary,
                            ),
                          ),
                          if (invoice.customerPhone.trim().isNotEmpty) ...[
                            pw.SizedBox(height: 2),
                            pw.Text(
                              invoice.customerPhone.trim(),
                              style: const pw.TextStyle(
                                fontSize: 9.2,
                                color: _bodyText,
                              ),
                            ),
                          ],
                          if (fullAddress.trim().isNotEmpty) ...[
                            pw.SizedBox(height: 2),
                            pw.Text(
                              fullAddress.trim(),
                              style: const pw.TextStyle(
                                fontSize: 9.2,
                                color: _bodyText,
                              ),
                            ),
                          ],
                          if (invoice.workSiteAddress.trim().isNotEmpty) ...[
                            pw.SizedBox(height: 3),
                            pw.Text(
                              'Work Site: ${invoice.workSiteAddress.trim()}',
                              style: const pw.TextStyle(
                                fontSize: 8.8,
                                color: _bodyText,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 24),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          pw.Text(
                            'From:',
                            style: pw.TextStyle(
                              font: fonts.bold,
                              fontSize: 10,
                              color: _navyPrimary,
                            ),
                          ),
                          pw.SizedBox(height: 3),
                          pw.Text(
                            displayBusinessName,
                            textAlign: pw.TextAlign.right,
                            style: pw.TextStyle(
                              font: fonts.bold,
                              fontSize: 10.5,
                              color: _navyPrimary,
                            ),
                          ),
                          if (settings.phone.trim().isNotEmpty) ...[
                            pw.SizedBox(height: 2),
                            pw.Text(
                              settings.phone.trim(),
                              textAlign: pw.TextAlign.right,
                              style: const pw.TextStyle(
                                fontSize: 9.2,
                                color: _bodyText,
                              ),
                            ),
                          ],
                          if (settings.email.trim().isNotEmpty) ...[
                            pw.SizedBox(height: 2),
                            pw.Text(
                              settings.email.trim(),
                              textAlign: pw.TextAlign.right,
                              style: const pw.TextStyle(
                                fontSize: 9.2,
                                color: _bodyText,
                              ),
                            ),
                          ],
                          if (settings.address.trim().isNotEmpty) ...[
                            pw.SizedBox(height: 2),
                            pw.Text(
                              settings.address.trim(),
                              textAlign: pw.TextAlign.right,
                              style: const pw.TextStyle(
                                fontSize: 9.2,
                                color: _bodyText,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),

                pw.SizedBox(height: 12),
                pw.RichText(
                  text: pw.TextSpan(
                    children: [
                      pw.TextSpan(
                        text: 'Date: ',
                        style: pw.TextStyle(
                          font: fonts.bold,
                          fontSize: 9.5,
                          color: _navyPrimary,
                        ),
                      ),
                      pw.TextSpan(
                        text: formatDisplayDate(invoice.date),
                        style: const pw.TextStyle(
                          fontSize: 9.5,
                          color: _bodyText,
                        ),
                      ),
                    ],
                  ),
                ),

                pw.SizedBox(height: 12),

                // 3. 4-Column Material Table
                pw.TableHelper.fromTextArray(
                  headers: [
                    'Material Name',
                    'Sq. Feet',
                    'Rate / Sq. Ft. ($sym)',
                    'Total ($sym)',
                  ],
                  data: lineItems.map((item) {
                    final unitNote = item.unit.isNotEmpty && item.unit != 'sq ft'
                        ? ' (${item.unit})'
                        : '';
                    final sqText = item.sqFeet == item.sqFeet.roundToDouble()
                        ? item.sqFeet.toInt().toString()
                        : item.sqFeet.toString();
                    return [
                      '${item.description}$unitNote',
                      sqText,
                      formatInvoicePdfMoney(item.unitPrice, sym),
                      formatInvoicePdfMoney(item.lineTotal, sym),
                    ];
                  }).toList(),
                  border: pw.TableBorder.all(color: _gridBorder, width: 0.6),
                  headerStyle: pw.TextStyle(
                    font: fonts.bold,
                    fontSize: 9.2,
                    color: PdfColors.white,
                  ),
                  headerDecoration: const pw.BoxDecoration(color: _navyPrimary),
                  cellStyle: const pw.TextStyle(
                    fontSize: 9,
                    color: _bodyText,
                  ),
                  cellPadding: const pw.EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 7,
                  ),
                  headerAlignments: {
                    0: pw.Alignment.centerLeft,
                    1: pw.Alignment.centerRight,
                    2: pw.Alignment.centerRight,
                    3: pw.Alignment.centerRight,
                  },
                  cellAlignments: {
                    0: pw.Alignment.topLeft,
                    1: pw.Alignment.topRight,
                    2: pw.Alignment.topRight,
                    3: pw.Alignment.topRight,
                  },
                  columnWidths: {
                    0: const pw.FlexColumnWidth(4.5),
                    1: const pw.FlexColumnWidth(1.5),
                    2: const pw.FlexColumnWidth(2.0),
                    3: const pw.FlexColumnWidth(2.0),
                  },
                ),

                pw.SizedBox(height: 14),

                // 4. Right-Aligned Navy Totals Panel
                pw.Align(
                  alignment: pw.Alignment.centerRight,
                  child: pw.Container(
                    width: 235,
                    color: _navyPrimary,
                    child: pw.Column(
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: pw.Column(
                            children: [
                              _pdfTotalRow(
                                'Subtotal',
                                formatInvoicePdfMoney(invoice.subtotal, sym),
                                fonts,
                              ),
                              if (invoice.discount > 0) ...[
                                pw.SizedBox(height: 4),
                                _pdfTotalRow(
                                  'Discount',
                                  '- ${formatInvoicePdfMoney(invoice.discount, sym)}',
                                  fonts,
                                ),
                              ],
                              if (invoice.labourCharges > 0) ...[
                                pw.SizedBox(height: 4),
                                _pdfTotalRow(
                                  'Labour Charges',
                                  '+ ${formatInvoicePdfMoney(invoice.labourCharges, sym)}',
                                  fonts,
                                ),
                              ],
                              if (invoice.transportCharges > 0) ...[
                                pw.SizedBox(height: 4),
                                _pdfTotalRow(
                                  'Transport Charges',
                                  '+ ${formatInvoicePdfMoney(invoice.transportCharges, sym)}',
                                  fonts,
                                ),
                              ],
                            ],
                          ),
                        ),
                        pw.Container(
                          width: double.infinity,
                          color: _invoiceSecondaryBlue,
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text(
                                'Grand Total',
                                style: pw.TextStyle(
                                  font: fonts.bold,
                                  fontSize: 10.5,
                                  color: PdfColors.white,
                                ),
                              ),
                              pw.Text(
                                formatInvoicePdfMoney(invoice.total, sym),
                                style: pw.TextStyle(
                                  font: fonts.bold,
                                  fontSize: 10.5,
                                  color: PdfColors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: pw.Column(
                            children: [
                              _pdfTotalRow(
                                'Advance Paid',
                                formatInvoicePdfMoney(invoice.paidAmount, sym),
                                fonts,
                              ),
                              pw.Container(
                                margin: const pw.EdgeInsets.symmetric(vertical: 5),
                                height: 0.6,
                                color: _invoiceSecondaryBlue,
                              ),
                              pw.Row(
                                mainAxisAlignment:
                                    pw.MainAxisAlignment.spaceBetween,
                                children: [
                                  pw.Text(
                                    'Balance Due',
                                    style: pw.TextStyle(
                                      font: fonts.bold,
                                      fontSize: 9.5,
                                      color: PdfColors.white,
                                    ),
                                  ),
                                  pw.Text(
                                    formatInvoicePdfMoney(invoice.balanceDue, sym),
                                    style: pw.TextStyle(
                                      font: fonts.bold,
                                      fontSize: 9.5,
                                      color: PdfColors.white,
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

                pw.SizedBox(height: 18),

                // 5. Lower Section: Notes + Payment Info (Left) & QR + Signature (Right)
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Expanded(
                      flex: 6,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          if (noteBody.isNotEmpty) ...[
                            pw.Text(
                              'Note:',
                              style: pw.TextStyle(
                                font: fonts.bold,
                                fontSize: 9.2,
                                color: _navyPrimary,
                              ),
                            ),
                            pw.SizedBox(height: 3),
                            pw.Text(
                              noteBody,
                              style: const pw.TextStyle(
                                fontSize: 8.5,
                                color: _bodyText,
                              ),
                            ),
                            pw.Container(
                              margin: const pw.EdgeInsets.symmetric(vertical: 7),
                              height: 0.6,
                              color: _ruleGrey,
                            ),
                          ],
                          if (showBankBlock) ...[
                            pw.Text(
                              'Payment Information:',
                              style: pw.TextStyle(
                                font: fonts.bold,
                                fontSize: 9.2,
                                color: _navyPrimary,
                              ),
                            ),
                            pw.SizedBox(height: 4),
                            _pdfBankLine('Bank Name:', settings.bankName.trim(), fonts),
                            if (settings.bankBranchName.trim().isNotEmpty)
                              _pdfBankLine('Branch:', settings.bankBranchName.trim(), fonts),
                            _pdfBankLine(
                              'Account Holder:',
                              settings.bankAccountHolder.trim(),
                              fonts,
                            ),
                            _pdfBankLine(
                              'Account Number:',
                              settings.bankAccountNumber.trim(),
                              fonts,
                            ),
                            _pdfBankLine(
                              'IFSC Code:',
                              settings.bankIfscCode.trim().toUpperCase(),
                              fonts,
                            ),
                            if (settings.bankUpiId.trim().isNotEmpty)
                              _pdfBankLine('UPI ID:', settings.bankUpiId.trim(), fonts),
                          ],
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 16),
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        if (qrImg != null) ...[
                          pw.Container(
                            width: 86,
                            padding: const pw.EdgeInsets.all(6),
                            decoration: pw.BoxDecoration(
                              color: PdfColors.white,
                              border: pw.Border.all(color: _gridBorder, width: 0.7),
                              borderRadius: pw.BorderRadius.circular(4),
                            ),
                            child: pw.Column(
                              children: [
                                pw.Image(
                                  qrImg,
                                  width: 66,
                                  height: 66,
                                  fit: pw.BoxFit.contain,
                                ),
                                pw.SizedBox(height: 4),
                                pw.Text(
                                  'Scan to Pay',
                                  style: pw.TextStyle(
                                    font: fonts.bold,
                                    fontSize: 7.5,
                                    color: _navyPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          pw.SizedBox(width: 10),
                        ],
                        pw.SizedBox(
                          width: 145,
                          child: pw.Column(
                            children: [
                              pw.Container(
                                width: 145,
                                height: 58,
                                padding: const pw.EdgeInsets.all(5),
                                decoration: pw.BoxDecoration(
                                  color: PdfColors.white,
                                  border: pw.Border.all(color: _gridBorder, width: 0.7),
                                  borderRadius: pw.BorderRadius.circular(4),
                                ),
                                child: sigImg != null
                                    ? pw.Center(
                                        child: pw.Image(
                                          sigImg,
                                          fit: pw.BoxFit.contain,
                                        ),
                                      )
                                    : pw.SizedBox(),
                              ),
                              pw.SizedBox(height: 5),
                              pw.Text(
                                'Authorized Signature',
                                style: pw.TextStyle(
                                  font: fonts.bold,
                                  fontSize: 8.5,
                                  color: _navyPrimary,
                                ),
                              ),
                              if (settings.signatoryName.trim().isNotEmpty)
                                pw.Text(
                                  settings.signatoryName.trim(),
                                  style: const pw.TextStyle(
                                    fontSize: 8.2,
                                    color: _bodyText,
                                  ),
                                ),
                              if (settings.signatoryDesignation.trim().isNotEmpty)
                                pw.Text(
                                  settings.signatoryDesignation.trim(),
                                  style: const pw.TextStyle(
                                    fontSize: 7.5,
                                    color: _bodyText,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );

        return widgets;
      },
    ),
  );

  return doc.save();
}

pw.Widget _pdfTotalRow(String label, String value, _PdfFonts fonts) {
  return pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Text(
        label,
        style: pw.TextStyle(
          font: fonts.regular,
          fontSize: 9,
          color: _lightText,
        ),
      ),
      pw.Text(
        value,
        style: pw.TextStyle(
          font: fonts.bold,
          fontSize: 9,
          color: PdfColors.white,
        ),
      ),
    ],
  );
}

pw.Widget _pdfBankLine(String label, String value, _PdfFonts fonts) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 2.5),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: 78,
          child: pw.Text(
            label,
            style: pw.TextStyle(
              font: fonts.bold,
              fontSize: 8.2,
              color: _navyPrimary,
            ),
          ),
        ),
        pw.Expanded(
          child: pw.Text(
            value,
            style: const pw.TextStyle(fontSize: 8.2, color: _bodyText),
          ),
        ),
      ],
    ),
  );
}

Future<void> shareInvoicePdf({
  required Invoice invoice,
  required BusinessSettings settings,
  List<InvoiceItem>? itemsOverride,
}) async {
  final bytes = await buildInvoicePdfBytes(
    invoice: invoice,
    settings: settings,
    itemsOverride: itemsOverride,
  );
  final safeName = '${invoice.invoiceNumber.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}.pdf';
  await Printing.sharePdf(bytes: bytes, filename: safeName);
}

Future<void> printInvoicePdf({
  required Invoice invoice,
  required BusinessSettings settings,
  List<InvoiceItem>? itemsOverride,
}) async {
  final bytes = await buildInvoicePdfBytes(
    invoice: invoice,
    settings: settings,
    itemsOverride: itemsOverride,
  );
  await Printing.layoutPdf(
    name: '${invoice.invoiceNumber}.pdf',
    onLayout: (_) async => bytes,
  );
}

// --- Month-End Business Report PDF ---

Future<Uint8List> buildMonthlyReportPdfBytes({
  required String month,
  required MonthlyPnLSummary summary,
  required List<Invoice> invoices,
  required List<Payment> payments,
  required List<JobCosting> jobCostings,
  required List<Expense> expenses,
  required BusinessSettings settings,
}) async {
  final fonts = await _loadPoppinsFonts();
  final whiteLogoSource = settings.logoWhiteUrl.trim().isNotEmpty
      ? settings.logoWhiteUrl.trim()
      : settings.logoUrl.trim();
  final whiteLogoBytes =
      await loadAssetPngBytesForPdf(whiteLogoSource, preferWhiteLogo: true);
  final whiteLogoImg =
      whiteLogoBytes != null ? pw.MemoryImage(whiteLogoBytes) : null;

  final doc = pw.Document(
    theme: pw.ThemeData.withFont(
      base: fonts.regular,
      bold: fonts.bold,
      italic: fonts.regular,
      boldItalic: fonts.bold,
    ),
  );

  final moneyCode =
      settings.currencyCode == 'INR' ? 'Rs.' : settings.currencyCode;
  final monthLabel = formatMonthLabel(month);
  final displayBusinessName = normalizeDisplayBusinessName(settings.businessName);
  final voidedIds =
      invoices.where((i) => !isInvoiceActive(i)).map((i) => i.id).toSet();

  final monthJobs = jobCostings.where((j) => j.date.startsWith(month)).toList();
  final monthInvoices = invoices
      .where((inv) => isInvoiceActive(inv) && inv.date.startsWith(month))
      .toList();
  final monthExpenses = expenses.where((e) => e.date.startsWith(month)).toList();
  final monthPayments = payments
      .where((p) => !voidedIds.contains(p.invoiceId) && p.date.startsWith(month))
      .toList();

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.only(bottom: 28),
      build: (ctx) => [
        // Navy Header Banner
        pw.Container(
          width: double.infinity,
          color: _navyPrimary,
          padding: const pw.EdgeInsets.fromLTRB(36, 22, 36, 20),
          child: pw.Row(
            children: [
              if (whiteLogoImg != null) ...[
                pw.Image(whiteLogoImg, height: 42, fit: pw.BoxFit.contain),
                pw.SizedBox(width: 16),
              ],
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      '$displayBusinessName — Month-End Report',
                      style: pw.TextStyle(
                        font: fonts.bold,
                        fontSize: 14.5,
                        color: PdfColors.white,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Reporting Period: $monthLabel ($month)',
                      style: const pw.TextStyle(fontSize: 9, color: PdfColors.white),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      [settings.address, settings.phone]
                              .where((s) => s.trim().isNotEmpty)
                              .join('  |  ')
                              .isNotEmpty
                          ? [settings.address, settings.phone]
                              .where((s) => s.trim().isNotEmpty)
                              .join('  |  ')
                          : 'Tamil Nadu, India',
                      style: const pw.TextStyle(fontSize: 9, color: _lightText),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        pw.Container(height: 5, width: double.infinity, color: _navySecondary),

        pw.Padding(
          padding: const pw.EdgeInsets.fromLTRB(36, 18, 36, 10),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // 1. Executive Financial Summary
              _sectionTitle('1. Executive Financial Summary', fonts),
              pw.TableHelper.fromTextArray(
                headers: ['Metric', 'Amount', 'Notes'],
                data: [
                  [
                    'Monthly Invoiced Sales',
                    formatPdfMoney(summary.invoicedSales, moneyCode),
                    '${summary.invoicedCount} invoice(s) issued',
                  ],
                  [
                    'Actual Cash Collected',
                    formatPdfMoney(summary.cashCollected, moneyCode),
                    'Adv: ${formatPdfMoney(summary.advanceCollected, moneyCode)} | Bal: ${formatPdfMoney(summary.balanceCollected, moneyCode)}',
                  ],
                  [
                    'Month Pending Balances',
                    formatPdfMoney(summary.monthPendingReceivables, moneyCode),
                    'All-time Receivable: ${formatPdfMoney(summary.totalOutstandingReceivables, moneyCode)}',
                  ],
                  [
                    'Job Material Costs',
                    formatPdfMoney(summary.materialCosts, moneyCode),
                    'Mosquito mesh, aluminium frames, accessories & materials',
                  ],
                  [
                    'Job Labour, Transport & Install',
                    formatPdfMoney(
                      summary.labourCosts +
                          summary.jobTransportCosts +
                          summary.installationCosts +
                          summary.otherJobCosts,
                      moneyCode,
                    ),
                    'Direct site & installation costs',
                  ],
                  [
                    'Operating Expenses',
                    formatPdfMoney(summary.totalOperatingExpenses, moneyCode),
                    'Rent, electricity, salary, transport, tools & misc',
                  ],
                  [
                    'Net Profit (Invoiced Basis)',
                    formatPdfMoney(summary.netProfitAccrual, moneyCode),
                    'Margin: ${summary.netProfitMarginPct.toStringAsFixed(1)}%',
                  ],
                ],
                border: pw.TableBorder.all(color: _borderColor, width: 0.6),
                headerDecoration: const pw.BoxDecoration(color: _navyPrimary),
                headerStyle: pw.TextStyle(
                  font: fonts.bold,
                  fontSize: 8.5,
                  color: PdfColors.white,
                ),
                oddRowDecoration: const pw.BoxDecoration(color: _lightBg),
                cellStyle: const pw.TextStyle(fontSize: 8.2, color: _mainText),
                cellPadding: const pw.EdgeInsets.all(6),
                cellAlignments: {1: pw.Alignment.centerRight},
                columnWidths: {
                  0: const pw.FlexColumnWidth(2.6),
                  1: const pw.FlexColumnWidth(1.8),
                  2: const pw.FlexColumnWidth(3.2),
                },
              ),

              pw.SizedBox(height: 16),
              _sectionTitle('2. Job-Wise Profitability', fonts),
              pw.TableHelper.fromTextArray(
                headers: [
                  'Date',
                  'Job Title',
                  'Customer',
                  'Materials',
                  'Labour/Site',
                  'Total Cost',
                  'Est. Profit',
                ],
                data: monthJobs.isNotEmpty
                    ? monthJobs
                        .map((j) => [
                              formatDisplayDate(j.date),
                              j.jobTitle,
                              j.customerName.isNotEmpty ? j.customerName : '-',
                              formatPdfMoney(j.totalMaterialCost, moneyCode),
                              formatPdfMoney(
                                j.labourCost +
                                    j.transportCost +
                                    j.installationCost +
                                    j.otherJobCost,
                                moneyCode,
                              ),
                              formatPdfMoney(j.totalJobCost, moneyCode),
                              formatPdfMoney(j.estimatedProfit, moneyCode),
                            ])
                        .toList()
                    : [
                        ['-', 'No job costings recorded for this month', '-', '-', '-', '-', '-']
                      ],
                border: pw.TableBorder.all(color: _borderColor, width: 0.5),
                headerDecoration: const pw.BoxDecoration(color: _navyPrimary),
                headerStyle: pw.TextStyle(
                  font: fonts.bold,
                  fontSize: 8,
                  color: PdfColors.white,
                ),
                oddRowDecoration: const pw.BoxDecoration(color: _lightBg),
                cellStyle: const pw.TextStyle(fontSize: 7.8, color: _mainText),
                cellPadding: const pw.EdgeInsets.all(5),
                cellAlignments: {
                  3: pw.Alignment.centerRight,
                  4: pw.Alignment.centerRight,
                  5: pw.Alignment.centerRight,
                  6: pw.Alignment.centerRight,
                },
              ),

              pw.SizedBox(height: 16),
              _sectionTitle('3. Monthly Invoices & Outstanding Balances', fonts),
              pw.TableHelper.fromTextArray(
                headers: ['Invoice #', 'Date', 'Customer', 'Total', 'Paid', 'Balance Due', 'Status'],
                data: monthInvoices.isNotEmpty
                    ? monthInvoices
                        .map((inv) => [
                              inv.invoiceNumber,
                              formatDisplayDate(inv.date),
                              inv.customerName,
                              formatPdfMoney(inv.total, moneyCode),
                              formatPdfMoney(inv.paidAmount, moneyCode),
                              formatPdfMoney(inv.balanceDue, moneyCode),
                              inv.paymentStatus.toUpperCase(),
                            ])
                        .toList()
                    : [
                        ['-', '-', 'No invoices issued for this month', '-', '-', '-', '-']
                      ],
                border: pw.TableBorder.all(color: _borderColor, width: 0.5),
                headerDecoration: const pw.BoxDecoration(color: _navyPrimary),
                headerStyle: pw.TextStyle(
                  font: fonts.bold,
                  fontSize: 8,
                  color: PdfColors.white,
                ),
                oddRowDecoration: const pw.BoxDecoration(color: _lightBg),
                cellStyle: const pw.TextStyle(fontSize: 7.8, color: _mainText),
                cellPadding: const pw.EdgeInsets.all(5),
                cellAlignments: {
                  3: pw.Alignment.centerRight,
                  4: pw.Alignment.centerRight,
                  5: pw.Alignment.centerRight,
                },
              ),

              pw.SizedBox(height: 16),
              _sectionTitle('4. Operating Expenses Breakdown', fonts),
              pw.TableHelper.fromTextArray(
                headers: ['Date', 'Category', 'Description', 'Mode', 'Amount'],
                data: monthExpenses.isNotEmpty
                    ? monthExpenses
                        .map((e) => [
                              formatDisplayDate(e.date),
                              e.category,
                              e.description,
                              e.paymentMode,
                              formatPdfMoney(e.amount, moneyCode),
                            ])
                        .toList()
                    : [
                        ['-', '-', 'No operating expenses recorded for this month', '-', '-']
                      ],
                border: pw.TableBorder.all(color: _borderColor, width: 0.5),
                headerDecoration: const pw.BoxDecoration(color: _navyPrimary),
                headerStyle: pw.TextStyle(
                  font: fonts.bold,
                  fontSize: 8,
                  color: PdfColors.white,
                ),
                oddRowDecoration: const pw.BoxDecoration(color: _lightBg),
                cellStyle: const pw.TextStyle(fontSize: 7.8, color: _mainText),
                cellPadding: const pw.EdgeInsets.all(5),
                cellAlignments: {4: pw.Alignment.centerRight},
              ),

              pw.SizedBox(height: 16),
              _sectionTitle('5. Payments Collected in Month', fonts),
              pw.TableHelper.fromTextArray(
                headers: ['Date', 'Invoice #', 'Customer', 'Method', 'Type', 'Amount'],
                data: monthPayments.isNotEmpty
                    ? monthPayments
                        .map((p) => [
                              formatDisplayDate(p.date),
                              p.invoiceNumber,
                              p.customerName,
                              p.method,
                              p.isAdvance ? 'Advance' : 'Payment',
                              formatPdfMoney(p.amount, moneyCode),
                            ])
                        .toList()
                    : [
                        ['-', '-', 'No payments collected in this month', '-', '-', '-']
                      ],
                border: pw.TableBorder.all(color: _borderColor, width: 0.5),
                headerDecoration: const pw.BoxDecoration(color: _navyPrimary),
                headerStyle: pw.TextStyle(
                  font: fonts.bold,
                  fontSize: 8,
                  color: PdfColors.white,
                ),
                oddRowDecoration: const pw.BoxDecoration(color: _lightBg),
                cellStyle: const pw.TextStyle(fontSize: 7.8, color: _mainText),
                cellPadding: const pw.EdgeInsets.all(5),
                cellAlignments: {5: pw.Alignment.centerRight},
              ),
            ],
          ),
        ),
      ],
    ),
  );

  return doc.save();
}

pw.Widget _sectionTitle(String text, _PdfFonts fonts) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 6),
    child: pw.Text(
      text,
      style: pw.TextStyle(
        font: fonts.bold,
        fontSize: 11,
        color: _navyPrimary,
      ),
    ),
  );
}

Future<void> shareMonthlyReportPdf({
  required String month,
  required MonthlyPnLSummary summary,
  required List<Invoice> invoices,
  required List<Payment> payments,
  required List<JobCosting> jobCostings,
  required List<Expense> expenses,
  required BusinessSettings settings,
}) async {
  final bytes = await buildMonthlyReportPdfBytes(
    month: month,
    summary: summary,
    invoices: invoices,
    payments: payments,
    jobCostings: jobCostings,
    expenses: expenses,
    settings: settings,
  );
  await Printing.sharePdf(
    bytes: bytes,
    filename: 'Netzone-Report-$month.pdf',
  );
}
