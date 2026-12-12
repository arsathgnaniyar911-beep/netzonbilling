import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/netzone_theme.dart';
import '../utils/format.dart';
import '../widgets/common_widgets.dart';
import '../widgets/confirm_dialog.dart';

class PaymentsScreen extends StatefulWidget {
  final AppState appState;

  const PaymentsScreen({super.key, required this.appState});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _monthFilter = 'all';
  bool _showPendingTab = true;
  int _lastSignalSeen = 0;

  @override
  void initState() {
    super.initState();
    _lastSignalSeen = widget.appState.recordPaymentSignal;
    if (_lastSignalSeen > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openRecordPaymentModal();
      });
    }
  }

  @override
  void didUpdateWidget(covariant PaymentsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.appState.recordPaymentSignal != _lastSignalSeen) {
      _lastSignalSeen = widget.appState.recordPaymentSignal;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openRecordPaymentModal();
      });
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openRecordPaymentModal({Invoice? preselected}) async {
    final app = widget.appState;
    final openInvoices = app.invoices
        .where((i) => isInvoiceActive(i) && i.balanceDue > 0)
        .toList();

    if (openInvoices.isEmpty) {
      app.notify('All active invoices are already paid in full.');
      return;
    }

    Invoice selectedInvoice = preselected ?? openInvoices.first;
    final amountCtrl = TextEditingController(
      text: selectedInvoice.balanceDue.toStringAsFixed(2),
    );
    var date = todayISO();
    var method = paymentMethods.first;
    final refCtrl = TextEditingController();
    String? errorMsg;
    var saving = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: !saving,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Text(
            'Record Customer Payment',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: NetzoneColors.navyPrimary,
            ),
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (errorMsg != null) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        errorMsg!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: NetzoneColors.statusError,
                        ),
                      ),
                    ),
                  ],
                  DropdownButtonFormField<String>(
                    initialValue: selectedInvoice.id,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Select Invoice *'),
                    items: openInvoices
                        .map(
                          (inv) => DropdownMenuItem(
                            value: inv.id,
                            child: Text(
                              '${inv.invoiceNumber} • ${inv.customerName} (Due: ${formatCurrency(inv.balanceDue, app.settings.currencySymbol)})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (id) {
                      final next = openInvoices.firstWhere(
                        (e) => e.id == id,
                        orElse: () => selectedInvoice,
                      );
                      setModalState(() {
                        selectedInvoice = next;
                        amountCtrl.text = next.balanceDue.toStringAsFixed(2);
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: NetzoneColors.bgLight,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Remaining Balance:',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          formatCurrency(
                            selectedInvoice.balanceDue,
                            app.settings.currencySymbol,
                          ),
                          style: NetzoneTheme.monoNum.copyWith(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: NetzoneColors.statusError,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: amountCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Payment Amount (${app.settings.currencySymbol}) *',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final picked = await pickDateIsoDialog(
                              ctx,
                              initialIso: date,
                            );
                            if (picked != null) {
                              setModalState(() => date = picked);
                            }
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Payment Date',
                              suffixIcon: Icon(Icons.calendar_today_rounded, size: 17),
                            ),
                            child: Text(formatDisplayDate(date)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: method,
                          decoration: const InputDecoration(labelText: 'Method'),
                          items: paymentMethods
                              .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setModalState(() => method = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: refCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Reference / UTR / Note',
                      hintText: 'Optional transaction reference',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      final uid = app.user?.uid;
                      if (uid == null) return;
                      final amount = parseNonNegative(amountCtrl.text);
                      if (amount <= 0) {
                        setModalState(() => errorMsg = 'Enter an amount greater than 0.');
                        return;
                      }
                      if (amount > selectedInvoice.balanceDue + 0.01) {
                        setModalState(
                          () => errorMsg =
                              'Amount cannot exceed remaining balance (${formatCurrency(selectedInvoice.balanceDue, app.settings.currencySymbol)}).',
                        );
                        return;
                      }
                      setModalState(() {
                        saving = true;
                        errorMsg = null;
                      });
                      try {
                        final paymentId =
                            app.firestoreService.createClientDocumentId('payments');
                        await app.firestoreService.recordInvoicePayment(
                          uid: uid,
                          paymentId: paymentId,
                          invoice: selectedInvoice,
                          amount: amount,
                          date: date,
                          method: method,
                          reference: refCtrl.text,
                        );
                        app.notify('Payment recorded successfully.');
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      } catch (e) {
                        setModalState(() {
                          saving = false;
                          errorMsg = e.toString().replaceFirst('Exception: ', '');
                        });
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Payment'),
            ),
          ],
        ),
      ),
    );

    amountCtrl.dispose();
    refCtrl.dispose();
  }

  Future<void> _deleteReceipt(Payment payment) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete Payment Receipt',
      message:
          'Delete payment of ${formatCurrency(payment.amount, widget.appState.settings.currencySymbol)} for ${payment.invoiceNumber}? The invoice balance due will automatically update.',
      confirmLabel: 'Delete Receipt',
      isDanger: true,
    );
    if (!ok) return;
    final uid = widget.appState.user?.uid;
    if (uid == null) return;

    try {
      await widget.appState.firestoreService
          .deletePaymentAndRecalculate(uid, payment);
      widget.appState.notify('Payment receipt deleted and balance updated.');
    } catch (e) {
      widget.appState.notify(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.appState;
    final sym = app.settings.currencySymbol;
    final activeInvoices = app.invoices.where(isInvoiceActive).toList();
    final voidedIds = app.invoices
        .where((i) => !isInvoiceActive(i))
        .map((i) => i.id)
        .toSet();
    final activePayments =
        app.payments.where((p) => !voidedIds.contains(p.invoiceId)).toList();

    final q = _query.trim().toLowerCase();

    final pendingInvoices = activeInvoices.where((inv) {
      if (inv.balanceDue <= 0) return false;
      if (_monthFilter != 'all' && !inv.date.startsWith(_monthFilter)) {
        return false;
      }
      if (q.isEmpty) return true;
      return inv.invoiceNumber.toLowerCase().contains(q) ||
          inv.customerName.toLowerCase().contains(q);
    }).toList();

    final filteredPayments = activePayments.where((p) {
      if (_monthFilter != 'all' && !p.date.startsWith(_monthFilter)) {
        return false;
      }
      if (q.isEmpty) return true;
      return p.invoiceNumber.toLowerCase().contains(q) ||
          p.customerName.toLowerCase().contains(q) ||
          p.method.toLowerCase().contains(q) ||
          p.reference.toLowerCase().contains(q);
    }).toList();

    final totalCashCollected = sumMoney(filteredPayments.map((p) => p.amount));
    final totalPendingBalances =
        sumMoney(activeInvoices.where((i) => i.balanceDue > 0).map((i) => i.balanceDue));

    final width = MediaQuery.of(context).size.width;
    final cols = width >= 840 ? 3 : (width >= 540 ? 2 : 1);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GridView.count(
          crossAxisCount: cols,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: cols == 1 ? 2.8 : 1.9,
          children: [
            KpiCard(
              label: 'Total Cash Collected',
              value: formatCurrencyCompact(totalCashCollected, sym),
              subtitle: _monthFilter == 'all'
                  ? 'All active receipts'
                  : formatMonthLabel(_monthFilter),
              icon: Icons.payments_rounded,
              accentColor: NetzoneColors.statusSuccess,
            ),
            KpiCard(
              label: 'Pending Balances',
              value: formatCurrencyCompact(totalPendingBalances, sym),
              subtitle: '${activeInvoices.where((i) => i.balanceDue > 0).length} unpaid/partial bills',
              icon: Icons.pending_actions_rounded,
              accentColor: NetzoneColors.statusWarning,
            ),
            KpiCard(
              label: 'Receipts in View',
              value: '${filteredPayments.length}',
              subtitle: 'Verified payment entries',
              icon: Icons.receipt_rounded,
              accentColor: NetzoneColors.navyPrimary,
            ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('Pending Balances')),
                ButtonSegment(value: false, label: Text('Payment Receipts')),
              ],
              selected: {_showPendingTab},
              onSelectionChanged: (sel) =>
                  setState(() => _showPendingTab = sel.first),
            ),
            ElevatedButton.icon(
              onPressed: () => _openRecordPaymentModal(),
              icon: const Icon(Icons.add_card_rounded, size: 18),
              label: const Text('Record Payment'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            SizedBox(
              width: 280,
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(
                  hintText: 'Search invoice #, customer, ref...',
                  prefixIcon: Icon(Icons.search_rounded, size: 19),
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await pickMonthIsoDialog(
                  context,
                  initialMonth:
                      _monthFilter == 'all' ? currentMonthISO() : _monthFilter,
                );
                if (picked != null) setState(() => _monthFilter = picked);
              },
              icon: const Icon(Icons.calendar_month_rounded, size: 17),
              label: Text(
                _monthFilter == 'all'
                    ? 'All Months'
                    : formatMonthLabel(_monthFilter),
              ),
            ),
            if (_monthFilter != 'all')
              TextButton(
                onPressed: () => setState(() => _monthFilter = 'all'),
                child: const Text('Show All Months'),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (_showPendingTab)
          pendingInvoices.isEmpty
              ? const EmptyStateCard(
                  icon: Icons.check_circle_outline_rounded,
                  title: 'No Pending Balances',
                  subtitle: 'All active invoices matching this filter are paid.',
                )
              : Column(
                  children: [
                    for (final inv in pendingInvoices)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            inv.invoiceNumber,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: NetzoneColors.navyPrimary,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          PaymentStatusBadge(
                                            status: inv.paymentStatus,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${inv.customerName} • ${formatDisplayDate(inv.date)}',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: NetzoneColors.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Total: ${formatCurrency(inv.total, sym)}  |  Paid: ${formatCurrency(inv.paidAmount, sym)}',
                                        style: NetzoneTheme.monoNum.copyWith(
                                          fontSize: 11.5,
                                          color: NetzoneColors.textMain,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      formatCurrency(inv.balanceDue, sym),
                                      style: NetzoneTheme.monoNum.copyWith(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: NetzoneColors.statusError,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    ElevatedButton(
                                      onPressed: () => _openRecordPaymentModal(
                                        preselected: inv,
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        minimumSize: const Size(0, 34),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                      ),
                                      child: const Text('Record'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                )
        else
          filteredPayments.isEmpty
              ? const EmptyStateCard(
                  icon: Icons.receipt_long_outlined,
                  title: 'No Payment Receipts Found',
                  subtitle: 'Record a payment or adjust your search filter.',
                )
              : Column(
                  children: [
                    for (final p in filteredPayments)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${p.invoiceNumber} • ${p.customerName}',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: NetzoneColors.navyPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${formatDisplayDate(p.date)} • ${p.method}${p.isAdvance ? ' • Advance' : ''}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: NetzoneColors.textSecondary,
                                        ),
                                      ),
                                      if (p.reference.isNotEmpty)
                                        Text(
                                          'Ref: ${p.reference}',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: NetzoneColors.textMain,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Text(
                                  formatCurrency(p.amount, sym),
                                  style: NetzoneTheme.monoNum.copyWith(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: NetzoneColors.statusSuccess,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                IconButton(
                                  onPressed: () => _deleteReceipt(p),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: NetzoneColors.statusError,
                                  ),
                                  tooltip: 'Delete Receipt',
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
      ],
    );
  }
}
