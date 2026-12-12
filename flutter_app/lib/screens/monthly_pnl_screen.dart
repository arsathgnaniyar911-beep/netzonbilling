import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/netzone_theme.dart';
import '../utils/format.dart';
import '../widgets/common_widgets.dart';

class MonthlyPnLScreen extends StatefulWidget {
  final AppState appState;

  const MonthlyPnLScreen({super.key, required this.appState});

  @override
  State<MonthlyPnLScreen> createState() => _MonthlyPnLScreenState();
}

class _MonthlyPnLScreenState extends State<MonthlyPnLScreen> {
  String _selectedMonth = currentMonthISO();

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

    final width = MediaQuery.of(context).size.width;
    final kpiCols = width >= 960 ? 4 : (width >= 520 ? 2 : 1);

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
              onPressed: () => app.navigateTo(AppTab.reports),
              icon: const Icon(Icons.summarize_rounded, size: 18),
              label: const Text('Month-End PDF Report'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: kpiCols,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: kpiCols == 1 ? 2.8 : 1.75,
          children: [
            KpiCard(
              label: 'Invoiced Sales',
              value: formatCurrencyCompact(summary.invoicedSales, sym),
              subtitle: '${summary.invoicedCount} active invoice(s)',
              icon: Icons.receipt_long_rounded,
              accentColor: NetzoneColors.navyPrimary,
            ),
            KpiCard(
              label: 'Cash Collected',
              value: formatCurrencyCompact(summary.cashCollected, sym),
              subtitle: '${summary.paymentCount} receipt(s)',
              icon: Icons.payments_rounded,
              accentColor: NetzoneColors.statusSuccess,
            ),
            KpiCard(
              label: 'Total Costs',
              value: formatCurrencyCompact(summary.totalAllCosts, sym),
              subtitle: 'Job costs + operating expenses',
              icon: Icons.account_balance_wallet_rounded,
              accentColor: NetzoneColors.statusWarning,
            ),
            KpiCard(
              label: 'Net Profit (Accrual)',
              value: formatCurrencyCompact(summary.netProfitAccrual, sym),
              subtitle:
                  'Margin: ${summary.netProfitMarginPct.toStringAsFixed(1)}%',
              icon: Icons.trending_up_rounded,
              accentColor: summary.netProfitAccrual >= 0
                  ? NetzoneColors.statusSuccess
                  : NetzoneColors.statusError,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Profit & Loss Statement — ${formatMonthLabel(_selectedMonth)}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: NetzoneColors.navyPrimary,
                  ),
                ),
                const Divider(height: 20),

                _sectionHeader('A. Sales & Revenue'),
                _ledgerRow(
                  'Invoiced Sales (${summary.invoicedCount} active invoices)',
                  formatCurrency(summary.invoicedSales, sym),
                  bold: true,
                ),
                _ledgerRow(
                  'Total Invoice Discounts Given',
                  formatCurrency(summary.totalDiscounts, sym),
                ),
                _ledgerRow(
                  'Pending Receivables (This Month Invoices)',
                  formatCurrency(summary.monthPendingReceivables, sym),
                ),
                _ledgerRow(
                  'All-Time Total Pending Receivables',
                  formatCurrency(summary.totalOutstandingReceivables, sym),
                ),

                const SizedBox(height: 14),
                _sectionHeader('B. Actual Cash Receipts'),
                _ledgerRow(
                  'Advance Payments Received',
                  formatCurrency(summary.advanceCollected, sym),
                ),
                _ledgerRow(
                  'Balance Payments Received',
                  formatCurrency(summary.balanceCollected, sym),
                ),
                _ledgerRow(
                  'Total Cash Collected (${summary.paymentCount} receipts)',
                  formatCurrency(summary.cashCollected, sym),
                  bold: true,
                  valueColor: NetzoneColors.statusSuccess,
                ),

                const SizedBox(height: 14),
                _sectionHeader('C. Direct Job Costs'),
                _ledgerRow(
                  'Materials (Mesh, Frames, Accessories)',
                  formatCurrency(summary.materialCosts, sym),
                ),
                _ledgerRow(
                  'Job Labour Costs',
                  formatCurrency(summary.labourCosts, sym),
                ),
                _ledgerRow(
                  'Job Transport Costs',
                  formatCurrency(summary.jobTransportCosts, sym),
                ),
                _ledgerRow(
                  'Installation Costs',
                  formatCurrency(summary.installationCosts, sym),
                ),
                _ledgerRow(
                  'Other Direct Job Costs',
                  formatCurrency(summary.otherJobCosts, sym),
                ),
                _ledgerRow(
                  'Total Direct Job Costs',
                  formatCurrency(summary.totalDirectJobCosts, sym),
                  bold: true,
                ),
                _ledgerRow(
                  'Gross Profit (Invoiced Sales - Direct Job Costs)',
                  formatCurrency(summary.grossProfit, sym),
                  bold: true,
                  valueColor: summary.grossProfit >= 0
                      ? NetzoneColors.navyPrimary
                      : NetzoneColors.statusError,
                ),

                const SizedBox(height: 14),
                _sectionHeader('D. Operating Expenses'),
                for (final cat in expenseCategories)
                  _ledgerRow(
                    cat,
                    formatCurrency(
                      summary.operatingExpensesByCategory[cat] ?? 0,
                      sym,
                    ),
                  ),
                _ledgerRow(
                  'Total Operating Expenses',
                  formatCurrency(summary.totalOperatingExpenses, sym),
                  bold: true,
                ),

                const SizedBox(height: 14),
                _sectionHeader('E. Net Profit & Cash Flow Summary'),
                _ledgerRow(
                  'Total Combined Costs (C + D)',
                  formatCurrency(summary.totalAllCosts, sym),
                  bold: true,
                ),
                _ledgerRow(
                  'Net Profit (Invoiced Accrual Basis)',
                  '${formatCurrency(summary.netProfitAccrual, sym)} (${summary.netProfitMarginPct.toStringAsFixed(1)}%)',
                  bold: true,
                  valueColor: summary.netProfitAccrual >= 0
                      ? NetzoneColors.statusSuccess
                      : NetzoneColors.statusError,
                ),
                _ledgerRow(
                  'Net Cash Flow (Cash Collected - All Costs)',
                  formatCurrency(summary.netCashFlow, sym),
                  bold: true,
                  valueColor: summary.netCashFlow >= 0
                      ? NetzoneColors.statusSuccess
                      : NetzoneColors.statusError,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          color: NetzoneColors.blueLight,
          child: const Padding(
            padding: EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Accounting Safeguards (Zero Double-Counting)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: NetzoneColors.navyPrimary,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  '• Voided invoices and their linked receipts are excluded automatically.\n'
                  '• Advance payments count once in Paid Amount and Cash Collected — never duplicated.\n'
                  '• Job Cost Calculator lines track direct job costs separately from shop Operating Expenses.',
                  style: TextStyle(
                    fontSize: 12,
                    color: NetzoneColors.textMain,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _sectionHeader(String title) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: NetzoneColors.bgLight,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: NetzoneColors.navyPrimary,
        ),
      ),
    );
  }

  Widget _ledgerRow(
    String label,
    String value, {
    bool bold = false,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                color: NetzoneColors.textMain,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            value,
            style: NetzoneTheme.monoNum.copyWith(
              fontSize: 13,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              color: valueColor ?? NetzoneColors.textMain,
            ),
          ),
        ],
      ),
    );
  }
}
