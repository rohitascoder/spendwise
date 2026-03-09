import 'dart:io';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

/// Result of OCR parsing from a receipt image
class ReceiptParseResult {
  final double? amount;
  final String? merchantName;
  final DateTime? date;
  final double confidence; // 0.0 to 1.0
  final String rawText;
  final String? error;

  ReceiptParseResult({
    this.amount,
    this.merchantName,
    this.date,
    required this.confidence,
    required this.rawText,
    this.error,
  });

  bool get isValid => amount != null && merchantName != null;
}

/// Service for scanning receipts and extracting transaction data using OCR
class ReceiptScannerService {
  final TextRecognizer _textRecognizer;
  final ImagePicker _imagePicker;

  ReceiptScannerService()
      : _textRecognizer = TextRecognizer(script: TextRecognitionScript.latin),
        _imagePicker = ImagePicker();

  /// Pick image from camera
  Future<File?> pickFromCamera() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
      );
      if (image != null) {
        return File(image.path);
      }
    } catch (e) {
      // Handle permission denied or other errors
    }
    return null;
  }

  /// Pick image from gallery
  Future<File?> pickFromGallery() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (image != null) {
        return File(image.path);
      }
    } catch (e) {
      // Handle permission denied or other errors
    }
    return null;
  }

  /// Extract text and parse receipt data from an image file
  Future<ReceiptParseResult> scanReceipt(File imageFile) async {
    try {
      final inputImage = InputImage.fromFile(imageFile);
      final RecognizedText recognizedText =
          await _textRecognizer.processImage(inputImage);

      final rawText = recognizedText.text;
      if (rawText.isEmpty) {
        return ReceiptParseResult(
          confidence: 0.0,
          rawText: '',
          error: 'No text found in image',
        );
      }

      // Parse the extracted text
      return _parseReceiptText(rawText);
    } catch (e) {
      return ReceiptParseResult(
        confidence: 0.0,
        rawText: '',
        error: 'Failed to process image: ${e.toString()}',
      );
    }
  }

  /// Parse receipt text to extract amount, merchant name, and date
  ReceiptParseResult _parseReceiptText(String text) {
    final lines = text.split('\n').where((line) => line.trim().isNotEmpty).toList();

    // Extract amount - look for ₹, Rs, Total, Amount Paid, etc.
    double? amount = _extractAmount(text);

    // Extract merchant name - typically the largest text at the top
    String? merchantName = _extractMerchantName(lines);

    // Extract date
    DateTime? date = _extractDate(text);

    // Calculate confidence based on what was found
    double confidence = _calculateConfidence(amount, merchantName, date);

    return ReceiptParseResult(
      amount: amount,
      merchantName: merchantName,
      date: date,
      confidence: confidence,
      rawText: text,
    );
  }

  /// Extract amount from receipt text
  double? _extractAmount(String text) {
    // Common patterns for amount on receipts
    final patterns = [
      // ₹ symbol patterns
      RegExp(r'₹\s*([\d,]+\.?\d*)'),
      RegExp(r'₹([\d,]+\.?\d*)'),
      // Rs patterns
      RegExp(r'Rs\.?\s*([\d,]+\.?\d*)', caseSensitive: false),
      RegExp(r'INR\s*([\d,]+\.?\d*)', caseSensitive: false),
      // Total patterns
      RegExp(r'Total[:\s]*₹?\s*([\d,]+\.?\d*)', caseSensitive: false),
      RegExp(r'Amount\s*Paid[:\s]*₹?\s*([\d,]+\.?\d*)', caseSensitive: false),
      RegExp(r'Grand\s*Total[:\s]*₹?\s*([\d,]+\.?\d*)', caseSensitive: false),
      RegExp(r'Net\s*Amount[:\s]*₹?\s*([\d,]+\.?\d*)', caseSensitive: false),
      RegExp(r'Pay\s*[:\s]*₹?\s*([\d,]+\.?\d*)', caseSensitive: false),
      // Simple amount pattern at end of lines
      RegExp(r'([\d,]+\.\d{2})'),
    ];

    double? maxAmount;
    for (final pattern in patterns) {
      final matches = pattern.allMatches(text);
      for (final match in matches) {
        if (match.group(1) != null) {
          final amountStr = match.group(1)!.replaceAll(',', '');
          final amount = double.tryParse(amountStr);
          if (amount != null && amount > 0) {
            if (maxAmount == null || amount > maxAmount) {
              maxAmount = amount;
            }
          }
        }
      }
    }

    return maxAmount;
  }

  /// Extract merchant name - typically the first few lines with larger text
  String? _extractMerchantName(List<String> lines) {
    if (lines.isEmpty) return null;

    // Usually merchant name is in the first few lines
    // Filter out common non-merchant lines
    final skipPatterns = [
      'receipt',
      'invoice',
      'bill',
      'date',
      'time',
      'tel',
      'phone',
      'address',
      'gst',
      'tax',
      'total',
      'amount',
      'payment',
      'thank',
      'visit',
      'www',
      'http',
    ];

    for (int i = 0; i < lines.length && i < 5; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;

      // Skip if line contains only numbers or common receipt words
      final lowerLine = line.toLowerCase();
      bool shouldSkip = false;
      for (final pattern in skipPatterns) {
        if (lowerLine.contains(pattern)) {
          shouldSkip = true;
          break;
        }
      }

      if (!shouldSkip && line.length >= 3) {
        // Clean up the merchant name
        return line.replaceAll(RegExp(r'\s+'), ' ').trim();
      }
    }

    // Fallback to first non-empty line
    return lines.first.trim();
  }

  /// Extract date from receipt text
  DateTime? _extractDate(String text) {
    // Common date patterns
    final datePatterns = [
      // DD/MM/YYYY or DD-MM-YYYY
      RegExp(r'(\d{1,2})[/\-](\d{1,2})[/\-](\d{2,4})'),
      // DD MMM YYYY
      RegExp(r'(\d{1,2})\s+(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*\s+(\d{2,4})', caseSensitive: false),
      // YYYY-MM-DD
      RegExp(r'(\d{4})[/\-](\d{1,2})[/\-](\d{1,2})'),
    ];

    for (final pattern in datePatterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        try {
          // Try parsing various date formats
          final dateStr = match.group(0)!;
          final parsed = DateTime.tryParse(dateStr.replaceAll('-', '/'));
          if (parsed != null) {
            return parsed;
          }

          // Try manual parsing for DD/MM/YYYY
          if (match.groupCount >= 3) {
            final g1 = match.group(1)!;
            final g2 = match.group(2)!;
            final g3 = match.group(3)!;

            int day, month, year;

            if (g3.length == 4) {
              // DD/MM/YYYY format
              day = int.parse(g1);
              month = int.parse(g2);
              year = int.parse(g3);
            } else if (g1.length == 4) {
              // YYYY/MM/DD format
              year = int.parse(g1);
              month = int.parse(g2);
              day = int.parse(g3);
            } else {
              // Try DD MMM YYYY
              final months = {
                'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4,
                'may': 5, 'jun': 6, 'jul': 7, 'aug': 8,
                'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
              };
              day = int.parse(g1);
              month = months[g2.toLowerCase().substring(0, 3)] ?? 1;
              year = int.parse(g3);
              if (year < 100) year += 2000;
            }

            if (day >= 1 && day <= 31 && month >= 1 && month <= 12) {
              return DateTime(year, month, day);
            }
          }
        } catch (e) {
          // Continue to next pattern
        }
      }
    }

    return null;
  }

  /// Calculate confidence based on what fields were successfully parsed
  double _calculateConfidence(double? amount, String? merchantName, DateTime? date) {
    double score = 0.0;

    if (amount != null && amount > 0) score += 0.4;
    if (merchantName != null && merchantName.length >= 3) score += 0.4;
    if (date != null) score += 0.2;

    return score;
  }

  /// Dispose the text recognizer
  void dispose() {
    _textRecognizer.close();
  }
}
