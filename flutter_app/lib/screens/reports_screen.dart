import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../theme/netzone_theme.dart';
import '../utils/format.dart';
import '../utils/pdf_generator.dart';
import '../widgets/common_widgets.dart';

class ReportsScreen extends StatefulWidget {
  final AppState appState;

  const ReportsScreen({super.key, required this.appState});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String _selectedMonth = currentMonthISO();
  bool _exportingPdf = false;

  Future<void> _downloadPdf() async {
    final app = widget.appState;
    final summary = computeMonthlyPnL(
      _selectedMonth,
      app.invoices,
      app.payments,
      app.jobCostings,
      app.expenses,
    );

    setState(() => _exportingPdf = true);
    try {
      await shareMonthlyReportPdf(
        month: _selectedMonth,
        summary: summary,
        invoices: app.invoices,
        payments: app.payments,
        jobCostings: app.jobCostings,
        expenses: app.expenses,
        settings: app.settings,
      );
    } catch (e) {
      app.notify(
        'Could not export report PDF: ${e.toString().replaceFirst('Exception: ', '')}',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.appState;
    final sym = app.settings.currencySymbol;
    final summary = computeMonthlyPnL(
      _selectedMonth,
      app.invoices,
      app.payments,
      app.jobCostings,
      app.expenses,
    );

    final monthInvoices = app.invoices
        .where((i) => isInvoiceActive(i) && i.date.startsWith(_selectedMonth))
        .toList();
    final monthJobs =
        app.jobCostings.where((j) => j.date.startsWith(_selectedMonth)).toList();
    final monthExpenses =
        app.expenses.where((e) => e.date.startsWith(_selectedMonth)).toList();

    final width = MediaQuery.of(context).size.width;
    final cols = width >= 980 ? 3 : (width >= 560 ? 2 : 1);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await pickMonthIsoDialog(
                  context,
                  initialMonth: _selectedMonth,
                );
                if (picked != null) setState(() => _selectedMonth = picked);
              },
              icon: const Icon(Icons.calendar_month_rounded, size: 18),
              label: Text(formatMonthLabel(_selectedMonth)),
            ),
            ElevatedButton.icon(
              onPressed: _exportingPdf ? null : _downloadPdf,
              icon: _exportingPdf
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.picture_as_pdf_rounded, size: 18),
              label: Text(_exportingPdf
                  ? 'Generating PDF...'
                  : 'Download / Share Monthly Report PDF'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: cols,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: cols == 1 ? 2.8 : 1.9,
          children: [
            KpiCard(
              label: 'Invoiced Sales',
              value: formatCurrencyCompact(summary.invoicedSales, sym),
              subtitle: '${summary.invoicedCount} invoice(s)',
              icon: Icons.receipt_long_rounded,
            ),
            KpiCard(
              label: 'Cash Collected',
              value: formatCurrencyCompact(summary.cashCollected, sym),
              subtitle: '${summary.paymentCount} receipt(s)',
              icon: Icons.payments_rounded,
              accentColor: NetzoneColors.statusSuccess,
            ),
            KpiCard(
              label: 'Pending Month Balances',
              value: formatCurrencyCompact(summary.monthPendingReceivables, sym),
              subtitle:
                  'All-time: ${formatCurrencyCompact(summary.totalOutstandingReceivables, sym)}',
              icon: Icons.pending_actions_rounded,
              accentColor: NetzoneColors.statusWarning,
            ),
            KpiCard(
              label: 'Direct Job Costs',
              value: formatCurrencyCompact(summary.totalDirectJobCosts, sym),
              subtitle: '${monthJobs.length} job costing(s)',
              icon: Icons.calculate_rounded,
            ),
            KpiCard(
              label: 'Operating Expenses',
              value: formatCurrencyCompact(summary.totalOperatingExpenses, sym),
              subtitle: '${monthExpenses.length} expense(s)',
              icon: Icons.account_balance_wallet_rounded,
            ),
            KpiCard(
              label: 'Net Profit',
              value: formatCurrencyCompact(summary.netProfitAccrual, sym),
              subtitle:
                  'Margin: ${summary.netProfitMarginPct.toStringAsFixed(1)}%',
              icon: Icons.analytics_rounded,
              accentColor: summary.netProfitAccrual >= 0
                  ? NetzoneColors.statusSuccess
                  : NetzoneColors.statusError,
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Job-Wise Profitability
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Job-Wise Profitability (${monthJobs.length})',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: NetzoneColors.navyPrimary,
                  ),
                ),
                const Divider(height: 16),
                if (monthJobs.isEmpty)
                  const Text(
                    'No job costings recorded for this month.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: NetzoneColors.textSecondary,
                    ),
                  )
                else
                  for (final j in monthJobs)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        j.jobTitle,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        '${formatDisplayDate(j.date)} • ${j.customerName.isEmpty ? 'No customer' : j.customerName} • Cost: ${formatCurrency(j.totalJobCost, sym)}',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      trailing: Text(
                        formatCurrency(j.estimatedProfit, sym),
                        style: NetzoneTheme.monoNum.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: j.estimatedProfit >= 0
                              ? NetzoneColors.statusSuccess
                              : NetzoneColors.statusError,
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // Monthly Invoices Issued
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Invoices Issued (${monthInvoices.length})',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: NetzoneColors.navyPrimary,
                  ),
                ),
                const Divider(height: 16),
                if (monthInvoices.isEmpty)
                  const Text(
                    'No active invoices issued for this month.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: NetzoneColors.textSecondary,
                    ),
                  )
                else
                  for (final inv in monthInvoices)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${inv.invoiceNumber} • ${inv.customerName}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        '${formatDisplayDate(inv.date)} • Paid: ${formatCurrency(inv.paidAmount, sym)} • Due: ${formatCurrency(inv.balanceDue, sym)}',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatCurrency(inv.total, sym),
                            style: NetzoneTheme.monoNum.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          PaymentStatusBadge(status: inv.paymentStatus),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // Operating Expenses
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Operating Expenses (${monthExpenses.length})',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: NetzoneColors.navyPrimary,
                  ),
                ),
                const Divider(height: 16),
                if (monthExpenses.isEmpty)
                  const Text(
                    'No operating expenses recorded for this month.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: NetzoneColors.textSecondary,
                    ),
                  )
                else
                  for (final exp in monthExpenses)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${exp.category} — ${exp.description}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        '${formatDisplayDate(exp.date)} • ${exp.paymentMode}',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      trailing: Text(
                        formatCurrency(exp.amount, sym),
                        style: NetzoneTheme.monoNum.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
