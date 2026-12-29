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

class Player {
  Player(this.id, this.last, this.first, this.dob, [Map<String, List<String>>? results])
      : results = results ?? {};
  final int id;
  final String last, first;
  final DateTime dob;
  final Map<String, List<String>> results;

  Map<String, dynamic> toJson() =>
      {'id': id, 'last': last, 'first': first, 'dob': dob.toIso8601String(), 'r': results};

  factory Player.fromJson(Map<String, dynamic> j) => Player(
        j['id'] as int,
        j['last'] as String,
        j['first'] as String,
        DateTime.parse(j['dob'] as String),
        (j['r'] as Map<String, dynamic>).map((k, v) => MapEntry(k, List<String>.from(v as List))),
      );
}

class Score {
  const Score(this.best, this.points);
  final double best;
  final int points;
}

Score? scoreFor(Exercise e, List<String> raw, List<double> bands) {
  final values = raw.map((s) => double.tryParse(s.trim().replaceAll(',', '.'))).toList();
  double best;
  if (e.isSum) {
    if (values.length < 2 || values[0] == null || values[1] == null) return null;
    best = values[0]! + values[1]!;
  } else {
    final valid = values.whereType<double>().where((v) => e.lowerIsBetter ? v > 0 : v >= 0).toList();
    if (valid.isEmpty) return null;
    best = valid.reduce((a, b) => (e.lowerIsBetter ? a < b : a > b) ? a : b);
  }
  final i = bands.indexWhere((limit) => e.lowerIsBetter ? best <= limit : best >= limit);
  return Score(best, i < 0 ? 0 : points[i]);
}

class Result {
  Result(Player p, Map<String, List<double>> bands)
      : scores = {
          for (final e in exercises) e.key: scoreFor(e, p.results[e.key] ?? [], bands[e.key]!),
        };
  final Map<String, Score?> scores;
  int get done => scores.values.where((s) => s != null).length;
  bool get complete => done == exercises.length;
  int get total => scores.values.fold(0, (sum, s) => sum + (s?.points ?? 0));
  int get stars => 5 - starMinimums.indexWhere((min) => total >= min);
}

String observation(int p) =>
    switch (p) { 10 => 'Excellent', 9 => 'Très bien', 6 => 'Bien', 3 => 'Moyen', _ => 'À travailler' };

String frDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

class Store extends ChangeNotifier {
  String venue = 'Cheraga';
  DateTime testDate = DateTime(2019, 8, 3);
  Map<String, List<double>> bands = defaultBands();
  List<Player> players = [
    Player(1, 'CHERRAD', 'Abdallah', DateTime(2010, 9, 24), {
      'rwb': ['5.53'], 'dri': ['18.71'], 'tur': ['27.75'],
      'sho': ['8', '4'], 'spd': ['13.65'], 'hea': ['2'],
    }),
  ];

  String category(Player p) => 'U${testDate.year - p.dob.year + 1}';
  Result result(Player p) => Result(p, bands);

  String export() => jsonEncode({
        'venue': venue,
        'date': testDate.toIso8601String(),
        'bands': bands,
        'players': players.map((p) => p.toJson()).toList(),
      });

  /// Throws if the text is not a valid backup. Nothing changes in that case.
  void restore(String text) {
    final j = jsonDecode(text) as Map<String, dynamic>;
    final newBands = (j['bands'] as Map<String, dynamic>).map((k, v) =>
        MapEntry(k, (v as List).map((n) => (n as num).toDouble()).toList()));
    if (exercises.any((e) => newBands[e.key]?.length != points.length)) {
      throw const FormatException('bands');
    }
    final newPlayers =
        (j['players'] as List).map((p) => Player.fromJson(p as Map<String, dynamic>)).toList();
    final newDate = DateTime.parse(j['date'] as String);
    venue = j['venue'] as String;
    testDate = newDate;
    bands = newBands;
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
