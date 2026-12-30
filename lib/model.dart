import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Exercise {
  const Exercise(this.key, this.name, this.arabic, {this.lowerIsBetter = false, this.isSum = false});
  final String key, name, arabic;
  final bool lowerIsBetter, isSum;
}

const exercises = [
  Exercise('rwb', 'Course avec ballon', 'الجري بالكرة', lowerIsBetter: true),
  Exercise('dri', 'Dribble', 'المراوغة', lowerIsBetter: true),
  Exercise('tur', 'Turning', 'الاتجاه المعاكس', lowerIsBetter: true),
  Exercise('sho', 'Tirs (gauche, droite)', 'القذف', isSum: true),
  Exercise('spd', 'Vitesse', 'السرعة', lowerIsBetter: true),
  Exercise('hea', 'Jeu de tête', 'اللعب بالرأس'),
];

// Provisional point tiers shared across all categories.
// Replace bands and star thresholds per category with the client's real tables.
const points = [10, 9, 6, 3];
const starCount = 5;
const defaultStarMinimums = [31, 25, 19, 13, 0];
int get maxTotal => exercises.length * points.first;

Map<String, List<double>> defaultU15Bands() => {
      'rwb': [4.5, 5, 5.4, 6],
      'dri': [18, 19, 20, 22],
      'tur': [26, 28, 30, 33],
      'sho': [18, 15, 12, 8],
      'spd': [12, 12.5, 13, 14],
      'hea': [4, 3, 2, 1],
    };

Map<String, List<double>> defaultU18Bands() => {
      'rwb': [4.2, 4.7, 5.1, 5.6],
      'dri': [16.5, 17.5, 18.5, 20],
      'tur': [24, 26, 28, 30],
      'sho': [20, 17, 14, 10],
      'spd': [11.2, 11.8, 12.4, 13.2],
      'hea': [5, 4, 3, 2],
    };

Map<String, List<double>> _cloneBands(Map<String, List<double>> src) =>
    src.map((k, v) => MapEntry(k, List<double>.from(v)));

Map<String, List<double>> _parseBands(Map<String, dynamic> raw) {
  final parsed = raw.map(
    (k, v) => MapEntry(k, (v as List).map((n) => (n as num).toDouble()).toList()),
  );
  if (exercises.any((e) => parsed[e.key]?.length != points.length)) {
    throw const FormatException('bands');
  }
  return parsed;
}

class Category {
  Category({
    required this.id,
    required this.name,
    required this.birthYear,
    required this.bands,
    required this.starMinimums,
  });

  final String id;
  String name;
  int birthYear;
  Map<String, List<double>> bands;
  List<int> starMinimums; // Descending: [5★, 4★, 3★, 2★, 1★]

  Category copyWith({
    String? id,
    String? name,
    int? birthYear,
    Map<String, List<double>>? bands,
    List<int>? starMinimums,
  }) =>
      Category(
        id: id ?? this.id,
        name: name ?? this.name,
        birthYear: birthYear ?? this.birthYear,
        bands: _cloneBands(bands ?? this.bands),
        starMinimums: List<int>.from(starMinimums ?? this.starMinimums),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'birthYear': birthYear,
        'bands': bands,
        'starMinimums': starMinimums,
      };

  factory Category.fromJson(Map<String, dynamic> j) {
    final id = (j['id'] as String).trim();
    final name = (j['name'] as String).trim();
    final birthYear = j['birthYear'] as int;
    final mins = (j['starMinimums'] as List).map((n) => (n as num).toInt()).toList();
    if (id.isEmpty || name.isEmpty || birthYear < 1900 || birthYear > 2100) {
      throw const FormatException('category');
    }
    if (mins.length != starCount) {
      throw const FormatException('starMinimums');
    }
    return Category(
      id: id,
      name: name,
      birthYear: birthYear,
      bands: _parseBands(j['bands'] as Map<String, dynamic>),
      starMinimums: mins,
    );
  }
}

List<Category> defaultCategories() => [
      Category(
        id: 'u15',
        name: 'U15',
        birthYear: 2005,
        bands: defaultU15Bands(),
        starMinimums: List<int>.from(defaultStarMinimums),
      ),
      Category(
        id: 'u18',
        name: 'U18',
        birthYear: 2002,
        bands: defaultU18Bands(),
        starMinimums: [42, 34, 26, 18, 0],
      ),
    ];

