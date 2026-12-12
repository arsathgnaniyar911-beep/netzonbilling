import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image/image.dart' as img;
import 'package:qr_flutter/qr_flutter.dart';
import '../models/models.dart';

const String defaultLogoAssetPath = 'assets/images/netzone_logo.png';
const String defaultWhiteLogoAssetPath = 'assets/images/netzone_logo_white.png';
const String attachedSignatureAssetPath = 'assets/images/attached_signature.jpeg';

const int maxImageFileBytes = 5 * 1024 * 1024;
const int maxFirestoreLogoChars = 340000;
const int maxFirestoreAssetChars = 120000;

// --- Bank & UPI Validators & Formatters ---

String normalizeAccountNumber(String value) =>
    value.replaceAll(RegExp(r'\s+'), '').trim();

bool isValidAccountNumber(String value) =>
    RegExp(r'^[a-zA-Z0-9]{6,25}$').hasMatch(normalizeAccountNumber(value));

String normalizeIfscCode(String value) =>
    value.replaceAll(RegExp(r'\s+'), '').trim().toUpperCase();

bool isValidIfscCode(String value) =>
    RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(normalizeIfscCode(value));

bool isValidUpiId(String value) =>
    RegExp(r'^[a-zA-Z0-9._-]{2,100}@[a-zA-Z0-9.-]{2,64}$').hasMatch(value.trim());

String maskAccountNumber(String accountNumber) {
  final clean = normalizeAccountNumber(accountNumber);
  if (clean.isEmpty) return '';
  if (clean.length <= 4) return '•' * clean.length;
  final tail = clean.substring(clean.length - 4);
  final maskedLen = math.max(4, clean.length - 4);
  return '${'•' * maskedLen}$tail';
}

bool hasConfiguredBankDetails(BusinessSettings? settings) {
  if (settings == null) return false;
  return settings.bankAccountHolder.trim().isNotEmpty &&
      settings.bankName.trim().isNotEmpty &&
      settings.bankAccountNumber.trim().isNotEmpty &&
      settings.bankIfscCode.trim().isNotEmpty;
}

// --- Data URL Helpers ---

bool isSvgDataUrl(String src) =>
    src.trim().toLowerCase().startsWith('data:image/svg+xml');

Uint8List? tryDecodeDataUrlBytes(String src) {
  final trimmed = src.trim();
  if (!trimmed.startsWith('data:')) return null;
  final commaIndex = trimmed.indexOf(',');
  if (commaIndex == -1) return null;
  final meta = trimmed.substring(0, commaIndex).toLowerCase();
  final body = trimmed.substring(commaIndex + 1);
  if (meta.contains(';base64')) {
    try {
      return base64Decode(body);
    } catch (_) {
      return null;
    }
  }
  try {
    return Uint8List.fromList(utf8.encode(Uri.decodeFull(body)));
  } catch (_) {
    return null;
  }
}

String encodePngDataUrl(Uint8List pngBytes) =>
    'data:image/png;base64,${base64Encode(pngBytes)}';

Future<Uint8List> loadBundledAssetBytes(String assetPath) async {
  final bd = await rootBundle.load(assetPath);
  return bd.buffer.asUint8List();
}

/// Renders either a Firestore base64 data URL (PNG/JPG/WebP/SVG) or bundled asset.
Widget buildBrandImageWidget(
  String? dataUrlOrEmpty, {
  String fallbackAsset = defaultLogoAssetPath,
  double? width,
  double? height,
  BoxFit fit = BoxFit.contain,
}) {
  final src = (dataUrlOrEmpty ?? '').trim();
  if (src.isEmpty) {
    return Image.asset(
      fallbackAsset,
      width: width,
      height: height,
      fit: fit,
    );
  }
  final bytes = tryDecodeDataUrlBytes(src);
  if (bytes == null) {
    return Image.asset(
      fallbackAsset,
      width: width,
      height: height,
      fit: fit,
    );
  }
  if (isSvgDataUrl(src)) {
    return SvgPicture.memory(
      bytes,
      width: width,
      height: height,
      fit: fit,
    );
  }
  return Image.memory(
    bytes,
    width: width,
    height: height,
    fit: fit,
    gaplessPlayback: true,
  );
}

