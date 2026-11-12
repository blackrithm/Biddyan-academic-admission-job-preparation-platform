import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/models.dart';
import '../providers/providers.dart';
import '../services/services.dart';

class BookReaderScreen extends StatefulWidget {
  const BookReaderScreen({super.key, required this.bookId});

  final String bookId;

  @override
  State<BookReaderScreen> createState() => _BookReaderScreenState();
}

class _BookReaderScreenState extends State<BookReaderScreen> {
  late final Future<BookDocument> _book =
      BookService(apiClient).getPublished(widget.bookId);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: const BackButton(),
          title: const Text('বই পড়ুন'),
        ),
        body: FutureBuilder<BookDocument>(
          future: _book,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('বইটি খোলা যায়নি: ${snapshot.error ?? ''}'),
                ),
              );
            }
            final book = snapshot.data!;
            return Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                  color: Theme.of(context).colorScheme.surface,
                  child: Column(
                    children: [
                      Text(
                        book.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (book.subtitle.isNotEmpty)
                        Text(
                          book.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                Expanded(child: _PdfBookPreview(book: book)),
              ],
            );
          },
        ),
      );
}

class _PdfBookPreview extends StatelessWidget {
  const _PdfBookPreview({required this.book});

  final BookDocument book;

  Future<Uint8List> _buildPdf(PdfPageFormat format) async {
    try {
      return await _generatePdf(format);
    } catch (error, stackTrace) {
      debugPrint('Book PDF generation failed: $error\n$stackTrace');
      rethrow;
    }
  }

  List<pw.Font> get _fallbackFonts => [pw.Font.helvetica()];

