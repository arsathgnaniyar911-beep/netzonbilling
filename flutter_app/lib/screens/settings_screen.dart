import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../firebase_options.dart';
import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../state/app_state.dart';
import '../theme/netzone_theme.dart';
import '../utils/format.dart';
import '../utils/image_utils.dart';
import '../widgets/confirm_dialog.dart';

class SettingsScreen extends StatefulWidget {
  final AppState appState;

  const SettingsScreen({super.key, required this.appState});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final ImagePicker _picker = ImagePicker();

  // Business profile controllers
  late TextEditingController _bizNameCtrl;
  late TextEditingController _addressCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _emailCtrl;
  late TextEditingController _prefixCtrl;
  late TextEditingController _symCtrl;
  late TextEditingController _codeCtrl;
  bool _savingProfile = false;

  // Logo editor state
  Uint8List? _pendingLogoRawBytes;
  ProcessedLogoResult? _processedLogoPreview;
  int _logoThreshold = 38;
  bool _logoTrimMargins = true;
  bool _processingLogo = false;
  bool _savingLogo = false;

  // Signature editor state
  Uint8List? _pendingSigRawBytes;
  ProcessedSignatureResult? _processedSigPreview;
  int _sigRotation = 0;
  bool _sigMakeTransparent = true;
  int _sigSensitivity = 55;
  bool _sigExtractDarkFrame = true;
  bool _processingSig = false;
  bool _savingSig = false;
  late TextEditingController _sigNameCtrl;
  late TextEditingController _sigDesigCtrl;

  // Bank details controllers
  bool _showBankOnInvoice = false;
  bool _revealAccountNumber = false;
  late TextEditingController _bankHolderCtrl;
  late TextEditingController _bankNameCtrl;
  late TextEditingController _bankBranchCtrl;
  late TextEditingController _bankAccCtrl;
  late TextEditingController _bankIfscCtrl;
  late TextEditingController _bankUpiCtrl;
  bool _savingBank = false;

  // QR code state
  bool _showQrOnInvoice = false;
  String _qrMode = 'uploaded';
  String _qrPreviewDataUrl = '';
  late TextEditingController _qrUpiCtrl;
  late TextEditingController _qrPayeeCtrl;
  bool _savingQr = false;

  // Backup & Cleanup state
  bool _exportingBackup = false;
  List<FlaggedTestCandidate>? _flaggedCandidates;

  @override
  void initState() {
    super.initState();
    _syncControllersFromSettings();
  }

  void _syncControllersFromSettings() {
    final s = widget.appState.settings;
    _bizNameCtrl = TextEditingController(text: s.businessName);
    _addressCtrl = TextEditingController(text: s.address);
    _phoneCtrl = TextEditingController(text: s.phone);
    _emailCtrl = TextEditingController(text: s.email);
    _prefixCtrl = TextEditingController(text: s.invoicePrefix);
    _symCtrl = TextEditingController(text: s.currencySymbol);
    _codeCtrl = TextEditingController(text: s.currencyCode);

    _sigNameCtrl = TextEditingController(text: s.signatoryName);
    _sigDesigCtrl = TextEditingController(text: s.signatoryDesignation);

    _showBankOnInvoice = s.showBankDetailsOnInvoice;
    _bankHolderCtrl = TextEditingController(text: s.bankAccountHolder);
    _bankNameCtrl = TextEditingController(text: s.bankName);
    _bankBranchCtrl = TextEditingController(text: s.bankBranchName);
    _bankAccCtrl = TextEditingController(text: s.bankAccountNumber);
    _bankIfscCtrl = TextEditingController(text: s.bankIfscCode);
    _bankUpiCtrl = TextEditingController(text: s.bankUpiId);

    _showQrOnInvoice = s.showQrOnInvoice;
    _qrMode = s.qrCodeMode.isNotEmpty ? s.qrCodeMode : 'uploaded';
    _qrPreviewDataUrl = s.qrCodeUrl;
    _qrUpiCtrl = TextEditingController(
      text: s.qrUpiId.isNotEmpty ? s.qrUpiId : s.bankUpiId,
    );
    _qrPayeeCtrl = TextEditingController(
      text: s.qrPayeeName.isNotEmpty
          ? s.qrPayeeName
          : (s.bankAccountHolder.isNotEmpty ? s.bankAccountHolder : s.businessName),
    );
  }

