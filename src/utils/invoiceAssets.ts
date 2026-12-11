import QRCode from 'qrcode';
import type { BusinessSettings } from '../types';

export const ATTACHED_SIGNATURE_ASSET_PATH =
  '/assets/aistudio/WhatsApp_Image_2026-11-16_at_9.25.06_PM__1__c6b1b095.jpeg';

export const ALLOWED_RASTER_IMAGE_TYPES = new Set([
  'image/png',
  'image/jpeg',
  'image/jpg',
  'image/webp',
]);

export const MAX_IMAGE_FILE_BYTES = 5 * 1024 * 1024; // 5 MB raw upload limit
export const MAX_FIRESTORE_ASSET_CHARS = 120_000; // Fits safely under 150,000-char rule limit

export type RotationDegrees = 0 | 90 | 180 | 270;

export interface SignatureProcessingOptions {
  rotationDeg?: RotationDegrees;
  makeTransparent?: boolean;
  bgSensitivity?: number;
  extractInnerWhiteCanvas?: boolean;
}

export interface ProcessedSignatureResult {
  dataUrl: string;
  width: number;
  height: number;
  hasTransparency: boolean;
  detectedDarkScreenshotFrame: boolean;
}

export interface ProcessedQrResult {
  dataUrl: string;
  width: number;
  height: number;
}

export interface PdfRasterAsset {
  dataUrl: string;
  width: number;
  height: number;
  format: 'PNG';
}

const pdfAssetCache = new Map<string, Promise<PdfRasterAsset>>();

// --- Validation Helpers for Bank & UPI Settings ---

export function normalizeAccountNumber(value: string): string {
  return (value || '').replace(/\s+/g, '').trim();
}

export function isValidAccountNumber(value: string): boolean {
  const clean = normalizeAccountNumber(value);
  return /^[a-zA-Z0-9]{6,25}$/.test(clean);
}

export function normalizeIfscCode(value: string): string {
  return (value || '').replace(/\s+/g, '').trim().toUpperCase();
}

export function isValidIfscCode(value: string): boolean {
  const clean = normalizeIfscCode(value);
  return /^[A-Z]{4}0[A-Z0-9]{6}$/.test(clean);
}

export function isValidUpiId(value: string): boolean {
  const clean = (value || '').trim();
  return /^[a-zA-Z0-9._-]{2,100}@[a-zA-Z0-9.-]{2,64}$/.test(clean);
}

export function maskAccountNumber(accountNumber: string): string {
  const clean = normalizeAccountNumber(accountNumber);
  if (!clean) return '';
  if (clean.length <= 4) return '•'.repeat(clean.length);
  const tail = clean.slice(-4);
  const maskedLen = Math.max(4, clean.length - 4);
  return `${'•'.repeat(maskedLen)}${tail}`;
}

export function hasConfiguredBankDetails(
  settings?: Pick<
    BusinessSettings,
    'bankAccountHolder' | 'bankName' | 'bankAccountNumber' | 'bankIfscCode'
  > | null
): boolean {
  if (!settings) return false;
  return Boolean(
    settings.bankAccountHolder?.trim() &&
      settings.bankName?.trim() &&
      settings.bankAccountNumber?.trim() &&
      settings.bankIfscCode?.trim()
  );
}

// --- Raster File & Image Helpers ---

export function isSupportedRasterImageFile(file: File): boolean {
  if (ALLOWED_RASTER_IMAGE_TYPES.has(file.type.toLowerCase())) {
    return true;
  }
  return /\.(png|jpe?g|webp)$/i.test(file.name);
}

function readFileAsDataUrl(file: File): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => {
      if (typeof reader.result === 'string') {
        resolve(reader.result);
      } else {
        reject(new Error('Could not read the selected image file.'));
      }
    };
    reader.onerror = () => reject(new Error('Failed to read the selected image file.'));
    reader.readAsDataURL(file);
  });
}

function loadHtmlImage(src: string, assetLabel: string): Promise<HTMLImageElement> {
  return new Promise((resolve, reject) => {
    const img = new Image();
    if (!src.startsWith('data:') && !src.startsWith('blob:')) {
      img.crossOrigin = 'anonymous';
    }
    img.onload = () => {
      const w = img.naturalWidth || img.width;
      const h = img.naturalHeight || img.height;
      if (w <= 0 || h <= 0) {
        reject(new Error(`${assetLabel} image has invalid dimensions.`));
        return;
      }
      resolve(img);
    };
    img.onerror = () =>
      reject(new Error(`Unable to load ${assetLabel} image asset.`));
    img.src = src;
  });
}

