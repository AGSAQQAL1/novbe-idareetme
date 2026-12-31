import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../core/az_dates.dart';
import '../models/models.dart';

class ExportService {
  ExportService._();

  /// Replaces Azerbaijani extended characters for built-in PDF Helvetica fallback
  /// so exported PDFs never render missing glyph boxes.
  static String _pdfSafe(String s) {
    return s
        .replaceAll('ə', 'e')
        .replaceAll('Ə', 'E')
        .replaceAll('ğ', 'g')
        .replaceAll('Ğ', 'G')
        .replaceAll('ı', 'i')
        .replaceAll('İ', 'I')
        .replaceAll('ş', 's')
        .replaceAll('Ş', 'S')
        .replaceAll('ç', 'c')
        .replaceAll('Ç', 'C')
        .replaceAll('ö', 'o')
        .replaceAll('Ö', 'O')
        .replaceAll('ü', 'u')
        .replaceAll('Ü', 'U')
        .replaceAll('—', '-')
        .replaceAll('•', '-');
  }

  /// Export Excel-compatible UTF-8 BOM CSV with full Azerbaijani Unicode intact.
  static Future<File> exportCsv({
    required Room room,
    required int year,
    required int month,
    required List<ShiftAssignment> assignments,
    required List<MemberFairnessStats> stats,
    required AppUser? Function(String id) userById,
  }) async {
    final buf = StringBuffer();
    buf.writeln('Otaq;${_csvCell(room.name)}');
    buf.writeln('Müəssisə;${_csvCell(room.hospitalName)}');
    buf.writeln('Ay;${AzDates.monthYear(year, month)}');
    buf.writeln('Növbə növü;${room.shiftKind.label}');
    buf.writeln('');
    buf.writeln('Gün;Tarix;Saat;Növbə;İştirakçı;Vəzifə;Qeyd');

    for (final a in assignments) {
      final dateStr = AzDates.fullNumeric(a.date);
      final user = a.userId != null ? userById(a.userId!) : null;
      final flags = <String>[];
      if (a.isWeekend) flags.add('Həftəsonu');
      if (a.isSpecialDay) flags.add('Xüsusi gün');
      if (a.isEmpty) flags.add('Boş');
      buf.writeln(
        '${a.day};$dateStr;${a.startTime}-${a.endTime};${a.shiftKind.shortLabel};${_csvCell(user?.fullName ?? 'Boş növbə')};${_csvCell(user?.specialty ?? '-')};${_csvCell(flags.join(', '))}',
      );
    }

    buf.writeln('');
    buf.writeln('Ədalətlilik Statistikası');
    buf.writeln('İştirakçı;Toplam;Həftəiçi;Həftəsonu;Xüsusi gün');
    for (final st in stats) {
      final user = userById(st.userId);
      buf.writeln(
        '${_csvCell(user?.fullName ?? st.userId)};${st.total};${st.weekday};${st.weekend};${st.specialDays}',
      );
    }

    final dir = await getTemporaryDirectory();
    final safeName = room.name.replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_');
    final file = File('${dir.path}/novbe_${safeName}_${year}_$month.csv');
    // UTF-8 BOM ensures Excel opens Azerbaijani letters correctly
    await file.writeAsBytes([0xEF, 0xBB, 0xBF, ...utf8.encode(buf.toString())]);
    return file;
  }

  static Future<File> exportPdf({
    required Room room,
    required int year,
    required int month,
    required List<ShiftAssignment> assignments,
    required List<MemberFairnessStats> stats,
    required AppUser? Function(String id) userById,
  }) async {
    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  _pdfSafe('${room.name} - Novbe Cedveli'),
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.blue900,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  _pdfSafe(
                    '${room.hospitalName} | ${AzDates.monthYear(year, month)} | ${room.shiftKind.label}',
                  ),
                  style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blue800),
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headers: ['Tarix', 'Saat', 'Novbe', 'Ishtirakci', 'Qeyd'],
            data: assignments.map((a) {
              final user = a.userId != null ? userById(a.userId!) : null;
              final notes = <String>[];
              if (a.isWeekend) notes.add('Heftesonu');
              if (a.isSpecialDay) notes.add('Xususi gun');
              if (a.isEmpty) notes.add('Bosh');
              return [
                AzDates.fullNumeric(a.date),
                '${a.startTime}-${a.endTime}',
                _pdfSafe(a.shiftKind.shortLabel),
                _pdfSafe(user?.fullName ?? 'Bosh novbe'),
                notes.join(', '),
              ];
            }).toList(),
          ),
          pw.SizedBox(height: 18),
          pw.Text(
            'Edaletlilik Statistikasi',
            style: pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.blue900,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerDecoration: const pw.BoxDecoration(color: PdfColors.teal700),
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headers: ['Ishtirakci', 'Toplam', 'Hefteici', 'Heftesonu', 'Xususi gun'],
            data: stats.map((st) {
              final user = userById(st.userId);
              return [
                _pdfSafe(user?.fullName ?? st.userId),
                st.total.toString(),
                st.weekday.toString(),
                st.weekend.toString(),
                st.specialDays.toString(),
              ];
            }).toList(),
          ),
        ],
      ),
    );

    final dir = await getTemporaryDirectory();
    final safeName = room.name.replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_');
    final file = File('${dir.path}/novbe_${safeName}_${year}_$month.pdf');
    await file.writeAsBytes(await doc.save());
    return file;
  }

  static Future<void> shareFile(File file, String subject) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: subject,
      ),
    );
  }

  static String _csvCell(String raw) {
    if (raw.contains(';') || raw.contains('"') || raw.contains('\n')) {
      return '"${raw.replaceAll('"', '""')}"';
    }
    return raw;
  }
}
