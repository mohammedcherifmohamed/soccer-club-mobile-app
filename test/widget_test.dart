import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:soccer_star/model.dart';

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });

  test('Cherrad (2005) auto-assigns to U15 and gets 36 points and 5 stars', () {
    final s = Store();
    final cherrad = s.players.first;
    final cat = s.categoryFor(cherrad);
    final r = s.resultFor(cherrad);
    expect(cat?.name, 'U15');
    expect(r?.total, 36);
    expect(r?.stars, 5);
  });

  test('Benali (2002) auto-assigns to U18 and gets 42 points and 5 stars', () {
    final s = Store();
    final benali = s.players[1];
    final cat = s.categoryFor(benali);
    final r = s.resultFor(benali);
    expect(cat?.name, 'U18');
    expect(r?.total, 42);
    expect(r?.stars, 5);
  });

  test('Same raw scores produce different points and stars across categories', () {
    final s = Store();
    final cherrad = s.players.first;
    final u15 = s.categories.firstWhere((c) => c.id == 'u15');
    final u18 = s.categories.firstWhere((c) => c.id == 'u18');
    final r15 = Result(cherrad, u15);
    final r18 = Result(cherrad, u18);
    expect(r15.total, 36);
    expect(r15.stars, 5);
    expect(r18.total, 18);
    expect(r18.stars, 2);
    // Same total score (36) yields 5 stars in U15 vs 4 stars in U18.
    expect(starsFor(36, u15.starMinimums), 5);
    expect(starsFor(36, u18.starMinimums), 4);
    // Below lowest star threshold returns 0 instead of 6.
    expect(starsFor(0, [30, 25, 20, 15, 10]), 0);
  });

  test('Unmatched DOB stays unassigned and never appears in any category', () {
    final s = Store();
    final unknown = Player(3, 'DOE', 'Ali', DateTime(2010, 5, 1), {
      'rwb': ['5.0'],
      'sho': ['7', '5'],
    });
    s.players.add(unknown);

    expect(s.categoryFor(unknown), isNull);
    expect(s.resultFor(unknown), isNull);
    expect(s.completedCount(unknown), 2);
    expect(s.unassignedPlayers().map((p) => p.id), [3]);
    for (final c in s.categories) {
      expect(s.playersInCategory(c).any((p) => p.id == 3), isFalse);
    }

    // Creating a category for 2010 immediately assigns the player.
    final err = s.saveCategory(Category(
      id: 'u10',
      name: 'U10',
      birthYear: 2010,
      bands: defaultU15Bands(),
      starMinimums: List<int>.from(defaultStarMinimums),
    ));
    expect(err, isNull);
    expect(s.categoryFor(unknown)?.name, 'U10');
    expect(s.resultFor(unknown), isNotNull);
    expect(s.unassignedPlayers(), isEmpty);
  });

  test('Duplicate birthYear and non-descending stars are rejected', () {
    final s = Store();
    final dupErr = s.saveCategory(Category(
      id: 'dup',
      name: 'U15 bis',
      birthYear: 2005,
      bands: defaultU15Bands(),
      starMinimums: [30, 25, 20, 15, 0],
    ));
    expect(dupErr, isNotNull);

    final starErr = s.saveCategory(Category(
      id: 'bad_stars',
      name: 'U14',
      birthYear: 2006,
      bands: defaultU15Bands(),
      starMinimums: [20, 30, 15, 10, 0],
    ));
    expect(starErr, isNotNull);
  });

  test('Deleting a category leaves its players unassigned', () {
    final s = Store();
    s.deleteCategory('u18');
    final benali = s.players.firstWhere((p) => p.id == 2);
    expect(s.categoryFor(benali), isNull);
    expect(s.resultFor(benali), isNull);
    expect(s.unassignedPlayers().map((p) => p.id), [2]);
  });

  test('Backup export/restore round-trip and legacy v1 migration', () {
    final s = Store();
    s.saveCategory(Category(
      id: 'u13',
      name: 'U13',
      birthYear: 2007,
      bands: defaultU15Bands(),
      starMinimums: [28, 22, 16, 10, 0],
    ));
    final exported = s.export();

    final s2 = Store();
    s2.restore(exported);
    expect(s2.categories.length, 3);
    expect(s2.categoryForYear(2007)?.name, 'U13');
    expect(s2.categoryForYear(2007)?.starMinimums.first, 28);

    // Legacy v1 JSON backup: keeps old bands in U15 (2005), unmatched year stays unassigned.
    final legacy = jsonEncode({
      'venue': 'Alger',
      'date': DateTime(2019, 8, 3).toIso8601String(),
      'bands': defaultU15Bands(),
      'players': [
        Player(99, 'OLD', 'Player', DateTime(2010, 1, 1)).toJson(),
      ],
    });
    final s3 = Store();
    s3.restore(legacy);
    expect(s3.venue, 'Alger');
    expect(s3.categories.length, 1);
    expect(s3.categories.first.birthYear, 2005);
    expect(s3.categoryFor(s3.players.first), isNull);
  });
}
