import type { BusinessSettings, Invoice, InvoiceItem } from '../types';
import { formatCurrency, formatDisplayDate } from '../utils/format';
import { hasConfiguredBankDetails } from '../utils/invoiceAssets';

interface InvoiceSheetProps {
  invoice: Invoice;
  items: InvoiceItem[];
  settings: BusinessSettings;
  headerLogoSrc?: string;
}

export function normalizeDisplayBusinessName(rawName?: string): string {
  const trimmed = rawName?.trim() || '';
  if (!trimmed || trimmed === 'Netzone Mesh & Interiors') {
    return 'Netzone';
  }
  return trimmed;
}

export function InvoiceSheet({
  invoice,
  items,
  settings,
  headerLogoSrc,
}: InvoiceSheetProps) {
  const sym = settings.currencySymbol || '₹';
  const displayBusinessName = normalizeDisplayBusinessName(settings.businessName);
  const isVoided = invoice.status === 'voided';

  const showBank =
    Boolean(settings.showBankDetailsOnInvoice) && hasConfiguredBankDetails(settings);
  const showQr = Boolean(settings.showQrOnInvoice) && Boolean(settings.qrCodeUrl?.trim());
  const signatureSrc = settings.signatureUrl?.trim() || '';
  const sigName = settings.signatoryName?.trim() || '';
  const sigRole = settings.signatoryDesignation?.trim() || '';

  const noteText = [
    isVoided && invoice.voidReason?.trim() ? `Void Reason: ${invoice.voidReason.trim()}` : '',
    invoice.notes?.trim() || '',
  ]
    .filter(Boolean)
    .join(' · ');

  const customerFullAddress = invoice.customerPincode?.trim()
    ? `${invoice.customerAddress} - ${invoice.customerPincode.trim()}`
    : invoice.customerAddress;

  return (
    <div className="print-container bg-white text-[#4B5563] overflow-hidden print:overflow-visible">
      {/* Curved Navy-Blue Invoice Header */}
      <div className="relative w-full overflow-hidden bg-white">
        <svg
          viewBox="0 0 800 176"
          preserveAspectRatio="none"
          aria-hidden="true"
          className="absolute inset-0 w-full h-full pointer-events-none select-none"
        >
          {/* Main curved navy-blue header shape */}
          <path
            d="M0,0 L800,0 L800,124 C650,154 500,148 340,134 C200,122 90,134 0,172 Z"
            fill="#0B1F3A"
          />
          {/* Subtle upper sweeping secondary blue wave */}
          <path
            d="M0,0 L620,0 C450,52 210,42 0,88 Z"
            fill="#164B85"
            fillOpacity="0.6"
          />
          <path
            d="M0,0 L410,0 C285,32 125,26 0,60 Z"
            fill="#164B85"
            fillOpacity="0.45"
          />
          {/* Soft lower-right wave accent */}
          <path
            d="M340,134 C500,148 650,154 800,124 L800,98 C645,134 495,136 340,134 Z"
            fill="#164B85"
            fillOpacity="0.5"
          />
        </svg>

        <div className="relative z-10 flex flex-col sm:flex-row sm:items-center print:flex-row print:items-center justify-between gap-3 sm:gap-4 px-4 sm:px-10 print:px-10 pt-5 pb-10 sm:pt-7 sm:pb-14 print:pt-7 print:pb-14">
          <div className="flex items-center gap-3 sm:gap-3.5 min-w-0">
            {headerLogoSrc && (
              <img
                src={headerLogoSrc}
                alt="Netzone logo"
                className="h-10 sm:h-14 print:h-14 w-auto max-w-[100px] sm:max-w-[130px] print:max-w-[130px] object-contain shrink-0"
              />
            )}
            <h2 className="text-base sm:text-[22px] print:text-[22px] font-bold text-white tracking-wide whitespace-nowrap">
              NETZONE INVOICE
            </h2>
          </div>

          <div className="sm:text-right print:text-right shrink-0">
            <p className="text-xs sm:text-base print:text-base font-semibold text-white tracking-wide tabular-nums whitespace-nowrap">
              NO: {invoice.invoiceNumber}
            </p>
          </div>
        </div>
      </div>

      {/* Body Content */}
      <div className="px-4 sm:px-10 print:px-10 pb-7 sm:pb-9 print:pb-9 pt-3 sm:pt-4 print:pt-4 space-y-5 sm:space-y-6 bg-white">
        {isVoided && (
          <div className="px-3.5 py-2 border border-[#0B1F3A]/35 bg-[#F4F7FB] text-xs font-semibold text-[#0B1F3A] uppercase tracking-wide">
            Voided Invoice — Excluded from Active Sales &amp; Reports
          </div>
        )}

        {/* Two-Column Customer (Bill To) and Business (From) Details */}
        <div className="space-y-4">
          <div className="grid grid-cols-1 sm:grid-cols-2 print:grid-cols-2 gap-6 items-start">
            {/* Left: Bill To */}
            <div className="space-y-1">
              <p className="text-sm font-bold text-[#0B1F3A]">Bill To:</p>
              <p className="text-[14px] font-semibold text-[#0B1F3A] pt-0.5">
                {invoice.customerName}
              </p>
              {invoice.customerPhone && (
                <p className="text-[13px] text-[#4B5563] tabular-nums">
                  {invoice.customerPhone}
                </p>
              )}
              {customerFullAddress && (
                <p className="text-[13px] text-[#4B5563] leading-relaxed max-w-xs break-words">
                  {customerFullAddress}
                </p>
              )}
              {invoice.workSiteAddress?.trim() && (
                <p className="text-[12.5px] text-[#4B5563] leading-relaxed max-w-xs break-words pt-0.5">
                  <span className="font-medium text-[#0B1F3A]">Work Site:</span>{' '}
                  {invoice.workSiteAddress.trim()}
                </p>
              )}
            </div>

            {/* Right: From (Netzone Business Contact Details from Settings) */}
            <div className="space-y-1 sm:text-right print:text-right">
              <p className="text-sm font-bold text-[#0B1F3A]">From:</p>
              <p className="text-[14px] font-semibold text-[#0B1F3A] pt-0.5">
                {displayBusinessName}
              </p>
              {settings.phone?.trim() && (
                <p className="text-[13px] text-[#4B5563] tabular-nums">
                  {settings.phone.trim()}
                </p>
              )}
              {settings.email?.trim() && (
                <p className="text-[13px] text-[#4B5563] break-all">
                  {settings.email.trim()}
                </p>
              )}
              {settings.address?.trim() && (
                <p className="text-[13px] text-[#4B5563] leading-relaxed sm:ml-auto print:ml-auto max-w-xs break-words">
                  {settings.address.trim()}
                </p>
              )}
            </div>
          </div>

          {/* Invoice Date */}
          <div className="pt-1">
            <p className="text-[13.5px] text-[#4B5563]">
              <span className="font-medium text-[#0B1F3A]">Date:</span>{' '}
              {formatDisplayDate(invoice.date)}
            </p>
          </div>
        </div>

        {/* Material Line Items Table */}
        <div className="w-full overflow-x-auto print:overflow-visible">
          <table className="w-full min-w-[500px] sm:min-w-0 sm:table-fixed print:min-w-0 print:table-fixed border-collapse border border-[#CBD5E1] text-[13px]">
            <thead>
              <tr className="bg-[#0B1F3A] text-white">
                <th className="w-[46%] text-left font-semibold px-3.5 py-3 border border-[#0B1F3A]">
                  Material Name
                </th>
                <th className="w-[16%] text-right font-semibold px-3 py-3 border border-[#0B1F3A]">
                  Sq. Feet
                </th>
                <th className="w-[19%] text-right font-semibold px-3 py-3 border border-[#0B1F3A]">
                  Rate / Sq. Ft. ({sym})
                </th>
                <th className="w-[19%] text-right font-semibold px-3.5 py-3 border border-[#0B1F3A]">
                  Total ({sym})
                </th>
              </tr>
            </thead>
            <tbody>
              {items.map((item, idx) => {
                const sqFeet = Number(item.sqFeet ?? item.quantity ?? 0);
                const legacyUnit =
                  item.unit && item.unit !== 'sq ft' ? ` (${item.unit})` : '';
                return (
                  <tr key={idx} className="bg-white">
                    <td className="px-3.5 py-3 border border-[#D1D5DB] text-[#4B5563] break-words whitespace-normal align-top">
                      {item.description}
                      {legacyUnit}
                    </td>
                    <td className="px-3 py-3 border border-[#D1D5DB] text-right text-[#4B5563] tabular-nums align-top">
                      {sqFeet}
                    </td>
                    <td className="px-3 py-3 border border-[#D1D5DB] text-right text-[#4B5563] tabular-nums align-top">
                      {formatCurrency(item.unitPrice, sym)}
                    </td>
                    <td className="px-3.5 py-3 border border-[#D1D5DB] text-right font-medium text-[#0B1F3A] tabular-nums align-top">
                      {formatCurrency(item.lineTotal, sym)}
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>

        {/* Right-Aligned Navy-Blue Totals Panel */}
        <div className="print-avoid-break flex justify-end">
          <div className="w-full sm:w-[46%] print:w-[46%] bg-[#0B1F3A] text-white overflow-hidden">
            <div className="px-4 py-3 space-y-2 text-[13px]">
              <div className="flex items-center justify-between gap-4">
                <span className="text-[#E2E8F0]">Subtotal</span>
                <span className="font-medium tabular-nums">
                  {formatCurrency(invoice.subtotal, sym)}
                </span>
              </div>

              {invoice.discount > 0 && (
                <div className="flex items-center justify-between gap-4">
                  <span className="text-[#E2E8F0]">Discount</span>
                  <span className="font-medium tabular-nums">
                    - {formatCurrency(invoice.discount, sym)}
                  </span>
                </div>
              )}

              {(invoice.labourCharges || 0) > 0 && (
                <div className="flex items-center justify-between gap-4">
                  <span className="text-[#E2E8F0]">Labour Charges</span>
                  <span className="font-medium tabular-nums">
                    + {formatCurrency(invoice.labourCharges || 0, sym)}
                  </span>
                </div>
              )}

              {(invoice.transportCharges || 0) > 0 && (
                <div className="flex items-center justify-between gap-4">
                  <span className="text-[#E2E8F0]">Transport Charges</span>
                  <span className="font-medium tabular-nums">
                    + {formatCurrency(invoice.transportCharges || 0, sym)}
                  </span>
                </div>
              )}
            </div>

            {/* Highlighted Grand Total Row */}
            <div className="bg-[#164B85] px-4 py-2.5 flex items-center justify-between gap-4 text-[14.5px] font-bold">
              <span>Grand Total</span>
              <span className="tabular-nums">{formatCurrency(invoice.total, sym)}</span>
            </div>

            {/* Advance Paid & Balance Due */}
            <div className="px-4 py-3 space-y-2 text-[13px]">
              <div className="flex items-center justify-between gap-4">
                <span className="text-[#E2E8F0]">Advance Paid</span>
                <span className="font-medium tabular-nums">
                  {formatCurrency(invoice.paidAmount, sym)}
                </span>
              </div>
              <div className="pt-2 border-t border-white/20 flex items-center justify-between gap-4 font-semibold text-[13.5px]">
                <span>Balance Due</span>
                <span className="tabular-nums">
                  {formatCurrency(invoice.balanceDue, sym)}
                </span>
              </div>
            </div>
          </div>
        </div>

        {/* Lower Section: Notes & Payment Information (Left) + QR Code & Authorized Signature (Right) */}
        <div className="print-avoid-break grid grid-cols-1 sm:grid-cols-12 print:grid-cols-12 gap-6 items-start pt-2">
          {/* Left: Notes + Payment Information */}
          <div className="sm:col-span-6 print:col-span-6 space-y-5">
            {noteText && (
              <div className="space-y-1.5">
                <p className="text-[13.5px] font-bold text-[#0B1F3A]">Note:</p>
                <p className="text-[12.5px] text-[#4B5563] leading-relaxed pb-2 border-b border-[#D1D5DB] break-words">
                  {noteText}
                </p>
              </div>
            )}

            {showBank && (
              <div className="space-y-1.5">
                <p className="text-[13.5px] font-bold text-[#0B1F3A]">
                  Payment Information:
                </p>
                <div className="space-y-1 text-[12.5px] text-[#4B5563]">
                  <div className="flex gap-2">
                    <span className="font-semibold text-[#0B1F3A] w-28 sm:w-32 print:w-32 shrink-0">
                      Bank Name:
                    </span>
                    <span className="min-w-0 break-words">{settings.bankName}</span>
                  </div>
                  {settings.bankBranchName?.trim() && (
                    <div className="flex gap-2">
                      <span className="font-semibold text-[#0B1F3A] w-28 sm:w-32 print:w-32 shrink-0">
                        Branch:
                      </span>
                      <span className="min-w-0 break-words">{settings.bankBranchName.trim()}</span>
                    </div>
                  )}
                  <div className="flex gap-2">
                    <span className="font-semibold text-[#0B1F3A] w-28 sm:w-32 print:w-32 shrink-0">
                      Account Holder:
                    </span>
                    <span className="min-w-0 break-words">{settings.bankAccountHolder}</span>
                  </div>
                  <div className="flex gap-2">
                    <span className="font-semibold text-[#0B1F3A] w-28 sm:w-32 print:w-32 shrink-0">
                      Account Number:
                    </span>
                    <span className="min-w-0 tabular-nums break-all">
                      {settings.bankAccountNumber}
                    </span>
                  </div>
                  <div className="flex gap-2">
                    <span className="font-semibold text-[#0B1F3A] w-28 sm:w-32 print:w-32 shrink-0">
                      IFSC Code:
                    </span>
                    <span className="min-w-0 tabular-nums">{settings.bankIfscCode}</span>
                  </div>
                  {settings.bankUpiId?.trim() && (
                    <div className="flex gap-2">
                      <span className="font-semibold text-[#0B1F3A] w-28 sm:w-32 print:w-32 shrink-0">
                        UPI ID:
                      </span>
                      <span className="min-w-0 break-all">{settings.bankUpiId.trim()}</span>
                    </div>
                  )}
                </div>
              </div>
            )}
          </div>

          {/* Right: Payment QR Code (if enabled) + Authorized Signature Box */}
          <div className="sm:col-span-6 print:col-span-6 flex flex-wrap items-start justify-start sm:justify-end print:justify-end gap-4">
            {showQr && (
              <div className="flex flex-col items-center bg-white border border-[#CBD5E1] rounded-md p-2.5 text-center shrink-0">
                <img
                  src={settings.qrCodeUrl}
                  alt="Payment QR Code"
                  className="w-24 h-24 object-contain"
                />
                <span className="mt-1.5 text-[11px] font-semibold text-[#0B1F3A]">
                  Scan to Pay
                </span>
              </div>
            )}

            <div className="w-full max-w-[195px] sm:w-[195px] print:w-[195px] text-center shrink-0">
              <div className="h-20 w-full bg-white border border-[#CBD5E1] rounded-md p-2 flex items-center justify-center">
                {signatureSrc ? (
                  <img
                    src={signatureSrc}
                    alt="Authorized Signature"
                    className="max-h-full max-w-full w-auto h-auto object-contain"
                  />
                ) : null}
              </div>
              <p className="mt-1.5 text-xs font-semibold text-[#0B1F3A]">
                Authorized Signature
              </p>
              {sigName && <p className="text-xs text-[#4B5563] mt-0.5">{sigName}</p>}
              {sigRole && <p className="text-[11px] text-[#4B5563]">{sigRole}</p>}
            </div>
          </div>
        </div>

        {/* Minimal "Thank You!" Footer */}
        <div className="print-avoid-break pt-5 flex justify-end">
          <p className="text-2xl sm:text-[26px] font-semibold text-[#0B1F3A] tracking-tight">
            Thank You!
          </p>
        </div>
      </div>
    </div>
  );
}