function encodePngWithinBudget(
  canvas: HTMLCanvasElement,
  maxChars: number
): { dataUrl: string; width: number; height: number } {
  let current = canvas;
  let dataUrl = current.toDataURL('image/png');
  let step = 0;

  while (
    dataUrl.length > maxChars &&
    step < 6 &&
    current.width > 120 &&
    current.height > 60
  ) {
    step++;
    const scale = 0.78;
    const next = document.createElement('canvas');
    next.width = Math.max(100, Math.round(current.width * scale));
    next.height = Math.max(50, Math.round(current.height * scale));
    const ctx = next.getContext('2d');
    if (!ctx) break;
    ctx.imageSmoothingEnabled = true;
    ctx.imageSmoothingQuality = 'high';
    ctx.drawImage(current, 0, 0, next.width, next.height);
    current = next;
    dataUrl = current.toDataURL('image/png');
  }

  if (dataUrl.length > maxChars) {
    throw new Error(
      'Processed image is still too large for cloud storage. Please upload a smaller PNG, JPG, or WebP image.'
    );
  }

  return { dataUrl, width: current.width, height: current.height };
}

function detectInnerBrightPaperBounds(
  data: Uint8ClampedArray,
  width: number,
  height: number
): {
  hasDarkFrame: boolean;
  sx: number;
  sy: number;
  sw: number;
  sh: number;
} {
  // Check outer corners to see if image has dark screenshot borders
  const corners: [number, number][] = [
    [0, 0],
    [width - 1, 0],
    [0, height - 1],
    [width - 1, height - 1],
  ];
  let darkCorners = 0;
  for (const [cx, cy] of corners) {
    const idx = (cy * width + cx) * 4;
    if (data[idx + 3] > 200 && data[idx] < 65 && data[idx + 1] < 65 && data[idx + 2] < 65) {
      darkCorners++;
    }
  }
  if (darkCorners < 3) {
    return { hasDarkFrame: false, sx: 0, sy: 0, sw: width, sh: height };
  }

  // Locate rows & columns containing a substantial span of bright white paper
  const rowWhiteCounts = new Uint32Array(height);
  const colWhiteCounts = new Uint32Array(width);
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const idx = (y * width + x) * 4;
      if (data[idx] >= 225 && data[idx + 1] >= 225 && data[idx + 2] >= 225) {
        rowWhiteCounts[y]++;
        colWhiteCounts[x]++;
      }
    }
  }

  const minRowWhite = Math.floor(width * 0.25);
  const minColWhite = Math.floor(height * 0.2);
  let minY = height;
  let maxY = -1;
  let minX = width;
  let maxX = -1;

  for (let y = 0; y < height; y++) {
    if (rowWhiteCounts[y] >= minRowWhite) {
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
  }
  for (let x = 0; x < width; x++) {
    if (colWhiteCounts[x] >= minColWhite) {
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
    }
  }

  if (maxX <= minX || maxY <= minY) {
    return { hasDarkFrame: false, sx: 0, sy: 0, sw: width, sh: height };
  }

  const sw = maxX - minX + 1;
  const sh = maxY - minY + 1;
  if (sw < width * 0.2 || sh < height * 0.2) {
    return { hasDarkFrame: false, sx: 0, sy: 0, sw: width, sh: height };
  }

  // Inset by 2px to avoid dark border anti-alias edge
  const inset = 2;
  const sx = Math.min(width - 1, minX + inset);
  const sy = Math.min(height - 1, minY + inset);
  const cw = Math.max(10, sw - inset * 2);
  const ch = Math.max(10, sh - inset * 2);

  return { hasDarkFrame: true, sx, sy, sw: cw, sh: ch };
}

function rotateCanvas(
  source: HTMLCanvasElement,
  degrees: RotationDegrees
): HTMLCanvasElement {
  if (degrees === 0) return source;
  const swap = degrees === 90 || degrees === 270;
  const out = document.createElement('canvas');
  out.width = swap ? source.height : source.width;
  out.height = swap ? source.width : source.height;
  const ctx = out.getContext('2d');
  if (!ctx) {
    throw new Error('Browser canvas context is unavailable.');
  }
  ctx.translate(out.width / 2, out.height / 2);
  ctx.rotate((degrees * Math.PI) / 180);
  ctx.drawImage(source, -source.width / 2, -source.height / 2);
  return out;
}

