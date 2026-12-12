import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/netzone_theme.dart';
import '../utils/format.dart';
import '../utils/image_utils.dart';

class InvoiceSheetWidget extends StatelessWidget {
  final Invoice invoice;
  final List<InvoiceItem> items;
  final BusinessSettings settings;

  const InvoiceSheetWidget({
    super.key,
    required this.invoice,
    required this.items,
    required this.settings,
  });

  @override
  Widget build(BuildContext context) {
    final sym = settings.currencySymbol.trim().isNotEmpty
        ? settings.currencySymbol.trim()
        : '₹';
    final displayBusinessName = normalizeDisplayBusinessName(settings.businessName);
    final whiteLogoSrc = settings.logoWhiteUrl.trim().isNotEmpty
        ? settings.logoWhiteUrl.trim()
        : settings.logoUrl.trim();
    final fullAddress = invoice.customerPincode.trim().isNotEmpty
        ? '${invoice.customerAddress} - ${invoice.customerPincode.trim()}'
        : invoice.customerAddress;
    final isVoided = invoice.status == 'voided';
    final showBank =
        settings.showBankDetailsOnInvoice && hasConfiguredBankDetails(settings);
    final showQr = settings.showQrOnInvoice && settings.qrCodeUrl.trim().isNotEmpty;

    final noteParts = <String>[];
    if (isVoided && invoice.voidReason.trim().isNotEmpty) {
      noteParts.add('Void Reason: ${invoice.voidReason.trim()}');
    }
    if (invoice.notes.trim().isNotEmpty) {
      noteParts.add(invoice.notes.trim());
    }
    final noteBody = noteParts.join('  |  ');

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: NetzoneColors.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: NetzoneColors.navyPrimary.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Curved Navy Header
          SizedBox(
            height: 108,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(painter: _CurvedInvoiceHeaderPainter()),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            buildBrandImageWidget(
                              whiteLogoSrc,
                              fallbackAsset: defaultWhiteLogoAssetPath,
                              height: 36,
                              fit: BoxFit.contain,
                            ),
                            const SizedBox(width: 10),
                            const Flexible(
                              child: Text(
                                'NETZONE INVOICE',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'NO: ${invoice.invoiceNumber}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isVoided)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: NetzoneColors.statusError),
                    ),
                    child: const Text(
                      'VOIDED INVOICE — EXCLUDED FROM ACTIVE SALES & REPORTS',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: NetzoneColors.statusError,
                      ),
                    ),
                  ),

                // 2. Bill To & From
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Bill To:',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: NetzoneColors.navyPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            invoice.customerName,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: NetzoneColors.navyPrimary,
                            ),
                          ),
                          if (invoice.customerPhone.trim().isNotEmpty)
                            Text(
                              invoice.customerPhone.trim(),
                              style: const TextStyle(
                                fontSize: 11,
                                color: NetzoneColors.textSecondary,
                              ),
                            ),
                          if (fullAddress.trim().isNotEmpty)
                            Text(
                              fullAddress.trim(),
                              style: const TextStyle(
                                fontSize: 11,
                                color: NetzoneColors.textSecondary,
                              ),
                            ),
                          if (invoice.workSiteAddress.trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(
                                'Work Site: ${invoice.workSiteAddress.trim()}',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: NetzoneColors.textSecondary,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'From:',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: NetzoneColors.navyPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            displayBusinessName,
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: NetzoneColors.navyPrimary,
                            ),
                          ),
                          if (settings.phone.trim().isNotEmpty)
                            Text(
                              settings.phone.trim(),
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                fontSize: 11,
                                color: NetzoneColors.textSecondary,
                              ),
                            ),
                          if (settings.email.trim().isNotEmpty)
                            Text(
                              settings.email.trim(),
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                fontSize: 11,
                                color: NetzoneColors.textSecondary,
                              ),
                            ),
                          if (settings.address.trim().isNotEmpty)
                            Text(
                              settings.address.trim(),
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                fontSize: 11,
                                color: NetzoneColors.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),
                Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(
                        text: 'Date: ',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: NetzoneColors.navyPrimary,
                        ),
                      ),
                      TextSpan(
                        text: formatDisplayDate(invoice.date),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: NetzoneColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // 3. 4-column table
                Table(
                  border: TableBorder.all(
                    color: const Color(0xFFCBD5E1),
                    width: 0.8,
                  ),
                  columnWidths: const {
                    0: FlexColumnWidth(4.2),
                    1: FlexColumnWidth(1.5),
                    2: FlexColumnWidth(2.1),
                    3: FlexColumnWidth(2.2),
                  },
                  children: [
                    TableRow(
                      decoration: const BoxDecoration(
                        color: NetzoneColors.navyPrimary,
                      ),
                      children: [
                        _th('Material Name', align: TextAlign.left),
                        _th('Sq. Feet'),
                        _th('Rate ($sym)'),
                        _th('Total ($sym)'),
                      ],
                    ),
                    for (final item in items)
                      TableRow(
                        children: [
                          _td(
                            '${item.description}${item.unit.isNotEmpty && item.unit != 'sq ft' ? ' (${item.unit})' : ''}',
                            align: TextAlign.left,
                          ),
                          _td(
                            item.sqFeet == item.sqFeet.roundToDouble()
                                ? item.sqFeet.toInt().toString()
                                : item.sqFeet.toString(),
                          ),
                          _td(formatCurrency(item.unitPrice, sym)),
                          _td(formatCurrency(item.lineTotal, sym), bold: true),
                        ],
                      ),
                  ],
                ),

                const SizedBox(height: 14),

                // 4. Right-aligned Navy Totals Box
                Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    width: 245,
                    color: NetzoneColors.navyPrimary,
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Column(
                            children: [
                              _totRow('Subtotal', formatCurrency(invoice.subtotal, sym)),
                              if (invoice.discount > 0) ...[
                                const SizedBox(height: 4),
                                _totRow('Discount', '- ${formatCurrency(invoice.discount, sym)}'),
                              ],
                              if (invoice.labourCharges > 0) ...[
                                const SizedBox(height: 4),
                                _totRow('Labour Charges', '+ ${formatCurrency(invoice.labourCharges, sym)}'),
                              ],
                              if (invoice.transportCharges > 0) ...[
                                const SizedBox(height: 4),
                                _totRow('Transport Charges', '+ ${formatCurrency(invoice.transportCharges, sym)}'),
                              ],
                            ],
                          ),
                        ),
                        Container(
                          width: double.infinity,
                          color: NetzoneColors.navyAccent,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Grand Total',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                formatCurrency(invoice.total, sym),
                                style: NetzoneTheme.monoNum.copyWith(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Column(
                            children: [
                              _totRow('Paid Amount', formatCurrency(invoice.paidAmount, sym)),
                              Container(
                                margin: const EdgeInsets.symmetric(vertical: 5),
                                height: 0.7,
                                color: NetzoneColors.navyAccent,
                              ),
                              _totRow(
                                'Balance Due',
                                formatCurrency(invoice.balanceDue, sym),
                                boldLabel: true,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // 5. Lower Section: Notes, Bank Info, QR, Signature
                Wrap(
                  spacing: 16,
                  runSpacing: 14,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.start,
                  children: [
                    if (noteBody.isNotEmpty || showBank)
                      SizedBox(
                        width: 260,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (noteBody.isNotEmpty) ...[
                              const Text(
                                'Note:',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: NetzoneColors.navyPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                noteBody,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: NetzoneColors.textSecondary,
                                ),
                              ),
                              const Divider(height: 16),
                            ],
                            if (showBank) ...[
                              const Text(
                                'Payment Information:',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: NetzoneColors.navyPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              _bankRow('Bank:', settings.bankName),
                              if (settings.bankBranchName.trim().isNotEmpty)
                                _bankRow('Branch:', settings.bankBranchName),
                              _bankRow('A/C Holder:', settings.bankAccountHolder),
                              _bankRow('A/C No:', settings.bankAccountNumber),
                              _bankRow('IFSC:', settings.bankIfscCode.toUpperCase()),
                              if (settings.bankUpiId.trim().isNotEmpty)
                                _bankRow('UPI ID:', settings.bankUpiId),
                            ],
                          ],
                        ),
                      ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (showQr) ...[
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFCBD5E1)),
                            ),
                            child: Column(
                              children: [
                                buildBrandImageWidget(
                                  settings.qrCodeUrl,
                                  width: 68,
                                  height: 68,
                                  fit: BoxFit.contain,
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Scan to Pay',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: NetzoneColors.navyPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        SizedBox(
                          width: 140,
                          child: Column(
                            children: [
                              Container(
                                width: 140,
                                height: 56,
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFFCBD5E1)),
                                ),
                                child: settings.signatureUrl.trim().isNotEmpty
                                    ? buildBrandImageWidget(
                                        settings.signatureUrl,
                                        fit: BoxFit.contain,
                                      )
                                    : const SizedBox.shrink(),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Authorized Signature',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: NetzoneColors.navyPrimary,
                                ),
                              ),
                              if (settings.signatoryName.trim().isNotEmpty)
                                Text(
                                  settings.signatoryName.trim(),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 9.5,
                                    color: NetzoneColors.textSecondary,
                                  ),
                                ),
                              if (settings.signatoryDesignation.trim().isNotEmpty)
                                Text(
                                  settings.signatoryDesignation.trim(),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 9,
                                    color: NetzoneColors.textSecondary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 16),
                const Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'Thank You!',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: NetzoneColors.navyPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _th(String text, {TextAlign align = TextAlign.right}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
      child: Text(
        text,
        textAlign: align,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _td(String text, {TextAlign align = TextAlign.right, bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
      child: Text(
        text,
        textAlign: align,
        style: NetzoneTheme.monoNum.copyWith(
          color: NetzoneColors.textMain,
          fontSize: 10.5,
          fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
    );
  }

  Widget _totRow(String label, String value, {bool boldLabel = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: boldLabel ? Colors.white : const Color(0xFFE2E8F0),
            fontSize: 11,
            fontWeight: boldLabel ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
        Text(
          value,
          style: NetzoneTheme.monoNum.copyWith(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _bankRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: NetzoneColors.navyPrimary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.trim(),
              style: const TextStyle(
                fontSize: 10,
                color: NetzoneColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CurvedInvoiceHeaderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    double sx(double x) => (x / 800.0) * w;
    double sy(double y) => (y / 176.0) * h;

    // 1. Main deep navy curved shape (#0B1F3A)
    final p1 = Path()
      ..moveTo(sx(0), sy(0))
      ..lineTo(sx(800), sy(0))
      ..lineTo(sx(800), sy(124))
      ..cubicTo(sx(650), sy(154), sx(500), sy(148), sx(340), sy(134))
      ..cubicTo(sx(200), sy(122), sx(90), sy(134), sx(0), sy(172))
      ..close();
    canvas.drawPath(p1, Paint()..color = NetzoneColors.navyPrimary);

    // 2. Subtle upper sweeping wave (#103561)
    final p2 = Path()
      ..moveTo(sx(0), sy(0))
      ..lineTo(sx(620), sy(0))
      ..cubicTo(sx(450), sy(52), sx(210), sy(42), sx(0), sy(88))
      ..close();
    canvas.drawPath(p2, Paint()..color = const Color(0xFF103561));

    // 3. Upper secondary ribbon (#164B85)
    final p3 = Path()
      ..moveTo(sx(0), sy(0))
      ..lineTo(sx(410), sy(0))
      ..cubicTo(sx(285), sy(32), sx(125), sy(26), sx(0), sy(60))
      ..close();
    canvas.drawPath(p3, Paint()..color = NetzoneColors.navyAccent);

    // 4. Lower-right wave accent (#164B85)
    final p4 = Path()
      ..moveTo(sx(340), sy(134))
      ..cubicTo(sx(500), sy(148), sx(650), sy(154), sx(800), sy(124))
      ..lineTo(sx(800), sy(98))
      ..cubicTo(sx(645), sy(134), sx(495), sy(136), sx(340), sy(134))
      ..close();
    canvas.drawPath(p4, Paint()..color = NetzoneColors.navyAccent);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
