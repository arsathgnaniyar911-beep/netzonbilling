import { Capacitor } from '@capacitor/core';
import { Directory, Filesystem } from '@capacitor/filesystem';
import { Share } from '@capacitor/share';
import jsPDF from 'jspdf';
import autoTable from 'jspdf-autotable';
import type {
  BusinessSettings,
  Expense,
  Invoice,
  InvoiceItem,
  JobCosting,
  MonthlyPnLSummary,
  Payment,
} from '../types';
import {
  formatDisplayDate,
  formatMonthLabel,
  formatPDFMoney,
  isInvoiceActive,
} from './format';
import {
  DEFAULT_BRAND_LOGO_PATH,
  generateWhiteLogoFromUrl,
  loadLogoForPDF,
} from './logo';
import {
  hasConfiguredBankDetails,
  loadPdfImageAsset,
  type PdfRasterAsset,
} from './invoiceAssets';

// Navy Blue + White Theme Palette for PDFs
const PRIMARY_NAVY: [number, number, number] = [11, 31, 58]; // #0B1F3A
const SECONDARY_NAVY: [number, number, number] = [22, 58, 99]; // #163A63
const INVOICE_SECONDARY_BLUE: [number, number, number] = [22, 75, 133]; // #164B85
const INVOICE_MID_BLUE: [number, number, number] = [16, 53, 97]; // #103561
const INVOICE_BODY_TEXT: [number, number, number] = [75, 85, 99]; // #4B5563
const INVOICE_LIGHT_TEXT: [number, number, number] = [226, 232, 240]; // #E2E8F0
const INVOICE_GRID_BORDER: [number, number, number] = [203, 213, 225]; // #CBD5E1
const INVOICE_RULE_GREY: [number, number, number] = [209, 213, 219]; // #D1D5DB
const MAIN_TEXT: [number, number, number] = [23, 35, 56]; // #172338
const SECONDARY_TEXT: [number, number, number] = [100, 116, 139]; // #64748B
const LIGHT_BG: [number, number, number] = [244, 247, 251]; // #F4F7FB
const BORDER_COLOR: [number, number, number] = [220, 228, 239]; // #DCE4EF

let cachedPoppinsRegular: string | null = null;
let cachedPoppinsBold: string | null = null;

function arrayBufferToBase64(buffer: ArrayBuffer): string {
  const bytes = new Uint8Array(buffer);
  const chunkSize = 0x8000;
  let binary = '';
  for (let i = 0; i < bytes.length; i += chunkSize) {
    const chunk = bytes.subarray(i, i + chunkSize);
    binary += String.fromCharCode(...chunk);
  }
  return btoa(binary);
}

async function ensurePoppinsFont(doc: jsPDF): Promise<string> {
  try {
    if (!cachedPoppinsRegular) {
      const res = await fetch('/fonts/Poppins-Regular.ttf');
      if (res.ok) {
        cachedPoppinsRegular = arrayBufferToBase64(await res.arrayBuffer());
      }
    }
    if (!cachedPoppinsBold) {
      const res = await fetch('/fonts/Poppins-Bold.ttf');
      if (res.ok) {
        cachedPoppinsBold = arrayBufferToBase64(await res.arrayBuffer());
      }
    }

    if (cachedPoppinsRegular && cachedPoppinsBold) {
      doc.addFileToVFS('Poppins-Regular.ttf', cachedPoppinsRegular);
      doc.addFont('Poppins-Regular.ttf', 'Poppins', 'normal');
      doc.addFileToVFS('Poppins-Bold.ttf', cachedPoppinsBold);
      doc.addFont('Poppins-Bold.ttf', 'Poppins', 'bold');
      doc.setFont('Poppins', 'normal');
      return 'Poppins';
    }
  } catch {
    // Fallback only if static font files cannot be loaded
  }
  doc.setFont('helvetica', 'normal');
  return 'helvetica';
}

function fitProportionalBox(
  naturalW: number,
  naturalH: number,
  maxW: number,
  maxH: number
): { width: number; height: number } {
  const safeW = Math.max(1, naturalW);
  const safeH = Math.max(1, naturalH);
  const ratio = Math.min(maxW / safeW, maxH / safeH);
  return {
    width: Math.max(4, Number((safeW * ratio).toFixed(2))),
    height: Math.max(4, Number((safeH * ratio).toFixed(2))),
  };
}

function formatInvoicePdfMoney(amount: number, symbol: string): string {
  const safe = Number.isFinite(amount) ? amount : 0;
  const absFormatted = new Intl.NumberFormat('en-IN', {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  }).format(Math.abs(safe));
  const prefix = symbol === 'Rs.' ? 'Rs. ' : symbol;
  return `${safe < 0 ? '-' : ''}${prefix}${absFormatted}`;
}