function removeWhitePaperBackground(
  canvas: HTMLCanvasElement,
  sensitivity: number
): HTMLCanvasElement {
  const out = document.createElement('canvas');
  out.width = canvas.width;
  out.height = canvas.height;
  const ctx = out.getContext('2d');
  if (!ctx) {
    throw new Error('Browser canvas context is unavailable.');
  }
  ctx.drawImage(canvas, 0, 0);
  const imgData = ctx.getImageData(0, 0, out.width, out.height);
  const px = imgData.data;

  // Higher sensitivity strips slightly darker off-white/gray paper shadows cleanly
  const minChannelThreshold = Math.max(130, Math.min(242, 255 - sensitivity));
  const softMargin = 28;

  for (let i = 0; i < px.length; i += 4) {
    const a = px[i + 3];
    if (a <= 4) {
      px[i + 3] = 0;
      continue;
    }

    const r = px[i];
    const g = px[i + 1];
    const b = px[i + 2];
    const minRGB = Math.min(r, g, b);
    const maxRGB = Math.max(r, g, b);
    const chroma = maxRGB - minRGB;

    // Only strip neutral light/white background; preserve dark/blue/colored ink intact
    if (chroma <= 42 && minRGB >= minChannelThreshold) {
      px[i + 3] = 0;
    } else if (chroma <= 42 && minRGB >= minChannelThreshold - softMargin) {
      const t = (minChannelThreshold - minRGB) / softMargin;
      px[i + 3] = Math.round(Math.min(a, Math.max(0, t * 255)));
    }
  }

  ctx.putImageData(imgData, 0, 0);
  return out;
}

export async function processSignatureSource(
  src: string,
  options?: SignatureProcessingOptions
): Promise<ProcessedSignatureResult> {
  const img = await loadHtmlImage(src, 'Authorized Signature');
  const natW = img.naturalWidth || img.width || 500;
  const natH = img.naturalHeight || img.height || 200;

  const maxDim = 760;
  const scale = Math.max(natW, natH) > maxDim ? maxDim / Math.max(natW, natH) : 1;
  const targetW = Math.max(1, Math.round(natW * scale));
  const targetH = Math.max(1, Math.round(natH * scale));

  const baseCanvas = document.createElement('canvas');
  baseCanvas.width = targetW;
  baseCanvas.height = targetH;
  const baseCtx = baseCanvas.getContext('2d');
  if (!baseCtx) {
    throw new Error('Browser canvas context is unavailable.');
  }
  baseCtx.imageSmoothingEnabled = true;
  baseCtx.imageSmoothingQuality = 'high';
  baseCtx.drawImage(img, 0, 0, targetW, targetH);

  const rawData = baseCtx.getImageData(0, 0, targetW, targetH).data;
  let transparentPixels = 0;
  for (let i = 3; i < rawData.length; i += 4) {
    if (rawData[i] <= 10) transparentPixels++;
  }
  const alreadyTransparent = transparentPixels / (targetW * targetH) > 0.05;
  const frameCheck = detectInnerBrightPaperBounds(rawData, targetW, targetH);

  let workCanvas = baseCanvas;
  if (options?.extractInnerWhiteCanvas && frameCheck.hasDarkFrame) {
    const extracted = document.createElement('canvas');
    extracted.width = frameCheck.sw;
    extracted.height = frameCheck.sh;
    const exCtx = extracted.getContext('2d');
    if (!exCtx) throw new Error('Browser canvas context is unavailable.');
    exCtx.drawImage(
      baseCanvas,
      frameCheck.sx,
      frameCheck.sy,
      frameCheck.sw,
      frameCheck.sh,
      0,
      0,
      frameCheck.sw,
      frameCheck.sh
    );
    workCanvas = extracted;
  }

  if (options?.rotationDeg) {
    workCanvas = rotateCanvas(workCanvas, options.rotationDeg);
  }

  const shouldMakeTransparent =
    options?.makeTransparent ?? (!alreadyTransparent && !frameCheck.hasDarkFrame);

  if (shouldMakeTransparent) {
    workCanvas = removeWhitePaperBackground(
      workCanvas,
      options?.bgSensitivity ?? 55
    );
  }

  const encoded = encodePngWithinBudget(workCanvas, MAX_FIRESTORE_ASSET_CHARS);

  return {
    dataUrl: encoded.dataUrl,
    width: encoded.width,
    height: encoded.height,
    hasTransparency: alreadyTransparent || shouldMakeTransparent,
    detectedDarkScreenshotFrame: frameCheck.hasDarkFrame,
  };
}

export async function processSignatureFile(
  file: File,
  options?: SignatureProcessingOptions
): Promise<{ result: ProcessedSignatureResult; rawDataUrl: string }> {
  if (!isSupportedRasterImageFile(file)) {
    throw new Error(
      'Unsupported signature format. Please upload a PNG, JPG, or WebP image.'
    );
  }
  if (file.size > MAX_IMAGE_FILE_BYTES) {
    throw new Error(
      'Signature image is larger than 5 MB. Please choose a smaller file.'
    );
  }

  const rawDataUrl = await readFileAsDataUrl(file);
  const result = await processSignatureSource(rawDataUrl, options);
  return { result, rawDataUrl };
}

