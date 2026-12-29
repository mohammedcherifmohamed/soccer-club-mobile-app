import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'model.dart';

const _star =
    '<svg viewBox="0 0 24 24"><path fill="#c8101b" d="M12 1l2.6 8H23l-6.8 5 2.6 8-6.8-5-6.8 5 2.6-8L1 9h8.4z"/></svg>';

Future<Uint8List> buildCertificate(Player p) async {
  final cat = store.categoryFor(p);
  final r = store.resultFor(p);
  if (cat == null || r == null) {
    throw StateError('Player is not assigned to any category');
  }
  final ink = PdfColor.fromHex('#12286b');
  final red = PdfColor.fromHex('#c8101b');
  pw.Widget line(String t, {double size = 14, PdfColor? color}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 5),
        child: pw.Text(t,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(font: pw.Font.timesBold(), fontSize: size, color: color ?? ink)),
      );
  final doc = pw.Document();
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a4,
    build: (_) => pw.Container(
      padding: const pw.EdgeInsets.all(32),
      decoration: pw.BoxDecoration(border: pw.Border.all(color: red, width: 4)),
      child: pw.Column(children: [
        line('SOCCER STAR MASTER CLASS', size: 18),
        pw.SizedBox(height: 40),
        line('SOCCER STAR ASSESSMENT', size: 28, color: red),
        pw.SizedBox(height: 20),
        line('THIS CERTIFIES THAT'),
        line('${p.first} ${p.last}'.toUpperCase(), size: 34),
        line('HAS SUCCESSFULLY COMPLETED THE COURSE'),
        line('OF INSTRUCTION IN THE AGE RANGE ${cat.name}'),
        pw.SizedBox(height: 20),
        line('AT VENUE: ${store.venue.toUpperCase()}'),
        line('DATE: ${frDate(store.testDate)}'),
        line('AND REWARDED'),
        pw.SizedBox(height: 12),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.center, children: [
          for (var i = 0; i < r.stars; i++) pw.SvgImage(svg: _star, width: 44, height: 44),
        ]),
        line('(${r.stars} STAR${r.stars > 1 ? 'S' : ''})', color: red),
        pw.Spacer(),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          line('MR RAB CHIBANE\n\n\nAUTO ENTREPRENEUR\nCARTE NO 55370207', size: 11),
          line('COACH\nSOCCER STAR COACH', size: 11),
        ]),
      ]),
    ),
  ));
  return doc.save();
}