  Future<Uint8List> _generatePdf(PdfPageFormat format) async {
    final regularBytes = await rootBundle.load(
      'assets/fonts/NotoSerifBengali-Regular.ttf',
    );
    final boldBytes = await rootBundle.load(
      'assets/fonts/NotoSerifBengali-Bold.ttf',
    );
    final regular = pw.Font.ttf(regularBytes);
    final bold = pw.Font.ttf(boldBytes);
    final pdf = pw.Document(
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
      title: book.title,
      author: book.brandHeader,
    );
    final pages = (book.content['pages'] as List<dynamic>? ?? const []);
    final logo = _imageFromDataUrl(book.logoDataUrl);
    var nextMcqNumber = 1;

    for (var pageIndex = 0; pageIndex < pages.length; pageIndex++) {
      final page = pages[pageIndex] as Map;
      final blocks = page['blocks'] as List<dynamic>? ?? const [];
      final pageWidgets = <pw.Widget>[];
      for (final rawBlock in blocks) {
        final block = rawBlock as Map;
        if (block['type'] == 'mcq') {
          final questions = block['questions'] as List<dynamic>? ?? const [];
          final configuredStart = (block['start_number'] as num?)?.toInt();
          final startNumber = configuredStart != null && configuredStart > 0
              ? configuredStart
              : nextMcqNumber;
          pageWidgets.addAll(
            _blockWidgets(block, mcqStartNumber: startNumber),
          );
          nextMcqNumber = startNumber + questions.length;
        } else {
          pageWidgets.addAll(_blockWidgets(block));
        }
      }
      pdf.addPage(
        pw.MultiPage(
          pageFormat: format,
          margin: const pw.EdgeInsets.fromLTRB(44, 62, 44, 54),
          header: (context) => pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 9),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(
                  color: PdfColor.fromInt(0xFF00736D),
                  width: 1.2,
                ),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      book.brandHeader,
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: const PdfColor.fromInt(0xFF00736D),
                        fontFallback: _fallbackFonts,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      book.title,
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontFallback: _fallbackFonts,
                      ),
                    ),
                  ],
                ),
                if (logo != null)
                  pw.SizedBox(height: 34, child: pw.Image(logo)),
              ],
            ),
          ),
          footer: (context) => pw.Container(
            padding: const pw.EdgeInsets.only(top: 7),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                top: pw.BorderSide(color: PdfColor.fromInt(0xFFD8E5E1)),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  book.brandHeader,
                  style: pw.TextStyle(
                    fontSize: 8,
                    color: PdfColors.grey700,
                    fontFallback: _fallbackFonts,
                  ),
                ),
                pw.Text(
                  'পৃষ্ঠা ${context.pageNumber}',
                  style: pw.TextStyle(
                    fontSize: 9,
                    color: const PdfColor.fromInt(0xFF00736D),
                    fontWeight: pw.FontWeight.bold,
                    fontFallback: _fallbackFonts,
                  ),
                ),
              ],
            ),
          ),
          build: (context) => [
            if (pageIndex == 0) ...[
              pw.SizedBox(height: 12),
              pw.Text(
                book.title,
                style: pw.TextStyle(
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                  fontFallback: _fallbackFonts,
                ),
              ),
              if (book.subtitle.isNotEmpty) ...[
                pw.SizedBox(height: 5),
                pw.Text(
                  book.subtitle,
                  style: pw.TextStyle(
                    fontSize: 13,
                    fontFallback: _fallbackFonts,
                  ),
                ),
              ],
              pw.SizedBox(height: 18),
            ],
            ...pageWidgets,
          ],
        ),
      );
    }
    return pdf.save();
  }

  List<pw.Widget> _blockWidgets(
    Map block, {
    int mcqStartNumber = 1,
  }) {
    final type = block['type']?.toString() ?? 'text';
    if (type == 'image') {
      final image = _imageFromDataUrl(block['data_url']?.toString());
      return [
        if (image != null) ...[
          pw.SizedBox(height: 8),
          pw.Center(
            child: pw.ConstrainedBox(
              constraints: const pw.BoxConstraints(maxHeight: 360, maxWidth: 440),
              child: pw.Image(image, fit: pw.BoxFit.contain),
            ),
          ),
        ],
        if ((block['caption']?.toString() ?? '').isNotEmpty) ...[
          pw.SizedBox(height: 4),
          pw.Center(
            child: pw.Text(
              block['caption'].toString(),
              style: pw.TextStyle(
                fontSize: 10,
                color: PdfColors.grey700,
                fontFallback: _fallbackFonts,
              ),
            ),
          ),
        ],
        pw.SizedBox(height: 12),
      ];
    }
    if (type == 'mcq') {
      final questions = block['questions'] as List<dynamic>? ?? const [];
      final showAnswers = block['show_answers'] == true;
      final showExplanations = block['show_explanations'] == true;
      return [
        for (var index = 0; index < questions.length; index++)
          _mcqWidget(
            mcqStartNumber + index,
            questions[index] as Map,
            showAnswer: showAnswers,
            showExplanation: showExplanations,
          ),
        pw.SizedBox(height: 8),
      ];
    }
    if (type == 'written') {
      final questions = block['questions'] as List<dynamic>? ?? const [];
      return [
        for (var index = 0; index < questions.length; index++)
          _writtenWidget(index + 1, questions[index] as Map),
        pw.SizedBox(height: 8),
      ];
    }

    final text = block['text']?.toString() ?? '';
    final style = block['style']?.toString() ?? 'body';
    final fontSize = (block['font_size'] as num?)?.toDouble() ?? 12;
    final fontWeight = block['bold'] == true || style == 'heading'
        ? pw.FontWeight.bold
        : pw.FontWeight.normal;
    final fontStyle = block['italic'] == true
        ? pw.FontStyle.italic
        : pw.FontStyle.normal;
    final textAlign = switch (block['alignment']?.toString()) {
      'center' => pw.TextAlign.center,
      'right' => pw.TextAlign.right,
      _ => pw.TextAlign.left,
    };
    if (style == 'heading') {
      return [
        pw.SizedBox(height: 8),
        pw.Text(
          text,
          textAlign: textAlign,
          style: pw.TextStyle(
            fontSize: fontSize < 17 ? 17 : fontSize,
            fontWeight: fontWeight,
            fontStyle: fontStyle,
            fontFallback: _fallbackFonts,
          ),
        ),
        pw.SizedBox(height: 6),
      ];
    }
    if (style == 'quote') {
      return [
        pw.Container(
          margin: const pw.EdgeInsets.symmetric(vertical: 6),
          padding: const pw.EdgeInsets.fromLTRB(10, 6, 8, 6),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              left: pw.BorderSide(
                color: PdfColor.fromInt(0xFF00736D),
                width: 3,
              ),
            ),
          ),
          child: pw.Text(
            text,
            textAlign: textAlign,
            style: pw.TextStyle(
              fontSize: fontSize,
              fontWeight: fontWeight,
              fontStyle: pw.FontStyle.italic,
              color: const PdfColor.fromInt(0xFF49605C),
              fontFallback: _fallbackFonts,
            ),
          ),
        ),
      ];
    }
    if (style == 'bullet') {
      return [
        for (final line in text.split('\n').where((line) => line.trim().isNotEmpty))
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 5),
            child: pw.Bullet(text: line.trim()),
          ),
        pw.SizedBox(height: 6),
      ];
    }
    return [
      pw.Text(
        text,
        textAlign: textAlign,
        style: pw.TextStyle(
          fontSize: fontSize,
          fontWeight: fontWeight,
          fontStyle: fontStyle,
          lineSpacing: 4,
          fontFallback: _fallbackFonts,
        ),
      ),
      pw.SizedBox(height: 9),
    ];
  }

  pw.Widget _mcqWidget(
    int number,
    Map question, {
    required bool showAnswer,
    required bool showExplanation,
  }) => pw.Inseparable(
        child: pw.Container(
        width: double.infinity,
        margin: const pw.EdgeInsets.only(bottom: 10),
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(
          color: const PdfColor.fromInt(0xFFF7FAFA),
          border: pw.Border.all(color: const PdfColor.fromInt(0xFFD8E5E1)),
          borderRadius: pw.BorderRadius.circular(6),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              '$number. ${question['question_text'] ?? ''}',
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                fontFallback: _fallbackFonts,
              ),
            ),
            pw.SizedBox(height: 5),
            for (final option in ['a', 'b', 'c', 'd'])
              pw.Padding(
                padding: const pw.EdgeInsets.only(left: 8, bottom: 2),
                child: pw.Text(
                  '${option.toUpperCase()}. ${question['option_$option'] ?? ''}',
                  style: pw.TextStyle(
                    fontSize: 10.5,
                    fontFallback: _fallbackFonts,
                  ),
                ),
              ),
              if (showAnswer &&
                  (question['correct_option']?.toString() ?? '').isNotEmpty) ...[
                pw.SizedBox(height: 5),
                pw.Text(
                  'সঠিক উত্তর: ${question['correct_option']}. ${_correctAnswerText(question)}',
                  style: pw.TextStyle(
                    fontSize: 10.5,
                    fontWeight: pw.FontWeight.bold,
                    color: const PdfColor.fromInt(0xFF006B63),
                    fontFallback: _fallbackFonts,
                  ),
                ),
              ],
              if (showExplanation &&
                  (question['explanation']?.toString() ?? '').trim().isNotEmpty) ...[
                pw.SizedBox(height: 4),
                pw.Text(
                  'ব্যাখ্যা: ${question['explanation']}',
                  style: pw.TextStyle(fontSize: 10, fontFallback: _fallbackFonts),
                ),
              ],
          ],
        ),
        ),
        );

    String _correctAnswerText(Map question) {
      final option = question['correct_option']?.toString().toLowerCase() ?? '';
      return question['option_$option']?.toString() ?? '';
    }

  pw.Widget _writtenWidget(int number, Map question) => pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 10),
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: const PdfColor.fromInt(0xFFF4F8F7),
          border: pw.Border.all(color: const PdfColor.fromInt(0xFFD8E5E1)),
          borderRadius: pw.BorderRadius.circular(5),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            if ((question['set_title']?.toString() ?? '').isNotEmpty) ...[
              pw.Text(
                question['set_title'].toString(),
                style: pw.TextStyle(
                  fontSize: 10,
                  color: PdfColors.grey700,
                  fontFallback: _fallbackFonts,
                ),
              ),
              pw.SizedBox(height: 4),
            ],
            pw.Text(
              '$number. ${question['question_text'] ?? ''} (${question['marks'] ?? 10} নম্বর)',
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                fontFallback: _fallbackFonts,
              ),
            ),
            if ((question['stimulus']?.toString() ?? '').isNotEmpty) ...[
              pw.SizedBox(height: 6),
              pw.Text(
                'উদ্দীপক: ${question['stimulus']}',
                style: pw.TextStyle(fontSize: 10.5, fontFallback: _fallbackFonts),
              ),
            ],
            if ((question['model_answer']?.toString() ?? '').isNotEmpty) ...[
              pw.SizedBox(height: 6),
              pw.Text(
                'নমুনা উত্তর: ${question['model_answer']}',
                style: pw.TextStyle(fontSize: 10.5, fontFallback: _fallbackFonts),
              ),
            ],
          ],
        ),
      );

  pw.MemoryImage? _imageFromDataUrl(String? dataUrl) {
    if (dataUrl == null || !dataUrl.startsWith('data:image/')) return null;
    try {
      return pw.MemoryImage(base64Decode(dataUrl.split(',').last));
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => PdfPreview(
        build: _buildPdf,
        pdfFileName: '${_fileName(book.title)}.pdf',
        allowPrinting: true,
        allowSharing: true,
        canChangePageFormat: false,
        canChangeOrientation: false,
        initialPageFormat: PdfPageFormat.a4,
        maxPageWidth: 720,
        loadingWidget: const Center(child: CircularProgressIndicator()),
        onError: (context, error) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('PDF তৈরি করা যায়নি: $error'),
          ),
        ),
      );

  String _fileName(String value) => value
      .replaceAll(RegExp(r'[\\/:*?"<>|]'), '-')
      .replaceAll(RegExp(r'\s+'), '-')
      .trim();
}