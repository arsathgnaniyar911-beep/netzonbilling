import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/netzone_theme.dart';
import '../utils/format.dart';
import '../widgets/common_widgets.dart';
import '../widgets/confirm_dialog.dart';

class CalculatorScreen extends StatefulWidget {
  final AppState appState;

  const CalculatorScreen({super.key, required this.appState});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _monthFilter = 'all';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openCostingModal({JobCosting? existing}) async {
    final app = widget.appState;
    final sym = app.settings.currencySymbol;
    final titleCtrl = TextEditingController(text: existing?.jobTitle ?? '');
    var date = existing?.date ?? todayISO();
    var selectedCustomerId = existing?.customerId ?? '';
    var selectedCustomerName = existing?.customerName ?? '';
    var selectedInvoiceId = existing?.invoiceId ?? '';
    var selectedInvoiceNum = existing?.invoiceNumber ?? '';

    final sellingCtrl = TextEditingController(
      text: existing != null && existing.estimatedSellingPrice > 0
          ? existing.estimatedSellingPrice.toStringAsFixed(2)
          : '',
    );
    final labourCtrl = TextEditingController(
      text: existing != null && existing.labourCost > 0
          ? existing.labourCost.toStringAsFixed(2)
          : '0',
    );
    final transportCtrl = TextEditingController(
      text: existing != null && existing.transportCost > 0
          ? existing.transportCost.toStringAsFixed(2)
          : '0',
    );
    final installCtrl = TextEditingController(
      text: existing != null && existing.installationCost > 0
          ? existing.installationCost.toStringAsFixed(2)
          : '0',
    );
    final otherCtrl = TextEditingController(
      text: existing != null && existing.otherJobCost > 0
          ? existing.otherJobCost.toStringAsFixed(2)
          : '0',
    );
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');

    final lines = existing != null && existing.materials.isNotEmpty
        ? existing.materials
            .map(
              (m) => _EditableMatRow(
                category: m.category,
                name: m.name,
                qty: m.quantity.toString(),
                unit: m.unit,
                unitCost: m.unitCost.toString(),
              ),
            )
            .toList()
        : [
            _EditableMatRow(
              category: materialCategories.first,
              name: '',
              qty: '1',
              unit: materialUnits.first,
              unitCost: '0',
            ),
          ];

    String? errorMsg;
    var saving = false;

    List<MaterialLine> buildMaterialModels() {
      return lines.map((l) {
        final q = parseNonNegative(l.qtyCtrl.text);
        final uc = parseNonNegative(l.costCtrl.text);
        return MaterialLine(
          category: l.category,
          name: l.nameCtrl.text.trim(),
          quantity: q <= 0 ? 0.01 : q,
          unit: l.unit,
          unitCost: uc,
          totalCost: round2((q <= 0 ? 0.01 : q) * uc),
        );
      }).toList();
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: !saving,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final liveCalc = calculateJobCostingTotals(
            buildMaterialModels(),
            parseNonNegative(labourCtrl.text),
            parseNonNegative(transportCtrl.text),
            parseNonNegative(installCtrl.text),
            parseNonNegative(otherCtrl.text),
            parseNonNegative(sellingCtrl.text),
          );

          return Dialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            insetPadding: const EdgeInsets.all(14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720, maxHeight: 760),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
                    decoration: const BoxDecoration(
                      color: NetzoneColors.navyPrimary,
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(14)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            existing == null
                                ? 'New Job Material Costing'
                                : 'Edit Job Costing',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed:
                              saving ? null : () => Navigator.of(ctx).pop(),
                          icon: const Icon(Icons.close_rounded,
                              color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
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
                          TextField(
                            controller: titleCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Job Title / Site Name *',
                              hintText: 'e.g., Velachery Villa Mosquito Mesh',
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              SizedBox(
                                width: 170,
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
                                      labelText: 'Date',
                                      suffixIcon: Icon(
                                          Icons.calendar_today_rounded,
                                          size: 16),
                                    ),
                                    child: Text(formatDisplayDate(date)),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 250,
                                child: DropdownButtonFormField<String>(
                                  initialValue: selectedInvoiceId.isEmpty
                                      ? ''
                                      : (app.invoices.any(
                                              (i) => i.id == selectedInvoiceId)
                                          ? selectedInvoiceId
                                          : ''),
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Link Invoice (Optional)',
                                  ),
                                  items: [
                                    const DropdownMenuItem(
                                      value: '',
                                      child: Text('None'),
                                    ),
                                    for (final inv
                                        in app.invoices.where(isInvoiceActive))
                                      DropdownMenuItem(
                                        value: inv.id,
                                        child: Text(
                                          '${inv.invoiceNumber} • ${inv.customerName}',
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                  onChanged: (invId) {
                                    setModalState(() {
                                      if (invId == null || invId.isEmpty) {
                                        selectedInvoiceId = '';
                                        selectedInvoiceNum = '';
                                      } else {
                                        final inv = app.invoices.firstWhere(
                                            (i) => i.id == invId);
                                        selectedInvoiceId = inv.id;
                                        selectedInvoiceNum = inv.invoiceNumber;
                                        selectedCustomerId = inv.customerId;
                                        selectedCustomerName = inv.customerName;
                                        if (sellingCtrl.text.trim().isEmpty ||
                                            parseNonNegative(sellingCtrl.text) ==
                                                0) {
                                          sellingCtrl.text =
                                              inv.total.toStringAsFixed(2);
                                        }
                                        if (titleCtrl.text.trim().isEmpty) {
                                          titleCtrl.text =
                                              '${inv.customerName} (${inv.invoiceNumber})';
                                        }
                                      }
                                    });
                                  },
                                ),
                              ),
                              SizedBox(
                                width: 220,
                                child: DropdownButtonFormField<String>(
                                  initialValue: selectedCustomerId.isEmpty
                                      ? ''
                                      : (app.customers.any(
                                              (c) => c.id == selectedCustomerId)
                                          ? selectedCustomerId
                                          : ''),
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Customer (Optional)',
                                  ),
                                  items: [
                                    const DropdownMenuItem(
                                      value: '',
                                      child: Text('None'),
                                    ),
                                    for (final c in app.customers)
                                      DropdownMenuItem(
                                        value: c.id,
                                        child: Text(
                                          c.name,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                  onChanged: (cid) {
                                    setModalState(() {
                                      if (cid == null || cid.isEmpty) {
                                        selectedCustomerId = '';
                                        selectedCustomerName = '';
                                      } else {
                                        final c = app.customers
                                            .firstWhere((e) => e.id == cid);
                                        selectedCustomerId = c.id;
                                        selectedCustomerName = c.name;
                                      }
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Material Lines (${lines.length}/${BlueprintLimits.maxItems})',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: NetzoneColors.navyPrimary,
                                ),
                              ),
                              if (lines.length < BlueprintLimits.maxItems)
                                OutlinedButton.icon(
                                  onPressed: () {
                                    setModalState(() {
                                      lines.add(
                                        _EditableMatRow(
                                          category: materialCategories.first,
                                          name: '',
                                          qty: '1',
                                          unit: materialUnits.first,
                                          unitCost: '0',
                                        ),
                                      );
                                    });
                                  },
                                  icon: const Icon(Icons.add_rounded, size: 17),
                                  label: const Text('Add Material'),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          for (var i = 0; i < lines.length; i++)
                            Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: NetzoneColors.bgLight,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                    color: NetzoneColors.borderSubtle),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: DropdownButtonFormField<String>(
                                          initialValue: materialCategories
                                                  .contains(lines[i].category)
                                              ? lines[i].category
                                              : materialCategories.last,
                                          isExpanded: true,
                                          decoration: const InputDecoration(
                                            labelText: 'Category',
                                          ),
                                          items: materialCategories
                                              .map((c) => DropdownMenuItem(
                                                    value: c,
                                                    child: Text(c),
                                                  ))
                                              .toList(),
                                          onChanged: (v) {
                                            if (v != null) {
                                              setModalState(
                                                  () => lines[i].category = v);
                                            }
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        flex: 2,
                                        child: TextField(
                                          controller: lines[i].nameCtrl,
                                          decoration: const InputDecoration(
                                            labelText: 'Material Name *',
                                            hintText: 'e.g., SS 304 Mesh',
                                          ),
                                        ),
                                      ),
                                      if (lines.length > 1)
                                        IconButton(
                                          onPressed: () {
                                            setModalState(() {
                                              lines[i].dispose();
                                              lines.removeAt(i);
                                            });
                                          },
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            color: NetzoneColors.statusError,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: lines[i].qtyCtrl,
                                          onChanged: (_) => setModalState(() {}),
                                          keyboardType: const TextInputType
                                              .numberWithOptions(decimal: true),
                                          decoration: const InputDecoration(
                                            labelText: 'Qty',
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: DropdownButtonFormField<String>(
                                          initialValue: materialUnits
                                                  .contains(lines[i].unit)
                                              ? lines[i].unit
                                              : materialUnits.first,
                                          decoration: const InputDecoration(
                                            labelText: 'Unit',
                                          ),
                                          items: materialUnits
                                              .map((u) => DropdownMenuItem(
                                                    value: u,
                                                    child: Text(u),
                                                  ))
                                              .toList(),
                                          onChanged: (v) {
                                            if (v != null) {
                                              setModalState(
                                                  () => lines[i].unit = v);
                                            }
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: TextField(
                                          controller: lines[i].costCtrl,
                                          onChanged: (_) => setModalState(() {}),
                                          keyboardType: const TextInputType
                                              .numberWithOptions(decimal: true),
                                          decoration: InputDecoration(
                                            labelText: 'Unit Cost ($sym)',
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 12),
                          const Text(
                            'Direct Site & Overhead Costs',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: NetzoneColors.navyPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              _numField('Labour ($sym)', labourCtrl,
                                  () => setModalState(() {})),
                              _numField('Transport ($sym)', transportCtrl,
                                  () => setModalState(() {})),
                              _numField('Installation ($sym)', installCtrl,
                                  () => setModalState(() {})),
                              _numField('Other Cost ($sym)', otherCtrl,
                                  () => setModalState(() {})),
                              _numField('Selling / Invoice Value ($sym)',
                                  sellingCtrl, () => setModalState(() {})),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: notesCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Notes',
                            ),
                          ),
                          const SizedBox(height: 14),
                          // Live Navy Summary Banner
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: NetzoneColors.navyPrimary,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Wrap(
                              spacing: 18,
                              runSpacing: 8,
                              alignment: WrapAlignment.spaceBetween,
                              children: [
                                _bannerStat(
                                  'Materials',
                                  formatCurrency(
                                      liveCalc.totalMaterialCost, sym),
                                ),
                                _bannerStat(
                                  'Total Job Cost',
                                  formatCurrency(liveCalc.totalJobCost, sym),
                                ),
                                _bannerStat(
                                  'Est. Profit',
                                  formatCurrency(liveCalc.estimatedProfit, sym),
                                  highlightColor: liveCalc.estimatedProfit >= 0
                                      ? const Color(0xFF6EE7B7)
                                      : const Color(0xFFFCA5A5),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed:
                              saving ? null : () => Navigator.of(ctx).pop(),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          onPressed: saving
                              ? null
                              : () async {
                                  final uid = app.user?.uid;
                                  if (uid == null) return;
                                  if (titleCtrl.text.trim().isEmpty) {
                                    setModalState(
                                        () => errorMsg = 'Job title is required.');
                                    return;
                                  }
                                  setModalState(() {
                                    saving = true;
                                    errorMsg = null;
                                  });
                                  try {
                                    await app.firestoreService.saveJobCosting(
                                      uid,
                                      jobTitle: titleCtrl.text.trim(),
                                      date: date,
                                      customerId: selectedCustomerId,
                                      customerName: selectedCustomerName,
                                      invoiceId: selectedInvoiceId,
                                      invoiceNumber: selectedInvoiceNum,
                                      estimatedSellingPrice:
                                          parseNonNegative(sellingCtrl.text),
                                      materials: buildMaterialModels(),
                                      labourCost:
                                          parseNonNegative(labourCtrl.text),
                                      transportCost:
                                          parseNonNegative(transportCtrl.text),
                                      installationCost:
                                          parseNonNegative(installCtrl.text),
                                      otherJobCost:
                                          parseNonNegative(otherCtrl.text),
                                      notes: notesCtrl.text,
                                      existingId: existing?.id,
                                    );
                                    app.notify(
                                      existing == null
                                          ? 'Job costing saved.'
                                          : 'Job costing updated.',
                                    );
                                    if (ctx.mounted) Navigator.of(ctx).pop();
                                  } catch (e) {
                                    setModalState(() {
                                      saving = false;
                                      errorMsg = e
                                          .toString()
                                          .replaceFirst('Exception: ', '');
                                    });
                                  }
                                },
                          child: Text(saving ? 'Saving...' : 'Save Costing'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    titleCtrl.dispose();
    sellingCtrl.dispose();
    labourCtrl.dispose();
    transportCtrl.dispose();
    installCtrl.dispose();
    otherCtrl.dispose();
    notesCtrl.dispose();
    for (final l in lines) {
      l.dispose();
    }
  }

  Widget _numField(
    String label,
    TextEditingController ctrl,
    VoidCallback onChange,
  ) {
    return SizedBox(
      width: 155,
      child: TextField(
        controller: ctrl,
        onChanged: (_) => onChange(),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
      ),
    );
  }

  Widget _bannerStat(String label, String val, {Color? highlightColor}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: NetzoneColors.textMutedDark,
          ),
        ),
        Text(
          val,
          style: NetzoneTheme.monoNum.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: highlightColor ?? Colors.white,
          ),
        ),
      ],
    );
  }

  Future<void> _deleteJob(JobCosting job) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete Job Costing',
      message: 'Delete costing record "${job.jobTitle}"?',
      confirmLabel: 'Delete',
      isDanger: true,
    );
    if (!ok) return;
    try {
      await widget.appState.firestoreService.deleteJobCosting(job.id);
      widget.appState.notify('Job costing deleted.');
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

    final filtered = app.jobCostings.where((j) {
      if (_monthFilter != 'all' && !j.date.startsWith(_monthFilter)) {
        return false;
      }
      if (q.isEmpty) return true;
      return j.jobTitle.toLowerCase().contains(q) ||
          j.customerName.toLowerCase().contains(q) ||
          j.invoiceNumber.toLowerCase().contains(q);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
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
                  width: 250,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: const InputDecoration(
                      hintText: 'Search job, customer, invoice #...',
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
                if (_monthFilter != 'all')
                  TextButton(
                    onPressed: () => setState(() => _monthFilter = 'all'),
                    child: const Text('All Months'),
                  ),
              ],
            ),
            ElevatedButton.icon(
              onPressed: () => _openCostingModal(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('New Job Costing'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          EmptyStateCard(
            icon: Icons.calculate_outlined,
            title: 'No Job Costings Recorded',
            subtitle:
                'Track mesh, aluminium, labour, and installation costs per job.',
            action: ElevatedButton.icon(
              onPressed: () => _openCostingModal(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Create Job Costing'),
            ),
          )
        else
          for (final job in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  job.jobTitle,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: NetzoneColors.navyPrimary,
                                  ),
                                ),
                                Text(
                                  [
                                    formatDisplayDate(job.date),
                                    if (job.customerName.isNotEmpty)
                                      job.customerName,
                                    if (job.invoiceNumber.isNotEmpty)
                                      job.invoiceNumber,
                                  ].join(' • '),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: NetzoneColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => _openCostingModal(existing: job),
                            icon: const Icon(Icons.edit_outlined, size: 19),
                          ),
                          IconButton(
                            onPressed: () => _deleteJob(job),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 19,
                              color: NetzoneColors.statusError,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 16),
                      Wrap(
                        spacing: 16,
                        runSpacing: 6,
                        children: [
                          Text(
                            '${job.materials.length} material(s)',
                            style: const TextStyle(
                              fontSize: 12,
                              color: NetzoneColors.textSecondary,
                            ),
                          ),
                          Text(
                            'Materials: ${formatCurrencyCompact(job.totalMaterialCost, sym)}',
                            style: NetzoneTheme.monoNum.copyWith(fontSize: 12),
                          ),
                          Text(
                            'Total Cost: ${formatCurrencyCompact(job.totalJobCost, sym)}',
                            style: NetzoneTheme.monoNum.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: NetzoneColors.navyPrimary,
                            ),
                          ),
                          Text(
                            'Selling: ${formatCurrencyCompact(job.estimatedSellingPrice, sym)}',
                            style: NetzoneTheme.monoNum.copyWith(fontSize: 12),
                          ),
                          Text(
                            'Est. Profit: ${formatCurrencyCompact(job.estimatedProfit, sym)}',
                            style: NetzoneTheme.monoNum.copyWith(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: job.estimatedProfit >= 0
                                  ? NetzoneColors.statusSuccess
                                  : NetzoneColors.statusError,
                            ),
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

class _EditableMatRow {
  String category;
  String unit;
  final TextEditingController nameCtrl;
  final TextEditingController qtyCtrl;
  final TextEditingController costCtrl;

  _EditableMatRow({
    required this.category,
    required String name,
    required String qty,
    required this.unit,
    required String unitCost,
  })  : nameCtrl = TextEditingController(text: name),
        qtyCtrl = TextEditingController(text: qty),
        costCtrl = TextEditingController(text: unitCost);

  void dispose() {
    nameCtrl.dispose();
    qtyCtrl.dispose();
    costCtrl.dispose();
  }
}
