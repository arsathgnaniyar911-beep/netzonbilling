import { useEffect, useRef, useState, type ChangeEvent, type FormEvent } from 'react';
import {
  AlertTriangle,
  Building2,
  Check,
  Download,
  Eye,
  EyeOff,
  ImagePlus,
  Landmark,
  PenTool,
  QrCode,
  RefreshCw,
  RotateCcw,
  RotateCw,
  Search,
  ShieldCheck,
  SlidersHorizontal,
  Trash2,
  X,
} from 'lucide-react';
import type {
  BusinessSettings,
  Customer,
  Expense,
  Invoice,
  JobCosting,
  Payment,
} from '../types';
import { AUTHORIZED_EMAIL } from '../firebase';
import { PWAInstallButton } from './PWAInstallButton';
import { BLUEPRINT_LIMITS, generateInvoiceNumber, todayISO } from '../utils/format';
import {
  deleteCustomer,
  deleteExpense,
  deleteInvoiceAndPayments,
  deleteJobCosting,
  exportWorkspaceBackup,
  findFlaggedTestCandidates,
  updateBankDetails,
  updateBusinessLogo,
  updateBusinessSettings,
  updateBusinessSignature,
  updatePaymentQrSettings,
  updateSignatoryInfo,
  type FlaggedTestCandidate,
} from '../services/firestoreService';
import {
  clearLogoCaches,
  processUploadedLogo,
  type ProcessedLogoResult,
} from '../utils/logo';
import {
  ATTACHED_SIGNATURE_ASSET_PATH,
  clearInvoiceAssetCaches,
  generateVerifiedUpiQr,
  hasConfiguredBankDetails,
  isValidAccountNumber,
  isValidIfscCode,
  isValidUpiId,
  maskAccountNumber,
  normalizeAccountNumber,
  normalizeIfscCode,
  processQrImageFile,
  processSignatureFile,
  processSignatureSource,
  type ProcessedQrResult,
  type ProcessedSignatureResult,
  type RotationDegrees,
} from '../utils/invoiceAssets';
import { useBrandLogos } from '../hooks/useBrandLogos';
import { ConfirmDialog } from './ConfirmDialog';

interface SettingsViewProps {
  uid: string;
  userEmail?: string | null;
  emailVerified?: boolean;
  settings: BusinessSettings;
  customers?: Customer[];
  invoices?: Invoice[];
  payments?: Payment[];
  jobCostings?: JobCosting[];
  expenses?: Expense[];
  onNotify: (message: string, type?: 'success' | 'error') => void;
}

