import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/netzone_theme.dart';
import '../utils/format.dart';
import '../widgets/common_widgets.dart';
import '../widgets/confirm_dialog.dart';

class ExpensesScreen extends StatefulWidget {
  final AppState appState;

  const ExpensesScreen({super.key, required this.appState});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _monthFilter = currentMonthISO();
  String _categoryFilter = 'all';
  int _lastSignalSeen = 0;

  @override
  void initState() {
    super.initState();
    _lastSignalSeen = widget.appState.addExpenseSignal;
    if (_lastSignalSeen > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openExpenseModal();
      });
    }
  }

  @override
  void didUpdateWidget(covariant ExpensesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.appState.addExpenseSignal != _lastSignalSeen) {
      _lastSignalSeen = widget.appState.addExpenseSignal;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openExpenseModal();
      });
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openExpenseModal({Expense? existing}) async {
    var date = existing?.date ?? todayISO();
    var category = existing?.category ?? expenseCategories.first;
    var mode = existing?.paymentMode ?? expensePaymentModes.first;
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final amountCtrl = TextEditingController(
      text: existing != null ? existing.amount.toStringAsFixed(2) : '',
    );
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
            existing == null ? 'Add Operating Expense' : 'Edit Expense',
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
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final picked =
                                await pickDateIsoDialog(ctx, initialIso: date);
                            if (picked != null) {
                              setModalState(() => date = picked);
                            }
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Date',
                              suffixIcon: Icon(Icons.calendar_today_rounded, size: 17),
                            ),
                            child: Text(formatDisplayDate(date)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: expenseCategories.contains(category)
                              ? category
                              : expenseCategories.last,
                          decoration: const InputDecoration(labelText: 'Category'),
                          items: expenseCategories
                              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setModalState(() => category = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Description *',
                      hintText: 'e.g., Shop rent, Electricity bill, Staff salary',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: amountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: InputDecoration(
                            labelText:
                                'Amount (${widget.appState.settings.currencySymbol}) *',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: expensePaymentModes.contains(mode)
                              ? mode
                              : expensePaymentModes.first,
                          decoration:
                              const InputDecoration(labelText: 'Payment Mode'),
                          items: expensePaymentModes
                              .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setModalState(() => mode = v);
                          },
                        ),
                      ),
                    ],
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
                      final desc = descCtrl.text.trim();
                      final amt = parseNonNegative(amountCtrl.text);
                      if (desc.isEmpty) {
                        setModalState(
                            () => errorMsg = 'Description is required.');
                        return;
                      }
                      if (amt <= 0) {
                        setModalState(() =>
                            errorMsg = 'Enter an amount greater than 0.');
                        return;
                      }
                      setModalState(() {
                        saving = true;
                        errorMsg = null;
                      });
                      try {
                        await widget.appState.firestoreService.saveExpense(
                          uid,
                          date: date,
                          category: category,
                          description: desc,
                          amount: amt,
                          paymentMode: mode,
                          existingId: existing?.id,
                        );
                        widget.appState.notify(
                          existing == null
                              ? 'Expense added.'
                              : 'Expense updated.',
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      } catch (e) {
                        setModalState(() {
                          saving = false;
                          errorMsg =
                              e.toString().replaceFirst('Exception: ', '');
                        });
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Expense'),
            ),
          ],
        ),
      ),
    );

    descCtrl.dispose();
    amountCtrl.dispose();
  }

  Future<void> _deleteExpense(Expense e) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete Expense',
      message:
          'Delete "${e.description}" (${formatCurrency(e.amount, widget.appState.settings.currencySymbol)})?',
      confirmLabel: 'Delete',
      isDanger: true,
    );
    if (!ok) return;
    try {
      await widget.appState.firestoreService.deleteExpense(e.id);
      widget.appState.notify('Expense deleted.');
    } catch (err) {
      widget.appState.notify(
        err.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.appState;
    final sym = app.settings.currencySymbol;
    final q = _query.trim().toLowerCase();

    final monthScoped = app.expenses.where((e) {
      if (_monthFilter != 'all' && !e.date.startsWith(_monthFilter)) {
        return false;
      }
      return true;
    }).toList();

    final catTotals = <String, double>{
      for (final c in expenseCategories)
        c: sumMoney(
          monthScoped.where((e) => e.category == c).map((e) => e.amount),
        ),
    };

    final filtered = monthScoped.where((e) {
      if (_categoryFilter != 'all' && e.category != _categoryFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return e.description.toLowerCase().contains(q) ||
          e.category.toLowerCase().contains(q) ||
          e.paymentMode.toLowerCase().contains(q);
    }).toList();

    final filteredTotal = sumMoney(filtered.map((e) => e.amount));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Category Summary Chips Strip
        SizedBox(
          height: 68,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final cat in expenseCategories)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => setState(
                      () => _categoryFilter =
                          _categoryFilter == cat ? 'all' : cat,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: _categoryFilter == cat
                            ? NetzoneColors.navyPrimary
                            : NetzoneColors.cardWhite,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _categoryFilter == cat
                              ? NetzoneColors.navyPrimary
                              : NetzoneColors.borderSubtle,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            cat,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: _categoryFilter == cat
                                  ? NetzoneColors.textMutedDark
                                  : NetzoneColors.textSecondary,
                            ),
                          ),
                          Text(
                            formatCurrencyCompact(catTotals[cat] ?? 0, sym),
                            style: NetzoneTheme.monoNum.copyWith(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: _categoryFilter == cat
                                  ? Colors.white
                                  : NetzoneColors.navyPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: 240,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: const InputDecoration(
                      hintText: 'Search expenses...',
                      prefixIcon: Icon(Icons.search_rounded, size: 19),
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await pickMonthIsoDialog(
                      context,
                      initialMonth: _monthFilter == 'all'
                          ? currentMonthISO()
                          : _monthFilter,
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
                if (_monthFilter != 'all' || _categoryFilter != 'all')
                  TextButton(
                    onPressed: () => setState(() {
                      _monthFilter = 'all';
                      _categoryFilter = 'all';
                    }),
                    child: const Text('Clear Filters'),
                  ),
              ],
            ),
            ElevatedButton.icon(
              onPressed: () => _openExpenseModal(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Expense'),
            ),
          ],
        ),

        const SizedBox(height: 12),

        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${filtered.length} expense(s)',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: NetzoneColors.textSecondary,
                ),
              ),
              Text(
                'Total: ${formatCurrency(filteredTotal, sym)}',
                style: NetzoneTheme.monoNum.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: NetzoneColors.navyPrimary,
                ),
              ),
            ],
          ),
        ),

        if (filtered.isEmpty)
          EmptyStateCard(
            icon: Icons.account_balance_wallet_outlined,
            title: 'No Operating Expenses',
            subtitle: 'Add rent, salary, electricity, or overhead bills.',
            action: ElevatedButton.icon(
              onPressed: () => _openExpenseModal(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Expense'),
            ),
          )
        else
          for (final exp in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: NetzoneColors.blueLight,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    exp.category,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: NetzoneColors.navyPrimary,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${formatDisplayDate(exp.date)} • ${exp.paymentMode}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: NetzoneColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              exp.description,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: NetzoneColors.textMain,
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
                            formatCurrency(exp.amount, sym),
                            style: NetzoneTheme.monoNum.copyWith(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: NetzoneColors.navyPrimary,
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                onPressed: () =>
                                    _openExpenseModal(existing: exp),
                                icon: const Icon(Icons.edit_outlined, size: 19),
                                tooltip: 'Edit',
                              ),
                              IconButton(
                                onPressed: () => _deleteExpense(exp),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 19,
                                  color: NetzoneColors.statusError,
                                ),
                                tooltip: 'Delete',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }
}