function drawCurvedInvoiceHeader(doc: jsPDF, pageWidth: number): void {
  const d = doc as unknown as {
    moveTo: (x: number, y: number) => void;
    lineTo: (x: number, y: number) => void;
    curveTo: (
      x1: number,
      y1: number,
      x2: number,
      y2: number,
      x3: number,
      y3: number
    ) => void;
    close: () => void;
    fill: () => void;
  };

  // Scale reference SVG coordinates (800 x 176) to A4 width (210mm x 46.2mm)
  const sx = (x: number) => (x / 800) * pageWidth;
  const sy = (y: number) => (y / 176) * 46.2;

  // 1. Primary deep navy-blue curved header body (#0B1F3A)
  doc.setFillColor(...PRIMARY_NAVY);
  d.moveTo(sx(0), sy(0));
  d.lineTo(sx(800), sy(0));
  d.lineTo(sx(800), sy(124));
  d.curveTo(sx(650), sy(154), sx(500), sy(148), sx(340), sy(134));
  d.curveTo(sx(200), sy(122), sx(90), sy(134), sx(0), sy(172));
  d.close();
  d.fill();

  // 2. Subtle upper sweeping blue wave accent (#103561)
  doc.setFillColor(...INVOICE_MID_BLUE);
  d.moveTo(sx(0), sy(0));
  d.lineTo(sx(620), sy(0));
  d.curveTo(sx(450), sy(52), sx(210), sy(42), sx(0), sy(88));
  d.close();
  d.fill();

  // 3. Upper secondary blue ribbon highlight (#164B85)
  doc.setFillColor(...INVOICE_SECONDARY_BLUE);
  d.moveTo(sx(0), sy(0));
  d.lineTo(sx(410), sy(0));
  d.curveTo(sx(285), sy(32), sx(125), sy(26), sx(0), sy(60));
  d.close();
  d.fill();

  // 4. Soft lower-right wave accent (#164B85)
  doc.setFillColor(...INVOICE_SECONDARY_BLUE);
  d.moveTo(sx(340), sy(134));
  d.curveTo(sx(500), sy(148), sx(650), sy(154), sx(800), sy(124));
  d.lineTo(sx(800), sy(98));
  d.curveTo(sx(645), sy(134), sx(495), sy(136), sx(340), sy(134));
  d.close();
  d.fill();
}

function addCleanContinuationPage(doc: jsPDF, pageWidth: number, pageHeight: number): number {
  doc.addPage();
  doc.setFillColor(255, 255, 255);
  doc.rect(0, 0, pageWidth, pageHeight, 'F');
  doc.setFillColor(...PRIMARY_NAVY);
  doc.rect(0, 0, pageWidth, 2.5, 'F');
  return 16;
}

async function savePdfDocument(doc: jsPDF, fileName: string): Promise<void> {
  if (!Capacitor.isNativePlatform()) {
    doc.save(fileName);
    return;
  }

  const dataUri = doc.output('datauristring');
  const base64Data = dataUri.split(',')[1];
  if (!base64Data) {
    throw new Error('Unable to encode PDF document for mobile export.');
  }

  const safeName = fileName.replace(/[^a-zA-Z0-9._-]/g, '_');
  const writeResult = await Filesystem.writeFile({
    path: safeName,
    data: base64Data,
    directory: Directory.Cache,
  });

  await Share.share({
    title: safeName,
    url: writeResult.uri,
    dialogTitle: 'Save, Print, or Share PDF',
  });
}

