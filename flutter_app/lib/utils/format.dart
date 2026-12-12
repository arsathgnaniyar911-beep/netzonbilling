import 'dart:math' as math;
import 'package:intl/intl.dart';
import '../models/models.dart';

class BlueprintLimits {
  static final RegExp idPattern = RegExp(r'^[a-zA-Z0-9_-]+$');
  static final RegExp datePattern = RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$');
  static final RegExp monthPattern = RegExp(r'^[0-9]{4}-[0-9]{2}$');
  static final RegExp pincodePattern = RegExp(r'^[0-9]{6}$');

  static const int maxItems = 30;
  static const int maxName = 120;
  static const int maxPhone = 20;
  static const int maxAddress = 300;
  static const int maxNotes = 500;
  static const int maxTitle = 160;
  static const int maxDescription = 250;
  static const int maxInvoiceNumber = 40;
  static const int maxPrefix = 15;
  static const int maxReference = 120;
}

String todayISO() {
  final now = DateTime.now();
  final y = now.year.toString().padLeft(4, '0');
  final m = now.month.toString().padLeft(2, '0');
  final d = now.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

String currentMonthISO() => todayISO().substring(0, 7);

final NumberFormat _indianNumberFormat = NumberFormat('#,##,##0.00', 'en_IN');
final NumberFormat _indianCompactFormat = NumberFormat('#,##,##0', 'en_IN');

String formatCurrency(double amount, [String symbol = '₹']) {
  final safe = amount.isFinite ? amount : 0.0;
  final absFormatted = _indianNumberFormat.format(safe.abs());
  return '${safe < 0 ? '-' : ''}$symbol$absFormatted';
}

String formatCurrencyCompact(double amount, [String symbol = '₹']) {
  final safe = amount.isFinite ? amount : 0.0;
  final absFormatted = _indianCompactFormat.format(safe.abs().round());
  return '${safe < 0 ? '-' : ''}$symbol$absFormatted';
}

String formatPdfMoney(double amount, [String code = 'Rs.']) {
  final safe = amount.isFinite ? amount : 0.0;
  final absFormatted = _indianNumberFormat.format(safe.abs());
  return '${safe < 0 ? '-' : ''}$code $absFormatted';
}

String formatInvoicePdfMoney(double amount, String symbol) {
  final safe = amount.isFinite ? amount : 0.0;
  final absFormatted = _indianNumberFormat.format(safe.abs());
  final prefix = symbol == 'Rs.' ? 'Rs. ' : symbol;
  return '${safe < 0 ? '-' : ''}$prefix$absFormatted';
}

const List<String> _shortMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const List<String> _fullMonths = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String formatDisplayDate(String dateStr) {
  if (dateStr.isEmpty || !BlueprintLimits.datePattern.hasMatch(dateStr)) {
    return dateStr.isEmpty ? '-' : dateStr;
  }
  final parts = dateStr.split('-');
  final y = int.parse(parts[0]);
  final m = int.parse(parts[1]);
  final d = int.parse(parts[2]);
  if (m < 1 || m > 12) return dateStr;
  return '${d.toString().padLeft(2, '0')} ${_shortMonths[m - 1]} $y';
}

String formatMonthLabel(String monthStr) {
  if (monthStr.isEmpty || !BlueprintLimits.monthPattern.hasMatch(monthStr)) {
    return monthStr.isEmpty ? 'All Months' : monthStr;
  }
  final parts = monthStr.split('-');
  final y = parts[0];
  final m = int.parse(parts[1]);
  if (m < 1 || m > 12) return monthStr;
  return '${_fullMonths[m - 1]} $y';
}

bool isDateInFilter(
  String dateStr,
  String monthFilter,
  String fromDate,
  String toDate,
) {
  if (dateStr.isEmpty) return false;
  if (monthFilter.isNotEmpty &&
      monthFilter != 'all' &&
      !dateStr.startsWith(monthFilter)) {
    return false;
  }
  if (fromDate.isNotEmpty && dateStr.compareTo(fromDate) < 0) return false;
  if (toDate.isNotEmpty && dateStr.compareTo(toDate) > 0) return false;
  return true;
}

int toMinorUnits(double n) {
  if (!n.isFinite || n == 0) return 0;
  final sign = n < 0 ? -1 : 1;
  return sign * ((n.abs() + 1e-9) * 100).round();
}

double fromMinorUnits(int minor) {
  if (minor == 0) return 0.0;
  return minor / 100.0;
}

double round2(double n) => fromMinorUnits(toMinorUnits(n));

double sumMoney(Iterable<double> values) {
  var totalMinor = 0;
  for (final v in values) {
    totalMinor += toMinorUnits(v);
  }
  return fromMinorUnits(totalMinor);
}

String sanitizeText(String? value, int maxLen) {
  final trimmed = (value ?? '').trim();
  if (trimmed.length <= maxLen) return trimmed;
  return trimmed.substring(0, maxLen);
}

bool isInvoiceActive(Invoice inv) => inv.status != 'voided';

String sanitizeDecimalInput(String raw) {
  final cleaned = raw.replaceAll(RegExp(r'[^0-9.]'), '');
  final parts = cleaned.split('.');
  if (parts.length <= 1) return cleaned;
  return '${parts.first}.${parts.sublist(1).join('')}';
}

double parseNonNegative(String raw) {
  final parsed = double.tryParse(raw.trim());
  if (parsed == null || !parsed.isFinite || parsed < 0) return 0.0;
  return round2(parsed);
}

class InvoiceCalculationResult {
  final List<InvoiceItem> items;
  final double subtotal;
  final double discount;
  final double labourCharges;
  final double transportCharges;
  final double total;
  final double paidAmount;
  final double balanceDue;
  final String paymentStatus;

  const InvoiceCalculationResult({
    required this.items,
    required this.subtotal,
    required this.discount,
    required this.labourCharges,
    required this.transportCharges,
    required this.total,
    required this.paidAmount,
    required this.balanceDue,
    required this.paymentStatus,
  });
}

InvoiceCalculationResult calculateInvoiceTotals(
  List<InvoiceItem> items,
  double discountInput,
  double paidAmountInput, [
  double labourChargesInput = 0,
  double transportChargesInput = 0,
]) {
  var subtotalMinor = 0;
  final cleanItems = <InvoiceItem>[];

  for (var idx = 0; idx < items.length; idx++) {
    final item = items[idx];
    final sqFeet = math.max(0.01, round2(item.sqFeet.isFinite ? item.sqFeet : 0));
    final unitPriceMinor =
        math.max(0, toMinorUnits(item.unitPrice.isFinite ? item.unitPrice : 0));
    final unitPrice = fromMinorUnits(unitPriceMinor);
    final lineTotalMinor = ((toMinorUnits(sqFeet) * unitPriceMinor) / 100).round();
    subtotalMinor += lineTotalMinor;
    final cleanDesc = sanitizeText(item.description, 200);
    final cleanUnit = sanitizeText(item.unit.isEmpty ? 'sq ft' : item.unit, 20);
    cleanItems.add(
      InvoiceItem(
        id: item.id,
        order: idx,
        description: cleanDesc.isEmpty ? 'Material' : cleanDesc,
        sqFeet: sqFeet,
        unit: cleanUnit.isEmpty ? 'sq ft' : cleanUnit,
        unitPrice: unitPrice,
        lineTotal: fromMinorUnits(lineTotalMinor),
      ),
    );
  }

  final subtotal = fromMinorUnits(subtotalMinor);
  final discountMinor = math.min(subtotalMinor, math.max(0, toMinorUnits(discountInput)));
  final labourMinor = math.max(0, toMinorUnits(labourChargesInput));
  final transportMinor = math.max(0, toMinorUnits(transportChargesInput));
  final totalMinor =
      math.max(0, subtotalMinor - discountMinor + labourMinor + transportMinor);
  final paidMinor = math.max(0, toMinorUnits(paidAmountInput));
  final balanceMinor = math.max(0, totalMinor - paidMinor);

  String paymentStatus = 'unpaid';
  if (totalMinor == 0 || balanceMinor == 0) {
    paymentStatus = 'paid';
  } else if (paidMinor > 0) {
    paymentStatus = 'partial';
  }

  return InvoiceCalculationResult(
    items: cleanItems,
    subtotal: subtotal,
    discount: fromMinorUnits(discountMinor),
    labourCharges: fromMinorUnits(labourMinor),
    transportCharges: fromMinorUnits(transportMinor),
    total: fromMinorUnits(totalMinor),
    paidAmount: fromMinorUnits(paidMinor),
    balanceDue: fromMinorUnits(balanceMinor),
    paymentStatus: paymentStatus,
  );
}

class JobCostingCalculationResult {
  final List<MaterialLine> materials;
  final double totalMaterialCost;
  final double labourCost;
  final double transportCost;
  final double installationCost;
  final double otherJobCost;
  final double totalJobCost;
  final double estimatedSellingPrice;
  final double estimatedProfit;

  const JobCostingCalculationResult({
    required this.materials,
    required this.totalMaterialCost,
    required this.labourCost,
    required this.transportCost,
    required this.installationCost,
    required this.otherJobCost,
    required this.totalJobCost,
    required this.estimatedSellingPrice,
    required this.estimatedProfit,
  });
}

JobCostingCalculationResult calculateJobCostingTotals(
  List<MaterialLine> materials,
  double labourCost,
  double transportCost,
  double installationCost,
  double otherJobCost,
  double estimatedSellingPrice,
) {
  var totalMaterialMinor = 0;
  final cleanMaterials = materials.take(BlueprintLimits.maxItems).map((m) {
    final qty = math.max(0.01, round2(m.quantity.isFinite ? m.quantity : 0));
    final unitCostMinor =
        math.max(0, toMinorUnits(m.unitCost.isFinite ? m.unitCost : 0));
    final totalCostMinor = ((toMinorUnits(qty) * unitCostMinor) / 100).round();
    totalMaterialMinor += totalCostMinor;
    final cleanName = sanitizeText(m.name, 120);
    final cleanUnit = sanitizeText(m.unit, 20);
    return MaterialLine(
      category: m.category,
      name: cleanName.isEmpty ? 'Material' : cleanName,
      quantity: qty,
      unit: cleanUnit.isEmpty ? 'nos' : cleanUnit,
      unitCost: fromMinorUnits(unitCostMinor),
      totalCost: fromMinorUnits(totalCostMinor),
    );
  }).toList();

  final labourMinor = math.max(0, toMinorUnits(labourCost));
  final transportMinor = math.max(0, toMinorUnits(transportCost));
  final installationMinor = math.max(0, toMinorUnits(installationCost));
  final otherMinor = math.max(0, toMinorUnits(otherJobCost));
  final totalJobMinor = totalMaterialMinor +
      labourMinor +
      transportMinor +
      installationMinor +
      otherMinor;
  final sellingMinor = math.max(0, toMinorUnits(estimatedSellingPrice));
  final estimatedProfitMinor = sellingMinor - totalJobMinor;

  return JobCostingCalculationResult(
    materials: cleanMaterials,
    totalMaterialCost: fromMinorUnits(totalMaterialMinor),
    labourCost: fromMinorUnits(labourMinor),
    transportCost: fromMinorUnits(transportMinor),
    installationCost: fromMinorUnits(installationMinor),
    otherJobCost: fromMinorUnits(otherMinor),
    totalJobCost: fromMinorUnits(totalJobMinor),
    estimatedSellingPrice: fromMinorUnits(sellingMinor),
    estimatedProfit: fromMinorUnits(estimatedProfitMinor),
  );
}

MonthlyPnLSummary computeMonthlyPnL(
  String month,
  List<Invoice> invoices,
  List<Payment> payments,
  List<JobCosting> jobCostings,
  List<Expense> expenses,
) {
  final activeInvoices = invoices.where(isInvoiceActive).toList();
  final voidedInvoiceIds = invoices
      .where((inv) => !isInvoiceActive(inv))
      .map((inv) => inv.id)
      .toSet();
  final activePayments =
      payments.where((p) => !voidedInvoiceIds.contains(p.invoiceId)).toList();

  final monthInvoices =
      activeInvoices.where((inv) => inv.date.startsWith(month)).toList();
  final monthPayments =
      activePayments.where((p) => p.date.startsWith(month)).toList();
  final monthJobs =
      jobCostings.where((j) => j.date.startsWith(month)).toList();
  final monthExpenses =
      expenses.where((e) => e.date.startsWith(month)).toList();

  final invoicedSales = sumMoney(monthInvoices.map((inv) => inv.total));
  final totalDiscounts = sumMoney(monthInvoices.map((inv) => inv.discount));
  final monthPendingReceivables =
      sumMoney(monthInvoices.map((inv) => inv.balanceDue));
  final totalOutstandingReceivables =
      sumMoney(activeInvoices.map((inv) => inv.balanceDue));

  final cashCollected = sumMoney(monthPayments.map((p) => p.amount));
  final advanceCollected = sumMoney(
      monthPayments.where((p) => p.isAdvance).map((p) => p.amount));
  final balanceCollected = sumMoney(
      monthPayments.where((p) => !p.isAdvance).map((p) => p.amount));

  final materialCosts = sumMoney(monthJobs.map((j) => j.totalMaterialCost));
  final labourCosts = sumMoney(monthJobs.map((j) => j.labourCost));
  final jobTransportCosts = sumMoney(monthJobs.map((j) => j.transportCost));
  final installationCosts = sumMoney(monthJobs.map((j) => j.installationCost));
  final otherJobCosts = sumMoney(monthJobs.map((j) => j.otherJobCost));
  final totalDirectJobCosts = sumMoney([
    materialCosts,
    labourCosts,
    jobTransportCosts,
    installationCosts,
    otherJobCosts,
  ]);

  final opByCatMinor = <String, int>{
    for (final cat in expenseCategories) cat: 0,
  };
  for (final exp in monthExpenses) {
    opByCatMinor[exp.category] =
        (opByCatMinor[exp.category] ?? 0) + toMinorUnits(exp.amount);
  }
  final operatingExpensesByCategory = <String, double>{
    for (final cat in expenseCategories)
      cat: fromMinorUnits(opByCatMinor[cat] ?? 0),
  };

  final totalOperatingExpenses = sumMoney(monthExpenses.map((e) => e.amount));
  final grossProfit = fromMinorUnits(
      toMinorUnits(invoicedSales) - toMinorUnits(totalDirectJobCosts));
  final totalAllCosts =
      sumMoney([totalDirectJobCosts, totalOperatingExpenses]);
  final netProfitAccrual =
      fromMinorUnits(toMinorUnits(invoicedSales) - toMinorUnits(totalAllCosts));
  final netProfitMarginPct =
      invoicedSales > 0 ? round2((netProfitAccrual / invoicedSales) * 100) : 0.0;
  final netCashFlow =
      fromMinorUnits(toMinorUnits(cashCollected) - toMinorUnits(totalAllCosts));

  return MonthlyPnLSummary(
    month: month,
    invoicedSales: invoicedSales,
    invoicedCount: monthInvoices.length,
    totalDiscounts: totalDiscounts,
    cashCollected: cashCollected,
    advanceCollected: advanceCollected,
    balanceCollected: balanceCollected,
    paymentCount: monthPayments.length,
    monthPendingReceivables: monthPendingReceivables,
    totalOutstandingReceivables: totalOutstandingReceivables,
    materialCosts: materialCosts,
    labourCosts: labourCosts,
    jobTransportCosts: jobTransportCosts,
    installationCosts: installationCosts,
    otherJobCosts: otherJobCosts,
    totalDirectJobCosts: totalDirectJobCosts,
    grossProfit: grossProfit,
    operatingExpensesByCategory: operatingExpensesByCategory,
    totalOperatingExpenses: totalOperatingExpenses,
    totalAllCosts: totalAllCosts,
    netProfitAccrual: netProfitAccrual,
    netProfitMarginPct: netProfitMarginPct,
    netCashFlow: netCashFlow,
  );
}

String generateInvoiceNumber(String prefix, int seq, [String? dateStr]) {
  var cleanPrefix = prefix.replaceAll(RegExp(r'[^a-zA-Z0-9-]'), '').toUpperCase();
  if (cleanPrefix.isEmpty) cleanPrefix = 'NZ';
  final year = dateStr != null && RegExp(r'^[0-9]{4}').hasMatch(dateStr)
      ? dateStr.substring(0, 4)
      : DateTime.now().year.toString();
  return '$cleanPrefix-INV-$year-${seq.toString().padLeft(3, '0')}';
}

String normalizeDisplayBusinessName(String? rawName) {
  final trimmed = (rawName ?? '').trim();
  if (trimmed.isEmpty || trimmed == 'Netzone Mesh & Interiors') {
    return 'Netzone';
  }
  return trimmed;
}