// --- Pure Dart Image Processing (Logos, Signatures, QRs) ---

img.Image _ensureRgba(img.Image src) {
  if (src.numChannels == 4) return src;
  final out = img.Image(width: src.width, height: src.height, numChannels: 4);
  for (var y = 0; y < src.height; y++) {
    for (var x = 0; x < src.width; x++) {
      final p = src.getPixel(x, y);
      out.setPixelRgba(x, y, p.r.toInt(), p.g.toInt(), p.b.toInt(), 255);
    }
  }
  return out;
}

img.Image _scaleDownIfNeeded(img.Image src, int maxDim) {
  final maxEdge = math.max(src.width, src.height);
  if (maxEdge <= maxDim) return src;
  final scale = maxDim / maxEdge;
  final targetW = math.max(1, (src.width * scale).round());
  final targetH = math.max(1, (src.height * scale).round());
  return img.copyResize(
    src,
    width: targetW,
    height: targetH,
    interpolation: img.Interpolation.cubic,
  );
}

({String dataUrl, int width, int height}) _encodePngWithinBudget(
  img.Image source,
  int maxChars,
) {
  var current = source;
  var dataUrl = encodePngDataUrl(Uint8List.fromList(img.encodePng(current)));
  var step = 0;

  while (dataUrl.length > maxChars &&
      step < 6 &&
      current.width > 120 &&
      current.height > 60) {
    step++;
    final nextW = math.max(100, (current.width * 0.78).round());
    final nextH = math.max(50, (current.height * 0.78).round());
    current = img.copyResize(
      current,
      width: nextW,
      height: nextH,
      interpolation: img.Interpolation.average,
    );
    dataUrl = encodePngDataUrl(Uint8List.fromList(img.encodePng(current)));
  }

  if (dataUrl.length > maxChars) {
    throw Exception(
      'Processed image is still too large for cloud storage. Please upload a smaller PNG, JPG, or WebP image.',
    );
  }
  return (dataUrl: dataUrl, width: current.width, height: current.height);
}

class _PixelBounds {
  final int minX;
  final int minY;
  final int maxX;
  final int maxY;
  final int fullyTransparentCount;

  const _PixelBounds(
    this.minX,
    this.minY,
    this.maxX,
    this.maxY,
    this.fullyTransparentCount,
  );
}

_PixelBounds _analyzeBounds(img.Image image) {
  var minX = image.width;
  var minY = image.height;
  var maxX = -1;
  var maxY = -1;
  var transparentCount = 0;

  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      final a = image.getPixel(x, y).a.toInt();
      if (a <= 4) {
        transparentCount++;
      } else {
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }
  return _PixelBounds(minX, minY, maxX, maxY, transparentCount);
}

({int r, int g, int b, bool isUniform}) _estimateCornerBg(img.Image image) {
  final w = image.width;
  final h = image.height;
  final coords = [
    (0, 0),
    (w - 1, 0),
    (0, h - 1),
    (w - 1, h - 1),
    (w ~/ 2, 0),
    (w ~/ 2, h - 1),
    (0, h ~/ 2),
    (w - 1, h ~/ 2),
  ];

  final samples = coords.map((c) {
    final p = image.getPixel(c.$1, c.$2);
    return (r: p.r.toInt(), g: p.g.toInt(), b: p.b.toInt());
  }).toList();

  final avgR = (samples.fold<int>(0, (s, p) => s + p.r) / samples.length).round();
  final avgG = (samples.fold<int>(0, (s, p) => s + p.g) / samples.length).round();
  final avgB = (samples.fold<int>(0, (s, p) => s + p.b) / samples.length).round();

  var maxSpread = 0;
  for (final p in samples) {
    final dist = (p.r - avgR).abs() + (p.g - avgG).abs() + (p.b - avgB).abs();
    if (dist > maxSpread) maxSpread = dist;
  }
  return (r: avgR, g: avgG, b: avgB, isUniform: maxSpread < 60);
}

