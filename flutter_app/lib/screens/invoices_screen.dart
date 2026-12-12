import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/netzone_theme.dart';
import '../utils/format.dart';
import '../utils/pdf_generator.dart';
import '../widgets/common_widgets.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/invoice_sheet_widget.dart';

class InvoicesScreen extends StatefulWidget {
  final AppState appState;

  const InvoicesScreen({super.key, required this.appState});

  @override
  State<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends State<InvoicesScreen> {
  bool _showHistory = false;
  int _wizardStep = 0; // 0..4
  int _lastNewSignalSeen = 0;

  // Draft / Edit state
  Invoice? _editingInvoice;
  Invoice? _savedInvoiceResult;
  List<InvoiceItem> _savedItemsResult = const [];

  String _draftInvoiceId = '';
  String _draftAdvancePayId = '';

  final TextEditingController _invoiceNumberCtrl = TextEditingController();
  String _date = todayISO();
  String _customerId = '';
  final TextEditingController _customerNameCtrl = TextEditingController();
  final TextEditingController _customerPhoneCtrl = TextEditingController();
  final TextEditingController _customerAddressCtrl = TextEditingController();
  final TextEditingController _customerPincodeCtrl = TextEditingController();
  final TextEditingController _workSiteCtrl = TextEditingController();
  bool _saveNewCustomer = true;

  final List<_DraftItemRow> _itemRows = [];
  final TextEditingController _discountCtrl = TextEditingController(text: '0');
  final TextEditingController _labourCtrl = TextEditingController(text: '0');
  final TextEditingController _transportCtrl = TextEditingController(text: '0');
  final TextEditingController _advanceCtrl = TextEditingController(text: '0');
  String _advanceMethod = paymentMethods.first;
  final TextEditingController _notesCtrl = TextEditingController();

  bool _saving = false;
  String? _formError;

  // History filters
  final TextEditingController _historySearchCtrl = TextEditingController();
  String _historyQuery = '';
  String _historyMonth = 'all';
  String _paymentFilter = 'all'; // all | paid | partial | unpaid
  String _recordFilter = 'active'; // active | voided | all

  @override
  void initState() {
    super.initState();
    _lastNewSignalSeen = widget.appState.newInvoiceSignal;
    _resetDraft();
  }

  @override
  void didUpdateWidget(covariant InvoicesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.appState.newInvoiceSignal != _lastNewSignalSeen) {
      _lastNewSignalSeen = widget.appState.newInvoiceSignal;
      _resetDraft();
      setState(() => _showHistory = false);
    }
  }

  @override
  void dispose() {
    _invoiceNumberCtrl.dispose();
    _customerNameCtrl.dispose();
    _customerPhoneCtrl.dispose();
    _customerAddressCtrl.dispose();
    _customerPincodeCtrl.dispose();
    _workSiteCtrl.dispose();
    _discountCtrl.dispose();
    _labourCtrl.dispose();
    _transportCtrl.dispose();
    _advanceCtrl.dispose();
    _notesCtrl.dispose();
    _historySearchCtrl.dispose();
    for (final r in _itemRows) {
      r.dispose();
    }
    super.dispose();
  }

  void _resetDraft() {
    final app = widget.appState;
    for (final r in _itemRows) {
      r.dispose();
    }
    _itemRows.clear();
    _itemRows.add(
      _DraftItemRow(
        description: '',
        sqFeet: '1',
        unit: productUnits.first,
        unitPrice: '0',
      ),
    );

    _editingInvoice = null;
    _savedInvoiceResult = null;
    _savedItemsResult = const [];
    _draftInvoiceId = app.firestoreService.createClientDocumentId('invoices');
    _draftAdvancePayId =
        app.firestoreService.createClientDocumentId('payments');

    _date = todayISO();
    _invoiceNumberCtrl.text = generateInvoiceNumber(
      app.settings.invoicePrefix,
      app.settings.nextInvoiceSeq,
      _date,
    );
    _customerId = '';
    _customerNameCtrl.clear();
    _customerPhoneCtrl.clear();
    _customerAddressCtrl.clear();
    _customerPincodeCtrl.clear();
    _workSiteCtrl.clear();
    _saveNewCustomer = true;
    _discountCtrl.text = '0';
    _labourCtrl.text = '0';
    _transportCtrl.text = '0';
    _advanceCtrl.text = '0';
    _advanceMethod = paymentMethods.first;
    _notesCtrl.clear();
    _wizardStep = 0;
    _formError = null;
  }

