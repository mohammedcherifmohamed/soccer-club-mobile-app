import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'model.dart';

final _headerStyle = CellStyle(
  bold: true,
  fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
  backgroundColorHex: ExcelColor.fromHexString('#12286B'),
  horizontalAlign: HorizontalAlign.Center,
);

void _appendHeader(Sheet sheet, List<String> titles) {
  sheet.appendRow([for (final t in titles) TextCellValue(t)]);
  for (var col = 0; col < titles.length; col++) {
    sheet.cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: 0)).cellStyle = _headerStyle;
  }
}

/// Builds a multi-sheet .xlsx workbook containing players, history, and categories.
Uint8List buildExcelExport(Store s) {
  final excel = Excel.createExcel();
  final defaultSheet = excel.getDefaultSheet() ?? 'Sheet1';
  excel.rename(defaultSheet, 'Joueurs');

  final playersSheet = excel['Joueurs'];
  _appendHeader(playersSheet, [
    'ID',
    'Nom',
    'Prénom',
    'Date de naissance',
    'Année',
    'Catégorie',
    'Statut',
    for (final e in exercises) ...[
      '${e.name} (résultat)',
      '${e.name} (pts)',
    ],
    'Total',
    'Max',
    'Pourcentage',
    'Étoiles',
    'Tests archivés',
  ]);

  for (final p in s.players) {
    final cat = s.categoryFor(p);
    final r = s.resultFor(p);
    final status = cat == null
        ? 'Non assigné'
        : (r!.complete ? 'Complet' : '${r.done}/${exercises.length} tests');
    playersSheet.appendRow([
      IntCellValue(p.id),
      TextCellValue(p.last),
      TextCellValue(p.first),
      TextCellValue(frDate(p.dob)),
      IntCellValue(p.dob.year),
      TextCellValue(cat?.name ?? 'Non assigné'),
      TextCellValue(status),
      for (final e in exercises) ...[
        _bestCell(bestAttemptFor(e, p.results[e.key] ?? [])),
        r?.scores[e.key] == null ? TextCellValue('-') : IntCellValue(r!.scores[e.key]!.points),
      ],
      r == null ? TextCellValue('-') : IntCellValue(r.total),
      IntCellValue(maxTotal),
      r == null ? TextCellValue('-') : TextCellValue('${(r.total * 100 / maxTotal).round()} %'),
      (r != null && r.complete) ? IntCellValue(r.stars) : TextCellValue('-'),
      IntCellValue(p.history.length),
    ]);
  }

  final historySheet = excel['Historique'];
  _appendHeader(historySheet, [
    'Date du test',
    'Lieu',
    'ID Joueur',
    'Nom',
    'Prénom',
    'Date de naissance',
    'Catégorie',
    for (final e in exercises) ...[
      '${e.name} (résultat)',
      '${e.name} (pts)',
    ],
    'Total',
    'Max',
    'Pourcentage',
    'Étoiles',
  ]);

  for (final item in s.allHistoryEntries()) {
    final p = item.player;
    final h = item.entry;
    historySheet.appendRow([
      TextCellValue(frDate(h.date)),
      TextCellValue(h.venue),
      IntCellValue(p.id),
      TextCellValue(p.last),
      TextCellValue(p.first),
      TextCellValue(frDate(p.dob)),
      TextCellValue(h.categoryName ?? 'Non assigné'),
      for (final e in exercises) ...[
        _bestCell(h.scores[e.key]?.best ?? bestAttemptFor(e, h.results[e.key] ?? [])),
        h.scores[e.key] == null ? TextCellValue('-') : IntCellValue(h.scores[e.key]!.points),
      ],
      h.assigned ? IntCellValue(h.total) : TextCellValue('-'),
      IntCellValue(h.maxScore),
      h.assigned && h.maxScore > 0
          ? TextCellValue('${(h.total * 100 / h.maxScore).round()} %')
          : TextCellValue('-'),
      (h.assigned && h.complete && h.stars != null) ? IntCellValue(h.stars!) : TextCellValue('-'),
    ]);
  }

  final categoriesSheet = excel['Catégories'];
  _appendHeader(categoriesSheet, [
    'Catégorie',
    'Année de naissance',
    for (var i = 0; i < starCount; i++) '${starCount - i}★ min',
    for (final e in exercises)
      for (final pt in points) '${e.name} ($pt pts)',
  ]);

  for (final c in s.categories) {
    categoriesSheet.appendRow([
      TextCellValue(c.name),
      IntCellValue(c.birthYear),
      for (final min in c.starMinimums) IntCellValue(min),
      for (final e in exercises)
        for (final threshold in c.bands[e.key]!) DoubleCellValue(threshold),
    ]);
  }

  final bytes = excel.encode();
  if (bytes == null) {
    throw StateError('Unable to encode Excel file');
  }
  return Uint8List.fromList(bytes);
}

CellValue _bestCell(double? value) => value == null ? TextCellValue('-') : DoubleCellValue(value);
