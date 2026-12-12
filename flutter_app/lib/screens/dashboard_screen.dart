import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/netzone_theme.dart';
import '../utils/format.dart';
import '../widgets/common_widgets.dart';

class DashboardScreen extends StatefulWidget {
  final AppState appState;

  const DashboardScreen({super.key, required this.appState});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _monthFilter = currentMonthISO();
  String _fromDate = '';
  String _toDate = '';

  @override
  Widget build(BuildContext context) {
    final app = widget.appState;
    final sym = app.settings.currencySymbol;
    final activeInvoices = app.invoices.where(isInvoiceActive).toList();
    final voidedIds = app.invoices
        .where((inv) => !isInvoiceActive(inv))
        .map((inv) => inv.id)
        .toSet();
    final activePayments =
        app.payments.where((p) => !voidedIds.contains(p.invoiceId)).toList();

    final filteredInvoices = activeInvoices
        .where((inv) => isDateInFilter(inv.date, _monthFilter, _fromDate, _toDate))
        .toList();
    final filteredPayments = activePayments
        .where((p) => isDateInFilter(p.date, _monthFilter, _fromDate, _toDate))
        .toList();
    final filteredJobs = app.jobCostings
        .where((j) => isDateInFilter(j.date, _monthFilter, _fromDate, _toDate))
        .toList();
    final filteredExpenses = app.expenses
        .where((e) => isDateInFilter(e.date, _monthFilter, _fromDate, _toDate))
        .toList();

    final totalSales = sumMoney(filteredInvoices.map((i) => i.total));
    final totalCollected = sumMoney(filteredPayments.map((p) => p.amount));
    final totalJobCosts = sumMoney(filteredJobs.map((j) => j.totalJobCost));
    final totalOperatingExpenses =
        sumMoney(filteredExpenses.map((e) => e.amount));
    final netProfit = fromMinorUnits(
      toMinorUnits(totalSales) -
          toMinorUnits(totalJobCosts) -
          toMinorUnits(totalOperatingExpenses),
    );

    final pendingInvoices = activeInvoices
        .where((i) => i.balanceDue > 0)
        .toList()
      ..sort((a, b) => b.balanceDue.compareTo(a.balanceDue));

    final recentInvoices = activeInvoices.take(8).toList();
    final periodLabel = _fromDate.isNotEmpty || _toDate.isNotEmpty
        ? '${_fromDate.isEmpty ? '...' : formatDisplayDate(_fromDate)} – ${_toDate.isEmpty ? '...' : formatDisplayDate(_toDate)}'
        : formatMonthLabel(_monthFilter);

    final width = MediaQuery.of(context).size.width;
    final kpiCols = width >= 1150 ? 5 : (width >= 700 ? 3 : 2);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Quick Actions Strip
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            ElevatedButton.icon(
              onPressed: app.triggerNewInvoice,
              icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
              label: const Text('New Invoice'),
            ),
            OutlinedButton.icon(
              onPressed: app.triggerRecordPayment,
              icon: const Icon(Icons.payments_outlined, size: 18),
              label: const Text('Record Payment'),
            ),
            OutlinedButton.icon(
              onPressed: app.triggerAddExpense,
              icon: const Icon(Icons.receipt_outlined, size: 18),
              label: const Text('Add Expense'),
            ),
            OutlinedButton.icon(
              onPressed: () => app.navigateTo(AppTab.calculator),
              icon: const Icon(Icons.calculate_outlined, size: 18),
              label: const Text('Cost Calculator'),
            ),
          ],
        ),

        const SizedBox(height: 14),

        // Filter Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await pickMonthIsoDialog(
                      context,
                      initialMonth: _monthFilter.isEmpty || _monthFilter == 'all'
                          ? currentMonthISO()
                          : _monthFilter,
                    );
                    if (picked != null) {
                      setState(() {
                        _monthFilter = picked;
                        _fromDate = '';
                        _toDate = '';
                      });
                    }
                  },
                  icon: const Icon(Icons.calendar_month_rounded, size: 17),
                  label: Text(
                    _monthFilter == 'all' || _monthFilter.isEmpty
                        ? 'All Months'
                        : formatMonthLabel(_monthFilter),
                  ),
                ),
                OutlinedButton(
                  onPressed: () {
                    setState(() {
                      _monthFilter = 'all';
                      _fromDate = '';
                      _toDate = '';
                    });
                  },
                  child: const Text('All Time'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await pickDateIsoDialog(
                      context,
                      initialIso: _fromDate.isNotEmpty ? _fromDate : todayISO(),
                    );
                    if (picked != null) {
                      setState(() {
                        _fromDate = picked;
                        _monthFilter = 'all';
                      });
                    }
                  },
                  icon: const Icon(Icons.date_range_rounded, size: 17),
                  label: Text(
                    _fromDate.isEmpty
                        ? 'From Date'
                        : 'From: ${formatDisplayDate(_fromDate)}',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await pickDateIsoDialog(
                      context,
                      initialIso: _toDate.isNotEmpty ? _toDate : todayISO(),
                    );
                    if (picked != null) {
                      setState(() {
                        _toDate = picked;
                        _monthFilter = 'all';
                      });
                    }
                  },
                  icon: const Icon(Icons.event_rounded, size: 17),
                  label: Text(
                    _toDate.isEmpty
                        ? 'To Date'
                        : 'To: ${formatDisplayDate(_toDate)}',
                  ),
                ),
                if (_fromDate.isNotEmpty ||
                    _toDate.isNotEmpty ||
                    _monthFilter != currentMonthISO())
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _monthFilter = currentMonthISO();
                        _fromDate = '';
                        _toDate = '';
                      });
                    },
                    icon: const Icon(Icons.refresh_rounded, size: 17),
                    label: const Text('Current Month'),
                  ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // 5 KPI Cards (NO "Pending Customer" amount card)
        GridView.count(
          crossAxisCount: kpiCols,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: width < 420 ? 1.32 : 1.58,
          children: [
            KpiCard(
              label: 'Total Sales',
              value: formatCurrencyCompact(totalSales, sym),
              subtitle: periodLabel,
              icon: Icons.trending_up_rounded,
              accentColor: NetzoneColors.navyPrimary,
              onTap: () => app.navigateTo(AppTab.invoices),
            ),
            KpiCard(
              label: 'Money Collected',
              value: formatCurrencyCompact(totalCollected, sym),
              subtitle: '${filteredPayments.length} receipt(s)',
              icon: Icons.account_balance_wallet_rounded,
              accentColor: NetzoneColors.statusSuccess,
              onTap: () => app.navigateTo(AppTab.payments),
            ),
            KpiCard(
              label: 'Total Invoices',
              value: '${filteredInvoices.length}',
              subtitle: 'Active bills in period',
              icon: Icons.receipt_long_rounded,
              accentColor: NetzoneColors.navyAccent,
              onTap: () => app.navigateTo(AppTab.invoices),
            ),
            KpiCard(
              label: 'Expenses',
              value: formatCurrencyCompact(totalOperatingExpenses, sym),
              subtitle: '${filteredExpenses.length} entry(s)',
              icon: Icons.money_off_csred_rounded,
              accentColor: NetzoneColors.statusWarning,
              onTap: () => app.navigateTo(AppTab.expenses),
            ),
            KpiCard(
              label: 'Net Profit',
              value: formatCurrencyCompact(netProfit, sym),
              subtitle: 'Sales minus job & op. costs',
              icon: Icons.analytics_rounded,
              accentColor: netProfit >= 0
                  ? NetzoneColors.statusSuccess
                  : NetzoneColors.statusError,
              onTap: () => app.navigateTo(AppTab.pnl),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // 6-Month Sales vs Money Collected Chart
        _SixMonthChartCard(
          invoices: activeInvoices,
          payments: activePayments,
          symbol: sym,
        ),

        const SizedBox(height: 16),

        // Pending Payments & Recent Invoices (responsive side-by-side on wide, stacked on mobile)
        LayoutBuilder(
          builder: (ctx, constraints) {
            final sideBySide = constraints.maxWidth >= 900;
            final pendingCard = _PendingCustomerListCard(
              pendingInvoices: pendingInvoices,
              symbol: sym,
              onRecordPayment: app.triggerRecordPayment,
            );
            final recentCard = _RecentInvoicesCard(
              recentInvoices: recentInvoices,
              symbol: sym,
              onOpenInvoices: () => app.navigateTo(AppTab.invoices),
            );

            if (sideBySide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: pendingCard),
                  const SizedBox(width: 14),
                  Expanded(child: recentCard),
                ],
              );
            }
            return Column(
              children: [
                pendingCard,
                const SizedBox(height: 14),
                recentCard,
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SixMonthChartCard extends StatelessWidget {
  final List<Invoice> invoices;
  final List<Payment> payments;
  final String symbol;

  const _SixMonthChartCard({
    required this.invoices,
    required this.payments,
    required this.symbol,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final buckets = <({String ym, String label, double sales, double collected})>[];

    const shortMonths = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];

    for (var i = 5; i >= 0; i--) {
      final dt = DateTime(now.year, now.month - i, 1);
      final ym =
          '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}';
      final label = shortMonths[dt.month - 1];
      final sales = sumMoney(
        invoices.where((inv) => inv.date.startsWith(ym)).map((inv) => inv.total),
      );
      final collected = sumMoney(
        payments.where((p) => p.date.startsWith(ym)).map((p) => p.amount),
      );
      buckets.add((ym: ym, label: label, sales: sales, collected: collected));
    }

    var maxVal = 1.0;
    for (final b in buckets) {
      maxVal = math.max(maxVal, math.max(b.sales, b.collected));
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 16,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  '6-Month Sales vs Money Collected',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: NetzoneColors.navyPrimary,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _LegendDot(
                      color: NetzoneColors.navyPrimary,
                      label: 'Invoiced Sales',
                    ),
                    const SizedBox(width: 12),
                    _LegendDot(
                      color: NetzoneColors.chartBlue,
                      label: 'Collected',
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 175,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final b in buckets)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  _BarStick(
                                    fraction: (b.sales / maxVal).clamp(0.0, 1.0),
                                    color: NetzoneColors.navyPrimary,
                                    tooltip:
                                        '${b.label} Sales: ${formatCurrencyCompact(b.sales, symbol)}',
                                  ),
                                  const SizedBox(width: 4),
                                  _BarStick(
                                    fraction:
                                        (b.collected / maxVal).clamp(0.0, 1.0),
                                    color: NetzoneColors.chartBlue,
                                    tooltip:
                                        '${b.label} Collected: ${formatCurrencyCompact(b.collected, symbol)}',
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              b.label,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: NetzoneColors.textSecondary,
                              ),
                            ),
                            Text(
                              b.sales > 0
                                  ? formatCurrencyCompact(b.sales, symbol)
                                  : '—',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: NetzoneTheme.monoNum.copyWith(
                                fontSize: 9.5,
                                color: NetzoneColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            color: NetzoneColors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _BarStick extends StatelessWidget {
  final double fraction;
  final Color color;
  final String tooltip;

  const _BarStick({
    required this.fraction,
    required this.color,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: LayoutBuilder(
        builder: (_, constraints) {
          final maxH = math.max(12.0, constraints.maxHeight);
          final h = fraction <= 0 ? 4.0 : math.max(6.0, maxH * fraction);
          return Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: 14,
              height: h,
              decoration: BoxDecoration(
                color: fraction <= 0 ? NetzoneColors.borderSubtle : color,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(4),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PendingCustomerListCard extends StatelessWidget {
  final List<Invoice> pendingInvoices;
  final String symbol;
  final VoidCallback onRecordPayment;

  const _PendingCustomerListCard({
    required this.pendingInvoices,
    required this.symbol,
    required this.onRecordPayment,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Pending Customer Payments',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: NetzoneColors.navyPrimary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onRecordPayment,
                  child: const Text('Collect'),
                ),
              ],
            ),
            const Divider(height: 16),
            if (pendingInvoices.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(
                    'All active invoices are fully settled.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: NetzoneColors.textSecondary,
                    ),
                  ),
                ),
              )
            else
              for (final inv in pendingInvoices.take(6))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              inv.customerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: NetzoneColors.textMain,
                              ),
                            ),
                            Text(
                              '${inv.invoiceNumber} • ${formatDisplayDate(inv.date)}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: NetzoneColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatCurrency(inv.balanceDue, symbol),
                            style: NetzoneTheme.monoNum.copyWith(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: NetzoneColors.statusError,
                            ),
                          ),
                          PaymentStatusBadge(status: inv.paymentStatus),
                        ],
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _RecentInvoicesCard extends StatelessWidget {
  final List<Invoice> recentInvoices;
  final String symbol;
  final VoidCallback onOpenInvoices;

  const _RecentInvoicesCard({
    required this.recentInvoices,
    required this.symbol,
    required this.onOpenInvoices,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Recent Invoices',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: NetzoneColors.navyPrimary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onOpenInvoices,
                  child: const Text('View All'),
                ),
              ],
            ),
            const Divider(height: 16),
            if (recentInvoices.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(
                    'No invoices recorded yet.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: NetzoneColors.textSecondary,
                    ),
                  ),
                ),
              )
            else
              for (final inv in recentInvoices)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              inv.invoiceNumber,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: NetzoneColors.navyPrimary,
                              ),
                            ),
                            Text(
                              '${inv.customerName} • ${formatDisplayDate(inv.date)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: NetzoneColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatCurrency(inv.total, symbol),
                            style: NetzoneTheme.monoNum.copyWith(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: NetzoneColors.textMain,
                            ),
                          ),
                          PaymentStatusBadge(status: inv.paymentStatus),
                        ],
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