  Future<void> _startEditingInvoice(Invoice inv) async {
    final app = widget.appState;
    List<InvoiceItem> loadedItems = inv.items;
    try {
      loadedItems = await app.firestoreService.getInvoiceItems(
        inv.id,
        fallbackItems: inv.items,
      );
    } catch (_) {}

    if (!mounted) return;
    for (final r in _itemRows) {
      r.dispose();
    }
    _itemRows.clear();
    if (loadedItems.isEmpty) {
      _itemRows.add(
        _DraftItemRow(
          description: 'Material',
          sqFeet: '1',
          unit: productUnits.first,
          unitPrice: '0',
        ),
      );
    } else {
      for (final item in loadedItems) {
        _itemRows.add(
          _DraftItemRow(
            description: item.description,
            sqFeet: item.sqFeet.toString(),
            unit: productUnits.contains(item.unit) ? item.unit : productUnits.first,
            unitPrice: item.unitPrice.toString(),
          ),
        );
      }
    }

    setState(() {
      _editingInvoice = inv;
      _savedInvoiceResult = null;
      _savedItemsResult = const [];
      _showHistory = false;
      _wizardStep = 0;
      _formError = null;
      _invoiceNumberCtrl.text = inv.invoiceNumber;
      _date = inv.date;
      _customerId = inv.customerId;
      _customerNameCtrl.text = inv.customerName;
      _customerPhoneCtrl.text = inv.customerPhone;
      _customerAddressCtrl.text = inv.customerAddress;
      _customerPincodeCtrl.text = inv.customerPincode;
      _workSiteCtrl.text = inv.workSiteAddress;
      _saveNewCustomer = false;
      _discountCtrl.text = inv.discount.toStringAsFixed(2);
      _labourCtrl.text = inv.labourCharges.toStringAsFixed(2);
      _transportCtrl.text = inv.transportCharges.toStringAsFixed(2);
      _advanceCtrl.text = inv.advancePaid.toStringAsFixed(2);
      _notesCtrl.text = inv.notes;
    });
  }

  List<InvoiceItem> _buildDraftItems() {
    final list = <InvoiceItem>[];
    for (var i = 0; i < _itemRows.length; i++) {
      final r = _itemRows[i];
      final sq = parseNonNegative(r.sqCtrl.text);
      final rate = parseNonNegative(r.rateCtrl.text);
      final safeSq = sq <= 0 ? 0.01 : sq;
      list.add(
        InvoiceItem(
          order: i,
          description: r.descCtrl.text.trim(),
          sqFeet: safeSq,
          unit: r.unit,
          unitPrice: rate,
          lineTotal: round2(safeSq * rate),
        ),
      );
    }
    return list;
  }

  InvoiceCalculationResult _computeDraftCalc() {
    final items = _buildDraftItems();
    final adv = parseNonNegative(_advanceCtrl.text);
    final existingExtraPaid = _editingInvoice != null
        ? math.max(0.0, _editingInvoice!.paidAmount - _editingInvoice!.advancePaid)
        : 0.0;
    return calculateInvoiceTotals(
      items,
      parseNonNegative(_discountCtrl.text),
      round2(adv + existingExtraPaid),
      parseNonNegative(_labourCtrl.text),
      parseNonNegative(_transportCtrl.text),
    );
  }

  Invoice _buildPreviewInvoiceModel(InvoiceCalculationResult calc) {
    return Invoice(
      id: _editingInvoice?.id ?? _draftInvoiceId,
      ownerId: widget.appState.user?.uid ?? '',
      invoiceNumber: _invoiceNumberCtrl.text.trim(),
      date: _date,
      customerId: _customerId,
      customerName: _customerNameCtrl.text.trim(),
      customerPhone: _customerPhoneCtrl.text.trim(),
      customerAddress: _customerAddressCtrl.text.trim(),
      customerPincode: _customerPincodeCtrl.text.trim(),
      workSiteAddress: _workSiteCtrl.text.trim(),
      itemCount: calc.items.length,
      items: calc.items,
      subtotal: calc.subtotal,
      discount: calc.discount,
      labourCharges: calc.labourCharges,
      transportCharges: calc.transportCharges,
      total: calc.total,
      advancePaid: parseNonNegative(_advanceCtrl.text),
      paidAmount: calc.paidAmount,
      balanceDue: calc.balanceDue,
      paymentStatus: calc.paymentStatus,
      status: _editingInvoice?.status ?? 'active',
      voidReason: _editingInvoice?.voidReason ?? '',
      notes: _notesCtrl.text.trim(),
    );
  }