class ProcessedLogoResult {
  final String originalDataUrl;
  final String whiteDataUrl;
  final int width;
  final int height;
  final bool hasTransparency;
  final bool trimmedPadding;
  final bool needsConfirmation;
  final String? warningReason;

  const ProcessedLogoResult({
    required this.originalDataUrl,
    required this.whiteDataUrl,
    required this.width,
    required this.height,
    required this.hasTransparency,
    required this.trimmedPadding,
    required this.needsConfirmation,
    this.warningReason,
  });
}

Future<ProcessedLogoResult> processUploadedLogoBytes(
  Uint8List rawBytes, {
  int bgThreshold = 38,
  bool trimTransparentMargin = true,
}) async {
  if (rawBytes.length > maxImageFileBytes) {
    throw Exception('Logo file is larger than 5 MB. Please upload a smaller file.');
  }
  final decoded = img.decodeImage(rawBytes);
  if (decoded == null) {
    throw Exception('Could not decode logo image. Please select a PNG, JPG, or WebP image.');
  }

  var work = _scaleDownIfNeeded(_ensureRgba(decoded), 720);
  final bounds = _analyzeBounds(work);
  if (bounds.maxX < bounds.minX || bounds.maxY < bounds.minY) {
    throw Exception('The uploaded logo image appears completely blank.');
  }

  final totalPixels = work.width * work.height;
  final hasTransparency = bounds.fullyTransparentCount / totalPixels > 0.03;
  var trimmedPadding = false;

  if (hasTransparency && trimTransparentMargin) {
    final contentW = bounds.maxX - bounds.minX + 1;
    final contentH = bounds.maxY - bounds.minY + 1;
    if ((contentW * contentH) / totalPixels < 0.72) {
      final pad = math.max(6, (math.max(contentW, contentH) * 0.03).round());
      final sx = math.max(0, bounds.minX - pad);
      final sy = math.max(0, bounds.minY - pad);
      final ex = math.min(work.width - 1, bounds.maxX + pad);
      final ey = math.min(work.height - 1, bounds.maxY + pad);
      work = img.copyCrop(work, x: sx, y: sy, width: ex - sx + 1, height: ey - sy + 1);
      trimmedPadding = true;
    }
  }

  final whiteOut = img.Image(width: work.width, height: work.height, numChannels: 4);
  var visiblePixels = 0;
  var bgColorUniform = true;

  if (hasTransparency) {
    for (var y = 0; y < work.height; y++) {
      for (var x = 0; x < work.width; x++) {
        final a = work.getPixel(x, y).a.toInt();
        if (a > 0) {
          whiteOut.setPixelRgba(x, y, 255, 255, 255, a);
          if (a > 24) visiblePixels++;
        } else {
          whiteOut.setPixelRgba(x, y, 0, 0, 0, 0);
        }
      }
    }
  } else {
    final bg = _estimateCornerBg(work);
    bgColorUniform = bg.isUniform;
    final threshold = bgThreshold.clamp(12, 120).toDouble();
    final feather = math.max(18.0, threshold * 0.65);

    for (var y = 0; y < work.height; y++) {
      for (var x = 0; x < work.width; x++) {
        final p = work.getPixel(x, y);
        final dr = p.r.toDouble() - bg.r;
        final dg = p.g.toDouble() - bg.g;
        final db = p.b.toDouble() - bg.b;
        final dist = math.sqrt(dr * dr + dg * dg + db * db);
        int outAlpha;
        if (dist <= threshold) {
          outAlpha = 0;
        } else if (dist < threshold + feather) {
          outAlpha = (((dist - threshold) / feather) * 255).round().clamp(0, 255);
        } else {
          outAlpha = 255;
        }
        if (outAlpha > 0) {
          whiteOut.setPixelRgba(x, y, 255, 255, 255, outAlpha);
          if (outAlpha > 24) visiblePixels++;
        } else {
          whiteOut.setPixelRgba(x, y, 0, 0, 0, 0);
        }
      }
    }
  }

  var finalWhite = whiteOut;
  if (!hasTransparency && trimTransparentMargin) {
    final wb = _analyzeBounds(finalWhite);
    if (wb.maxX >= wb.minX && wb.maxY >= wb.minY) {
      final cw = wb.maxX - wb.minX + 1;
      final ch = wb.maxY - wb.minY + 1;
      if ((cw * ch) / (finalWhite.width * finalWhite.height) < 0.72) {
        final pad = math.max(6, (math.max(cw, ch) * 0.03).round());
        final sx = math.max(0, wb.minX - pad);
        final sy = math.max(0, wb.minY - pad);
        final ex = math.min(finalWhite.width - 1, wb.maxX + pad);
        final ey = math.min(finalWhite.height - 1, wb.maxY + pad);
        finalWhite = img.copyCrop(
          finalWhite,
          x: sx,
          y: sy,
          width: ex - sx + 1,
          height: ey - sy + 1,
        );
      }
    }
  }

  final visibleRatio =
      (work.width * work.height) > 0 ? visiblePixels / (work.width * work.height) : 0.0;
  final solidRectRisk = visibleRatio > 0.82 || visibleRatio < 0.005;

  final origEncoded = _encodePngWithinBudget(work, maxFirestoreLogoChars);
  final whiteEncoded = _encodePngWithinBudget(finalWhite, maxFirestoreLogoChars);

  var needsConfirmation = false;
  String? warningReason;
  if (!hasTransparency) {
    needsConfirmation = true;
    warningReason = bgColorUniform
        ? 'This image has a solid background. Please review the auto-converted white logo below and adjust sensitivity if needed before saving.'
        : 'This image has a varied/opaque background without transparency. Please inspect the white preview carefully before saving.';
  } else if (solidRectRisk) {
    needsConfirmation = true;
    warningReason =
        'Automatic white conversion detected either very high solid fill or almost no visible artwork. Please confirm the white preview before applying.';
  }

  return ProcessedLogoResult(
    originalDataUrl: origEncoded.dataUrl,
    whiteDataUrl: whiteEncoded.dataUrl,
    width: origEncoded.width,
    height: origEncoded.height,
    hasTransparency: hasTransparency,
    trimmedPadding: trimmedPadding,
    needsConfirmation: needsConfirmation,
    warningReason: warningReason,
  );
}