export async function processQrImageFile(file: File): Promise<ProcessedQrResult> {
  if (!isSupportedRasterImageFile(file)) {
    throw new Error(
      'Unsupported QR format. Please upload a PNG, JPG, or WebP image.'
    );
  }
  if (file.size > MAX_IMAGE_FILE_BYTES) {
    throw new Error('QR image is larger than 5 MB. Please choose a smaller file.');
  }

  const rawDataUrl = await readFileAsDataUrl(file);
  const img = await loadHtmlImage(rawDataUrl, 'Payment QR Code');
  const natW = img.naturalWidth || img.width || 400;
  const natH = img.naturalHeight || img.height || 400;

  // Keep crisp aspect ratio without cropping any quiet zone or finder square
  const maxDim = 560;
  const scale = Math.max(natW, natH) > maxDim ? maxDim / Math.max(natW, natH) : 1;
  const targetW = Math.max(1, Math.round(natW * scale));
  const targetH = Math.max(1, Math.round(natH * scale));

  const canvas = document.createElement('canvas');
  canvas.width = targetW;
  canvas.height = targetH;
  const ctx = canvas.getContext('2d');
  if (!ctx) throw new Error('Browser canvas context is unavailable.');
  ctx.imageSmoothingEnabled = true;
  ctx.imageSmoothingQuality = 'high';
  ctx.drawImage(img, 0, 0, targetW, targetH);

  return encodePngWithinBudget(canvas, MAX_FIRESTORE_ASSET_CHARS);
}

export async function generateVerifiedUpiQr(input: {
  upiId: string;
  payeeName: string;
}): Promise<{ dataUrl: string; upiUri: string }> {
  const cleanUpi = input.upiId.trim();
  const cleanName = input.payeeName.trim();

  if (!isValidUpiId(cleanUpi)) {
    throw new Error(
      'Please enter a valid UPI ID (for example: name@okaxis or 9840000000@ybl).'
    );
  }
  if (cleanName.length < 2) {
    throw new Error(
      'Please enter and confirm the Payee / Account Holder Name before generating the UPI QR code.'
    );
  }

  const upiUri = `upi://pay?pa=${encodeURIComponent(cleanUpi)}&pn=${encodeURIComponent(
    cleanName
  )}&cu=INR`;

  try {
    const dataUrl = await QRCode.toDataURL(upiUri, {
      errorCorrectionLevel: 'M',
      margin: 2,
      width: 420,
      color: {
        dark: '#0B1F3A',
        light: '#FFFFFF',
      },
    });
    if (!dataUrl || dataUrl.length > MAX_FIRESTORE_ASSET_CHARS) {
      throw new Error('Generated QR image exceeded size budget.');
    }
    return { dataUrl, upiUri };
  } catch (err) {
    throw new Error(
      err instanceof Error
        ? `Unable to generate UPI QR code automatically (${err.message}). Please upload your QR code image manually.`
        : 'Unable to generate UPI QR code automatically. Please upload your QR code image manually.'
    );
  }
}

// --- PDF & Print Asset Loaders (Abort on Failure — Never Silent Partial Output) ---

export function loadPdfImageAsset(
  src: string,
  assetLabel: string
): Promise<PdfRasterAsset> {
  const cacheKey = `${assetLabel}::${src}`;
  const existing = pdfAssetCache.get(cacheKey);
  if (existing) return existing;

  const task = (async (): Promise<PdfRasterAsset> => {
    const img = await loadHtmlImage(src, assetLabel);
    const natW = img.naturalWidth || img.width;
    const natH = img.naturalHeight || img.height;

    const maxEdge = 900;
    const scale = Math.max(natW, natH) > maxEdge ? maxEdge / Math.max(natW, natH) : 1;
    const targetW = Math.max(1, Math.round(natW * scale));
    const targetH = Math.max(1, Math.round(natH * scale));

    const canvas = document.createElement('canvas');
    canvas.width = targetW;
    canvas.height = targetH;
    const ctx = canvas.getContext('2d');
    if (!ctx) {
      throw new Error(
        `Could not initialize canvas while embedding ${assetLabel} into PDF.`
      );
    }
    ctx.imageSmoothingEnabled = true;
    ctx.imageSmoothingQuality = 'high';
    ctx.drawImage(img, 0, 0, targetW, targetH);

    return {
      dataUrl: canvas.toDataURL('image/png'),
      width: targetW,
      height: targetH,
      format: 'PNG',
    };
  })().catch((err) => {
    pdfAssetCache.delete(cacheKey);
    throw err instanceof Error
      ? err
      : new Error(`Failed to load ${assetLabel} image for PDF export.`);
  });

  pdfAssetCache.set(cacheKey, task);
  return task;
}

export async function preloadImagesForPrint(
  assets: Array<{ src?: string; label: string }>
): Promise<void> {
  const tasks = assets
    .filter((a) => Boolean(a.src && a.src.trim()))
    .map((a) => loadHtmlImage(a.src!.trim(), a.label));
  await Promise.all(tasks);
}

export function clearInvoiceAssetCaches(): void {
  pdfAssetCache.clear();
}