  bool _validateStep(int step) {
    if (step == 0) {
      if (_invoiceNumberCtrl.text.trim().isEmpty) {
        setState(() => _formError = 'Invoice number is required.');
        return false;
      }
      if (_customerNameCtrl.text.trim().isEmpty) {
        setState(() => _formError = 'Customer name is required.');
        return false;
      }
      if (_editingInvoice == null &&
          _customerId.isEmpty &&
          _saveNewCustomer &&
          !BlueprintLimits.pincodePattern
              .hasMatch(_customerPincodeCtrl.text.trim())) {
        setState(
          () => _formError =
              'Enter a valid 6-digit pincode to save this customer to Directory (or uncheck saving to Directory).',
        );
        return false;
      }
    } else if (step == 1) {
      if (_itemRows.isEmpty) {
        setState(() => _formError = 'Add at least one material line.');
        return false;
      }
      for (final r in _itemRows) {
        if (r.descCtrl.text.trim().isEmpty) {
          setState(() => _formError = 'Enter a Material Name for all rows.');
          return false;
        }
        if (parseNonNegative(r.sqCtrl.text) <= 0) {
          setState(() => _formError = 'Sq. Feet / Quantity must be > 0.');
          return false;
        }
      }
    }
    setState(() => _formError = null);
    return true;
  }