class TestEntry {
  TestEntry({
    required this.id,
    required this.date,
    required this.venue,
    required Map<String, List<String>> results,
    required this.categoryName,
    required this.scores,
    required this.total,
    required this.maxScore,
    required this.stars,
  }) : results = results.map((k, v) => MapEntry(k, List<String>.from(v)));

  final int id;
  final DateTime date;
  final String venue;
  final Map<String, List<String>> results;
  final String? categoryName;
  final Map<String, Score?> scores;
  final int total;
  final int maxScore;
  final int? stars; // null when player was unassigned at archive time

  bool get assigned => categoryName != null;
  int get done => exercises.where((e) => bestAttemptFor(e, results[e.key] ?? []) != null).length;
  bool get complete => done == exercises.length;

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'venue': venue,
        'r': results,
        'cat': categoryName,
        'scores': scores.map((k, v) => MapEntry(k, v == null ? null : {'b': v.best, 'p': v.points})),
        'total': total,
        'max': maxScore,
        'stars': stars,
      };

  factory TestEntry.fromJson(Map<String, dynamic> j) {
    final rawResults = (j['r'] as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, List<String>.from(v as List)));
    final rawScores = (j['scores'] as Map<String, dynamic>?)?.map(
          (k, v) => MapEntry(
            k,
            v == null
                ? null
                : Score(((v as Map<String, dynamic>)['b'] as num).toDouble(), v['p'] as int),
          ),
        ) ??
        <String, Score?>{};
    return TestEntry(
      id: j['id'] as int,
      date: DateTime.parse(j['date'] as String),
      venue: j['venue'] as String,
      results: rawResults,
      categoryName: j['cat'] as String?,
      scores: rawScores,
      total: (j['total'] as num?)?.toInt() ?? 0,
      maxScore: (j['max'] as num?)?.toInt() ?? maxTotal,
      stars: (j['stars'] as num?)?.toInt(),
    );
  }
}

class Player {
  Player(
    this.id,
    this.last,
    this.first,
    this.dob, [
    Map<String, List<String>>? results,
    List<TestEntry>? history,
  ])  : results = results ?? {},
        history = history ?? [];
  final int id;
  String last, first;
  DateTime dob;
  final Map<String, List<String>> results;
  final List<TestEntry> history;

  Map<String, dynamic> toJson() => {
        'id': id,
        'last': last,
        'first': first,
        'dob': dob.toIso8601String(),
        'r': results,
        'h': history.map((e) => e.toJson()).toList(),
      };