  @override
  void dispose() {
    _bizNameCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _prefixCtrl.dispose();
    _symCtrl.dispose();
    _codeCtrl.dispose();
    _sigNameCtrl.dispose();
    _sigDesigCtrl.dispose();
    _bankHolderCtrl.dispose();
    _bankNameCtrl.dispose();
    _bankBranchCtrl.dispose();
    _bankAccCtrl.dispose();
    _bankIfscCtrl.dispose();
    _bankUpiCtrl.dispose();
    _qrUpiCtrl.dispose();
    _qrPayeeCtrl.dispose();
    super.dispose();
  }

  // --- Logo Actions ---

  Future<void> _pickLogoImage() async {
    try {
      final file = await _picker.pickImage(source: ImageSource.gallery);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      _pendingLogoRawBytes = bytes;
      await _reprocessLogo();
    } catch (e) {
      widget.appState.notify(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  Future<void> _reprocessLogo() async {
    final bytes = _pendingLogoRawBytes;
    if (bytes == null) return;
    setState(() => _processingLogo = true);
    try {
      final result = await processUploadedLogoBytes(
        bytes,
        bgThreshold: _logoThreshold,
        trimTransparentMargin: _logoTrimMargins,
      );
      if (mounted) setState(() => _processedLogoPreview = result);
    } catch (e) {
      widget.appState.notify(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _processingLogo = false);
    }
  }

  Future<void> _saveProcessedLogo() async {
    final uid = widget.appState.user?.uid;
    final preview = _processedLogoPreview;
    if (uid == null || preview == null) return;
    setState(() => _savingLogo = true);
    try {
      await widget.appState.firestoreService.updateBusinessLogo(
        uid,
        preview.originalDataUrl,
        preview.whiteDataUrl,
      );
      if (mounted) {
        setState(() {
          _pendingLogoRawBytes = null;
          _processedLogoPreview = null;
        });
      }
      widget.appState.notify('Company logo updated in cloud settings.');
    } catch (e) {
      widget.appState.notify(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _savingLogo = false);
    }
  }

  Future<void> _restoreDefaultLogo() async {
    final uid = widget.appState.user?.uid;
    if (uid == null) return;
    setState(() => _savingLogo = true);
    try {
      await widget.appState.firestoreService.updateBusinessLogo(uid, '', '');
      if (mounted) {
        setState(() {
          _pendingLogoRawBytes = null;
          _processedLogoPreview = null;
        });
      }
      widget.appState.notify('Restored official Netzone logo.');
    } catch (e) {
      widget.appState.notify(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _savingLogo = false);
    }
  }

  // --- Signature Actions ---

  Future<void> _pickSignatureImage() async {
    try {
      final file = await _picker.pickImage(source: ImageSource.gallery);
      if (file == null) return;
      _pendingSigRawBytes = await file.readAsBytes();
      _sigRotation = 0;
      await _reprocessSignature();
    } catch (e) {
      widget.appState.notify(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  Future<void> _loadAttachedSignatureAsset() async {
    try {
      _pendingSigRawBytes =
          await loadBundledAssetBytes(attachedSignatureAssetPath);
      _sigRotation = 0;
      await _reprocessSignature();
    } catch (e) {
      widget.appState.notify(
        'Could not load attached signature: $e',
        isError: true,
      );
    }
  }

  Future<void> _reprocessSignature() async {
    final bytes = _pendingSigRawBytes;
    if (bytes == null) return;
    setState(() => _processingSig = true);
    try {
      final result = await processSignatureBytes(
        bytes,
        rotationDeg: _sigRotation,
        makeTransparent: _sigMakeTransparent,
        bgSensitivity: _sigSensitivity,
        extractInnerWhiteCanvas: _sigExtractDarkFrame,
      );
      if (mounted) setState(() => _processedSigPreview = result);
    } catch (e) {
      widget.appState.notify(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _processingSig = false);
    }
  }

  Future<void> _saveSignature() async {
    final uid = widget.appState.user?.uid;
    if (uid == null) return;
    setState(() => _savingSig = true);
    try {
      if (_processedSigPreview != null) {
        await widget.appState.firestoreService.updateBusinessSignature(
          uid,
          signatureUrl: _processedSigPreview!.dataUrl,
          signatoryName: _sigNameCtrl.text.trim(),
          signatoryDesignation: _sigDesigCtrl.text.trim(),
        );
        if (mounted) {
          setState(() {
            _pendingSigRawBytes = null;
            _processedSigPreview = null;
          });
        }
      } else {
        await widget.appState.firestoreService.updateSignatoryInfo(
          uid,
          signatoryName: _sigNameCtrl.text.trim(),
          signatoryDesignation: _sigDesigCtrl.text.trim(),
        );
      }
      widget.appState.notify('Signature & signatory details saved.');
    } catch (e) {
      widget.appState.notify(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _savingSig = false);
    }
  }

  Future<void> _clearSignature() async {
    final uid = widget.appState.user?.uid;
    if (uid == null) return;
    setState(() => _savingSig = true);
    try {
      await widget.appState.firestoreService.updateBusinessSignature(
        uid,
        signatureUrl: '',
        signatoryName: _sigNameCtrl.text.trim(),
        signatoryDesignation: _sigDesigCtrl.text.trim(),
      );
      widget.appState.notify('Signature removed.');
    } catch (e) {
      widget.appState.notify(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _savingSig = false);
    }
  }

  // --- Profile, Bank & QR Save ---

  Future<void> _saveBusinessProfile() async {
    final uid = widget.appState.user?.uid;
    if (uid == null) return;
    setState(() => _savingProfile = true);
    try {
      await widget.appState.firestoreService.updateBusinessSettings(
        uid,
        businessName: _bizNameCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        invoicePrefix: _prefixCtrl.text.trim(),
        currencySymbol: _symCtrl.text.trim(),
        currencyCode: _codeCtrl.text.trim(),
      );
      widget.appState.notify('Business profile saved.');
    } catch (e) {
      widget.appState.notify(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _saveBankDetails() async {
    final uid = widget.appState.user?.uid;
    if (uid == null) return;
    final acc = normalizeAccountNumber(_bankAccCtrl.text);
    final ifsc = normalizeIfscCode(_bankIfscCtrl.text);
    final upi = _bankUpiCtrl.text.trim();

    if (acc.isNotEmpty && !isValidAccountNumber(acc)) {
      widget.appState.notify(
        'Bank Account Number must be 6 to 25 alphanumeric characters.',
        isError: true,
      );
      return;
    }
    if (ifsc.isNotEmpty && !isValidIfscCode(ifsc)) {
      widget.appState.notify(
        'Invalid IFSC Code (e.g., HDFC0001234).',
        isError: true,
      );
      return;
    }
    if (upi.isNotEmpty && !isValidUpiId(upi)) {
      widget.appState.notify('Invalid UPI ID format.', isError: true);
      return;
    }

    setState(() => _savingBank = true);
    try {
      await widget.appState.firestoreService.updateBankDetails(
        uid,
        showBankDetailsOnInvoice: _showBankOnInvoice,
        bankAccountHolder: _bankHolderCtrl.text.trim(),
        bankName: _bankNameCtrl.text.trim(),
        bankBranchName: _bankBranchCtrl.text.trim(),
        bankAccountNumber: acc,
        bankIfscCode: ifsc,
        bankUpiId: upi,
      );
      widget.appState.notify('Bank details saved.');
    } catch (e) {
      widget.appState.notify(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _savingBank = false);
    }
  }

  Future<void> _pickQrImage() async {
    try {
      final file = await _picker.pickImage(source: ImageSource.gallery);
      if (file == null) return;
      final res = await processQrImageBytes(await file.readAsBytes());
      if (mounted) {
        setState(() {
          _qrMode = 'uploaded';
          _qrPreviewDataUrl = res.dataUrl;
        });
      }
    } catch (e) {
      widget.appState.notify(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  Future<void> _generateUpiQr() async {
    try {
      final res = await generateVerifiedUpiQr(
        upiId: _qrUpiCtrl.text,
        payeeName: _qrPayeeCtrl.text,
      );
      if (mounted) {
        setState(() {
          _qrMode = 'generated';
          _qrPreviewDataUrl = res.dataUrl;
        });
      }
      widget.appState.notify('Verified UPI QR generated! Tap Save QR to apply.');
    } catch (e) {
      widget.appState.notify(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  Future<void> _saveQrSettings() async {
    final uid = widget.appState.user?.uid;
    if (uid == null) return;
    setState(() => _savingQr = true);
    try {
      await widget.appState.firestoreService.updatePaymentQrSettings(
        uid,
        showQrOnInvoice: _showQrOnInvoice,
        qrCodeUrl: _qrPreviewDataUrl,
        qrCodeMode: _qrPreviewDataUrl.isEmpty ? '' : _qrMode,
        qrUpiId: _qrUpiCtrl.text.trim(),
        qrPayeeName: _qrPayeeCtrl.text.trim(),
      );
      widget.appState.notify('Payment QR settings saved.');
    } catch (e) {
      widget.appState.notify(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _savingQr = false);
    }
  }

  // --- Backup & Cleanup ---

  Future<void> _exportBackup() async {
    final uid = widget.appState.user?.uid;
    if (uid == null) return;
    setState(() => _exportingBackup = true);
    try {
      final jsonStr =
          await widget.appState.firestoreService.exportWorkspaceBackupJson(uid);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/netzone_backup_${todayISO()}.json');
      await file.writeAsString(jsonStr);
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Netzone Business Manager Cloud Backup (${todayISO()})',
      );
    } catch (e) {
      widget.appState.notify(
        'Backup export failed: ${e.toString().replaceFirst('Exception: ', '')}',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _exportingBackup = false);
    }
  }

  void _scanTestCandidates() {
    final app = widget.appState;
    final found = FirestoreService.findFlaggedTestCandidates(
      customers: app.customers,
      invoices: app.invoices,
      jobCostings: app.jobCostings,
      expenses: app.expenses,
      payments: app.payments,
    );
    setState(() => _flaggedCandidates = found);
  }

  Future<void> _deleteFlaggedCandidate(FlaggedTestCandidate c) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete Flagged Record',
      message:
          'Delete "${c.label}" from ${c.collection}?\n${c.dependentWarning}',
      confirmLabel: 'Delete',
      isDanger: true,
    );
    if (!ok) return;

    final app = widget.appState;
    final uid = app.user?.uid;
    if (uid == null) return;

    try {
      switch (c.collection) {
        case 'customers':
          await app.firestoreService.deleteCustomer(c.id);
          break;
        case 'invoices':
          final inv = app.invoices.firstWhere((e) => e.id == c.id);
          await app.firestoreService.deleteInvoiceAndPayments(uid, inv);
          break;
        case 'jobCostings':
          await app.firestoreService.deleteJobCosting(c.id);
          break;
        case 'expenses':
          await app.firestoreService.deleteExpense(c.id);
          break;
      }
      app.notify('Deleted flagged record.');
      _scanTestCandidates();
    } catch (e) {
      app.notify(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.appState;
    final s = app.settings;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 1. Company Logo
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Company Logo (Invoices & Reports)',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: NetzoneColors.navyPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    Container(
                      width: 140,
                      height: 82,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: NetzoneColors.navyPrimary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: buildBrandImageWidget(
                        _processedLogoPreview?.whiteDataUrl ?? s.logoWhiteUrl,
                        fallbackAsset: defaultWhiteLogoAssetPath,
                        fit: BoxFit.contain,
                      ),
                    ),
                    Container(
                      width: 140,
                      height: 82,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: NetzoneColors.borderSubtle),
                      ),
                      child: buildBrandImageWidget(
                        _processedLogoPreview?.originalDataUrl ?? s.logoUrl,
                        fallbackAsset: defaultLogoAssetPath,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _processingLogo ? null : _pickLogoImage,
                      icon: const Icon(Icons.upload_rounded, size: 18),
                      label: const Text('Pick Logo'),
                    ),
                    OutlinedButton(
                      onPressed: _savingLogo ? null : _restoreDefaultLogo,
                      child: const Text('Restore Official Logo'),
                    ),
                  ],
                ),
                if (_processedLogoPreview != null) ...[
                  const SizedBox(height: 12),
                  if (_processedLogoPreview!.warningReason != null)
                    Text(
                      _processedLogoPreview!.warningReason!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: NetzoneColors.statusWarning,
                      ),
                    ),
                  Row(
                    children: [
                      const Text('BG Sensitivity:', style: TextStyle(fontSize: 12)),
                      Expanded(
                        child: Slider(
                          value: _logoThreshold.toDouble(),
                          min: 12,
                          max: 110,
                          onChanged: (v) =>
                              setState(() => _logoThreshold = v.round()),
                          onChangeEnd: (_) => _reprocessLogo(),
                        ),
                      ),
                    ],
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _logoTrimMargins,
                    onChanged: (v) {
                      setState(() => _logoTrimMargins = v == true);
                      _reprocessLogo();
                    },
                    title: const Text('Trim transparent margins',
                        style: TextStyle(fontSize: 12.5)),
                  ),
                  ElevatedButton(
                    onPressed: _savingLogo ? null : _saveProcessedLogo,
                    child: Text(_savingLogo ? 'Saving...' : 'Apply & Save Logo'),
                  ),
                ],
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // 2. Business Profile
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Business Profile & Invoice Prefix',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: NetzoneColors.navyPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _bizNameCtrl,
                  decoration: const InputDecoration(labelText: 'Business Name *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _addressCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Business Address'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(labelText: 'Phone'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(labelText: 'Email'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _prefixCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(labelText: 'Invoice Prefix'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _symCtrl,
                        decoration: const InputDecoration(labelText: 'Currency Symbol'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _codeCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(labelText: 'Currency Code'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    onPressed: _savingProfile ? null : _saveBusinessProfile,
                    child:
                        Text(_savingProfile ? 'Saving...' : 'Save Profile'),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // 3. Authorized Signature
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Authorized Signature',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: NetzoneColors.navyPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  height: 92,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: NetzoneColors.borderSubtle),
                  ),
                  child: (_processedSigPreview?.dataUrl ?? s.signatureUrl)
                          .isNotEmpty
                      ? buildBrandImageWidget(
                          _processedSigPreview?.dataUrl ?? s.signatureUrl,
                          fit: BoxFit.contain,
                        )
                      : const Center(
                          child: Text(
                            'No signature uploaded',
                            style: TextStyle(
                              fontSize: 12,
                              color: NetzoneColors.textSecondary,
                            ),
                          ),
                        ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _processingSig ? null : _pickSignatureImage,
                      icon: const Icon(Icons.draw_rounded, size: 17),
                      label: const Text('Pick Signature'),
                    ),
                    OutlinedButton(
                      onPressed:
                          _processingSig ? null : _loadAttachedSignatureAsset,
                      child: const Text('Load Attached Signature'),
                    ),
                    if (s.signatureUrl.isNotEmpty)
                      TextButton(
                        onPressed: _savingSig ? null : _clearSignature,
                        child: const Text(
                          'Remove',
                          style: TextStyle(color: NetzoneColors.statusError),
                        ),
                      ),
                  ],
                ),
                if (_pendingSigRawBytes != null) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () {
                          _sigRotation = (_sigRotation - 90) % 360;
                          _reprocessSignature();
                        },
                        icon: const Icon(Icons.rotate_left_rounded, size: 17),
                        label: const Text('-90°'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          _sigRotation = (_sigRotation + 90) % 360;
                          _reprocessSignature();
                        },
                        icon: const Icon(Icons.rotate_right_rounded, size: 17),
                        label: const Text('+90°'),
                      ),
                    ],
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _sigMakeTransparent,
                    onChanged: (v) {
                      setState(() => _sigMakeTransparent = v == true);
                      _reprocessSignature();
                    },
                    title: const Text('Remove white paper background',
                        style: TextStyle(fontSize: 12.5)),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _sigExtractDarkFrame,
                    onChanged: (v) {
                      setState(() => _sigExtractDarkFrame = v == true);
                      _reprocessSignature();
                    },
                    title: const Text('Auto-crop dark screenshot border',
                        style: TextStyle(fontSize: 12.5)),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _sigNameCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Signatory Name'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _sigDesigCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Designation'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    onPressed: _savingSig ? null : _saveSignature,
                    child: Text(_savingSig ? 'Saving...' : 'Save Signature'),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // 4. Bank Details
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _showBankOnInvoice,
                  onChanged: (v) => setState(() => _showBankOnInvoice = v),
                  title: const Text(
                    'Show Bank Details on Invoices',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: NetzoneColors.navyPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _bankHolderCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Account Holder Name'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _bankNameCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Bank Name'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _bankBranchCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Branch Name'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _bankAccCtrl,
                  obscureText: !_revealAccountNumber,
                  decoration: InputDecoration(
                    labelText: 'Account Number',
                    suffixIcon: IconButton(
                      onPressed: () => setState(
                          () => _revealAccountNumber = !_revealAccountNumber),
                      icon: Icon(_revealAccountNumber
                          ? Icons.visibility_off_rounded
                          : Icons.visibility_rounded),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _bankIfscCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration:
                            const InputDecoration(labelText: 'IFSC Code'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _bankUpiCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Bank UPI ID'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    onPressed: _savingBank ? null : _saveBankDetails,
                    child:
                        Text(_savingBank ? 'Saving...' : 'Save Bank Details'),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // 5. Payment QR Code
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _showQrOnInvoice,
                  onChanged: (v) => setState(() => _showQrOnInvoice = v),
                  title: const Text(
                    'Show Payment QR Code on Invoices',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: NetzoneColors.navyPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                if (_qrPreviewDataUrl.isNotEmpty)
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: NetzoneColors.borderSubtle),
                      ),
                      child: buildBrandImageWidget(
                        _qrPreviewDataUrl,
                        width: 140,
                        height: 140,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _pickQrImage,
                      icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                      label: const Text('Upload QR Image'),
                    ),
                  ],
                ),
                const Divider(height: 22),
                const Text(
                  'Or Generate Verified UPI QR Code:',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: NetzoneColors.navyPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _qrUpiCtrl,
                        decoration: const InputDecoration(
                          labelText: 'UPI ID *',
                          hintText: 'name@okaxis',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _qrPayeeCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Payee Name *'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _generateUpiQr,
                      icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                      label: const Text('Generate UPI QR'),
                    ),
                    ElevatedButton(
                      onPressed: _savingQr ? null : _saveQrSettings,
                      child: Text(_savingQr ? 'Saving...' : 'Save QR Settings'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // 6. Cloud Backup & Safe Test-Data Review
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Backup & Safe Database Cleanup',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: NetzoneColors.navyPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Export a complete JSON snapshot of your cloud database or inspect records that appear to be test/dummy entries without deleting production data.',
                  style: TextStyle(
                    fontSize: 12,
                    color: NetzoneColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _exportingBackup ? null : _exportBackup,
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: Text(_exportingBackup
                          ? 'Exporting...'
                          : 'Export JSON Backup'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _scanTestCandidates,
                      icon: const Icon(Icons.manage_search_rounded, size: 18),
                      label: const Text('Scan for Test Records'),
                    ),
                  ],
                ),
                if (_flaggedCandidates != null) ...[
                  const Divider(height: 22),
                  if (_flaggedCandidates!.isEmpty)
                    const Text(
                      'No obvious test/sample records detected.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: NetzoneColors.statusSuccess,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  else
                    for (final c in _flaggedCandidates!)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${c.collection}: ${c.label}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '${c.reason}${c.dependentWarning.isNotEmpty ? ' • ${c.dependentWarning}' : ''}',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        trailing: TextButton(
                          onPressed: c.canDeleteSafely
                              ? () => _deleteFlaggedCandidate(c)
                              : null,
                          child: Text(
                            c.canDeleteSafely ? 'Delete' : 'Blocked',
                            style: TextStyle(
                              color: c.canDeleteSafely
                                  ? NetzoneColors.statusError
                                  : NetzoneColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                ],
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // 7. Account & Security
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Account & Firebase Connection',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: NetzoneColors.navyPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Signed in as: ${app.user?.email ?? '-'}\n'
                  'Authorized Owner: $authorizedEmail\n'
                  'Firebase Project: ${DefaultFirebaseOptions.projectId}\n'
                  'Firestore Database: ${DefaultFirebaseOptions.firestoreDatabaseId}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: NetzoneColors.textSecondary,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: app.signOut,
                  icon: const Icon(
                    Icons.logout_rounded,
                    color: NetzoneColors.statusError,
                    size: 18,
                  ),
                  label: const Text(
                    'Sign Out',
                    style: TextStyle(color: NetzoneColors.statusError),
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