export function SettingsView({
  uid,
  userEmail,
  emailVerified = true,
  settings,
  customers = [],
  invoices = [],
  payments = [],
  jobCostings = [],
  expenses = [],
  onNotify,
}: SettingsViewProps) {
  // Business Profile state
  const [businessName, setBusinessName] = useState(settings.businessName);
  const [address, setAddress] = useState(settings.address);
  const [phone, setPhone] = useState(settings.phone);
  const [email, setEmail] = useState(settings.email);
  const [invoicePrefix, setInvoicePrefix] = useState(settings.invoicePrefix);
  const [currencySymbol, setCurrencySymbol] = useState(settings.currencySymbol);
  const [currencyCode, setCurrencyCode] = useState(settings.currencyCode);
  const [saving, setSaving] = useState(false);

  // Company Logo Upload & White Conversion Confirmation State
  const fileInputRef = useRef<HTMLInputElement | null>(null);
  const { originalLogoSrc, whiteLogoSrc, isCustomLogo } = useBrandLogos(settings);
  const [processingLogo, setProcessingLogo] = useState(false);
  const [savingLogo, setSavingLogo] = useState(false);
  const [pendingFile, setPendingFile] = useState<File | null>(null);
  const [pendingPreview, setPendingPreview] = useState<ProcessedLogoResult | null>(null);
  const [bgThreshold, setBgThreshold] = useState<number>(38);
  const [trimPadding, setTrimPadding] = useState<boolean>(true);
  const [confirmRestoreOpen, setConfirmRestoreOpen] = useState(false);

  // Authorized Signature & Signatory State
  const sigInputRef = useRef<HTMLInputElement | null>(null);
  const [signatoryName, setSignatoryName] = useState(settings.signatoryName || '');
  const [signatoryDesignation, setSignatoryDesignation] = useState(
    settings.signatoryDesignation || ''
  );
  const [savingSignatory, setSavingSignatory] = useState(false);
  const [processingSig, setProcessingSig] = useState(false);
  const [savingSig, setSavingSig] = useState(false);
  const [pendingSigSource, setPendingSigSource] = useState<string | null>(null);
  const [pendingSigPreview, setPendingSigPreview] =
    useState<ProcessedSignatureResult | null>(null);
  const [sigRotation, setSigRotation] = useState<RotationDegrees>(0);
  const [sigMakeTransparent, setSigMakeTransparent] = useState<boolean>(true);
  const [sigSensitivity, setSigSensitivity] = useState<number>(55);
  const [sigExtractFrame, setSigExtractFrame] = useState<boolean>(false);
  const [confirmRemoveSigOpen, setConfirmRemoveSigOpen] = useState(false);

  // Bank Details State
  const [showBankOnInvoice, setShowBankOnInvoice] = useState(
    Boolean(settings.showBankDetailsOnInvoice)
  );
  const [bankAccountHolder, setBankAccountHolder] = useState(
    settings.bankAccountHolder || ''
  );
  const [bankName, setBankName] = useState(settings.bankName || '');
  const [bankBranchName, setBankBranchName] = useState(settings.bankBranchName || '');
  const [bankAccountNumber, setBankAccountNumber] = useState(
    settings.bankAccountNumber || ''
  );
  const [bankIfscCode, setBankIfscCode] = useState(settings.bankIfscCode || '');
  const [bankUpiId, setBankUpiId] = useState(settings.bankUpiId || '');
  const [revealSavedAccount, setRevealSavedAccount] = useState(false);
  const [showAccountInput, setShowAccountInput] = useState(false);
  const [savingBank, setSavingBank] = useState(false);
  const [confirmClearBankOpen, setConfirmClearBankOpen] = useState(false);

  // Payment QR Code State
  const qrInputRef = useRef<HTMLInputElement | null>(null);
  const [showQrOnInvoice, setShowQrOnInvoice] = useState(
    Boolean(settings.showQrOnInvoice)
  );
  const [qrMethodTab, setQrMethodTab] = useState<'upload' | 'generate'>(
    settings.qrCodeMode === 'generated' ? 'generate' : 'upload'
  );
  const [processingQr, setProcessingQr] = useState(false);
  const [savingQr, setSavingQr] = useState(false);
  const [pendingQrPreview, setPendingQrPreview] = useState<{
    dataUrl: string;
    mode: 'uploaded' | 'generated';
    upiId: string;
    payeeName: string;
  } | null>(null);
  const [qrUpiInput, setQrUpiInput] = useState(
    settings.qrUpiId || settings.bankUpiId || ''
  );
  const [qrPayeeInput, setQrPayeeInput] = useState(
    settings.qrPayeeName || settings.bankAccountHolder || settings.businessName || ''
  );
  const [qrConfirmedDetails, setQrConfirmedDetails] = useState(false);
  const [confirmRemoveQrOpen, setConfirmRemoveQrOpen] = useState(false);

  // Backup & Safe Test-Data Review State
  const [exportingBackup, setExportingBackup] = useState(false);
  const [scanResults, setScanResults] = useState<FlaggedTestCandidate[] | null>(null);
  const [deleteCandidateTarget, setDeleteCandidateTarget] =
    useState<FlaggedTestCandidate | null>(null);
  const [deletingCandidate, setDeletingCandidate] = useState(false);

  const isAuthorizedAdmin =
    emailVerified &&
    Boolean(uid) &&
    userEmail?.trim().toLowerCase() === AUTHORIZED_EMAIL;
  const savedSignatureUrl = settings.signatureUrl?.trim() || '';
  const savedBankReady = hasConfiguredBankDetails(settings);
  const savedQrUrl = settings.qrCodeUrl?.trim() || '';

  useEffect(() => {
    setBusinessName(settings.businessName);
    setAddress(settings.address);
    setPhone(settings.phone);
    setEmail(settings.email);
    setInvoicePrefix(settings.invoicePrefix);
    setCurrencySymbol(settings.currencySymbol);
    setCurrencyCode(settings.currencyCode);

    setSignatoryName(settings.signatoryName || '');
    setSignatoryDesignation(settings.signatoryDesignation || '');

    setShowBankOnInvoice(Boolean(settings.showBankDetailsOnInvoice));
    setBankAccountHolder(settings.bankAccountHolder || '');
    setBankName(settings.bankName || '');
    setBankBranchName(settings.bankBranchName || '');
    setBankAccountNumber(settings.bankAccountNumber || '');
    setBankIfscCode(settings.bankIfscCode || '');
    setBankUpiId(settings.bankUpiId || '');

    setShowQrOnInvoice(Boolean(settings.showQrOnInvoice));
    setQrUpiInput((prev) => settings.qrUpiId || settings.bankUpiId || prev);
    setQrPayeeInput(
      (prev) =>
        settings.qrPayeeName ||
        settings.bankAccountHolder ||
        prev ||
        settings.businessName
    );
  }, [settings]);

  // --- Business Profile Save ---
  const handleSubmit = async (e: FormEvent) => {
    e.preventDefault();
    if (!businessName.trim() || !invoicePrefix.trim()) {
      onNotify('Business name and invoice prefix are required.', 'error');
      return;
    }
    setSaving(true);
    try {
      await updateBusinessSettings(uid, {
        businessName,
        address,
        phone,
        email,
        invoicePrefix,
        currencySymbol,
        currencyCode,
      });
      onNotify('Business settings saved to Cloud Firestore.', 'success');
    } catch (err) {
      onNotify(err instanceof Error ? err.message : 'Failed to update settings.', 'error');
    } finally {
      setSaving(false);
    }
  };

  // --- Company Logo Handlers ---
  const applyLogoToCloud = async (logoUrl: string, logoWhiteUrl: string, msg: string) => {
    setSavingLogo(true);
    try {
      await updateBusinessLogo(uid, { logoUrl, logoWhiteUrl });
      clearLogoCaches();
      setPendingFile(null);
      setPendingPreview(null);
      onNotify(msg, 'success');
    } catch (err) {
      onNotify(
        err instanceof Error ? err.message : 'Failed to save logo to Cloud Firestore.',
        'error'
      );
    } finally {
      setSavingLogo(false);
    }
  };

  const handleSelectLogoFile = async (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    e.target.value = '';
    if (!file) return;

    if (!isAuthorizedAdmin) {
      onNotify('Only a verified workspace administrator can update the company logo.', 'error');
      return;
    }

    setProcessingLogo(true);
    const defaultThreshold = 38;
    const defaultTrim = true;
    setBgThreshold(defaultThreshold);
    setTrimPadding(defaultTrim);

    try {
      const result = await processUploadedLogo(file, {
        bgThreshold: defaultThreshold,
        trimTransparentMargin: defaultTrim,
      });

      if (!result.needsConfirmation) {
        await applyLogoToCloud(
          result.originalDataUrl,
          result.whiteDataUrl,
          'Company logo and pure-white sidebar version saved to Firestore.'
        );
      } else {
        setPendingFile(file);
        setPendingPreview(result);
      }
    } catch (err) {
      onNotify(
        err instanceof Error ? err.message : 'Could not process the selected logo file.',
        'error'
      );
    } finally {
      setProcessingLogo(false);
    }
  };

  const reprocessPendingLogo = async (nextThreshold: number, nextTrim: boolean) => {
    if (!pendingFile) return;
    setBgThreshold(nextThreshold);
    setTrimPadding(nextTrim);
    setProcessingLogo(true);
    try {
      const updated = await processUploadedLogo(pendingFile, {
        bgThreshold: nextThreshold,
        trimTransparentMargin: nextTrim,
      });
      setPendingPreview(updated);
    } catch (err) {
      onNotify(
        err instanceof Error ? err.message : 'Failed to update white logo preview.',
        'error'
      );
    } finally {
      setProcessingLogo(false);
    }
  };

  const handleConfirmPendingLogo = async () => {
    if (!pendingPreview) return;
    await applyLogoToCloud(
      pendingPreview.originalDataUrl,
      pendingPreview.whiteDataUrl,
      'Custom logo and confirmed white version saved to Firestore.'
    );
  };

  const handleRestoreDefaultLogo = async () => {
    setConfirmRestoreOpen(false);
    await applyLogoToCloud('', '', 'Restored default Netzone company logo.');
  };

  // --- Authorized Signature Handlers ---
  const handleSelectSignatureFile = async (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    e.target.value = '';
    if (!file) return;

    if (!isAuthorizedAdmin) {
      onNotify(
        'Only a verified workspace administrator can upload or change the signature.',
        'error'
      );
      return;
    }

    setProcessingSig(true);
    try {
      const { result: initial, rawDataUrl } = await processSignatureFile(file, {
        rotationDeg: 0,
        makeTransparent: true,
        bgSensitivity: 55,
        extractInnerWhiteCanvas: false,
      });

      const autoExtract = initial.detectedDarkScreenshotFrame;
      const finalPreview = autoExtract
        ? await processSignatureSource(rawDataUrl, {
            rotationDeg: 0,
            makeTransparent: true,
            bgSensitivity: 55,
            extractInnerWhiteCanvas: true,
          })
        : initial;

      setSigRotation(0);
      setSigMakeTransparent(true);
      setSigSensitivity(55);
      setSigExtractFrame(autoExtract);
      setPendingSigSource(rawDataUrl);
      setPendingSigPreview(finalPreview);
    } catch (err) {
      onNotify(
        err instanceof Error ? err.message : 'Unable to load signature image.',
        'error'
      );
    } finally {
      setProcessingSig(false);
    }
  };

  const handleLoadAttachedSignaturePreview = async () => {
    if (!isAuthorizedAdmin) {
      onNotify(
        'Only a verified workspace administrator can manage the signature.',
        'error'
      );
      return;
    }
    setProcessingSig(true);
    try {
      const initial = await processSignatureSource(ATTACHED_SIGNATURE_ASSET_PATH, {
        rotationDeg: 0,
        makeTransparent: true,
        bgSensitivity: 55,
        extractInnerWhiteCanvas: true,
      });
      setSigRotation(0);
      setSigMakeTransparent(true);
      setSigSensitivity(55);
      setSigExtractFrame(initial.detectedDarkScreenshotFrame);
      setPendingSigSource(ATTACHED_SIGNATURE_ASSET_PATH);
      setPendingSigPreview(initial);
    } catch (err) {
      onNotify(
        err instanceof Error ? err.message : 'Unable to load attached signature preview.',
        'error'
      );
    } finally {
      setProcessingSig(false);
    }
  };

  const reprocessPendingSignature = async (opts: {
    rotationDeg: RotationDegrees;
    makeTransparent: boolean;
    bgSensitivity: number;
    extractInnerWhiteCanvas: boolean;
  }) => {
    if (!pendingSigSource) return;
    setSigRotation(opts.rotationDeg);
    setSigMakeTransparent(opts.makeTransparent);
    setSigSensitivity(opts.bgSensitivity);
    setSigExtractFrame(opts.extractInnerWhiteCanvas);
    setProcessingSig(true);
    try {
      const next = await processSignatureSource(pendingSigSource, opts);
      setPendingSigPreview(next);
    } catch (err) {
      onNotify(
        err instanceof Error ? err.message : 'Failed to update signature preview.',
        'error'
      );
    } finally {
      setProcessingSig(false);
    }
  };

  const handleConfirmSaveSignature = async () => {
    if (!pendingSigPreview || !isAuthorizedAdmin) return;
    setSavingSig(true);
    try {
      await updateBusinessSignature(uid, {
        signatureUrl: pendingSigPreview.dataUrl,
        signatoryName,
        signatoryDesignation,
      });
      clearInvoiceAssetCaches();
      setPendingSigSource(null);
      setPendingSigPreview(null);
      onNotify('Authorized Signature saved to Cloud Firestore.', 'success');
    } catch (err) {
      onNotify(
        err instanceof Error ? err.message : 'Failed to save Authorized Signature.',
        'error'
      );
    } finally {
      setSavingSig(false);
    }
  };

  const handleRemoveSignature = async () => {
    setConfirmRemoveSigOpen(false);
    if (!isAuthorizedAdmin) return;
    setSavingSig(true);
    try {
      await updateBusinessSignature(uid, {
        signatureUrl: '',
        signatoryName,
        signatoryDesignation,
      });
      clearInvoiceAssetCaches();
      onNotify('Authorized Signature removed. Invoices now show an empty signature box.', 'success');
    } catch (err) {
      onNotify(
        err instanceof Error ? err.message : 'Failed to remove signature.',
        'error'
      );
    } finally {
      setSavingSig(false);
    }
  };

  const handleSaveSignatoryDetails = async () => {
    if (!isAuthorizedAdmin) return;
    setSavingSignatory(true);
    try {
      await updateSignatoryInfo(uid, {
        signatoryName,
        signatoryDesignation,
      });
      onNotify('Signatory name and designation saved.', 'success');
    } catch (err) {
      onNotify(
        err instanceof Error ? err.message : 'Failed to save signatory details.',
        'error'
      );
    } finally {
      setSavingSignatory(false);
    }
  };

  // --- Bank Details Handlers ---
  const handleSaveBankDetails = async (e: FormEvent) => {
    e.preventDefault();
    if (!isAuthorizedAdmin) {
      onNotify('Only an authorized administrator can update bank details.', 'error');
      return;
    }

    const holder = bankAccountHolder.trim();
    const bank = bankName.trim();
    const branch = bankBranchName.trim();
    const accNo = normalizeAccountNumber(bankAccountNumber);
    const ifsc = normalizeIfscCode(bankIfscCode);
    const upi = bankUpiId.trim();

    const anyBankEntered = Boolean(holder || bank || branch || accNo || ifsc || upi);

    if (showBankOnInvoice || anyBankEntered) {
      if (!holder) {
        onNotify('Account Holder Name is required.', 'error');
        return;
      }
      if (!bank) {
        onNotify('Bank Name is required.', 'error');
        return;
      }
      if (!isValidAccountNumber(accNo)) {
        onNotify(
          'Please enter a valid Account Number (6–25 letters or digits, no spaces).',
          'error'
        );
        return;
      }
      if (!isValidIfscCode(ifsc)) {
        onNotify(
          'Please enter a valid 11-character IFSC code (for example: SBIN0001234).',
          'error'
        );
        return;
      }
      if (upi && !isValidUpiId(upi)) {
        onNotify(
          'Please enter a valid UPI ID (for example: name@okaxis) or leave it blank.',
          'error'
        );
        return;
      }
    }

    setSavingBank(true);
    try {
      await updateBankDetails(uid, {
        showBankDetailsOnInvoice: showBankOnInvoice && anyBankEntered,
        bankAccountHolder: holder,
        bankName: bank,
        bankBranchName: branch,
        bankAccountNumber: accNo,
        bankIfscCode: ifsc,
        bankUpiId: upi,
      });
      onNotify('Bank details saved to Cloud Firestore.', 'success');
    } catch (err) {
      onNotify(
        err instanceof Error ? err.message : 'Failed to save bank details.',
        'error'
      );
    } finally {
      setSavingBank(false);
    }
  };

  const handleToggleBankOnInvoice = async (enabled: boolean) => {
    setShowBankOnInvoice(enabled);
    if (!savedBankReady) {
      return;
    }

    setSavingBank(true);
    try {
      await updateBankDetails(uid, {
        showBankDetailsOnInvoice: enabled,
        bankAccountHolder: settings.bankAccountHolder || bankAccountHolder,
        bankName: settings.bankName || bankName,
        bankBranchName: settings.bankBranchName || bankBranchName,
        bankAccountNumber: settings.bankAccountNumber || bankAccountNumber,
        bankIfscCode: settings.bankIfscCode || bankIfscCode,
        bankUpiId: settings.bankUpiId || bankUpiId,
      });
      onNotify(
        enabled
          ? 'Bank details enabled on invoices and PDFs.'
          : 'Bank details hidden from invoices and PDFs.',
        'success'
      );
    } catch (err) {
      onNotify(err instanceof Error ? err.message : 'Failed to update setting.', 'error');
    } finally {
      setSavingBank(false);
    }
  };

  const handleClearBankDetails = async () => {
    setConfirmClearBankOpen(false);
    if (!isAuthorizedAdmin) return;
    setSavingBank(true);
    try {
      await updateBankDetails(uid, {
        showBankDetailsOnInvoice: false,
        bankAccountHolder: '',
        bankName: '',
        bankBranchName: '',
        bankAccountNumber: '',
        bankIfscCode: '',
        bankUpiId: '',
      });
      setRevealSavedAccount(false);
      onNotify('Saved bank details cleared.', 'success');
    } catch (err) {
      onNotify(err instanceof Error ? err.message : 'Failed to clear bank details.', 'error');
    } finally {
      setSavingBank(false);
    }
  };

  // --- Payment QR Code Handlers ---
  const handleSelectQrFile = async (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    e.target.value = '';
    if (!file) return;
    if (!isAuthorizedAdmin) {
      onNotify('Only an authorized administrator can upload a payment QR code.', 'error');
      return;
    }

    setProcessingQr(true);
    try {
      const processed: ProcessedQrResult = await processQrImageFile(file);
      setPendingQrPreview({
        dataUrl: processed.dataUrl,
        mode: 'uploaded',
        upiId: '',
        payeeName: '',
      });
    } catch (err) {
      onNotify(
        err instanceof Error ? err.message : 'Failed to process QR code image.',
        'error'
      );
    } finally {
      setProcessingQr(false);
    }
  };

  const handleGenerateUpiQrPreview = async () => {
    if (!isAuthorizedAdmin) return;
    if (!qrConfirmedDetails) {
      onNotify(
        'Please tick the confirmation checkbox verifying your UPI ID and Payee Name before generating.',
        'error'
      );
      return;
    }

    setProcessingQr(true);
    try {
      const generated = await generateVerifiedUpiQr({
        upiId: qrUpiInput,
        payeeName: qrPayeeInput,
      });
      setPendingQrPreview({
        dataUrl: generated.dataUrl,
        mode: 'generated',
        upiId: qrUpiInput.trim(),
        payeeName: qrPayeeInput.trim(),
      });
    } catch (err) {
      onNotify(
        err instanceof Error ? err.message : 'Unable to generate UPI QR code.',
        'error'
      );
    } finally {
      setProcessingQr(false);
    }
  };

  const handleConfirmSaveQr = async () => {
    if (!pendingQrPreview || !isAuthorizedAdmin) return;
    setSavingQr(true);
    try {
      await updatePaymentQrSettings(uid, {
        showQrOnInvoice: true,
        qrCodeUrl: pendingQrPreview.dataUrl,
        qrCodeMode: pendingQrPreview.mode,
        qrUpiId: pendingQrPreview.upiId,
        qrPayeeName: pendingQrPreview.payeeName,
      });
      clearInvoiceAssetCaches();
      setShowQrOnInvoice(true);
      setPendingQrPreview(null);
      onNotify('Payment QR Code saved and enabled for invoices.', 'success');
    } catch (err) {
      onNotify(err instanceof Error ? err.message : 'Failed to save Payment QR Code.', 'error');
    } finally {
      setSavingQr(false);
    }
  };

  const handleToggleQrOnInvoice = async (enabled: boolean) => {
    if (enabled && !savedQrUrl) {
      onNotify(
        'Upload or generate & save a Payment QR Code before enabling it on invoices.',
        'error'
      );
      return;
    }
    setShowQrOnInvoice(enabled);
    setSavingQr(true);
    try {
      await updatePaymentQrSettings(uid, {
        showQrOnInvoice: enabled,
        qrCodeUrl: savedQrUrl,
        qrCodeMode: settings.qrCodeMode || (savedQrUrl ? 'uploaded' : ''),
        qrUpiId: settings.qrUpiId || '',
        qrPayeeName: settings.qrPayeeName || '',
      });
      onNotify(
        enabled
          ? 'Payment QR Code enabled on invoices and PDFs.'
          : 'Payment QR Code hidden from invoices and PDFs.',
        'success'
      );
    } catch (err) {
      onNotify(err instanceof Error ? err.message : 'Failed to update QR visibility.', 'error');
    } finally {
      setSavingQr(false);
    }
  };

  const handleRemoveQr = async () => {
    setConfirmRemoveQrOpen(false);
    if (!isAuthorizedAdmin) return;
    setSavingQr(true);
    try {
      await updatePaymentQrSettings(uid, {
        showQrOnInvoice: false,
        qrCodeUrl: '',
        qrCodeMode: '',
        qrUpiId: '',
        qrPayeeName: '',
      });
      clearInvoiceAssetCaches();
      setShowQrOnInvoice(false);
      setPendingQrPreview(null);
      onNotify('Payment QR Code removed.', 'success');
    } catch (err) {
      onNotify(err instanceof Error ? err.message : 'Failed to remove QR code.', 'error');
    } finally {
      setSavingQr(false);
    }
  };

  return (
    <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
      <div className="lg:col-span-2 space-y-6 min-w-0">
        {/* 1. COMPANY LOGO UPLOAD & PREVIEW */}
        <div className="bg-white border border-[#DCE4EF] rounded-xl p-4 sm:p-6 shadow-[0_1px_3px_rgba(11,31,58,0.05)] space-y-5">
          <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 pb-3 border-b border-[#DCE4EF]">
            <div>
              <h2 className="text-base font-semibold text-[#0B1F3A]">
                Company Logo &amp; Brand Identity
              </h2>
              <p className="text-xs text-[#64748B] mt-1">
                Upload your exact logo (PNG, JPG, SVG, or WebP). Used on every invoice PDF, print
                sheet, and automatically converted to pure white for the navy sidebar.
              </p>
            </div>
            <span className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-md bg-[#E8EFF8] text-[#0B1F3A] text-xs font-medium shrink-0 self-start">
              <ShieldCheck className="w-3.5 h-3.5 text-[#163A63]" />
              <span>Admin Verified</span>
            </span>
          </div>

          {!isAuthorizedAdmin && (
            <div className="p-3.5 rounded-lg bg-[#D64545]/10 border border-[#D64545]/30 text-xs text-[#D64545]">
              Your Google account email is not verified. Only verified workspace administrators can
              modify logos, signature, bank details, or payment QR settings.
            </div>
          )}

          {/* Current Saved Logo Previews (Light & Dark Navy) */}
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div className="border border-[#DCE4EF] rounded-xl p-4 bg-white">
              <div className="flex items-center justify-between mb-2.5">
                <span className="text-xs font-semibold text-[#0B1F3A]">
                  Original Logo (Invoices &amp; White UI)
                </span>
                <span className="text-[11px] text-[#64748B]">
                  {isCustomLogo ? 'Custom Saved' : 'Default Netzone'}
                </span>
              </div>
              <div className="h-28 rounded-lg border border-dashed border-[#DCE4EF] bg-white flex items-center justify-center p-3">
                {originalLogoSrc ? (
                  <img
                    src={originalLogoSrc}
                    alt="Original company logo"
                    className="max-h-full max-w-full w-auto h-auto object-contain"
                  />
                ) : (
                  <span className="text-xs text-[#64748B]">No logo loaded</span>
                )}
              </div>
            </div>

            <div className="border border-[#071629] rounded-xl p-4 bg-[#0B1F3A]">
              <div className="flex items-center justify-between mb-2.5">
                <span className="text-xs font-semibold text-white">
                  White Logo (Dark Navy Sidebar)
                </span>
                <span className="text-[11px] text-[#B8CAE0]">Auto Transparent</span>
              </div>
              <div className="h-28 rounded-lg border border-white/15 bg-[#071629] flex items-center justify-center p-3">
                {whiteLogoSrc ? (
                  <img
                    src={whiteLogoSrc}
                    alt="White logo on dark navy"
                    className="max-h-full max-w-full w-auto h-auto object-contain"
                  />
                ) : (
                  <span className="text-xs text-[#9FB4CE]">Generating white preview...</span>
                )}
              </div>
            </div>
          </div>

          {/* Pending Logo Confirmation Workflow */}
          {pendingPreview && (
            <div className="border-2 border-[#D99722]/60 bg-[#D99722]/5 rounded-xl p-4 sm:p-5 space-y-4">
              <div className="flex items-start gap-3">
                <AlertTriangle className="w-5 h-5 text-[#D99722] shrink-0 mt-0.5" />
                <div>
                  <h3 className="text-sm font-semibold text-[#0B1F3A]">
                    Confirm White Logo Conversion Before Applying
                  </h3>
                  <p className="text-xs text-[#64748B] mt-0.5 leading-relaxed">
                    {pendingPreview.warningReason ||
                      'Please verify that the white version below looks clean on dark navy with transparent background.'}
                  </p>
                </div>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <div className="rounded-lg border border-[#DCE4EF] bg-white p-3">
                  <p className="text-[11px] font-medium text-[#64748B] mb-2">
                    Uploaded Original Preview
                  </p>
                  <div className="h-24 flex items-center justify-center">
                    <img
                      src={pendingPreview.originalDataUrl}
                      alt="Uploaded logo preview"
                      className="max-h-full max-w-full object-contain"
                    />
                  </div>
                </div>
                <div className="rounded-lg border border-[#071629] bg-[#0B1F3A] p-3">
                  <p className="text-[11px] font-medium text-[#CBD8E8] mb-2">
                    Generated White Preview (on Navy)
                  </p>
                  <div className="h-24 flex items-center justify-center">
                    <img
                      src={pendingPreview.whiteDataUrl}
                      alt="Converted white logo preview"
                      className="max-h-full max-w-full object-contain"
                    />
                  </div>
                </div>
              </div>

              {!pendingPreview.hasTransparency && (
                <div className="bg-white border border-[#DCE4EF] rounded-lg p-3.5 space-y-3">
                  <div className="flex items-center justify-between gap-2 text-xs">
                    <span className="inline-flex items-center gap-1.5 font-medium text-[#0B1F3A]">
                      <SlidersHorizontal className="w-3.5 h-3.5" />
                      Background Removal Sensitivity
                    </span>
                    <span className="font-mono-num text-[#64748B]">{bgThreshold}</span>
                  </div>
                  <input
                    type="range"
                    min={15}
                    max={110}
                    step={2}
                    value={bgThreshold}
                    disabled={processingLogo}
                    onChange={(e) => reprocessPendingLogo(Number(e.target.value), trimPadding)}
                    className="w-full accent-[#0B1F3A] cursor-pointer"
                  />
                  <label className="inline-flex items-center gap-2 text-xs text-[#172338] cursor-pointer">
                    <input
                      type="checkbox"
                      checked={trimPadding}
                      disabled={processingLogo}
                      onChange={(e) => reprocessPendingLogo(bgThreshold, e.target.checked)}
                      className="w-4 h-4 rounded border-[#DCE4EF] text-[#0B1F3A]"
                    />
                    <span>Trim empty outer margin around converted logo</span>
                  </label>
                </div>
              )}

              <div className="flex flex-wrap items-center gap-2.5">
                <button
                  type="button"
                  disabled={savingLogo || processingLogo}
                  onClick={handleConfirmPendingLogo}
                  className="min-h-[44px] inline-flex items-center gap-2 px-4 py-2 bg-[#0B1F3A] hover:bg-[#163A63] disabled:opacity-60 text-white text-sm font-medium rounded-lg cursor-pointer"
                >
                  <Check className="w-4 h-4" />
                  <span>{savingLogo ? 'Saving...' : 'Confirm & Apply White Logo'}</span>
                </button>
                <button
                  type="button"
                  disabled={savingLogo}
                  onClick={() => {
                    setPendingFile(null);
                    setPendingPreview(null);
                  }}
                  className="min-h-[44px] inline-flex items-center gap-1.5 px-4 py-2 bg-white border border-[#DCE4EF] hover:bg-[#E8EFF8] text-[#172338] text-sm font-medium rounded-lg cursor-pointer"
                >
                  <X className="w-4 h-4" />
                  <span>Cancel</span>
                </button>
              </div>
            </div>
          )}

          {/* Upload / Replace / Restore Action Buttons */}
          <input
            ref={fileInputRef}
            type="file"
            accept=".png,.jpg,.jpeg,.webp,.svg,image/png,image/jpeg,image/webp,image/svg+xml"
            onChange={handleSelectLogoFile}
            className="hidden"
          />

          <div className="flex flex-wrap items-center gap-3 pt-1">
            <button
              type="button"
              disabled={!isAuthorizedAdmin || processingLogo || savingLogo}
              onClick={() => fileInputRef.current?.click()}
              className="min-h-[44px] inline-flex items-center gap-2 px-4 py-2.5 bg-[#0B1F3A] hover:bg-[#163A63] disabled:opacity-60 text-white text-sm font-medium rounded-lg transition-colors cursor-pointer"
            >
              {isCustomLogo ? (
                <RefreshCw className="w-4 h-4" />
              ) : (
                <ImagePlus className="w-4 h-4" />
              )}
              <span>
                {processingLogo
                  ? 'Processing Logo...'
                  : savingLogo
                  ? 'Saving to Cloud...'
                  : isCustomLogo
                  ? 'Replace Logo'
                  : 'Upload Logo'}
              </span>
            </button>

            {isCustomLogo && (
              <button
                type="button"
                disabled={!isAuthorizedAdmin || savingLogo}
                onClick={() => setConfirmRestoreOpen(true)}
                className="min-h-[44px] inline-flex items-center gap-2 px-4 py-2.5 bg-white border border-[#DCE4EF] hover:bg-[#F4F7FB] disabled:opacity-60 text-[#172338] text-sm font-medium rounded-lg transition-colors cursor-pointer"
              >
                <RotateCcw className="w-4 h-4" />
                <span>Restore Default Logo</span>
              </button>
            )}

            <span className="text-xs text-[#64748B]">
              Supports PNG, JPG, SVG, WebP (max 5 MB). Aspect ratio is always preserved.
            </span>
          </div>
        </div>

        {/* 2. BUSINESS PROFILE & INVOICE SETTINGS FORM */}
        <div className="bg-white border border-[#DCE4EF] rounded-xl p-4 sm:p-6 shadow-[0_1px_3px_rgba(11,31,58,0.05)]">
          <div className="flex items-center gap-2 pb-3 border-b border-[#DCE4EF]">
            <Building2 className="w-4 h-4 text-[#0B1F3A]" />
            <h2 className="text-base font-semibold text-[#0B1F3A]">
              Business Profile &amp; Invoice Settings
            </h2>
          </div>
          <p className="text-xs text-[#64748B] mt-2">
            These details appear on all printed invoices, PDF bills, and Month-End Reports.
          </p>

          <form onSubmit={handleSubmit} className="mt-5 space-y-4">
            <div>
              <label className="block text-xs font-medium text-[#172338] mb-1">
                Business Name *
              </label>
              <input
                type="text"
                required
                maxLength={BLUEPRINT_LIMITS.maxName}
                value={businessName}
                onChange={(e) => setBusinessName(e.target.value)}
                placeholder="Netzone"
                className="w-full min-h-[42px] px-3 py-2 text-sm text-[#172338] border border-[#DCE4EF] rounded-lg focus:outline-none focus:ring-2 focus:ring-[#163A63]"
              />
            </div>

            <div>
              <label className="block text-xs font-medium text-[#172338] mb-1">
                Workshop / Office Address
              </label>
              <textarea
                rows={2}
                maxLength={BLUEPRINT_LIMITS.maxAddress}
                value={address}
                onChange={(e) => setAddress(e.target.value)}
                placeholder="Street, Area, District, Tamil Nadu - Pincode"
                className="w-full px-3 py-2 text-sm text-[#172338] border border-[#DCE4EF] rounded-lg focus:outline-none focus:ring-2 focus:ring-[#163A63]"
              />
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <div>
                <label className="block text-xs font-medium text-[#172338] mb-1">
                  Business Phone Number
                </label>
                <input
                  type="tel"
                  maxLength={25}
                  value={phone}
                  onChange={(e) => setPhone(e.target.value)}
                  placeholder="+91 98400 00000"
                  className="w-full min-h-[42px] px-3 py-2 text-sm text-[#172338] border border-[#DCE4EF] rounded-lg focus:outline-none focus:ring-2 focus:ring-[#163A63]"
                />
              </div>
              <div>
                <label className="block text-xs font-medium text-[#172338] mb-1">
                  Business Email
                </label>
                <input
                  type="email"
                  maxLength={120}
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  placeholder="contact@netzone.in"
                  className="w-full min-h-[42px] px-3 py-2 text-sm text-[#172338] border border-[#DCE4EF] rounded-lg focus:outline-none focus:ring-2 focus:ring-[#163A63]"
                />
              </div>
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
              <div>
                <label className="block text-xs font-medium text-[#172338] mb-1">
                  Invoice Prefix *
                </label>
                <input
                  type="text"
                  required
                  maxLength={BLUEPRINT_LIMITS.maxPrefix}
                  value={invoicePrefix}
                  onChange={(e) => setInvoicePrefix(e.target.value.toUpperCase())}
                  placeholder="NZ"
                  className="w-full min-h-[42px] px-3 py-2 text-sm font-mono-num text-[#172338] border border-[#DCE4EF] rounded-lg focus:outline-none focus:ring-2 focus:ring-[#163A63]"
                />
                <p className="mt-1 text-[11px] text-[#64748B]">
                  Next: {generateInvoiceNumber(invoicePrefix || 'NZ', settings.nextInvoiceSeq || 1)}
                </p>
              </div>
              <div>
                <label className="block text-xs font-medium text-[#172338] mb-1">
                  Default Currency
                </label>
                <select
                  value={currencyCode}
                  onChange={(e) => {
                    const code = e.target.value;
                    setCurrencyCode(code);
                    setCurrencySymbol(code === 'INR' ? '₹' : code === 'USD' ? '$' : '₹');
                  }}
                  className="w-full min-h-[42px] px-3 py-2 text-sm text-[#172338] border border-[#DCE4EF] rounded-lg bg-white"
                >
                  <option value="INR">INR (₹) — Indian Rupee</option>
                </select>
              </div>
              <div>
                <label className="block text-xs font-medium text-[#172338] mb-1">
                  Currency Symbol
                </label>
                <input
                  type="text"
                  maxLength={5}
                  value={currencySymbol}
                  onChange={(e) => setCurrencySymbol(e.target.value)}
                  className="w-full min-h-[42px] px-3 py-2 text-sm font-mono-num text-[#172338] border border-[#DCE4EF] rounded-lg"
                />
              </div>
            </div>

            <div className="pt-2">
              <button
                type="submit"
                disabled={saving}
                className="min-h-[44px] inline-flex items-center gap-2 px-5 py-2.5 bg-[#0B1F3A] hover:bg-[#163A63] disabled:opacity-60 text-white text-sm font-medium rounded-lg transition-colors cursor-pointer"
              >
                <Check className="w-4 h-4" />
                <span>{saving ? 'Saving...' : 'Save Settings'}</span>
              </button>
            </div>
          </form>
        </div>

        {/* 3. AUTHORIZED SIGNATURE SECTION */}
        <div className="bg-white border border-[#DCE4EF] rounded-xl p-4 sm:p-6 shadow-[0_1px_3px_rgba(11,31,58,0.05)] space-y-5">
          <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 pb-3 border-b border-[#DCE4EF]">
            <div className="flex items-start gap-2.5">
              <PenTool className="w-4 h-4 text-[#0B1F3A] mt-1 shrink-0" />
              <div>
                <h2 className="text-base font-semibold text-[#0B1F3A]">
                  Authorized Signature
                </h2>
                <p className="text-xs text-[#64748B] mt-0.5">
                  Upload a PNG, JPG, or WebP signature image (transparent PNG works best).
                  Displayed inside the signature box on invoice previews, prints, and PDFs.
                </p>
              </div>
            </div>
            <span className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-md bg-[#E8EFF8] text-[#0B1F3A] text-xs font-medium shrink-0 self-start">
              <ShieldCheck className="w-3.5 h-3.5 text-[#163A63]" />
              <span>Admin Only</span>
            </span>
          </div>

          {/* Saved Signature Display */}
          <div className="border border-[#DCE4EF] rounded-xl p-4 bg-[#F4F7FB]">
            <div className="flex items-center justify-between mb-2.5">
              <span className="text-xs font-semibold text-[#0B1F3A]">
                Saved Invoice Signature
              </span>
              <span className="text-[11px] text-[#64748B]">
                {savedSignatureUrl ? 'Active on Invoices & PDFs' : 'Empty Box (No Signature Uploaded)'}
              </span>
            </div>
            <div className="h-28 rounded-lg border border-dashed border-[#CBD8E8] bg-white flex items-center justify-center p-3">
              {savedSignatureUrl ? (
                <img
                  src={savedSignatureUrl}
                  alt="Authorized Signature"
                  className="max-h-full max-w-full w-auto h-auto object-contain"
                />
              ) : (
                <span className="text-xs text-[#64748B] text-center">
                  No signature uploaded. Invoices will display an empty Authorized Signature box.
                </span>
              )}
            </div>
          </div>

          {/* Pending Signature Preview Before Saving */}
          {pendingSigPreview && (
            <div className="border-2 border-[#163A63]/40 bg-[#E8EFF8]/40 rounded-xl p-4 sm:p-5 space-y-4">
              <div className="flex items-start justify-between gap-3">
                <div>
                  <h3 className="text-sm font-semibold text-[#0B1F3A]">
                    Signature Preview Before Saving
                  </h3>
                  <p className="text-xs text-[#64748B] mt-0.5">
                    Verify orientation and clarity before applying to invoices. Aspect ratio is
                    preserved without stretching.
                  </p>
                </div>
                <span className="text-[11px] font-mono-num text-[#64748B] shrink-0">
                  {pendingSigPreview.width}×{pendingSigPreview.height}px
                </span>
              </div>

              <div className="rounded-lg border border-[#DCE4EF] bg-white p-4 flex items-center justify-center h-36">
                <img
                  src={pendingSigPreview.dataUrl}
                  alt="Signature preview before saving"
                  className="max-h-full max-w-full w-auto h-auto object-contain"
                />
              </div>

              {/* Optional clean-up & orientation tools */}
              <div className="bg-white border border-[#DCE4EF] rounded-lg p-3.5 space-y-3">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <span className="text-xs font-medium text-[#0B1F3A]">
                    Orientation &amp; Clean Background
                  </span>
                  <div className="flex items-center gap-2">
                    <button
                      type="button"
                      disabled={processingSig}
                      onClick={() =>
                        reprocessPendingSignature({
                          rotationDeg: ((sigRotation + 270) % 360) as RotationDegrees,
                          makeTransparent: sigMakeTransparent,
                          bgSensitivity: sigSensitivity,
                          extractInnerWhiteCanvas: sigExtractFrame,
                        })
                      }
                      className="min-h-[36px] inline-flex items-center gap-1.5 px-2.5 py-1 text-xs font-medium bg-[#F4F7FB] hover:bg-[#E8EFF8] border border-[#DCE4EF] text-[#0B1F3A] rounded-md cursor-pointer"
                    >
                      <RotateCcw className="w-3.5 h-3.5" />
                      <span>Rotate Left</span>
                    </button>
                    <button
                      type="button"
                      disabled={processingSig}
                      onClick={() =>
                        reprocessPendingSignature({
                          rotationDeg: ((sigRotation + 90) % 360) as RotationDegrees,
                          makeTransparent: sigMakeTransparent,
                          bgSensitivity: sigSensitivity,
                          extractInnerWhiteCanvas: sigExtractFrame,
                        })
                      }
                      className="min-h-[36px] inline-flex items-center gap-1.5 px-2.5 py-1 text-xs font-medium bg-[#F4F7FB] hover:bg-[#E8EFF8] border border-[#DCE4EF] text-[#0B1F3A] rounded-md cursor-pointer"
                    >
                      <RotateCw className="w-3.5 h-3.5" />
                      <span>Rotate Right</span>
                    </button>
                  </div>
                </div>

                <div className="flex flex-col sm:flex-row sm:items-center gap-4">
                  <label className="inline-flex items-center gap-2 text-xs text-[#172338] cursor-pointer">
                    <input
                      type="checkbox"
                      checked={sigMakeTransparent}
                      disabled={processingSig}
                      onChange={(e) =>
                        reprocessPendingSignature({
                          rotationDeg: sigRotation,
                          makeTransparent: e.target.checked,
                          bgSensitivity: sigSensitivity,
                          extractInnerWhiteCanvas: sigExtractFrame,
                        })
                      }
                      className="w-4 h-4 rounded border-[#DCE4EF] text-[#0B1F3A]"
                    />
                    <span>Convert white background to transparent PNG</span>
                  </label>

                  {pendingSigPreview.detectedDarkScreenshotFrame && (
                    <label className="inline-flex items-center gap-2 text-xs text-[#172338] cursor-pointer">
                      <input
                        type="checkbox"
                        checked={sigExtractFrame}
                        disabled={processingSig}
                        onChange={(e) =>
                          reprocessPendingSignature({
                            rotationDeg: sigRotation,
                            makeTransparent: sigMakeTransparent,
                            bgSensitivity: sigSensitivity,
                            extractInnerWhiteCanvas: e.target.checked,
                          })
                        }
                        className="w-4 h-4 rounded border-[#DCE4EF] text-[#0B1F3A]"
                      />
                      <span>Remove dark phone screenshot borders</span>
                    </label>
                  )}
                </div>

                {sigMakeTransparent && (
                  <div className="space-y-1.5">
                    <div className="flex items-center justify-between text-xs text-[#64748B]">
                      <span>Paper Transparency Sensitivity</span>
                      <span className="font-mono-num">{sigSensitivity}</span>
                    </div>
                    <input
                      type="range"
                      min={20}
                      max={110}
                      step={5}
                      value={sigSensitivity}
                      disabled={processingSig}
                      onChange={(e) =>
                        reprocessPendingSignature({
                          rotationDeg: sigRotation,
                          makeTransparent: sigMakeTransparent,
                          bgSensitivity: Number(e.target.value),
                          extractInnerWhiteCanvas: sigExtractFrame,
                        })
                      }
                      className="w-full accent-[#0B1F3A] cursor-pointer"
                    />
                  </div>
                )}
              </div>

              <div className="flex flex-wrap items-center gap-2.5">
                <button
                  type="button"
                  disabled={savingSig || processingSig}
                  onClick={handleConfirmSaveSignature}
                  className="min-h-[44px] inline-flex items-center gap-2 px-4 py-2 bg-[#0B1F3A] hover:bg-[#163A63] disabled:opacity-60 text-white text-sm font-medium rounded-lg cursor-pointer"
                >
                  <Check className="w-4 h-4" />
                  <span>{savingSig ? 'Saving...' : 'Confirm & Save Signature'}</span>
                </button>
                <button
                  type="button"
                  disabled={savingSig}
                  onClick={() => {
                    setPendingSigSource(null);
                    setPendingSigPreview(null);
                  }}
                  className="min-h-[44px] inline-flex items-center gap-1.5 px-4 py-2 bg-white border border-[#DCE4EF] hover:bg-[#E8EFF8] text-[#172338] text-sm font-medium rounded-lg cursor-pointer"
                >
                  <X className="w-4 h-4" />
                  <span>Cancel</span>
                </button>
              </div>
            </div>
          )}

          {/* Upload / Replace / Remove Signature Buttons */}
          <input
            ref={sigInputRef}
            type="file"
            accept=".png,.jpg,.jpeg,.webp,image/png,image/jpeg,image/webp"
            onChange={handleSelectSignatureFile}
            className="hidden"
          />

          <div className="flex flex-wrap items-center gap-3">
            <button
              type="button"
              disabled={!isAuthorizedAdmin || processingSig || savingSig}
              onClick={() => sigInputRef.current?.click()}
              className="min-h-[44px] inline-flex items-center gap-2 px-4 py-2.5 bg-[#0B1F3A] hover:bg-[#163A63] disabled:opacity-60 text-white text-sm font-medium rounded-lg transition-colors cursor-pointer"
            >
              {savedSignatureUrl ? (
                <RefreshCw className="w-4 h-4" />
              ) : (
                <ImagePlus className="w-4 h-4" />
              )}
              <span>
                {processingSig
                  ? 'Preparing Preview...'
                  : savedSignatureUrl
                  ? 'Replace Signature'
                  : 'Upload Signature'}
              </span>
            </button>

            {!savedSignatureUrl && !pendingSigPreview && (
              <button
                type="button"
                disabled={!isAuthorizedAdmin || processingSig || savingSig}
                onClick={handleLoadAttachedSignaturePreview}
                className="min-h-[44px] inline-flex items-center gap-2 px-4 py-2.5 bg-[#E8EFF8] hover:bg-[#DCE4EF] disabled:opacity-60 text-[#0B1F3A] text-sm font-medium rounded-lg transition-colors cursor-pointer"
              >
                <Eye className="w-4 h-4" />
                <span>Preview Uploaded Attachment</span>
              </button>
            )}

            {savedSignatureUrl && (
              <button
                type="button"
                disabled={!isAuthorizedAdmin || savingSig}
                onClick={() => setConfirmRemoveSigOpen(true)}
                className="min-h-[44px] inline-flex items-center gap-2 px-4 py-2.5 bg-white border border-[#D64545]/40 hover:bg-[#D64545]/10 disabled:opacity-60 text-[#D64545] text-sm font-medium rounded-lg transition-colors cursor-pointer"
              >
                <Trash2 className="w-4 h-4" />
                <span>Remove Signature</span>
              </button>
            )}
          </div>

          {/* Optional Editable Signatory Name & Designation */}
          <div className="pt-4 border-t border-[#DCE4EF] space-y-3">
            <p className="text-xs font-semibold text-[#0B1F3A]">
              Signatory Name &amp; Designation (Optional)
            </p>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <div>
                <label className="block text-xs font-medium text-[#172338] mb-1">
                  Signatory Name
                </label>
                <input
                  type="text"
                  maxLength={100}
                  value={signatoryName}
                  onChange={(e) => setSignatoryName(e.target.value)}
                  placeholder="e.g. Arsath"
                  className="w-full min-h-[42px] px-3 py-2 text-sm text-[#172338] border border-[#DCE4EF] rounded-lg focus:outline-none focus:ring-2 focus:ring-[#163A63]"
                />
              </div>
              <div>
                <label className="block text-xs font-medium text-[#172338] mb-1">
                  Designation
                </label>
                <input
                  type="text"
                  maxLength={100}
                  value={signatoryDesignation}
                  onChange={(e) => setSignatoryDesignation(e.target.value)}
                  placeholder="e.g. Proprietor"
                  className="w-full min-h-[42px] px-3 py-2 text-sm text-[#172338] border border-[#DCE4EF] rounded-lg focus:outline-none focus:ring-2 focus:ring-[#163A63]"
                />
              </div>
            </div>
            <button
              type="button"
              disabled={!isAuthorizedAdmin || savingSignatory}
              onClick={handleSaveSignatoryDetails}
              className="min-h-[42px] inline-flex items-center gap-2 px-4 py-2 bg-[#E8EFF8] hover:bg-[#DCE4EF] disabled:opacity-60 text-[#0B1F3A] text-sm font-medium rounded-lg transition-colors cursor-pointer"
            >
              <Check className="w-4 h-4" />
              <span>{savingSignatory ? 'Saving...' : 'Save Signatory Details'}</span>
            </button>
          </div>
        </div>

        {/* 4. BANK DETAILS SECTION */}
        <div className="bg-white border border-[#DCE4EF] rounded-xl p-4 sm:p-6 shadow-[0_1px_3px_rgba(11,31,58,0.05)] space-y-5">
          <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 pb-3 border-b border-[#DCE4EF]">
            <div className="flex items-start gap-2.5">
              <Landmark className="w-4 h-4 text-[#0B1F3A] mt-1 shrink-0" />
              <div>
                <h2 className="text-base font-semibold text-[#0B1F3A]">Bank Details</h2>
                <p className="text-xs text-[#64748B] mt-0.5">
                  Configure your business bank account to appear in the Normal Invoice footer.
                  Only details entered and saved here are shown on invoices.
                </p>
              </div>
            </div>

            <label className="inline-flex items-center gap-2.5 text-xs font-medium text-[#0B1F3A] bg-[#F4F7FB] border border-[#DCE4EF] px-3 py-2 rounded-lg cursor-pointer shrink-0 self-start">
              <input
                type="checkbox"
                checked={showBankOnInvoice}
                disabled={!isAuthorizedAdmin || savingBank}
                onChange={(e) => handleToggleBankOnInvoice(e.target.checked)}
                className="w-4 h-4 rounded border-[#DCE4EF] text-[#0B1F3A] accent-[#0B1F3A]"
              />
              <span>Show on Invoices</span>
            </label>
          </div>

          {!savedBankReady && showBankOnInvoice && (
            <div className="p-3 rounded-lg bg-[#E8EFF8]/70 border border-[#CBD8E8] text-xs text-[#0B1F3A]">
              Fill in your required bank details below and click <strong>Save Bank Details</strong>{' '}
              to include them on invoices and PDFs.
            </div>
          )}

          {/* Masked Saved Bank Summary */}
          {savedBankReady && (
            <div className="bg-[#F4F7FB] border border-[#DCE4EF] rounded-xl p-4 space-y-3">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <span className="text-xs font-semibold text-[#0B1F3A]">
                  Saved Bank Payment Summary{' '}
                  <span className="text-[#64748B] font-normal">
                    ({settings.showBankDetailsOnInvoice ? 'Enabled on Invoices' : 'Hidden on Invoices'})
                  </span>
                </span>
                {isAuthorizedAdmin && (
                  <button
                    type="button"
                    onClick={() => setRevealSavedAccount((prev) => !prev)}
                    className="min-h-[34px] inline-flex items-center gap-1.5 px-2.5 py-1 text-xs font-medium bg-white border border-[#DCE4EF] hover:bg-[#E8EFF8] text-[#0B1F3A] rounded-md cursor-pointer"
                  >
                    {revealSavedAccount ? (
                      <>
                        <EyeOff className="w-3.5 h-3.5" />
                        <span>Hide Account No.</span>
                      </>
                    ) : (
                      <>
                        <Eye className="w-3.5 h-3.5" />
                        <span>Reveal Account No.</span>
                      </>
                    )}
                  </button>
                )}
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 gap-x-6 gap-y-2 text-xs">
                <div>
                  <span className="text-[#64748B]">Account Holder: </span>
                  <span className="font-medium text-[#172338]">
                    {settings.bankAccountHolder}
                  </span>
                </div>
                <div>
                  <span className="text-[#64748B]">Bank Name: </span>
                  <span className="font-medium text-[#172338]">
                    {settings.bankName}
                    {settings.bankBranchName ? ` (${settings.bankBranchName})` : ''}
                  </span>
                </div>
                <div>
                  <span className="text-[#64748B]">Account Number: </span>
                  <span className="font-mono-num font-semibold text-[#0B1F3A]">
                    {revealSavedAccount && isAuthorizedAdmin
                      ? settings.bankAccountNumber
                      : maskAccountNumber(settings.bankAccountNumber || '')}
                  </span>
                </div>
                <div>
                  <span className="text-[#64748B]">IFSC Code: </span>
                  <span className="font-mono-num font-medium text-[#172338]">
                    {settings.bankIfscCode}
                  </span>
                </div>
                {settings.bankUpiId && (
                  <div className="sm:col-span-2">
                    <span className="text-[#64748B]">UPI ID: </span>
                    <span className="font-mono-num font-medium text-[#172338]">
                      {settings.bankUpiId}
                    </span>
                  </div>
                )}
              </div>
            </div>
          )}

          <form onSubmit={handleSaveBankDetails} className="space-y-4">
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <div>
                <label className="block text-xs font-medium text-[#172338] mb-1">
                  Account Holder Name *
                </label>
                <input
                  type="text"
                  maxLength={120}
                  value={bankAccountHolder}
                  onChange={(e) => setBankAccountHolder(e.target.value)}
                  placeholder="Account holder or business name"
                  className="w-full min-h-[42px] px-3 py-2 text-sm text-[#172338] border border-[#DCE4EF] rounded-lg focus:outline-none focus:ring-2 focus:ring-[#163A63]"
                />
              </div>
              <div>
                <label className="block text-xs font-medium text-[#172338] mb-1">
                  Bank Name *
                </label>
                <input
                  type="text"
                  maxLength={120}
                  value={bankName}
                  onChange={(e) => setBankName(e.target.value)}
                  placeholder="e.g. State Bank of India"
                  className="w-full min-h-[42px] px-3 py-2 text-sm text-[#172338] border border-[#DCE4EF] rounded-lg focus:outline-none focus:ring-2 focus:ring-[#163A63]"
                />
              </div>
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <div>
                <label className="block text-xs font-medium text-[#172338] mb-1">
                  Account Number *
                </label>
                <div className="relative">
                  <input
                    type={showAccountInput ? 'text' : 'password'}
                    autoComplete="off"
                    maxLength={30}
                    value={bankAccountNumber}
                    onChange={(e) => setBankAccountNumber(e.target.value)}
                    placeholder="Enter account number"
                    className="w-full min-h-[42px] pl-3 pr-10 py-2 text-sm font-mono-num text-[#172338] border border-[#DCE4EF] rounded-lg focus:outline-none focus:ring-2 focus:ring-[#163A63]"
                  />
                  {isAuthorizedAdmin && (
                    <button
                      type="button"
                      onClick={() => setShowAccountInput((v) => !v)}
                      aria-label={showAccountInput ? 'Mask account number' : 'Reveal account number'}
                      title={showAccountInput ? 'Mask account number' : 'Reveal account number'}
                      className="absolute right-1.5 top-1/2 -translate-y-1/2 min-h-[34px] min-w-[34px] inline-flex items-center justify-center rounded-md text-[#64748B] hover:text-[#0B1F3A] hover:bg-[#F4F7FB] cursor-pointer"
                    >
                      {showAccountInput ? (
                        <EyeOff className="w-4 h-4" />
                      ) : (
                        <Eye className="w-4 h-4" />
                      )}
                    </button>
                  )}
                </div>
              </div>
              <div>
                <label className="block text-xs font-medium text-[#172338] mb-1">
                  IFSC Code *
                </label>
                <input
                  type="text"
                  maxLength={20}
                  value={bankIfscCode}
                  onChange={(e) => setBankIfscCode(e.target.value.toUpperCase())}
                  placeholder="e.g. SBIN0001234"
                  className="w-full min-h-[42px] px-3 py-2 text-sm font-mono-num uppercase text-[#172338] border border-[#DCE4EF] rounded-lg focus:outline-none focus:ring-2 focus:ring-[#163A63]"
                />
              </div>
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <div>
                <label className="block text-xs font-medium text-[#172338] mb-1">
                  Branch Name (Optional)
                </label>
                <input
                  type="text"
                  maxLength={120}
                  value={bankBranchName}
                  onChange={(e) => setBankBranchName(e.target.value)}
                  placeholder="Optional branch location"
                  className="w-full min-h-[42px] px-3 py-2 text-sm text-[#172338] border border-[#DCE4EF] rounded-lg focus:outline-none focus:ring-2 focus:ring-[#163A63]"
                />
              </div>
              <div>
                <label className="block text-xs font-medium text-[#172338] mb-1">
                  UPI ID (Optional)
                </label>
                <input
                  type="text"
                  maxLength={120}
                  value={bankUpiId}
                  onChange={(e) => setBankUpiId(e.target.value)}
                  placeholder="e.g. yourname@okaxis"
                  className="w-full min-h-[42px] px-3 py-2 text-sm font-mono-num text-[#172338] border border-[#DCE4EF] rounded-lg focus:outline-none focus:ring-2 focus:ring-[#163A63]"
                />
              </div>
            </div>

            <div className="flex flex-wrap items-center gap-3 pt-1">
              <button
                type="submit"
                disabled={!isAuthorizedAdmin || savingBank}
                className="min-h-[44px] inline-flex items-center gap-2 px-5 py-2.5 bg-[#0B1F3A] hover:bg-[#163A63] disabled:opacity-60 text-white text-sm font-medium rounded-lg transition-colors cursor-pointer"
              >
                <Check className="w-4 h-4" />
                <span>{savingBank ? 'Saving...' : 'Save Bank Details'}</span>
              </button>

              {savedBankReady && (
                <button
                  type="button"
                  disabled={!isAuthorizedAdmin || savingBank}
                  onClick={() => setConfirmClearBankOpen(true)}
                  className="min-h-[44px] inline-flex items-center gap-2 px-4 py-2.5 bg-white border border-[#D64545]/40 hover:bg-[#D64545]/10 disabled:opacity-60 text-[#D64545] text-sm font-medium rounded-lg transition-colors cursor-pointer"
                >
                  <Trash2 className="w-4 h-4" />
                  <span>Clear Bank Details</span>
                </button>
              )}
            </div>
          </form>
        </div>

        {/* 5. PAYMENT QR CODE SECTION */}
        <div className="bg-white border border-[#DCE4EF] rounded-xl p-4 sm:p-6 shadow-[0_1px_3px_rgba(11,31,58,0.05)] space-y-5">
          <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 pb-3 border-b border-[#DCE4EF]">
            <div className="flex items-start gap-2.5">
              <QrCode className="w-4 h-4 text-[#0B1F3A] mt-1 shrink-0" />
              <div>
                <h2 className="text-base font-semibold text-[#0B1F3A]">Payment QR Code</h2>
                <p className="text-xs text-[#64748B] mt-0.5">
                  Upload your bank/UPI QR image or generate a verified UPI QR code after
                  confirming your UPI ID. Displayed near bank details with a &ldquo;Scan to Pay&rdquo;
                  label.
                </p>
              </div>
            </div>

            <label className="inline-flex items-center gap-2.5 text-xs font-medium text-[#0B1F3A] bg-[#F4F7FB] border border-[#DCE4EF] px-3 py-2 rounded-lg cursor-pointer shrink-0 self-start">
              <input
                type="checkbox"
                checked={showQrOnInvoice}
                disabled={!isAuthorizedAdmin || savingQr}
                onChange={(e) => handleToggleQrOnInvoice(e.target.checked)}
                className="w-4 h-4 rounded border-[#DCE4EF] text-[#0B1F3A] accent-[#0B1F3A]"
              />
              <span>Print QR on Invoices</span>
            </label>
          </div>

          {/* Saved QR Preview */}
          {savedQrUrl && (
            <div className="bg-[#F4F7FB] border border-[#DCE4EF] rounded-xl p-4 flex flex-col sm:flex-row items-center justify-between gap-4">
              <div className="flex flex-col min-[380px]:flex-row items-center gap-3 sm:gap-4 min-w-0 text-center min-[380px]:text-left">
                <div className="bg-white border border-[#DCE4EF] rounded-lg p-2 shrink-0 text-center">
                  <img
                    src={savedQrUrl}
                    alt="Saved Payment QR Code"
                    className="w-24 h-24 object-contain mx-auto"
                  />
                  <span className="block text-[10px] font-semibold text-[#0B1F3A] mt-1">
                    Scan to Pay
                  </span>
                </div>
                <div className="space-y-1 text-xs min-w-0">
                  <p className="font-semibold text-[#0B1F3A]">
                    {settings.qrCodeMode === 'generated'
                      ? 'Generated UPI QR Code'
                      : 'Uploaded Payment QR Image'}
                  </p>
                  {settings.qrCodeMode === 'generated' && settings.qrUpiId && (
                    <p className="text-[#172338] font-mono-num break-all">UPI: {settings.qrUpiId}</p>
                  )}
                  {settings.qrCodeMode === 'generated' && settings.qrPayeeName && (
                    <p className="text-[#64748B] break-words">Payee: {settings.qrPayeeName}</p>
                  )}
                  <p className="text-[#64748B]">
                    Status:{' '}
                    <span
                      className={
                        settings.showQrOnInvoice
                          ? 'text-[#16805D] font-medium'
                          : 'text-[#64748B]'
                      }
                    >
                      {settings.showQrOnInvoice ? 'Enabled on Invoices & PDFs' : 'Hidden'}
                    </span>
                  </p>
                </div>
              </div>

              <button
                type="button"
                disabled={!isAuthorizedAdmin || savingQr}
                onClick={() => setConfirmRemoveQrOpen(true)}
                className="w-full sm:w-auto min-h-[40px] inline-flex items-center justify-center gap-1.5 px-3.5 py-2 bg-white border border-[#D64545]/40 hover:bg-[#D64545]/10 text-[#D64545] text-xs font-medium rounded-lg cursor-pointer shrink-0"
              >
                <Trash2 className="w-3.5 h-3.5" />
                <span>Remove QR Code</span>
              </button>
            </div>
          )}

          {/* Mode Tabs: Upload Image vs Generate Verified UPI QR */}
          <div className="flex flex-wrap sm:inline-flex p-1 bg-[#E8EFF8] rounded-lg w-full sm:w-auto gap-1">
            <button
              type="button"
              onClick={() => {
                setQrMethodTab('upload');
                setPendingQrPreview(null);
              }}
              className={`min-h-[38px] flex-1 sm:flex-initial px-3.5 py-1.5 text-xs font-medium rounded-md transition-colors cursor-pointer ${
                qrMethodTab === 'upload'
                  ? 'bg-[#0B1F3A] text-white'
                  : 'text-[#172338] hover:bg-white/70'
              }`}
            >
              Upload QR Image
            </button>
            <button
              type="button"
              onClick={() => {
                setQrMethodTab('generate');
                setPendingQrPreview(null);
              }}
              className={`min-h-[38px] flex-1 sm:flex-initial px-3.5 py-1.5 text-xs font-medium rounded-md transition-colors cursor-pointer ${
                qrMethodTab === 'generate'
                  ? 'bg-[#0B1F3A] text-white'
                  : 'text-[#172338] hover:bg-white/70'
              }`}
            >
              Generate UPI QR Code
            </button>
          </div>

          {qrMethodTab === 'upload' ? (
            <div className="space-y-3">
              <input
                ref={qrInputRef}
                type="file"
                accept=".png,.jpg,.jpeg,.webp,image/png,image/jpeg,image/webp"
                onChange={handleSelectQrFile}
                className="hidden"
              />
              <div className="flex flex-wrap items-center gap-3">
                <button
                  type="button"
                  disabled={!isAuthorizedAdmin || processingQr || savingQr}
                  onClick={() => qrInputRef.current?.click()}
                  className="min-h-[44px] inline-flex items-center gap-2 px-4 py-2.5 bg-[#0B1F3A] hover:bg-[#163A63] disabled:opacity-60 text-white text-sm font-medium rounded-lg cursor-pointer"
                >
                  <ImagePlus className="w-4 h-4" />
                  <span>
                    {processingQr
                      ? 'Loading QR Image...'
                      : savedQrUrl
                      ? 'Upload Replacement QR'
                      : 'Upload QR Image'}
                  </span>
                </button>
                <span className="text-xs text-[#64748B]">
                  Supports PNG, JPG, WebP (max 5 MB). Previewed before saving.
                </span>
              </div>
            </div>
          ) : (
            <div className="space-y-4 bg-[#F4F7FB] border border-[#DCE4EF] rounded-xl p-4">
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <div>
                  <label className="block text-xs font-medium text-[#172338] mb-1">
                    Verified UPI ID *
                  </label>
                  <input
                    type="text"
                    maxLength={120}
                    value={qrUpiInput}
                    onChange={(e) => {
                      setQrUpiInput(e.target.value);
                      setPendingQrPreview(null);
                    }}
                    placeholder="e.g. business@okaxis"
                    className="w-full min-h-[42px] px-3 py-2 text-sm font-mono-num text-[#172338] bg-white border border-[#DCE4EF] rounded-lg focus:outline-none focus:ring-2 focus:ring-[#163A63]"
                  />
                </div>
                <div>
                  <label className="block text-xs font-medium text-[#172338] mb-1">
                    Confirmed Payee / Account Name *
                  </label>
                  <input
                    type="text"
                    maxLength={120}
                    value={qrPayeeInput}
                    onChange={(e) => {
                      setQrPayeeInput(e.target.value);
                      setPendingQrPreview(null);
                    }}
                    placeholder="Payee name registered with UPI"
                    className="w-full min-h-[42px] px-3 py-2 text-sm text-[#172338] bg-white border border-[#DCE4EF] rounded-lg focus:outline-none focus:ring-2 focus:ring-[#163A63]"
                  />
                </div>
              </div>

              <label className="inline-flex items-start gap-2.5 text-xs text-[#172338] cursor-pointer">
                <input
                  type="checkbox"
                  checked={qrConfirmedDetails}
                  onChange={(e) => setQrConfirmedDetails(e.target.checked)}
                  className="mt-0.5 w-4 h-4 rounded border-[#DCE4EF] text-[#0B1F3A]"
                />
                <span>
                  I confirm that the UPI ID and Payee Name above are verified and belong to this
                  business. (If automatic generation fails, use Upload QR Image instead.)
                </span>
              </label>

              <div>
                <button
                  type="button"
                  disabled={!isAuthorizedAdmin || processingQr || savingQr}
                  onClick={handleGenerateUpiQrPreview}
                  className="min-h-[42px] inline-flex items-center gap-2 px-4 py-2 bg-[#163A63] hover:bg-[#0B1F3A] disabled:opacity-60 text-white text-sm font-medium rounded-lg cursor-pointer"
                >
                  <QrCode className="w-4 h-4" />
                  <span>{processingQr ? 'Generating...' : 'Generate QR Preview'}</span>
                </button>
              </div>
            </div>
          )}

          {/* Pending QR Preview Before Saving */}
          {pendingQrPreview && (
            <div className="border-2 border-[#163A63]/40 bg-[#E8EFF8]/40 rounded-xl p-4 sm:p-5 space-y-4">
              <div>
                <h3 className="text-sm font-semibold text-[#0B1F3A]">
                  Payment QR Preview Before Saving
                </h3>
                <p className="text-xs text-[#64748B] mt-0.5">
                  Please scan or verify this QR code before saving it to your invoices.
                </p>
              </div>

              <div className="flex flex-col sm:flex-row items-center gap-4">
                <div className="bg-white border border-[#DCE4EF] rounded-xl p-3 text-center shrink-0">
                  <img
                    src={pendingQrPreview.dataUrl}
                    alt="Payment QR Preview"
                    className="w-36 h-36 object-contain mx-auto"
                  />
                  <span className="block text-[11px] font-semibold text-[#0B1F3A] mt-1.5">
                    Scan to Pay
                  </span>
                </div>
                <div className="text-xs text-[#172338] space-y-1.5">
                  <p className="font-semibold text-[#0B1F3A]">
                    {pendingQrPreview.mode === 'generated'
                      ? 'Generated from Verified UPI Details'
                      : 'Uploaded QR Image'}
                  </p>
                  {pendingQrPreview.upiId && (
                    <p className="font-mono-num">UPI ID: {pendingQrPreview.upiId}</p>
                  )}
                  {pendingQrPreview.payeeName && (
                    <p>Payee Name: {pendingQrPreview.payeeName}</p>
                  )}
                  <p className="text-[#64748B]">
                    If the QR code does not scan cleanly on your phone, cancel and upload your
                    bank app&apos;s QR image directly.
                  </p>
                </div>
              </div>

              <div className="flex flex-wrap items-center gap-2.5">
                <button
                  type="button"
                  disabled={savingQr}
                  onClick={handleConfirmSaveQr}
                  className="min-h-[44px] inline-flex items-center gap-2 px-4 py-2 bg-[#0B1F3A] hover:bg-[#163A63] disabled:opacity-60 text-white text-sm font-medium rounded-lg cursor-pointer"
                >
                  <Check className="w-4 h-4" />
                  <span>{savingQr ? 'Saving...' : 'Confirm & Save QR Code'}</span>
                </button>
                <button
                  type="button"
                  disabled={savingQr}
                  onClick={() => setPendingQrPreview(null)}
                  className="min-h-[44px] inline-flex items-center gap-1.5 px-4 py-2 bg-white border border-[#DCE4EF] hover:bg-[#E8EFF8] text-[#172338] text-sm font-medium rounded-lg cursor-pointer"
                >
                  <X className="w-4 h-4" />
                  <span>Cancel</span>
                </button>
              </div>
            </div>
          )}
        </div>
      </div>

      {/* Security & Database Summary */}
      <div className="bg-white border border-[#DCE4EF] rounded-xl p-4 sm:p-6 space-y-4 self-start shadow-[0_1px_3px_rgba(11,31,58,0.05)] min-w-0">
        <div className="flex items-center gap-2 text-[#0B1F3A]">
          <ShieldCheck className="w-5 h-5 text-[#163A63]" />
          <h3 className="text-sm font-semibold text-[#0B1F3A]">
            Database &amp; Security Architecture
          </h3>
        </div>
        <div className="text-xs text-[#64748B] space-y-2.5 leading-relaxed">
          <p>
            <strong className="text-[#172338]">Cloud Persistence:</strong> Connected to Firebase Cloud
            Firestore. Every customer, invoice, job cost, expense, payment, logo, signature, bank
            profile, and QR image is persisted online across devices.
          </p>
          <p>
            <strong className="text-[#172338]">Administrator Access:</strong>{' '}
            {userEmail ? `Signed in as ${userEmail}. ` : ''}
            Logo, signature, bank details, and payment QR changes require verified Google Sign-In.
          </p>
          <p>
            <strong className="text-[#172338]">Owner-Only Rules:</strong> Firestore security rules
            enforce strict owner-only access (<code>ownerId == request.auth.uid</code>) and schema
            validation on every write.
          </p>
        </div>

        <div className="pt-4 border-t border-[#DCE4EF] space-y-2.5">
          <h4 className="text-xs font-semibold text-[#0B1F3A]">
            Firestore Backup &amp; Safe Test-Data Review
          </h4>
          <p className="text-xs text-[#64748B] leading-relaxed">
            Download a full JSON backup of all Cloud Firestore collections before reviewing or
            removing any leftover test records. Real records are never modified automatically.
          </p>
          <div className="flex flex-col gap-2">
            <button
              type="button"
              disabled={exportingBackup}
              onClick={async () => {
                setExportingBackup(true);
                try {
                  const payload = await exportWorkspaceBackup(uid);
                  const blob = new Blob([JSON.stringify(payload, null, 2)], {
                    type: 'application/json',
                  });
                  const url = URL.createObjectURL(blob);
                  const link = document.createElement('a');
                  link.href = url;
                  link.download = `netzone-firestore-backup-${todayISO()}.json`;
                  document.body.appendChild(link);
                  link.click();
                  document.body.removeChild(link);
                  URL.revokeObjectURL(url);
                  onNotify('Full Firestore backup exported as JSON.', 'success');
                } catch (err) {
                  onNotify(
                    err instanceof Error ? err.message : 'Failed to export Firestore backup.',
                    'error'
                  );
                } finally {
                  setExportingBackup(false);
                }
              }}
              className="min-h-[40px] inline-flex items-center justify-center gap-2 px-3 py-2 bg-[#0B1F3A] hover:bg-[#163A63] disabled:opacity-60 text-white text-xs font-medium rounded-lg transition-colors cursor-pointer"
            >
              <Download className="w-3.5 h-3.5" />
              <span>{exportingBackup ? 'Exporting Backup...' : 'Download Firestore Backup (.json)'}</span>
            </button>
            <button
              type="button"
              onClick={() => {
                const found = findFlaggedTestCandidates({
                  customers,
                  invoices,
                  payments,
                  jobCostings,
                  expenses,
                });
                setScanResults(found);
              }}
              className="min-h-[40px] inline-flex items-center justify-center gap-2 px-3 py-2 bg-[#E8EFF8] hover:bg-[#DCE4EF] text-[#0B1F3A] text-xs font-medium rounded-lg transition-colors cursor-pointer"
            >
              <Search className="w-3.5 h-3.5" />
              <span>Scan for Test / Placeholder Records</span>
            </button>
          </div>

          {scanResults !== null && (
            <div className="mt-2 rounded-lg border border-[#DCE4EF] bg-[#F4F7FB] p-3 space-y-2.5">
              {scanResults.length === 0 ? (
                <p className="text-xs text-[#16805D] font-medium">
                  No obvious test or placeholder records detected in live Firestore collections.
                </p>
              ) : (
                <>
                  <p className="text-xs font-semibold text-[#0B1F3A]">
                    Flagged for Manual Review ({scanResults.length})
                  </p>
                  <div className="space-y-2 max-h-60 overflow-y-auto pr-1">
                    {scanResults.map((item) => (
                      <div
                        key={`${item.collection}-${item.id}`}
                        className="bg-white border border-[#DCE4EF] rounded-md p-2.5 space-y-1 text-xs"
                      >
                        <div className="flex items-start justify-between gap-2">
                          <span className="font-semibold text-[#0B1F3A] break-words">
                            [{item.collection}] {item.label}
                          </span>
                          <button
                            type="button"
                            disabled={!item.canDeleteSafely}
                            onClick={() => setDeleteCandidateTarget(item)}
                            className="shrink-0 px-2 py-1 text-[11px] font-medium rounded bg-[#D64545]/10 text-[#D64545] hover:bg-[#D64545]/20 disabled:opacity-40 cursor-pointer disabled:cursor-not-allowed"
                          >
                            Delete
                          </button>
                        </div>
                        <p className="text-[#64748B]">{item.reason}</p>
                        <p className="text-[11px] text-[#172338]">{item.dependentWarning}</p>
                      </div>
                    ))}
                  </div>
                </>
              )}
            </div>
          )}
        </div>

        <div className="pt-4 border-t border-[#DCE4EF] space-y-2.5">
          <h4 className="text-xs font-semibold text-[#0B1F3A]">
            Install on Phone / Desktop
          </h4>
          <p className="text-xs text-[#64748B] leading-relaxed">
            Install Netzone Business Manager as a standalone app for quick launch from your home
            screen.
          </p>
          <PWAInstallButton variant="settings" />
        </div>
      </div>

      {/* Confirmation Dialogs */}
      <ConfirmDialog
        open={confirmRestoreOpen}
        title="Restore Default Netzone Logo?"
        message="This will remove your custom uploaded logo and restore the default Netzone company logo across the sidebar and all future PDFs."
        confirmLabel="Restore Default"
        busy={savingLogo}
        onConfirm={handleRestoreDefaultLogo}
        onCancel={() => !savingLogo && setConfirmRestoreOpen(false)}
      />

      <ConfirmDialog
        open={confirmRemoveSigOpen}
        title="Remove Authorized Signature?"
        message="This will remove the saved signature image from Cloud Firestore. Invoices will display an empty Authorized Signature box until a new signature is uploaded."
        confirmLabel="Remove Signature"
        busy={savingSig}
        onConfirm={handleRemoveSignature}
        onCancel={() => !savingSig && setConfirmRemoveSigOpen(false)}
      />

      <ConfirmDialog
        open={confirmClearBankOpen}
        title="Clear Saved Bank Details?"
        message="This will erase all saved bank account details and hide the bank payment section from invoices and PDFs."
        confirmLabel="Clear Bank Details"
        busy={savingBank}
        onConfirm={handleClearBankDetails}
        onCancel={() => !savingBank && setConfirmClearBankOpen(false)}
      />

      <ConfirmDialog
        open={confirmRemoveQrOpen}
        title="Remove Payment QR Code?"
        message="This will delete the saved Payment QR Code and disable it from invoice previews, prints, and PDFs."
        confirmLabel="Remove QR Code"
        busy={savingQr}
        onConfirm={handleRemoveQr}
        onCancel={() => !savingQr && setConfirmRemoveQrOpen(false)}
      />

      <ConfirmDialog
        open={Boolean(deleteCandidateTarget)}
        title="Delete Flagged Test Record?"
        message={
          deleteCandidateTarget
            ? `Permanently delete [${deleteCandidateTarget.collection}] "${deleteCandidateTarget.label}" from Cloud Firestore? ${deleteCandidateTarget.dependentWarning}`
            : ''
        }
        confirmLabel="Confirm Delete"
        busy={deletingCandidate}
        onConfirm={async () => {
          if (!deleteCandidateTarget) return;
          setDeletingCandidate(true);
          try {
            if (deleteCandidateTarget.collection === 'customers') {
              await deleteCustomer(deleteCandidateTarget.id);
            } else if (deleteCandidateTarget.collection === 'invoices') {
              const inv = invoices.find((i) => i.id === deleteCandidateTarget.id);
              if (inv) {
                const linked = payments.filter((p) => p.invoiceId === inv.id);
                await deleteInvoiceAndPayments(uid, inv, linked);
              }
            } else if (deleteCandidateTarget.collection === 'jobCostings') {
              await deleteJobCosting(deleteCandidateTarget.id);
            } else if (deleteCandidateTarget.collection === 'expenses') {
              await deleteExpense(deleteCandidateTarget.id);
            }
            setScanResults((prev) =>
              prev
                ? prev.filter(
                    (r) =>
                      !(
                        r.collection === deleteCandidateTarget.collection &&
                        r.id === deleteCandidateTarget.id
                      )
                  )
                : prev
            );
            setDeleteCandidateTarget(null);
            onNotify('Selected test record removed from Cloud Firestore.', 'success');
          } catch (err) {
            onNotify(
              err instanceof Error ? err.message : 'Failed to delete test record.',
              'error'
            );
          } finally {
            setDeletingCandidate(false);
          }
        }}
        onCancel={() => !deletingCandidate && setDeleteCandidateTarget(null)}
      />
    </div>
  );
}