  Future<void> _saveInvoice() async {
    if (!_validateStep(0) || !_validateStep(1)) return;
    final app = widget.appState;
    final uid = app.user?.uid;
    if (uid == null) return;

    final calc = _computeDraftCalc();
    final adv = parseNonNegative(_advanceCtrl.text);

    setState(() {
      _saving = true;
      _formError = null;
    });

    try {
      if (_editingInvoice == null) {
        final res = await app.firestoreService.createNormalInvoice(
          uid: uid,
          invoiceId: _draftInvoiceId,
          advancePaymentId: _draftAdvancePayId,
          invoiceNumber: _invoiceNumberCtrl.text.trim(),
          date: _date,
          customerId: _customerId,
          customerName: _customerNameCtrl.text.trim(),
          customerPhone: _customerPhoneCtrl.text.trim(),
          customerAddress: _customerAddressCtrl.text.trim(),
          customerPincode: _customerPincodeCtrl.text.trim(),
          workSiteAddress: _workSiteCtrl.text.trim(),
          saveNewCustomer: _saveNewCustomer,
          items: calc.items,
          discount: calc.discount,
          labourCharges: calc.labourCharges,
          transportCharges: calc.transportCharges,
          advancePaid: adv,
          advanceMethod: _advanceMethod,
          notes: _notesCtrl.text.trim(),
        );
        _invoiceNumberCtrl.text = res.invoiceNumber;
        _customerId = res.customerId;
        final saved = _buildPreviewInvoiceModel(calc);
        setState(() {
          _savedInvoiceResult = Invoice(
            id: res.invoiceId,
            ownerId: uid,
            invoiceNumber: res.invoiceNumber,
            date: saved.date,
            customerId: res.customerId,
            customerName: saved.customerName,
            customerPhone: saved.customerPhone,
            customerAddress: saved.customerAddress,
            customerPincode: saved.customerPincode,
            workSiteAddress: saved.workSiteAddress,
            itemCount: calc.items.length,
            items: calc.items,
            subtotal: calc.subtotal,
            discount: calc.discount,
            labourCharges: calc.labourCharges,
            transportCharges: calc.transportCharges,
            total: calc.total,
            advancePaid: adv,
            paidAmount: calc.paidAmount,
            balanceDue: calc.balanceDue,
            paymentStatus: calc.paymentStatus,
            notes: saved.notes,
          );
          _savedItemsResult = calc.items;
          _wizardStep = 4;
        });
        app.notify('Invoice ${res.invoiceNumber} saved.');
      } else {
        await app.firestoreService.updateNormalInvoice(
          uid: uid,
          existingInvoice: _editingInvoice!,
          invoiceNumber: _invoiceNumberCtrl.text.trim(),
          date: _date,
          customerId: _customerId,
          customerName: _customerNameCtrl.text.trim(),
          customerPhone: _customerPhoneCtrl.text.trim(),
          customerAddress: _customerAddressCtrl.text.trim(),
          customerPincode: _customerPincodeCtrl.text.trim(),
          workSiteAddress: _workSiteCtrl.text.trim(),
          items: calc.items,
          discount: calc.discount,
          labourCharges: calc.labourCharges,
          transportCharges: calc.transportCharges,
          advancePaid: adv,
          notes: _notesCtrl.text.trim(),
        );
        setState(() {
          _savedInvoiceResult = _buildPreviewInvoiceModel(calc);
          _savedItemsResult = calc.items;
          _wizardStep = 4;
        });
        app.notify('Invoice ${_invoiceNumberCtrl.text.trim()} updated.');
      }
    } catch (e) {
      setState(
        () => _formError = e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _previewHistoryInvoice(Invoice inv) async {
    final app = widget.appState;
    List<InvoiceItem> items = inv.items;
    try {
      items = await app.firestoreService.getInvoiceItems(
        inv.id,
        fallbackItems: inv.items,
      );
    } catch (_) {}

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: NetzoneColors.bgLight,
        insetPadding: const EdgeInsets.all(12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760, maxHeight: 820),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: const BoxDecoration(
                  color: NetzoneColors.navyPrimary,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Invoice ${inv.invoiceNumber}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => shareInvoicePdf(
                        invoice: inv,
                        settings: app.settings,
                        itemsOverride: items,
                      ),
                      icon: const Icon(Icons.share_rounded, color: Colors.white),
                      tooltip: 'Share / Save PDF',
                    ),
                    IconButton(
                      onPressed: () => printInvoicePdf(
                        invoice: inv,
                        settings: app.settings,
                        itemsOverride: items,
                      ),
                      icon: const Icon(Icons.print_rounded, color: Colors.white),
                      tooltip: 'Print PDF',
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: InvoiceSheetWidget(
                    invoice: inv,
                    items: items,
                    settings: app.settings,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exportPdfFromHistory(Invoice inv, {required bool printMode}) async {
    final app = widget.appState;
    try {
      final items = await app.firestoreService.getInvoiceItems(
        inv.id,
        fallbackItems: inv.items,
      );
      if (printMode) {
        await printInvoicePdf(
          invoice: inv,
          settings: app.settings,
          itemsOverride: items,
        );
      } else {
        await shareInvoicePdf(
          invoice: inv,
          settings: app.settings,
          itemsOverride: items,
        );
      }
    } catch (e) {
      app.notify(
        'PDF error: ${e.toString().replaceFirst('Exception: ', '')}',
        isError: true,
      );
    }
  }

  Future<void> _voidInvoice(Invoice inv) async {
    final reason = await showVoidReasonDialog(
      context,
      invoiceNumber: inv.invoiceNumber,
    );
    if (reason == null) return;
    final uid = widget.appState.user?.uid;
    if (uid == null) return;
    try {
      await widget.appState.firestoreService
          .voidNormalInvoice(uid, inv.id, reason);
      widget.appState.notify('Invoice ${inv.invoiceNumber} voided.');
    } catch (e) {
      widget.appState.notify(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  Future<void> _deleteVoidedInvoice(Invoice inv) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete Voided Invoice',
      message:
          'Permanently delete voided invoice ${inv.invoiceNumber} and its linked payment records? This cannot be undone.',
      confirmLabel: 'Delete Permanently',
      isDanger: true,
    );
    if (!ok) return;
    final uid = widget.appState.user?.uid;
    if (uid == null) return;
    try {
      await widget.appState.firestoreService.deleteInvoiceAndPayments(uid, inv);
      widget.appState.notify('Invoice ${inv.invoiceNumber} deleted.');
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

    return Column(
      children: [
        Container(
          color: NetzoneColors.cardWhite,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(
                      value: false,
                      icon: const Icon(Icons.edit_document, size: 17),
                      label: Text(_editingInvoice == null
                          ? 'Create Invoice'
                          : 'Edit ${_editingInvoice!.invoiceNumber}'),
                    ),
                    ButtonSegment(
                      value: true,
                      icon: const Icon(Icons.history_rounded, size: 17),
                      label: Text('History (${app.invoices.length})'),
                    ),
                  ],
                  selected: {_showHistory},
                  onSelectionChanged: (s) =>
                      setState(() => _showHistory = s.first),
                ),
              ),
              if (!_showHistory && _editingInvoice != null) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => setState(_resetDraft),
                  child: const Text('Cancel Edit'),
                ),
              ],
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _showHistory ? _buildHistoryView() : _buildWizardView(),
        ),
      ],
    );
  }

  Widget _buildWizardView() {
    final app = widget.appState;
    final sym = app.settings.currencySymbol;
    final calc = _computeDraftCalc();
    final previewInv = _buildPreviewInvoiceModel(calc);
    const stepLabels = [
      'Customer',
      'Materials',
      'Charges',
      'Preview',
      'Save & PDF',
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Step Indicator
        SizedBox(
          height: 42,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: stepLabels.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, idx) {
              final active = _wizardStep == idx;
              final done = _wizardStep > idx;
              return InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  if (idx <= _wizardStep ||
                      (_wizardStep == 0 && _validateStep(0)) ||
                      (_wizardStep == 1 && _validateStep(1))) {
                    setState(() => _wizardStep = idx);
                  }
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: active
                        ? NetzoneColors.navyPrimary
                        : (done ? NetzoneColors.blueLight : Colors.white),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: active
                          ? NetzoneColors.navyPrimary
                          : NetzoneColors.borderSubtle,
                    ),
                  ),
                  child: Text(
                    '${idx + 1}. ${stepLabels[idx]}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: active
                          ? Colors.white
                          : NetzoneColors.navyPrimary,
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 14),

        if (_formError != null) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFEE2E2),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFFCA5A5)),
            ),
            child: Text(
              _formError!,
              style: const TextStyle(
                fontSize: 12.5,
                color: NetzoneColors.statusError,
              ),
            ),
          ),
        ],

        // Step Content
        if (_wizardStep == 0) _buildStep1Customer(app),
        if (_wizardStep == 1) _buildStep2Materials(sym),
        if (_wizardStep == 2) _buildStep3Charges(sym, calc),
        if (_wizardStep == 3)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InvoiceSheetWidget(
                invoice: previewInv,
                items: calc.items,
                settings: app.settings,
              ),
            ],
          ),
        if (_wizardStep == 4) _buildStep5SaveAndExport(sym, calc, previewInv),

        const SizedBox(height: 16),

        // Wizard Navigation Buttons
        if (_wizardStep < 4)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (_wizardStep > 0)
                OutlinedButton.icon(
                  onPressed: () => setState(() => _wizardStep--),
                  icon: const Icon(Icons.arrow_back_rounded, size: 17),
                  label: const Text('Back'),
                )
              else
                const SizedBox.shrink(),
              ElevatedButton.icon(
                onPressed: () {
                  if (_wizardStep == 0 && !_validateStep(0)) return;
                  if (_wizardStep == 1 && !_validateStep(1)) return;
                  setState(() => _wizardStep++);
                },
                icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                label: Text(_wizardStep == 3 ? 'Proceed to Save' : 'Next Step'),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildStep1Customer(AppState app) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Step 1: Invoice & Customer Details',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: NetzoneColors.navyPrimary,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _invoiceNumberCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Invoice Number *',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: () async {
                      final picked =
                          await pickDateIsoDialog(context, initialIso: _date);
                      if (picked != null) setState(() => _date = picked);
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Invoice Date *',
                        suffixIcon: Icon(Icons.calendar_today_rounded, size: 17),
                      ),
                      child: Text(formatDisplayDate(_date)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _customerId.isEmpty
                  ? ''
                  : (app.customers.any((c) => c.id == _customerId)
                      ? _customerId
                      : ''),
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Choose Existing Customer (or enter new below)',
              ),
              items: [
                const DropdownMenuItem(
                  value: '',
                  child: Text('+ New Customer Entry'),
                ),
                for (final c in app.customers)
                  DropdownMenuItem(
                    value: c.id,
                    child: Text(
                      '${c.name}${c.phone.isNotEmpty ? ' (${c.phone})' : ''}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (cid) {
                setState(() {
                  if (cid == null || cid.isEmpty) {
                    _customerId = '';
                    _saveNewCustomer = true;
                  } else {
                    final c = app.customers.firstWhere((e) => e.id == cid);
                    _customerId = c.id;
                    _customerNameCtrl.text = c.name;
                    _customerPhoneCtrl.text = c.phone;
                    _customerAddressCtrl.text = c.address;
                    _customerPincodeCtrl.text = c.pincode;
                    _saveNewCustomer = false;
                  }
                });
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _customerNameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Customer Name *'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _customerPhoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone Number'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _customerPincodeCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: const InputDecoration(
                      labelText: '6-Digit Pincode',
                      counterText: '',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _customerAddressCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Billing Address'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _workSiteCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Work Site Address (Optional)',
                hintText: 'If installation site differs from billing address',
              ),
            ),
            if (_editingInvoice == null && _customerId.isEmpty) ...[
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _saveNewCustomer,
                onChanged: (v) => setState(() => _saveNewCustomer = v == true),
                title: const Text(
                  'Save as new customer in Customer Directory',
                  style: TextStyle(fontSize: 13),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStep2Materials(String sym) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Step 2: Material Lines (${_itemRows.length}/${BlueprintLimits.maxItems})',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: NetzoneColors.navyPrimary,
                    ),
                  ),
                ),
                if (_itemRows.length < BlueprintLimits.maxItems)
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _itemRows.add(
                          _DraftItemRow(
                            description: '',
                            sqFeet: '1',
                            unit: productUnits.first,
                            unitPrice: '0',
                          ),
                        );
                      });
                    },
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text('Add Row'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < _itemRows.length; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: NetzoneColors.bgLight,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: NetzoneColors.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Item #${i + 1}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: NetzoneColors.navyPrimary,
                          ),
                        ),
                        const Spacer(),
                        if (_itemRows.length > 1)
                          IconButton(
                            onPressed: () {
                              setState(() {
                                _itemRows[i].dispose();
                                _itemRows.removeAt(i);
                              });
                            },
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 19,
                              color: NetzoneColors.statusError,
                            ),
                            tooltip: 'Remove item',
                          ),
                      ],
                    ),
                    TextField(
                      controller: _itemRows[i].descCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Material Name *',
                        hintText: 'e.g., Pleated Mosquito Mesh',
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 32,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (final s in invoiceProductSuggestions)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ActionChip(
                                label: Text(
                                  s,
                                  style: const TextStyle(fontSize: 11),
                                ),
                                onPressed: () => setState(
                                  () => _itemRows[i].descCtrl.text = s,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _itemRows[i].sqCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            onChanged: (v) {
                              final clean = sanitizeDecimalInput(v);
                              if (clean != v) {
                                _itemRows[i].sqCtrl.value = TextEditingValue(
                                  text: clean,
                                  selection: TextSelection.collapsed(
                                      offset: clean.length),
                                );
                              }
                              setState(() {});
                            },
                            decoration: const InputDecoration(
                              labelText: 'Sq. Feet / Qty',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue:
                                productUnits.contains(_itemRows[i].unit)
                                    ? _itemRows[i].unit
                                    : productUnits.first,
                            decoration: const InputDecoration(labelText: 'Unit'),
                            items: productUnits
                                .map((u) =>
                                    DropdownMenuItem(value: u, child: Text(u)))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => _itemRows[i].unit = v);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _itemRows[i].rateCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: 'Rate ($sym)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        'Line Total: ${formatCurrency(round2(parseNonNegative(_itemRows[i].sqCtrl.text) * parseNonNegative(_itemRows[i].rateCtrl.text)), sym)}',
                        style: NetzoneTheme.monoNum.copyWith(
                          fontSize: 13,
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
      ),
    );
  }

  Widget _buildStep3Charges(String sym, InvoiceCalculationResult calc) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Step 3: Charges, Discount & Advance Payment',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: NetzoneColors.navyPrimary,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: 165,
                  child: TextField(
                    controller: _discountCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(labelText: 'Discount ($sym)'),
                  ),
                ),
                SizedBox(
                  width: 165,
                  child: TextField(
                    controller: _labourCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration:
                        InputDecoration(labelText: 'Labour Charges ($sym)'),
                  ),
                ),
                SizedBox(
                  width: 165,
                  child: TextField(
                    controller: _transportCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration:
                        InputDecoration(labelText: 'Transport ($sym)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _advanceCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration:
                        InputDecoration(labelText: 'Advance Paid ($sym)'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _advanceMethod,
                    decoration:
                        const InputDecoration(labelText: 'Advance Method'),
                    items: paymentMethods
                        .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _advanceMethod = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Invoice Notes / Terms',
                hintText: 'e.g., 1-year warranty on pleated mesh fittings.',
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: NetzoneColors.navyPrimary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  _sumLine('Subtotal', formatCurrency(calc.subtotal, sym)),
                  if (calc.discount > 0)
                    _sumLine('Discount', '- ${formatCurrency(calc.discount, sym)}'),
                  if (calc.labourCharges > 0)
                    _sumLine(
                        'Labour', '+ ${formatCurrency(calc.labourCharges, sym)}'),
                  if (calc.transportCharges > 0)
                    _sumLine('Transport',
                        '+ ${formatCurrency(calc.transportCharges, sym)}'),
                  const Divider(color: Colors.white24, height: 14),
                  _sumLine('Grand Total', formatCurrency(calc.total, sym),
                      bold: true),
                  _sumLine('Paid Total', formatCurrency(calc.paidAmount, sym)),
                  _sumLine(
                    'Balance Due',
                    formatCurrency(calc.balanceDue, sym),
                    bold: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sumLine(String label, String val, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: bold ? Colors.white : NetzoneColors.textMutedDark,
              fontSize: bold ? 14 : 12.5,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
          Text(
            val,
            style: NetzoneTheme.monoNum.copyWith(
              color: Colors.white,
              fontSize: bold ? 14.5 : 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep5SaveAndExport(
    String sym,
    InvoiceCalculationResult calc,
    Invoice previewInv,
  ) {
    final app = widget.appState;
    final saved = _savedInvoiceResult;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (saved == null) ...[
              const Text(
                'Step 5: Confirm & Save Invoice',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: NetzoneColors.navyPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Invoice #${previewInv.invoiceNumber} • ${previewInv.customerName}\n'
                '${calc.items.length} item(s) • Grand Total: ${formatCurrency(calc.total, sym)} • Balance Due: ${formatCurrency(calc.balanceDue, sym)}',
                style: const TextStyle(
                  fontSize: 13,
                  color: NetzoneColors.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  OutlinedButton.icon(
                    onPressed:
                        _saving ? null : () => setState(() => _wizardStep = 3),
                    icon: const Icon(Icons.arrow_back_rounded, size: 17),
                    label: const Text('Back to Preview'),
                  ),
                  ElevatedButton.icon(
                    onPressed: _saving ? null : _saveInvoice,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.cloud_upload_rounded, size: 18),
                    label: Text(_saving
                        ? 'Saving to Firebase...'
                        : (_editingInvoice == null
                            ? 'Save Invoice'
                            : 'Save Changes')),
                  ),
                ],
              ),
            ] else ...[
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD1FAE5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      color: NetzoneColors.statusSuccess,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Invoice ${saved.invoiceNumber} Saved!',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: NetzoneColors.navyPrimary,
                          ),
                        ),
                        Text(
                          '${saved.customerName} • Total ${formatCurrency(saved.total, sym)}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: NetzoneColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => shareInvoicePdf(
                      invoice: saved,
                      settings: app.settings,
                      itemsOverride: _savedItemsResult,
                    ),
                    icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                    label: const Text('Download / Share PDF'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => printInvoicePdf(
                      invoice: saved,
                      settings: app.settings,
                      itemsOverride: _savedItemsResult,
                    ),
                    icon: const Icon(Icons.print_rounded, size: 18),
                    label: const Text('Print Invoice'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => setState(_resetDraft),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('New Invoice'),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _showHistory = true),
                    child: const Text('View History'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryView() {
    final app = widget.appState;
    final sym = app.settings.currencySymbol;
    final q = _historyQuery.trim().toLowerCase();

    final filtered = app.invoices.where((inv) {
      if (_recordFilter == 'active' && !isInvoiceActive(inv)) return false;
      if (_recordFilter == 'voided' && isInvoiceActive(inv)) return false;
      if (_paymentFilter != 'all' && inv.paymentStatus != _paymentFilter) {
        return false;
      }
      if (_historyMonth != 'all' && !inv.date.startsWith(_historyMonth)) {
        return false;
      }
      if (q.isEmpty) return true;
      return inv.invoiceNumber.toLowerCase().contains(q) ||
          inv.customerName.toLowerCase().contains(q) ||
          inv.customerPhone.toLowerCase().contains(q) ||
          inv.workSiteAddress.toLowerCase().contains(q);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            SizedBox(
              width: 260,
              child: TextField(
                controller: _historySearchCtrl,
                onChanged: (v) => setState(() => _historyQuery = v),
                decoration: const InputDecoration(
                  hintText: 'Search invoice #, customer, phone...',
                  prefixIcon: Icon(Icons.search_rounded, size: 19),
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await pickMonthIsoDialog(
                  context,
                  initialMonth: _historyMonth == 'all'
                      ? currentMonthISO()
                      : _historyMonth,
                );
                if (picked != null) setState(() => _historyMonth = picked);
              },
              icon: const Icon(Icons.calendar_month_rounded, size: 17),
              label: Text(
                _historyMonth == 'all'
                    ? 'All Months'
                    : formatMonthLabel(_historyMonth),
              ),
            ),
            if (_historyMonth != 'all')
              TextButton(
                onPressed: () => setState(() => _historyMonth = 'all'),
                child: const Text('All Months'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final st in ['all', 'paid', 'partial', 'unpaid'])
              ChoiceChip(
                label: Text(st[0].toUpperCase() + st.substring(1)),
                selected: _paymentFilter == st,
                onSelected: (_) => setState(() => _paymentFilter = st),
              ),
            const SizedBox(width: 8),
            for (final rec in ['active', 'voided', 'all'])
              ChoiceChip(
                label: Text(
                  rec == 'active'
                      ? 'Active'
                      : (rec == 'voided' ? 'Voided' : 'All Records'),
                ),
                selected: _recordFilter == rec,
                onSelected: (_) => setState(() => _recordFilter = rec),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          const EmptyStateCard(
            icon: Icons.receipt_long_outlined,
            title: 'No Matching Invoices',
            subtitle: 'Adjust filters or create a new Normal Invoice.',
          )
        else
          for (final inv in filtered)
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
                                Wrap(
                                  spacing: 8,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      inv.invoiceNumber,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: NetzoneColors.navyPrimary,
                                      ),
                                    ),
                                    PaymentStatusBadge(
                                      status: isInvoiceActive(inv)
                                          ? inv.paymentStatus
                                          : 'voided',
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
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                formatCurrency(inv.total, sym),
                                style: NetzoneTheme.monoNum.copyWith(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: NetzoneColors.navyPrimary,
                                ),
                              ),
                              if (inv.balanceDue > 0 && isInvoiceActive(inv))
                                Text(
                                  'Due: ${formatCurrency(inv.balanceDue, sym)}',
                                  style: NetzoneTheme.monoNum.copyWith(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: NetzoneColors.statusError,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                      if (inv.status == 'voided' && inv.voidReason.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'Void Reason: ${inv.voidReason}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: NetzoneColors.statusError,
                            ),
                          ),
                        ),
                      const Divider(height: 16),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _previewHistoryInvoice(inv),
                            icon: const Icon(Icons.visibility_outlined, size: 16),
                            label: const Text('Preview'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () =>
                                _exportPdfFromHistory(inv, printMode: false),
                            icon: const Icon(Icons.share_rounded, size: 16),
                            label: const Text('PDF'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () =>
                                _exportPdfFromHistory(inv, printMode: true),
                            icon: const Icon(Icons.print_outlined, size: 16),
                            label: const Text('Print'),
                          ),
                          if (isInvoiceActive(inv)) ...[
                            OutlinedButton.icon(
                              onPressed: () => _startEditingInvoice(inv),
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              label: const Text('Edit'),
                            ),
                            TextButton.icon(
                              onPressed: () => _voidInvoice(inv),
                              icon: const Icon(
                                Icons.block_rounded,
                                size: 16,
                                color: NetzoneColors.statusError,
                              ),
                              label: const Text(
                                'Void',
                                style: TextStyle(color: NetzoneColors.statusError),
                              ),
                            ),
                          ] else
                            TextButton.icon(
                              onPressed: () => _deleteVoidedInvoice(inv),
                              icon: const Icon(
                                Icons.delete_forever_rounded,
                                size: 17,
                                color: NetzoneColors.statusError,
                              ),
                              label: const Text(
                                'Delete Permanently',
                                style: TextStyle(color: NetzoneColors.statusError),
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

class _DraftItemRow {
  final TextEditingController descCtrl;
  final TextEditingController sqCtrl;
  final TextEditingController rateCtrl;
  String unit;

  _DraftItemRow({
    required String description,
    required String sqFeet,
    required this.unit,
    required String unitPrice,
  })  : descCtrl = TextEditingController(text: description),
        sqCtrl = TextEditingController(text: sqFeet),
        rateCtrl = TextEditingController(text: unitPrice);

  void dispose() {
    descCtrl.dispose();
    sqCtrl.dispose();
    rateCtrl.dispose();
  }
}