  factory Player.fromJson(Map<String, dynamic> j) => Player(
        j['id'] as int,
        j['last'] as String,
        j['first'] as String,
        DateTime.parse(j['dob'] as String),
        (j['r'] as Map<String, dynamic>).map((k, v) => MapEntry(k, List<String>.from(v as List))),
        (j['h'] as List?)
                ?.map((e) => TestEntry.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
      );
}

class Score {
  const Score(this.best, this.points);
  final double best;
  final int points;
}

double? bestAttemptFor(Exercise e, List<String> raw) {
  final values = raw.map((s) => double.tryParse(s.trim().replaceAll(',', '.'))).toList();
  if (e.isSum) {
    if (values.length < 2 || values[0] == null || values[1] == null) return null;
    return values[0]! + values[1]!;
  }
  final valid = values.whereType<double>().where((v) => e.lowerIsBetter ? v > 0 : v >= 0).toList();
  if (valid.isEmpty) return null;
  return valid.reduce((a, b) => (e.lowerIsBetter ? a < b : a > b) ? a : b);
}

Score? scoreFor(Exercise e, List<String> raw, List<double> bands) {
  final best = bestAttemptFor(e, raw);
  if (best == null) return null;
  final i = bands.indexWhere((limit) => e.lowerIsBetter ? best <= limit : best >= limit);
  return Score(best, i < 0 ? 0 : points[i]);
}

int starsFor(int total, List<int> starMinimums) {
  final i = starMinimums.indexWhere((min) => total >= min);
  return i < 0 ? 0 : starCount - i;
}

class Result {
  Result(Player p, this.category)
      : scores = {
          for (final e in exercises)
            e.key: scoreFor(e, p.results[e.key] ?? [], category.bands[e.key]!),
        };
  final Category category;
  final Map<String, Score?> scores;
  int get done => scores.values.where((s) => s != null).length;
  bool get complete => done == exercises.length;
  int get total => scores.values.fold(0, (sum, s) => sum + (s?.points ?? 0));
  int get stars => starsFor(total, category.starMinimums);
}

String observation(int p) =>
    switch (p) { 10 => 'Excellent', 9 => 'Très bien', 6 => 'Bien', 3 => 'Moyen', _ => 'À travailler' };

String frDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

class Store extends ChangeNotifier {
  String venue = 'Cheraga';
  DateTime testDate = DateTime(2019, 8, 3);
  List<Category> categories = defaultCategories();
  List<Player> players = [
    Player(
      1,
      'CHERRAD',
      'Abdallah',
      DateTime(2005, 9, 24),
      {
        'rwb': ['5.53'], 'dri': ['18.71'], 'tur': ['27.75'],
        'sho': ['8', '4'], 'spd': ['13.65'], 'hea': ['2'],
      },
      [
        TestEntry(
          id: 1001,
          date: DateTime(2019, 5, 10),
          venue: 'Cheraga',
          results: {
            'rwb': ['5.90'], 'dri': ['19.80'], 'tur': ['29.50'],
            'sho': ['6', '4'], 'spd': ['14.10'], 'hea': ['1'],
          },
          categoryName: 'U15',
          scores: const {
            'rwb': Score(5.90, 3),
            'dri': Score(19.80, 6),
            'tur': Score(29.50, 6),
            'sho': Score(10, 3),
            'spd': Score(14.10, 0),
            'hea': Score(1, 3),
          },
          total: 21,
          maxScore: 60,
          stars: 3,
        ),
      ],
    ),
    Player(2, 'BENALI', 'Yacine', DateTime(2002, 4, 15), {
      'rwb': ['5.05'], 'dri': ['17.40'], 'tur': ['25.90'],
      'sho': ['9', '6'], 'spd': ['12.30'], 'hea': ['3'],
    }),
  ];

  /// Returns the unique category matching [year], or null if none exists.
  Category? categoryForYear(int year) {
    for (final c in categories) {
      if (c.birthYear == year) return c;
    }
    return null;
  }

  /// Auto-assigns a player strictly by their birth year. Never falls back to another category.
  Category? categoryFor(Player p) => categoryForYear(p.dob.year);

  /// Returns null when the player's birth year has no matching category.
  Result? resultFor(Player p) {
    final c = categoryFor(p);
    return c == null ? null : Result(p, c);
  }

  List<Player> playersInCategory(Category c) =>
      players.where((p) => categoryFor(p)?.id == c.id).toList();

  List<Player> unassignedPlayers() => players.where((p) => categoryFor(p) == null).toList();

  int completedCount(Player p) =>
      exercises.where((e) => bestAttemptFor(e, p.results[e.key] ?? []) != null).length;

  /// Filters players by text query (last name, first name, birth date/year, or category name).
  bool matchesQuery(Player p, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final cat = categoryFor(p);
    final haystack = [
      p.last,
      p.first,
      '${p.last} ${p.first}',
      '${p.first} ${p.last}',
      frDate(p.dob),
      '${p.dob.year}',
      cat?.name ?? 'non assigné',
    ].join(' ').toLowerCase();
    return haystack.contains(q);
  }

  /// Archives a snapshot of the player's current test results into their history.
  TestEntry archivePlayerTest(Player p, {bool resetCurrent = false}) {
    final cat = categoryFor(p);
    final r = resultFor(p);
    final entry = TestEntry(
      id: DateTime.now().microsecondsSinceEpoch,
      date: testDate,
      venue: venue,
      results: p.results,
      categoryName: cat?.name,
      scores: r == null ? {} : Map<String, Score?>.from(r.scores),
      total: r?.total ?? 0,
      maxScore: maxTotal,
      stars: r == null ? null : (r.complete ? r.stars : 0),
    );
    p.history.insert(0, entry);
    if (resetCurrent) {
      p.results.clear();
    }
    changed();
    return entry;
  }

