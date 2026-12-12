import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/netzone_theme.dart';
import '../utils/format.dart';
import '../widgets/common_widgets.dart';
import '../widgets/confirm_dialog.dart';

class CustomersScreen extends StatefulWidget {
  final AppState appState;

  const CustomersScreen({super.key, required this.appState});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openCustomerEditor({Customer? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final addressCtrl = TextEditingController(text: existing?.address ?? '');
    final pincodeCtrl = TextEditingController(text: existing?.pincode ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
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
          title: Text(
            existing == null ? 'Add Customer' : 'Edit Customer',
            style: const TextStyle(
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
                children: [
                  if (errorMsg != null) ...[
                    Container(
                      width: double.infinity,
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
                  TextField(
                    controller: nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Customer / Site Name *',
                      hintText: 'e.g., Arjun Kumar',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      hintText: 'e.g., 98400 12345',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: addressCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Address',
                      hintText: 'Street, locality, city',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: pincodeCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: const InputDecoration(
                      labelText: '6-Digit Pincode *',
                      hintText: 'e.g., 600001',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Notes',
                      hintText: 'Optional site or preference notes',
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
                      final uid = widget.appState.user?.uid;
                      if (uid == null) return;
                      final cleanName = nameCtrl.text.trim();
                      final cleanPin = pincodeCtrl.text.trim();
                      if (cleanName.isEmpty) {
                        setModalState(() => errorMsg = 'Customer name is required.');
                        return;
                      }
                      if (!BlueprintLimits.pincodePattern.hasMatch(cleanPin)) {
                        setModalState(
                          () => errorMsg = 'Enter a valid 6-digit pincode.',
                        );
                        return;
                      }
                      setModalState(() {
                        saving = true;
                        errorMsg = null;
                      });
                      try {
                        await widget.appState.firestoreService.saveCustomer(
                          uid,
                          name: cleanName,
                          phone: phoneCtrl.text,
                          address: addressCtrl.text,
                          pincode: cleanPin,
                          notes: notesCtrl.text,
                          existingId: existing?.id,
                        );
                        widget.appState.notify(
                          existing == null
                              ? 'Customer added.'
                              : 'Customer updated.',
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      } catch (e) {
                        setModalState(() {
                          saving = false;
                          errorMsg = e.toString().replaceFirst('Exception: ', '');
                        });
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Customer'),
            ),
          ],
        ),
      ),
    );

    nameCtrl.dispose();
    phoneCtrl.dispose();
    addressCtrl.dispose();
    pincodeCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _showCustomerHistory(Customer customer) async {
    final app = widget.appState;
    final sym = app.settings.currencySymbol;
    final custInvoices = app.invoices
        .where((i) => i.customerId == customer.id)
        .toList();
    final activeCustInvoices = custInvoices.where(isInvoiceActive).toList();
    final custPayments = app.payments
        .where((p) => p.customerId == customer.id)
        .toList();
    final custJobs = app.jobCostings
        .where((j) => j.customerId == customer.id)
        .toList();

    final billed = sumMoney(activeCustInvoices.map((i) => i.total));
    final paid = sumMoney(activeCustInvoices.map((i) => i.paidAmount));
    final due = sumMoney(activeCustInvoices.map((i) => i.balanceDue));

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              customer.name,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: NetzoneColors.navyPrimary,
              ),
            ),
            Text(
              '${customer.phone} • ${customer.address}${customer.pincode.isNotEmpty ? ' - ${customer.pincode}' : ''}',
              style: const TextStyle(
                fontSize: 11.5,
                color: NetzoneColors.textSecondary,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    _MiniMetric('Billed', formatCurrency(billed, sym)),
                    _MiniMetric('Paid', formatCurrency(paid, sym),
                        color: NetzoneColors.statusSuccess),
                    _MiniMetric('Balance Due', formatCurrency(due, sym),
                        color: due > 0
                            ? NetzoneColors.statusError
                            : NetzoneColors.navyPrimary),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Invoices (${custInvoices.length})',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: NetzoneColors.navyPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                if (custInvoices.isEmpty)
                  const Text(
                    'No invoices yet.',
                    style: TextStyle(fontSize: 12, color: NetzoneColors.textSecondary),
                  )
                else
                  for (final inv in custInvoices)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${inv.invoiceNumber} • ${formatDisplayDate(inv.date)}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        'Total: ${formatCurrency(inv.total, sym)} | Due: ${formatCurrency(inv.balanceDue, sym)}',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      trailing: PaymentStatusBadge(
                        status: isInvoiceActive(inv)
                            ? inv.paymentStatus
                            : 'voided',
                      ),
                    ),
                const Divider(height: 20),
                Text(
                  'Payment Receipts (${custPayments.length})',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: NetzoneColors.navyPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                if (custPayments.isEmpty)
                  const Text(
                    'No payments recorded.',
                    style: TextStyle(fontSize: 12, color: NetzoneColors.textSecondary),
                  )
                else
                  for (final p in custPayments)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${formatCurrency(p.amount, sym)} (${p.method})',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        '${formatDisplayDate(p.date)} • ${p.invoiceNumber} ${p.isAdvance ? '(Advance)' : ''}',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                if (custJobs.isNotEmpty) ...[
                  const Divider(height: 20),
                  Text(
                    'Job Costings (${custJobs.length})',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: NetzoneColors.navyPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final j in custJobs)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        j.jobTitle,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        '${formatDisplayDate(j.date)} • Cost: ${formatCurrency(j.totalJobCost, sym)} | Profit: ${formatCurrency(j.estimatedProfit, sym)}',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteCustomer(Customer customer) async {
    final linkedCount = widget.appState.invoices
        .where((i) => i.customerId == customer.id)
        .length;
    if (linkedCount > 0) {
      widget.appState.notify(
        'Cannot delete "${customer.name}" because $linkedCount invoice(s) are linked to this customer.',
        isError: true,
      );
      return;
    }

    final ok = await showConfirmDialog(
      context,
      title: 'Delete Customer',
      message: 'Delete "${customer.name}" from your customer directory?',
      confirmLabel: 'Delete',
      isDanger: true,
    );
    if (!ok) return;

    try {
      await widget.appState.firestoreService.deleteCustomer(customer.id);
      widget.appState.notify('Customer deleted.');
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
    final q = _query.trim().toLowerCase();
    final filtered = app.customers.where((c) {
      if (q.isEmpty) return true;
      return c.name.toLowerCase().contains(q) ||
          c.phone.toLowerCase().contains(q) ||
          c.address.toLowerCase().contains(q) ||
          c.pincode.toLowerCase().contains(q);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 320,
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Search customers by name, phone, pincode...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close_rounded, size: 18),
                        )
                      : null,
                ),
              ),
            ),
            ElevatedButton.icon(
              onPressed: () => _openCustomerEditor(),
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
              label: const Text('Add Customer'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          EmptyStateCard(
            icon: Icons.people_outline_rounded,
            title: _query.isEmpty
                ? 'No Customers Yet'
                : 'No Matching Customers',
            subtitle: _query.isEmpty
                ? 'Add customers here or save them automatically when creating an invoice.'
                : 'Try searching with a different name, phone number, or pincode.',
            action: _query.isEmpty
                ? ElevatedButton.icon(
                    onPressed: () => _openCustomerEditor(),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add Customer'),
                  )
                : null,
          )
        else
          for (final c in filtered) ...[
            Builder(
              builder: (_) {
                final custInvs = app.invoices
                    .where((i) => i.customerId == c.id && isInvoiceActive(i))
                    .toList();
                final billed = sumMoney(custInvs.map((i) => i.total));
                final balance = sumMoney(custInvs.map((i) => i.balanceDue));

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                radius: 20,
                                backgroundColor: NetzoneColors.blueLight,
                                child: Text(
                                  c.name.isNotEmpty
                                      ? c.name[0].toUpperCase()
                                      : 'C',
                                  style: const TextStyle(
                                    color: NetzoneColors.navyPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      c.name,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: NetzoneColors.navyPrimary,
                                      ),
                                    ),
                                    if (c.phone.isNotEmpty)
                                      Text(
                                        c.phone,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: NetzoneColors.textMain,
                                        ),
                                      ),
                                    Text(
                                      '${c.address}${c.pincode.isNotEmpty ? ' - ${c.pincode}' : ''}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: NetzoneColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuButton<String>(
                                onSelected: (val) {
                                  if (val == 'history') {
                                    _showCustomerHistory(c);
                                  } else if (val == 'edit') {
                                    _openCustomerEditor(existing: c);
                                  } else if (val == 'delete') {
                                    _deleteCustomer(c);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'history',
                                    child: Text('View History'),
                                  ),
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Edit Customer'),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text(
                                      'Delete',
                                      style: TextStyle(
                                          color: NetzoneColors.statusError),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const Divider(height: 18),
                          Wrap(
                            spacing: 14,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '${custInvs.length} invoice(s)',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: NetzoneColors.textSecondary,
                                ),
                              ),
                              Text(
                                'Billed: ${formatCurrencyCompact(billed, sym)}',
                                style: NetzoneTheme.monoNum.copyWith(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'Due: ${formatCurrencyCompact(balance, sym)}',
                                style: NetzoneTheme.monoNum.copyWith(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: balance > 0
                                      ? NetzoneColors.statusError
                                      : NetzoneColors.statusSuccess,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () => _showCustomerHistory(c),
                                icon: const Icon(Icons.history_rounded, size: 16),
                                label: const Text('History'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
      ],
    );
  }
}

class _MiniMetric extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;

  const _MiniMetric(this.label, this.value, {this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: NetzoneColors.bgLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: NetzoneColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              color: NetzoneColors.textSecondary,
            ),
          ),
          Text(
            value,
            style: NetzoneTheme.monoNum.copyWith(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: color ?? NetzoneColors.navyPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