class ProcessedSignatureResult {
  final String dataUrl;
  final int width;
  final int height;
  final bool hasTransparency;
  final bool detectedDarkScreenshotFrame;

  const ProcessedSignatureResult({
    required this.dataUrl,
    required this.width,
    required this.height,
    required this.hasTransparency,
    required this.detectedDarkScreenshotFrame,
  });
}

({bool hasDarkFrame, int sx, int sy, int sw, int sh}) _detectInnerPaperBounds(
  img.Image image,
) {
  final w = image.width;
  final h = image.height;
  final corners = [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)];
  var darkCorners = 0;
  for (final c in corners) {
    final p = image.getPixel(c.$1, c.$2);
    if (p.a > 200 && p.r < 65 && p.g < 65 && p.b < 65) {
      darkCorners++;
    }
  }
  if (darkCorners < 3) {
    return (hasDarkFrame: false, sx: 0, sy: 0, sw: w, sh: h);
  }

  final rowCounts = List<int>.filled(h, 0);
  final colCounts = List<int>.filled(w, 0);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final p = image.getPixel(x, y);
      if (p.r >= 225 && p.g >= 225 && p.b >= 225) {
        rowCounts[y]++;
        colCounts[x]++;
      }
    }
  }

  final minRowWhite = (w * 0.25).floor();
  final minColWhite = (h * 0.2).floor();
  var minY = h;
  var maxY = -1;
  var minX = w;
  var maxX = -1;

  for (var y = 0; y < h; y++) {
    if (rowCounts[y] >= minRowWhite) {
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
  }
  for (var x = 0; x < w; x++) {
    if (colCounts[x] >= minColWhite) {
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
    }
  }

  if (maxX <= minX || maxY <= minY) {
    return (hasDarkFrame: false, sx: 0, sy: 0, sw: w, sh: h);
  }
  final sw = maxX - minX + 1;
  final sh = maxY - minY + 1;
  if (sw < w * 0.2 || sh < h * 0.2) {
    return (hasDarkFrame: false, sx: 0, sy: 0, sw: w, sh: h);
  }

  const inset = 2;
  final sx = math.min(w - 1, minX + inset);
  final sy = math.min(h - 1, minY + inset);
  final cw = math.max(10, sw - inset * 2);
  final ch = math.max(10, sh - inset * 2);
  return (hasDarkFrame: true, sx: sx, sy: sy, sw: cw, sh: ch);
}