export async function downloadInvoicePDF(
  invoice: Invoice,
  settings: BusinessSettings,
  itemsOverride?: InvoiceItem[]
): Promise<void> {
  // Preload all active image assets BEFORE constructing/saving PDF so partial documents are never generated silently
  const logoSource = settings.logoUrl?.trim() || DEFAULT_BRAND_LOGO_PATH;
  const sigSource = settings.signatureUrl?.trim() || '';
  const qrSource =
    settings.showQrOnInvoice && settings.qrCodeUrl?.trim()
      ? settings.qrCodeUrl.trim()
      : '';

  const whiteLogoSource =
    settings.logoWhiteUrl?.trim() || (await generateWhiteLogoFromUrl(logoSource));

  const [whiteLogoAsset, signatureAsset, qrAsset]: [
    Awaited<ReturnType<typeof loadLogoForPDF>>,
    PdfRasterAsset | null,
    PdfRasterAsset | null
  ] = await Promise.all([
    loadLogoForPDF(whiteLogoSource),
    sigSource ? loadPdfImageAsset(sigSource, 'Authorized Signature') : Promise.resolve(null),
    qrSource ? loadPdfImageAsset(qrSource, 'Payment QR Code') : Promise.resolve(null),
  ]);

  const doc = new jsPDF({ orientation: 'portrait', unit: 'mm', format: 'a4' });
  const fontFamily = await ensurePoppinsFont(doc);
  const pageWidth = doc.internal.pageSize.getWidth();
  const pageHeight = doc.internal.pageSize.getHeight();
  const sym =
    fontFamily === 'Poppins'
      ? settings.currencySymbol?.trim() || '₹'
      : settings.currencyCode === 'INR'
      ? 'Rs.'
      : settings.currencyCode;
  const lineItems =
    itemsOverride && itemsOverride.length > 0
      ? itemsOverride
      : invoice.items && invoice.items.length > 0
      ? invoice.items
      : [];
  const labourCharges = Number(invoice.labourCharges) || 0;
  const transportCharges = Number(invoice.transportCharges) || 0;
  const isVoided = invoice.status === 'voided';

  // Pure White A4 Sheet Background
  doc.setFillColor(255, 255, 255);
  doc.rect(0, 0, pageWidth, pageHeight, 'F');

  // --- 1. CURVED NAVY-BLUE HEADER ---
  drawCurvedInvoiceHeader(doc, pageWidth);

  // Left: Existing Uploaded Netzone Logo (White on Navy, Proportional & Uncropped) + "NETZONE INVOICE"
  const logoSize = fitProportionalBox(
    whiteLogoAsset.width,
    whiteLogoAsset.height,
    30,
    14.5
  );
  const logoX = 14;
  const headerCenterY = 18;
  const logoY = headerCenterY - logoSize.height / 2;

  doc.addImage(
    whiteLogoAsset.dataUrl,
    whiteLogoAsset.format,
    logoX,
    logoY,
    logoSize.width,
    logoSize.height,
    undefined,
    'FAST'
  );

  const titleX = logoX + logoSize.width + 4.5;
  doc.setTextColor(255, 255, 255);
  doc.setFont(fontFamily, 'bold');
  doc.setFontSize(15.5);
  doc.text('NETZONE INVOICE', titleX, headerCenterY + 2);

  // Top-Right: Prominent Invoice Number
  doc.setFont(fontFamily, 'bold');
  doc.setFontSize(11);
  doc.setTextColor(255, 255, 255);
  doc.text(`NO: ${invoice.invoiceNumber}`, pageWidth - 14, headerCenterY + 1.5, {
    align: 'right',
  });

  // --- 2. CUSTOMER (BILL TO) & BUSINESS (FROM) TWO-COLUMN DETAILS ---
  let y = 52;

  if (isVoided) {
    doc.setFillColor(...LIGHT_BG);
    doc.setDrawColor(...PRIMARY_NAVY);
    doc.rect(14, y - 3.5, pageWidth - 28, 7.5, 'FD');
    doc.setFont(fontFamily, 'bold');
    doc.setFontSize(8.2);
    doc.setTextColor(...PRIMARY_NAVY);
    doc.text(
      'VOIDED INVOICE — EXCLUDED FROM ACTIVE SALES & REPORTS',
      17,
      y + 1.3
    );
    y += 10;
  }

  const leftColX = 14;
  const rightColX = pageWidth - 14;
  const colMaxW = 84;

  // Left side: Bill To
  let ly = y;
  doc.setFont(fontFamily, 'bold');
  doc.setFontSize(10);
  doc.setTextColor(...PRIMARY_NAVY);
  doc.text('Bill To:', leftColX, ly);
  ly += 5.5;

  doc.setFont(fontFamily, 'bold');
  doc.setFontSize(10);
  doc.setTextColor(...PRIMARY_NAVY);
  const custNameLines = doc.splitTextToSize(invoice.customerName, colMaxW);
  doc.text(custNameLines, leftColX, ly);
  ly += custNameLines.length * 4.7 + 0.5;

  doc.setFont(fontFamily, 'normal');
  doc.setFontSize(9.2);
  doc.setTextColor(...INVOICE_BODY_TEXT);
  if (invoice.customerPhone?.trim()) {
    doc.text(invoice.customerPhone.trim(), leftColX, ly);
    ly += 4.6;
  }

  const fullAddress = invoice.customerPincode?.trim()
    ? `${invoice.customerAddress} - ${invoice.customerPincode.trim()}`
    : invoice.customerAddress;
  if (fullAddress?.trim()) {
    const addrLines = doc.splitTextToSize(fullAddress.trim(), colMaxW);
    doc.text(addrLines, leftColX, ly);
    ly += addrLines.length * 4.5;
  }

  if (invoice.workSiteAddress?.trim()) {
    ly += 1;
    const siteLines = doc.splitTextToSize(
      `Work Site: ${invoice.workSiteAddress.trim()}`,
      colMaxW
    );
    doc.setFontSize(8.8);
    doc.text(siteLines, leftColX, ly);
    ly += siteLines.length * 4.3;
  }

  // Right side: From (Netzone Business Contact Details from Settings)
  const displayBusinessName =
    !settings.businessName?.trim() ||
    settings.businessName.trim() === 'Netzone Mesh & Interiors'
      ? 'Netzone'
      : settings.businessName.trim();

  let ry = y;
  doc.setFont(fontFamily, 'bold');
  doc.setFontSize(10);
  doc.setTextColor(...PRIMARY_NAVY);
  doc.text('From:', rightColX, ry, { align: 'right' });
  ry += 5.5;

  doc.setFont(fontFamily, 'bold');
  doc.setFontSize(10);
  doc.setTextColor(...PRIMARY_NAVY);
  const bizNameLines = doc.splitTextToSize(displayBusinessName, colMaxW);
  doc.text(bizNameLines, rightColX, ry, { align: 'right' });
  ry += bizNameLines.length * 4.7 + 0.5;

  doc.setFont(fontFamily, 'normal');
  doc.setFontSize(9.2);
  doc.setTextColor(...INVOICE_BODY_TEXT);
  if (settings.phone?.trim()) {
    doc.text(settings.phone.trim(), rightColX, ry, { align: 'right' });
    ry += 4.6;
  }
  if (settings.email?.trim()) {
    doc.text(settings.email.trim(), rightColX, ry, { align: 'right' });
    ry += 4.6;
  }
  if (settings.address?.trim()) {
    const bizAddrLines = doc.splitTextToSize(settings.address.trim(), colMaxW);
    doc.text(bizAddrLines, rightColX, ry, { align: 'right' });
    ry += bizAddrLines.length * 4.5;
  }

  // Invoice Date clearly below Bill To / From
  const dateY = Math.max(ly, ry) + 5;
  doc.setFont(fontFamily, 'bold');
  doc.setFontSize(9.5);
  doc.setTextColor(...PRIMARY_NAVY);
  doc.text('Date:', leftColX, dateY);
  const dateLabelW = doc.getTextWidth('Date: ');
  doc.setFont(fontFamily, 'normal');
  doc.setTextColor(...INVOICE_BODY_TEXT);
  doc.text(formatDisplayDate(invoice.date), leftColX + dateLabelW, dateY);

  // --- 3. MATERIAL TABLE (4 COLUMNS, NAVY HEADER, THIN GREY BORDERS, REPEATING HEAD) ---
  autoTable(doc, {
    startY: dateY + 7,
    showHead: 'everyPage',
    rowPageBreak: 'avoid',
    head: [
      ['Material Name', 'Sq. Feet', `Rate / Sq. Ft. (${sym})`, `Total (${sym})`],
    ],
    body: lineItems.map((item) => {
      const sqFeet = Number(item.sqFeet ?? item.quantity ?? 0);
      const legacyUnitNote =
        item.unit && item.unit !== 'sq ft' ? ` (${item.unit})` : '';
      return [
        `${item.description}${legacyUnitNote}`,
        String(sqFeet),
        formatInvoicePdfMoney(item.unitPrice, sym),
        formatInvoicePdfMoney(item.lineTotal, sym),
      ];
    }),
    styles: {
      font: fontFamily,
      fontSize: 9,
      cellPadding: { top: 3.4, right: 3.5, bottom: 3.4, left: 3.5 },
      textColor: INVOICE_BODY_TEXT,
      fillColor: [255, 255, 255],
      lineColor: INVOICE_GRID_BORDER,
      lineWidth: 0.25,
      overflow: 'linebreak',
      valign: 'top',
    },
    headStyles: {
      font: fontFamily,
      fillColor: PRIMARY_NAVY,
      textColor: [255, 255, 255],
      fontStyle: 'bold',
      fontSize: 9.2,
      lineColor: PRIMARY_NAVY,
      lineWidth: 0.25,
    },
    columnStyles: {
      0: { cellWidth: 'auto', halign: 'left' },
      1: { cellWidth: 26, halign: 'right' },
      2: { cellWidth: 36, halign: 'right' },
      3: {
        cellWidth: 36,
        halign: 'right',
        textColor: PRIMARY_NAVY,
        fontStyle: 'bold',
      },
    },
    didParseCell(data) {
      if (data.section === 'head') {
        data.cell.styles.halign = data.column.index === 0 ? 'left' : 'right';
      }
    },
    didDrawPage(data) {
      if (data.pageNumber > 1) {
        doc.setFillColor(...PRIMARY_NAVY);
        doc.rect(0, 0, pageWidth, 2.5, 'F');
      }
    },
    margin: { top: 14, left: 14, right: 14, bottom: 14 },
  });

  // --- 4. RIGHT-ALIGNED NAVY-BLUE TOTALS PANEL ---
  const tableFinalY =
    (doc as unknown as { lastAutoTable: { finalY: number } }).lastAutoTable.finalY;

  const upperTotalRows: Array<{ label: string; value: string }> = [
    { label: 'Subtotal', value: formatInvoicePdfMoney(invoice.subtotal, sym) },
  ];
  if (invoice.discount > 0) {
    upperTotalRows.push({
      label: 'Discount',
      value: `- ${formatInvoicePdfMoney(invoice.discount, sym)}`,
    });
  }
  if (labourCharges > 0) {
    upperTotalRows.push({
      label: 'Labour Charges',
      value: `+ ${formatInvoicePdfMoney(labourCharges, sym)}`,
    });
  }
  if (transportCharges > 0) {
    upperTotalRows.push({
      label: 'Transport Charges',
      value: `+ ${formatInvoicePdfMoney(transportCharges, sym)}`,
    });
  }

  const rowStep = 5.6;
  const upperBlockH = 3.5 + upperTotalRows.length * rowStep + 1.5;
  const grandBandH = 8.2;
  const lowerTotalsH = 3.2 + 5.6 + 6.5 + 2.5;
  const totalsPanelH = upperBlockH + grandBandH + lowerTotalsH;

  let totalsY = tableFinalY + 6;
  if (totalsY + totalsPanelH > pageHeight - 16) {
    totalsY = addCleanContinuationPage(doc, pageWidth, pageHeight);
  }

  const panelW = 84;
  const panelX = pageWidth - 14 - panelW;
  const panelPadX = 4.5;

  // Panel container in #0B1F3A
  doc.setFillColor(...PRIMARY_NAVY);
  doc.rect(panelX, totalsY, panelW, totalsPanelH, 'F');

  let ty = totalsY + 5.6;
  doc.setFontSize(9);
  for (const row of upperTotalRows) {
    doc.setFont(fontFamily, 'normal');
    doc.setTextColor(...INVOICE_LIGHT_TEXT);
    doc.text(row.label, panelX + panelPadX, ty);
    doc.setFont(fontFamily, 'bold');
    doc.setTextColor(255, 255, 255);
    doc.text(row.value, panelX + panelW - panelPadX, ty, { align: 'right' });
    ty += rowStep;
  }

  // Emphasized Grand Total band in #164B85
  const grandBandY = totalsY + upperBlockH;
  doc.setFillColor(...INVOICE_SECONDARY_BLUE);
  doc.rect(panelX, grandBandY, panelW, grandBandH, 'F');
  doc.setFont(fontFamily, 'bold');
  doc.setFontSize(10.5);
  doc.setTextColor(255, 255, 255);
  doc.text('Grand Total', panelX + panelPadX, grandBandY + 5.6);
  doc.text(
    formatInvoicePdfMoney(invoice.total, sym),
    panelX + panelW - panelPadX,
    grandBandY + 5.6,
    { align: 'right' }
  );

  // Advance Paid & Balance Due inside panel
  let py = grandBandY + grandBandH + 5.4;
  doc.setFontSize(9);
  doc.setFont(fontFamily, 'normal');
  doc.setTextColor(...INVOICE_LIGHT_TEXT);
  doc.text('Advance Paid', panelX + panelPadX, py);
  doc.setFont(fontFamily, 'bold');
  doc.setTextColor(255, 255, 255);
  doc.text(
    formatInvoicePdfMoney(invoice.paidAmount, sym),
    panelX + panelW - panelPadX,
    py,
    { align: 'right' }
  );

  py += 2.6;
  doc.setDrawColor(...INVOICE_SECONDARY_BLUE);
  doc.setLineWidth(0.3);
  doc.line(panelX + panelPadX, py, panelX + panelW - panelPadX, py);

  py += 5.2;
  doc.setFont(fontFamily, 'bold');
  doc.setFontSize(9.5);
  doc.setTextColor(255, 255, 255);
  doc.text('Balance Due', panelX + panelPadX, py);
  doc.text(
    formatInvoicePdfMoney(invoice.balanceDue, sym),
    panelX + panelW - panelPadX,
    py,
    { align: 'right' }
  );

  // --- 5. NOTES & PAYMENT INFORMATION (LEFT) + QR & AUTHORIZED SIGNATURE (RIGHT) ---
  const afterTotalsY = totalsY + totalsPanelH + 8;

  const noteBody = [
    isVoided && invoice.voidReason?.trim()
      ? `Void Reason: ${invoice.voidReason.trim()}`
      : '',
    invoice.notes?.trim() || '',
  ]
    .filter(Boolean)
    .join('  |  ');

  const leftBlockMaxW = 86;
  let wrappedNotes: string[] = [];
  let noteSectionH = 0;
  if (noteBody) {
    doc.setFont(fontFamily, 'normal');
    doc.setFontSize(8.5);
    wrappedNotes = doc.splitTextToSize(noteBody, leftBlockMaxW);
    noteSectionH = 5.5 + wrappedNotes.length * 4.3 + 4;
  }

  const showBankBlock =
    Boolean(settings.showBankDetailsOnInvoice) && hasConfiguredBankDetails(settings);
  const bankRows: Array<{ label: string; lines: string[] }> = [];
  let bankSectionH = 0;
  if (showBankBlock) {
    const rawBankRows: Array<{ label: string; value: string }> = [
      { label: 'Bank Name:', value: (settings.bankName || '').trim() },
      ...(settings.bankBranchName?.trim()
        ? [{ label: 'Branch:', value: settings.bankBranchName.trim() }]
        : []),
      { label: 'Account Holder:', value: (settings.bankAccountHolder || '').trim() },
      { label: 'Account Number:', value: (settings.bankAccountNumber || '').trim() },
      {
        label: 'IFSC Code:',
        value: (settings.bankIfscCode || '').trim().toUpperCase(),
      },
      ...(settings.bankUpiId?.trim()
        ? [{ label: 'UPI ID:', value: settings.bankUpiId.trim() }]
        : []),
    ];
    doc.setFont(fontFamily, 'normal');
    doc.setFontSize(8.3);
    bankSectionH = 6;
    for (const r of rawBankRows) {
      const wrappedVal = doc.splitTextToSize(r.value, leftBlockMaxW - 28);
      bankRows.push({ label: r.label, lines: wrappedVal });
      bankSectionH += Math.max(1, wrappedVal.length) * 4.2 + 0.8;
    }
  }

  const leftTotalH =
    noteSectionH + (noteSectionH > 0 && bankSectionH > 0 ? 4 : 0) + bankSectionH;

  const sigName = settings.signatoryName?.trim() || '';
  const sigRole = settings.signatoryDesignation?.trim() || '';
  const sigBoxW = 52;
  const sigBoxH = 21;
  const sigBlockH = sigBoxH + 5.5 + (sigName ? 4.3 : 0) + (sigRole ? 4 : 0);
  const qrCardW = 31;
  const qrCardH = 34;
  const rightTotalH = Math.max(sigBlockH, qrAsset ? qrCardH : 0);

  const lowerBandH = Math.max(leftTotalH, rightTotalH, 32);
  const footerReserve = 18;

  let lowerY = afterTotalsY;
  if (lowerY + lowerBandH + footerReserve > pageHeight - 8) {
    lowerY = addCleanContinuationPage(doc, pageWidth, pageHeight) + 2;
  }

  // Left column rendering
  let curLeftY = lowerY;
  if (noteBody) {
    doc.setFont(fontFamily, 'bold');
    doc.setFontSize(9.2);
    doc.setTextColor(...PRIMARY_NAVY);
    doc.text('Note:', 14, curLeftY);
    curLeftY += 4.8;

    doc.setFont(fontFamily, 'normal');
    doc.setFontSize(8.5);
    doc.setTextColor(...INVOICE_BODY_TEXT);
    doc.text(wrappedNotes, 14, curLeftY);
    curLeftY += wrappedNotes.length * 4.3 + 1.5;

    doc.setDrawColor(...INVOICE_RULE_GREY);
    doc.setLineWidth(0.25);
    doc.line(14, curLeftY, 14 + leftBlockMaxW, curLeftY);
    curLeftY += 6;
  }

  if (showBankBlock) {
    doc.setFont(fontFamily, 'bold');
    doc.setFontSize(9.2);
    doc.setTextColor(...PRIMARY_NAVY);
    doc.text('Payment Information:', 14, curLeftY);
    curLeftY += 5.2;

    for (const row of bankRows) {
      doc.setFont(fontFamily, 'bold');
      doc.setFontSize(8.2);
      doc.setTextColor(...PRIMARY_NAVY);
      doc.text(row.label, 14, curLeftY);

      doc.setFont(fontFamily, 'normal');
      doc.setTextColor(...INVOICE_BODY_TEXT);
      doc.text(row.lines, 42, curLeftY);
      curLeftY += Math.max(1, row.lines.length) * 4.2 + 0.8;
    }
  }

  // Right column rendering (Payment QR Code + Authorized Signature Box)
  const sigBoxX = pageWidth - 14 - sigBoxW;
  if (qrAsset) {
    const qrCardX = sigBoxX - qrCardW - 5;
    doc.setFillColor(255, 255, 255);
    doc.setDrawColor(...INVOICE_GRID_BORDER);
    doc.setLineWidth(0.3);
    doc.roundedRect(qrCardX, lowerY, qrCardW, qrCardH, 1.5, 1.5, 'FD');

    const qrFitted = fitProportionalBox(qrAsset.width, qrAsset.height, 24, 24);
    const qrImgX = qrCardX + (qrCardW - qrFitted.width) / 2;
    const qrImgY = lowerY + 2 + (24 - qrFitted.height) / 2;
    doc.addImage(
      qrAsset.dataUrl,
      qrAsset.format,
      qrImgX,
      qrImgY,
      qrFitted.width,
      qrFitted.height,
      undefined,
      'FAST'
    );

    doc.setFont(fontFamily, 'bold');
    doc.setFontSize(7.6);
    doc.setTextColor(...PRIMARY_NAVY);
    doc.text('Scan to Pay', qrCardX + qrCardW / 2, lowerY + 30.5, {
      align: 'center',
    });
  }

  doc.setFillColor(255, 255, 255);
  doc.setDrawColor(...INVOICE_GRID_BORDER);
  doc.setLineWidth(0.3);
  doc.roundedRect(sigBoxX, lowerY, sigBoxW, sigBoxH, 1.5, 1.5, 'FD');

  if (signatureAsset) {
    const fittedSig = fitProportionalBox(
      signatureAsset.width,
      signatureAsset.height,
      sigBoxW - 6,
      sigBoxH - 4
    );
    const sigImgX = sigBoxX + (sigBoxW - fittedSig.width) / 2;
    const sigImgY = lowerY + (sigBoxH - fittedSig.height) / 2;
    doc.addImage(
      signatureAsset.dataUrl,
      signatureAsset.format,
      sigImgX,
      sigImgY,
      fittedSig.width,
      fittedSig.height,
      undefined,
      'FAST'
    );
  }

  const sigCenterX = sigBoxX + sigBoxW / 2;
  let sigLabelY = lowerY + sigBoxH + 5;
  doc.setFont(fontFamily, 'bold');
  doc.setFontSize(8.5);
  doc.setTextColor(...PRIMARY_NAVY);
  doc.text('Authorized Signature', sigCenterX, sigLabelY, { align: 'center' });

  if (sigName) {
    sigLabelY += 4.3;
    doc.setFont(fontFamily, 'normal');
    doc.setFontSize(8.2);
    doc.setTextColor(...INVOICE_BODY_TEXT);
    doc.text(doc.splitTextToSize(sigName, sigBoxW)[0], sigCenterX, sigLabelY, {
      align: 'center',
    });
  }
  if (sigRole) {
    sigLabelY += 3.9;
    doc.setFont(fontFamily, 'normal');
    doc.setFontSize(7.6);
    doc.setTextColor(...INVOICE_BODY_TEXT);
    doc.text(doc.splitTextToSize(sigRole, sigBoxW)[0], sigCenterX, sigLabelY, {
      align: 'center',
    });
  }

  // --- 6. MINIMAL "Thank You!" FOOTER ---
  const thankYouY = Math.max(lowerY + lowerBandH + 10, pageHeight - 16);
  doc.setFont(fontFamily, 'bold');
  doc.setFontSize(17.5);
  doc.setTextColor(...PRIMARY_NAVY);
  doc.text('Thank You!', pageWidth - 14, thankYouY, { align: 'right' });

  await savePdfDocument(doc, `${invoice.invoiceNumber}.pdf`);
}

