import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:pdfrx/pdfrx.dart';

import '../models/imported_workout_routine.dart';
import '../models/saved_workout_summary.dart';
import 'workout_pdf_parser.dart';

class WorkoutPdfImportService {
  WorkoutPdfImportService({Future<String> Function(Uint8List)? extractText})
    : _extractText = extractText ?? extractPdfText;

  final Future<String> Function(Uint8List) _extractText;

  Future<(ImportedWorkoutRoutine, List<String>)> read(
    String name,
    Uint8List bytes,
  ) async {
    if (bytes.length < 5 || String.fromCharCodes(bytes.take(5)) != '%PDF-') {
      throw const FormatException(
        'El archivo seleccionado no es un PDF válido.',
      );
    }
    final text = await _extractText(bytes);
    final parsed = WorkoutPdfParser().parse(text);
    return (
      ImportedWorkoutRoutine(
        id: SavedWorkoutSummary.newSessionId(),
        name: name.replaceFirst(RegExp(r'\.pdf$', caseSensitive: false), ''),
        documentName: name,
        documentHash: sha256.convert(bytes).toString(),
        days: parsed.days,
        templateVersion: parsed.templateVersion,
      ),
      parsed.warnings,
    );
  }

  static Future<String> extractPdfText(Uint8List bytes) async {
    await pdfrxFlutterInitialize();
    final PdfDocument document;
    try {
      document = await PdfDocument.openData(bytes);
    } on PdfException {
      throw const FormatException(
        'No se pudo abrir el PDF. Comprueba que sea válido y que no esté protegido.',
      );
    }
    try {
      final text = StringBuffer();
      for (final page in document.pages) {
        final raw = await page.loadText();
        if (raw != null) text.writeln(_readRows(raw));
      }
      return text.toString();
    } finally {
      await document.dispose();
    }
  }

  static String _readRows(PdfPageRawText raw) {
    final text = raw.fullText;
    if (text.length != raw.charRects.length) return text;
    final glyphs = <(int, PdfRect)>[];
    for (var index = 0; index < text.length; index++) {
      final rect = raw.charRects[index];
      if (text[index].trim().isNotEmpty && rect.height > 0) {
        glyphs.add((index, rect));
      }
    }
    if (glyphs.isEmpty) return text;

    double center(PdfRect rect) => (rect.top + rect.bottom) / 2;
    // Taller glyphs define the rows before punctuation and superscripts join them.
    glyphs.sort((a, b) => b.$2.height.compareTo(a.$2.height));
    final rows = <List<(int, PdfRect)>>[];
    for (final glyph in glyphs) {
      final y = center(glyph.$2);
      List<(int, PdfRect)>? closest;
      var distance = double.infinity;
      for (final row in rows) {
        final anchor = row.first.$2;
        final offset = (center(anchor) - y).abs();
        if (offset <= anchor.height * .72 && offset < distance) {
          closest = row;
          distance = offset;
        }
      }
      if (closest == null) {
        rows.add([glyph]);
      } else {
        closest.add(glyph);
      }
    }

    rows.sort((a, b) => center(b.first.$2).compareTo(center(a.first.$2)));
    return rows
        .map((row) {
          final line = StringBuffer();
          final height = row.first.$2.height;
          row.sort((a, b) => a.$2.left.compareTo(b.$2.left));
          (int, PdfRect)? previous;
          for (final glyph in row) {
            final (index, rect) = glyph;
            if (previous != null) {
              final (priorIndex, priorRect) = previous;
              final gap = rect.left - priorRect.right;
              if (gap > height * 1.15) {
                line.write('  ');
              } else if (index > priorIndex + 1 &&
                  text.substring(priorIndex + 1, index).trim().isEmpty) {
                line.write(' ');
              }
            }
            line.write(text[index]);
            previous = glyph;
          }
          return line.toString();
        })
        .join('\n');
  }
}