img.Image _removeWhitePaperBg(img.Image src, int sensitivity) {
  final out = img.Image(width: src.width, height: src.height, numChannels: 4);
  final minThreshold = (255 - sensitivity).clamp(130, 242);
  const softMargin = 28;

  for (var y = 0; y < src.height; y++) {
    for (var x = 0; x < src.width; x++) {
      final p = src.getPixel(x, y);
      final a = p.a.toInt();
      if (a <= 4) {
        out.setPixelRgba(x, y, 0, 0, 0, 0);
        continue;
      }
      final r = p.r.toInt();
      final g = p.g.toInt();
      final b = p.b.toInt();
      final minRgb = math.min(r, math.min(g, b));
      final maxRgb = math.max(r, math.max(g, b));
      final chroma = maxRgb - minRgb;

      if (chroma <= 42 && minRgb >= minThreshold) {
        out.setPixelRgba(x, y, r, g, b, 0);
      } else if (chroma <= 42 && minRgb >= minThreshold - softMargin) {
        final t = (minThreshold - minRgb) / softMargin;
        final newA = (t * 255).round().clamp(0, a);
        out.setPixelRgba(x, y, r, g, b, newA);
      } else {
        out.setPixelRgba(x, y, r, g, b, a);
      }
    }
  }
  return out;
}

Future<ProcessedSignatureResult> processSignatureBytes(
  Uint8List rawBytes, {
  int rotationDeg = 0,
  bool? makeTransparent,
  int bgSensitivity = 55,
  bool extractInnerWhiteCanvas = false,
}) async {
  if (rawBytes.length > maxImageFileBytes) {
    throw Exception('Signature image is larger than 5 MB. Please choose a smaller file.');
  }
  final decoded = img.decodeImage(rawBytes);
  if (decoded == null) {
    throw Exception('Unsupported signature format. Please upload a PNG, JPG, or WebP image.');
  }

  var work = _scaleDownIfNeeded(_ensureRgba(decoded), 760);
  var transparentPixels = 0;
  for (var y = 0; y < work.height; y++) {
    for (var x = 0; x < work.width; x++) {
      if (work.getPixel(x, y).a <= 10) transparentPixels++;
    }
  }
  final alreadyTransparent =
      transparentPixels / (work.width * work.height) > 0.05;
  final frameCheck = _detectInnerPaperBounds(work);

  if (extractInnerWhiteCanvas && frameCheck.hasDarkFrame) {
    work = img.copyCrop(
      work,
      x: frameCheck.sx,
      y: frameCheck.sy,
      width: frameCheck.sw,
      height: frameCheck.sh,
    );
  }

  if (rotationDeg != 0) {
    work = img.copyRotate(work, angle: rotationDeg);
  }

  final shouldMakeTransparent =
      makeTransparent ?? (!alreadyTransparent && !frameCheck.hasDarkFrame);
  if (shouldMakeTransparent) {
    work = _removeWhitePaperBg(work, bgSensitivity);
  }

  final encoded = _encodePngWithinBudget(work, maxFirestoreAssetChars);
  return ProcessedSignatureResult(
    dataUrl: encoded.dataUrl,
    width: encoded.width,
    height: encoded.height,
    hasTransparency: alreadyTransparent || shouldMakeTransparent,
    detectedDarkScreenshotFrame: frameCheck.hasDarkFrame,
  );
}