  void updatePlayer(
    Player p, {
    required String last,
    required String first,
    required DateTime dob,
  }) {
    p.last = last.trim().toUpperCase();
    p.first = first.trim();
    p.dob = dob;
    changed();
  }

  void deletePlayer(int id) {
    players.removeWhere((p) => p.id == id);
    changed();
  }

  void deleteHistoryEntry(Player p, int entryId) {
    p.history.removeWhere((e) => e.id == entryId);
    changed();
  }

  List<({Player player, TestEntry entry})> allHistoryEntries() {
    final items = <({Player player, TestEntry entry})>[
      for (final p in players)
        for (final e in p.history) (player: p, entry: e),
    ];
    items.sort((a, b) {
      final byDate = b.entry.date.compareTo(a.entry.date);
      return byDate != 0 ? byDate : b.entry.id.compareTo(a.entry.id);
    });
    return items;
  }

  /// Validates and adds or updates a category. Returns an error message on failure, else null.
  String? saveCategory(Category draft) {
    final name = draft.name.trim();
    if (name.isEmpty) return 'Entrez un nom de catégorie.';
    if (draft.birthYear < 1900 || draft.birthYear > 2100) {
      return 'Année de naissance non valide.';
    }
    final conflict = categoryForYear(draft.birthYear);
    if (conflict != null && conflict.id != draft.id) {
      return 'L\'année ${draft.birthYear} est déjà liée à ${conflict.name}.';
    }
    if (draft.starMinimums.length != starCount) {
      return 'Entrez les 5 seuils d\'étoiles.';
    }
    for (var i = 0; i < starCount - 1; i++) {
      if (draft.starMinimums[i] < draft.starMinimums[i + 1]) {
        return 'Les seuils d\'étoiles doivent être décroissants (5★ → 1★).';
      }
    }
    final saved = draft.copyWith(name: name);
    final idx = categories.indexWhere((c) => c.id == saved.id);
    if (idx >= 0) {
      categories[idx] = saved;
    } else {
      categories.add(saved);
    }
    changed();
    return null;
  }

  /// Removes a category; players born in its year become unassigned automatically.
  void deleteCategory(String id) {
    categories.removeWhere((c) => c.id == id);
    changed();
  }

  String export() => jsonEncode({
        'version': 2,
        'venue': venue,
        'date': testDate.toIso8601String(),
        'categories': categories.map((c) => c.toJson()).toList(),
        'players': players.map((p) => p.toJson()).toList(),
      });

  /// Throws if the text is not a valid backup. Nothing changes in that case.
  void restore(String text) {
    final j = jsonDecode(text) as Map<String, dynamic>;
    final List<Category> newCategories;
    if (j.containsKey('categories')) {
      newCategories = (j['categories'] as List)
          .map((c) => Category.fromJson(c as Map<String, dynamic>))
          .toList();
      final seenYears = <int>{};
      final seenIds = <String>{};
      for (final c in newCategories) {
        if (!seenIds.add(c.id)) throw const FormatException('duplicate category id');
        if (!seenYears.add(c.birthYear)) throw const FormatException('duplicate birth year');
      }
    } else if (j.containsKey('bands')) {
      // Legacy v1 backup: keep old bands inside U15 (2005) and leave any other year unassigned.
      final legacyBands = _parseBands(j['bands'] as Map<String, dynamic>);
      newCategories = [
        Category(
          id: 'u15',
          name: 'U15',
          birthYear: 2005,
          bands: legacyBands,
          starMinimums: List<int>.from(defaultStarMinimums),
        ),
      ];
    } else {
      throw const FormatException('categories');
    }
    final newPlayers =
        (j['players'] as List).map((p) => Player.fromJson(p as Map<String, dynamic>)).toList();
    final newDate = DateTime.parse(j['date'] as String);
    venue = j['venue'] as String;
    testDate = newDate;
    categories = newCategories;
    players = newPlayers;
    changed();
  }

  Future<void> load() async {
    final saved = (await SharedPreferences.getInstance()).getString('data');
    if (saved != null) restore(saved);
  }

  void changed() {
    notifyListeners();
    SharedPreferences.getInstance().then((p) => p.setString('data', export()));
  }
}

final store = Store();