export async function downloadMonthlyReportPDF(
  month: string,
  summary: MonthlyPnLSummary,
  invoices: Invoice[],
  payments: Payment[],
  jobCostings: JobCosting[],
  expenses: Expense[],
  settings: BusinessSettings
): Promise<void> {
  const whiteSource =
    settings.logoWhiteUrl?.trim() ||
    (await generateWhiteLogoFromUrl(settings.logoUrl?.trim() || DEFAULT_BRAND_LOGO_PATH));
  const whiteLogoAsset = await loadLogoForPDF(whiteSource);

  const doc = new jsPDF({ orientation: 'portrait', unit: 'mm', format: 'a4' });
  const fontFamily = await ensurePoppinsFont(doc);
  const pageWidth = doc.internal.pageSize.getWidth();
  const moneyCode = settings.currencyCode === 'INR' ? 'Rs.' : settings.currencyCode;
  const monthLabel = formatMonthLabel(month);

  // Header
  doc.setFillColor(...PRIMARY_NAVY);
  doc.rect(0, 0, pageWidth, 34, 'F');

  const logoSize = fitProportionalBox(whiteLogoAsset.width, whiteLogoAsset.height, 34, 18);
  const logoX = 14;
  const logoY = (34 - logoSize.height) / 2;
  doc.addImage(
    whiteLogoAsset.dataUrl,
    whiteLogoAsset.format,
    logoX,
    logoY,
    logoSize.width,
    logoSize.height,
    undefined,
    'FAST'
  );

  const displayBusinessName =
    !settings.businessName?.trim() ||
    settings.businessName.trim() === 'Netzone Mesh & Interiors'
      ? 'Netzone'
      : settings.businessName.trim();

  const textX = logoX + logoSize.width + 6;
  doc.setTextColor(255, 255, 255);
  doc.setFont(fontFamily, 'bold');
  doc.setFontSize(14.5);
  doc.text(`${displayBusinessName} — Month-End Report`, textX, 13.5);
  doc.setFont(fontFamily, 'normal');
  doc.setFontSize(9);
  doc.text(`Reporting Period: ${monthLabel} (${month})`, textX, 20.5);
  doc.text(
    [settings.address, settings.phone].filter(Boolean).join('  |  ') || 'Tamil Nadu, India',
    textX,
    26.5
  );

  doc.setFillColor(...SECONDARY_NAVY);
  doc.rect(0, 34, pageWidth, 1.8, 'F');

  // 1. Financial Summary Table
  doc.setTextColor(...PRIMARY_NAVY);
  doc.setFont(fontFamily, 'bold');
  doc.setFontSize(11);
  doc.text('1. Executive Financial Summary', 14, 42);

  autoTable(doc, {
    startY: 45,
    head: [['Metric', 'Amount', 'Notes']],
    body: [
      [
        'Monthly Invoiced Sales',
        formatPDFMoney(summary.invoicedSales, moneyCode),
        `${summary.invoicedCount} invoice(s) issued`,
      ],
      [
        'Actual Cash Collected',
        formatPDFMoney(summary.cashCollected, moneyCode),
        `Adv: ${formatPDFMoney(summary.advanceCollected, moneyCode)} | Bal: ${formatPDFMoney(summary.balanceCollected, moneyCode)}`,
      ],
      [
        'Month Pending Balances',
        formatPDFMoney(summary.monthPendingReceivables, moneyCode),
        `All-time Receivable: ${formatPDFMoney(summary.totalOutstandingReceivables, moneyCode)}`,
      ],
      [
        'Job Material Costs',
        formatPDFMoney(summary.materialCosts, moneyCode),
        'Mosquito mesh, aluminium frames, accessories & materials',
      ],
      [
        'Job Labour, Transport & Install',
        formatPDFMoney(
          summary.labourCosts +
            summary.jobTransportCosts +
            summary.installationCosts +
            summary.otherJobCosts,
          moneyCode
        ),
        'Direct site & installation costs',
      ],
      [
        'Operating Expenses',
        formatPDFMoney(summary.totalOperatingExpenses, moneyCode),
        'Rent, electricity, salary, transport, tools & misc',
      ],
      [
        'Net Profit (Invoiced Basis)',
        formatPDFMoney(summary.netProfitAccrual, moneyCode),
        `Margin: ${summary.netProfitMarginPct.toFixed(1)}%`,
      ],
    ],
    styles: {
      font: fontFamily,
      fontSize: 8.5,
      cellPadding: 3,
      textColor: MAIN_TEXT,
      lineColor: BORDER_COLOR,
      lineWidth: 0.2,
    },
    headStyles: {
      font: fontFamily,
      fontStyle: 'bold',
      fillColor: PRIMARY_NAVY,
      textColor: [255, 255, 255],
    },
    alternateRowStyles: { fillColor: LIGHT_BG },
    columnStyles: {
      0: { cellWidth: 58, fontStyle: 'bold' },
      1: { cellWidth: 40, halign: 'right' },
      2: { cellWidth: 'auto' },
    },
    margin: { left: 14, right: 14 },
  });

  // 2. Job-wise Profitability
  let nextY =
    (doc as unknown as { lastAutoTable: { finalY: number } }).lastAutoTable.finalY + 10;
  doc.setTextColor(...PRIMARY_NAVY);
  doc.setFont(fontFamily, 'bold');
  doc.setFontSize(11);
  doc.text('2. Job-Wise Profitability', 14, nextY);

  const monthJobs = jobCostings.filter((j) => j.date.startsWith(month));
  autoTable(doc, {
    startY: nextY + 3,
    head: [['Date', 'Job Title', 'Customer', 'Materials', 'Labour/Site', 'Total Cost', 'Est. Profit']],
    body:
      monthJobs.length > 0
        ? monthJobs.map((j) => [
            formatDisplayDate(j.date),
            j.jobTitle,
            j.customerName || '-',
            formatPDFMoney(j.totalMaterialCost, moneyCode),
            formatPDFMoney(
              j.labourCost + j.transportCost + j.installationCost + j.otherJobCost,
              moneyCode
            ),
            formatPDFMoney(j.totalJobCost, moneyCode),
            formatPDFMoney(j.estimatedProfit, moneyCode),
          ])
        : [['-', 'No job costings recorded for this month', '-', '-', '-', '-', '-']],
    styles: {
      font: fontFamily,
      fontSize: 8,
      cellPadding: 2.5,
      textColor: MAIN_TEXT,
      lineColor: BORDER_COLOR,
      lineWidth: 0.2,
    },
    headStyles: {
      font: fontFamily,
      fontStyle: 'bold',
      fillColor: PRIMARY_NAVY,
      textColor: [255, 255, 255],
    },
    alternateRowStyles: { fillColor: LIGHT_BG },
    columnStyles: {
      3: { halign: 'right' },
      4: { halign: 'right' },
      5: { halign: 'right' },
      6: { halign: 'right', fontStyle: 'bold' },
    },
    margin: { left: 14, right: 14 },
  });

  // 3. Invoices Issued in Month
  nextY =
    (doc as unknown as { lastAutoTable: { finalY: number } }).lastAutoTable.finalY + 10;
  if (nextY > 245) {
    doc.addPage();
    nextY = 20;
  }
  doc.setTextColor(...PRIMARY_NAVY);
  doc.setFont(fontFamily, 'bold');
  doc.setFontSize(11);
  doc.text('3. Monthly Invoices & Outstanding Balances', 14, nextY);

  const voidedInvoiceIds = new Set(
    invoices.filter((inv) => !isInvoiceActive(inv)).map((inv) => inv.id)
  );
  const monthInvoices = invoices.filter(
    (inv) => isInvoiceActive(inv) && inv.date.startsWith(month)
  );
  autoTable(doc, {
    startY: nextY + 3,
    head: [['Invoice #', 'Date', 'Customer', 'Total', 'Paid', 'Balance Due', 'Status']],
    body:
      monthInvoices.length > 0
        ? monthInvoices.map((inv) => [
            inv.invoiceNumber,
            formatDisplayDate(inv.date),
            inv.customerName,
            formatPDFMoney(inv.total, moneyCode),
            formatPDFMoney(inv.paidAmount, moneyCode),
            formatPDFMoney(inv.balanceDue, moneyCode),
            inv.paymentStatus.toUpperCase(),
          ])
        : [['-', '-', 'No invoices issued for this month', '-', '-', '-', '-']],
    styles: {
      font: fontFamily,
      fontSize: 8,
      cellPadding: 2.5,
      textColor: MAIN_TEXT,
      lineColor: BORDER_COLOR,
      lineWidth: 0.2,
    },
    headStyles: {
      font: fontFamily,
      fontStyle: 'bold',
      fillColor: PRIMARY_NAVY,
      textColor: [255, 255, 255],
    },
    alternateRowStyles: { fillColor: LIGHT_BG },
    columnStyles: {
      3: { halign: 'right' },
      4: { halign: 'right' },
      5: { halign: 'right' },
    },
    margin: { left: 14, right: 14 },
  });

  // 4. Operating Expenses
  nextY =
    (doc as unknown as { lastAutoTable: { finalY: number } }).lastAutoTable.finalY + 10;
  if (nextY > 245) {
    doc.addPage();
    nextY = 20;
  }
  doc.setTextColor(...PRIMARY_NAVY);
  doc.setFont(fontFamily, 'bold');
  doc.setFontSize(11);
  doc.text('4. Operating Expenses Breakdown', 14, nextY);

  const monthExpenses = expenses.filter((e) => e.date.startsWith(month));
  autoTable(doc, {
    startY: nextY + 3,
    head: [['Date', 'Category', 'Description', 'Mode', 'Amount']],
    body:
      monthExpenses.length > 0
        ? monthExpenses.map((e) => [
            formatDisplayDate(e.date),
            e.category,
            e.description,
            e.paymentMode,
            formatPDFMoney(e.amount, moneyCode),
          ])
        : [['-', '-', 'No operating expenses recorded for this month', '-', '-']],
    styles: {
      font: fontFamily,
      fontSize: 8,
      cellPadding: 2.5,
      textColor: MAIN_TEXT,
      lineColor: BORDER_COLOR,
      lineWidth: 0.2,
    },
    headStyles: {
      font: fontFamily,
      fontStyle: 'bold',
      fillColor: PRIMARY_NAVY,
      textColor: [255, 255, 255],
    },
    alternateRowStyles: { fillColor: LIGHT_BG },
    columnStyles: { 4: { halign: 'right' } },
    margin: { left: 14, right: 14 },
  });

  // 5. Payments Received
  nextY =
    (doc as unknown as { lastAutoTable: { finalY: number } }).lastAutoTable.finalY + 10;
  if (nextY > 245) {
    doc.addPage();
    nextY = 20;
  }
  doc.setTextColor(...PRIMARY_NAVY);
  doc.setFont(fontFamily, 'bold');
  doc.setFontSize(11);
  doc.text('5. Payments Collected in Month', 14, nextY);

  const monthPayments = payments.filter(
    (p) => !voidedInvoiceIds.has(p.invoiceId) && p.date.startsWith(month)
  );
  autoTable(doc, {
    startY: nextY + 3,
    head: [['Date', 'Invoice #', 'Customer', 'Method', 'Type', 'Amount']],
    body:
      monthPayments.length > 0
        ? monthPayments.map((p) => [
            formatDisplayDate(p.date),
            p.invoiceNumber,
            p.customerName,
            p.method,
            p.isAdvance ? 'Advance' : 'Payment',
            formatPDFMoney(p.amount, moneyCode),
          ])
        : [['-', '-', 'No payments collected in this month', '-', '-', '-']],
    styles: {
      font: fontFamily,
      fontSize: 8,
      cellPadding: 2.5,
      textColor: MAIN_TEXT,
      lineColor: BORDER_COLOR,
      lineWidth: 0.2,
    },
    headStyles: {
      font: fontFamily,
      fontStyle: 'bold',
      fillColor: PRIMARY_NAVY,
      textColor: [255, 255, 255],
    },
    alternateRowStyles: { fillColor: LIGHT_BG },
    columnStyles: { 5: { halign: 'right' } },
    margin: { left: 14, right: 14 },
  });

  await savePdfDocument(doc, `Netzone-Report-${month}.pdf`);
}