Future<({String dataUrl, int width, int height})> processQrImageBytes(
  Uint8List rawBytes,
) async {
  if (rawBytes.length > maxImageFileBytes) {
    throw Exception('QR image is larger than 5 MB. Please choose a smaller file.');
  }
  final decoded = img.decodeImage(rawBytes);
  if (decoded == null) {
    throw Exception('Unsupported QR format. Please upload a PNG, JPG, or WebP image.');
  }
  final work = _scaleDownIfNeeded(_ensureRgba(decoded), 560);
  return _encodePngWithinBudget(work, maxFirestoreAssetChars);
}

Future<({String dataUrl, String upiUri})> generateVerifiedUpiQr({
  required String upiId,
  required String payeeName,
}) async {
  final cleanUpi = upiId.trim();
  final cleanName = payeeName.trim();

  if (!isValidUpiId(cleanUpi)) {
    throw Exception(
      'Please enter a valid UPI ID (for example: name@okaxis or 9840000000@ybl).',
    );
  }
  if (cleanName.length < 2) {
    throw Exception(
      'Please enter and confirm the Payee / Account Holder Name before generating the UPI QR code.',
    );
  }

  final upiUri =
      'upi://pay?pa=${Uri.encodeComponent(cleanUpi)}&pn=${Uri.encodeComponent(cleanName)}&cu=INR';

  try {
    final painter = QrPainter(
      data: upiUri,
      version: QrVersions.auto,
      errorCorrectionLevel: QrErrorCorrectLevel.M,
      eyeStyle: const QrEyeStyle(
        eyeShape: QrEyeShape.square,
        color: Color(0xFF0B1F3A),
      ),
      dataModuleStyle: const QrDataModuleStyle(
        dataModuleShape: QrDataModuleShape.square,
        color: Color(0xFF0B1F3A),
      ),
      gapless: true,
    );
    final byteData = await painter.toImageData(420);
    if (byteData == null) {
      throw Exception('QR renderer returned empty image.');
    }
    final rawPng = byteData.buffer.asUint8List();
    // Composite onto solid white background so it scans reliably everywhere
    final qrImg = img.decodePng(rawPng);
    if (qrImg == null) {
      throw Exception('Unable to decode rendered QR.');
    }
    final whiteCanvas = img.Image(width: 440, height: 440, numChannels: 4);
    img.fill(whiteCanvas, color: img.ColorRgba8(255, 255, 255, 255));
    img.compositeImage(whiteCanvas, qrImg, dstX: 10, dstY: 10);
    final finalPng = Uint8List.fromList(img.encodePng(whiteCanvas));
    final dataUrl = encodePngDataUrl(finalPng);
    if (dataUrl.length > maxFirestoreAssetChars) {
      throw Exception('Generated QR image exceeded size budget.');
    }
    return (dataUrl: dataUrl, upiUri: upiUri);
  } catch (e) {
    throw Exception(
      'Unable to generate UPI QR code automatically ($e). Please upload your QR code image manually.',
    );
  }
}

/// Ensures any image (including SVG data URL if uploaded on web) is rasterized to PNG bytes for PDF embedding.
Future<Uint8List?> loadAssetPngBytesForPdf(String? srcOrEmpty, {bool preferWhiteLogo = false}) async {
  final src = (srcOrEmpty ?? '').trim();
  if (src.isEmpty) {
    return loadBundledAssetBytes(
      preferWhiteLogo ? defaultWhiteLogoAssetPath : defaultLogoAssetPath,
    );
  }
  final decoded = tryDecodeDataUrlBytes(src);
  if (decoded == null) {
    return loadBundledAssetBytes(
      preferWhiteLogo ? defaultWhiteLogoAssetPath : defaultLogoAssetPath,
    );
  }
  if (isSvgDataUrl(src)) {
    // Fallback to bundled white logo if cloud logo is SVG (vector SVG shouldn't crash PDF export)
    return loadBundledAssetBytes(
      preferWhiteLogo ? defaultWhiteLogoAssetPath : defaultLogoAssetPath,
    );
  }
  final raster = img.decodeImage(decoded);
  if (raster == null) return null;
  final scaled = _scaleDownIfNeeded(_ensureRgba(raster), 900);
  return Uint8List.fromList(img.encodePng(scaled));
}
