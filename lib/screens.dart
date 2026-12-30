import 'dart:convert';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'certificate.dart';
import 'excel_export.dart';
import 'model.dart';

const ink = Color(0xFF12286B);
const flag = Color(0xFFC8101B);
const warnBg = Color(0xFFFFF4E5);
const warnInk = Color(0xFF8A4B00);

void open(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));

Future<DateTime?> pickDate(BuildContext context, DateTime initial) => showDatePicker(
    context: context, initialDate: initial, firstDate: DateTime(1990), lastDate: DateTime(2100));

class _UnassignedWarning extends StatelessWidget {
  const _UnassignedWarning(this.birthYear);
  final int birthYear;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: warnBg,
          border: Border.all(color: Colors.orange.shade700),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.warning_amber_rounded, color: warnInk),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Aucune catégorie ne correspond à l\'année $birthYear. '
              'Le joueur reste non assigné et aucun score n\'est calculé tant qu\'une catégorie '
              'pour $birthYear n\'est pas créée.',
              style: const TextStyle(color: warnInk),
            ),
          ),
        ]),
      );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeState();
}

class _HomeState extends State<HomeScreen> {
  int tab = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Soccer Star Master Class')),
        body: ListenableBuilder(
          listenable: store,
          // Not const: a const tab would not redraw when the data changes.
          // ignore: prefer_const_constructors
          builder: (context, _) => [PlayersTab(), HistoryTab(), CategoriesTab(), BackupTab()][tab],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.groups), label: 'Joueurs'),
            NavigationDestination(icon: Icon(Icons.history), label: 'Historique'),
            NavigationDestination(icon: Icon(Icons.category), label: 'Catégories'),
            NavigationDestination(icon: Icon(Icons.save), label: 'Sauvegarde'),
          ],
        ),
      );
}

class PlayersTab extends StatefulWidget {
  const PlayersTab({super.key});
  @override
  State<PlayersTab> createState() => _PlayersTabState();
}

class _PlayersTabState extends State<PlayersTab> {
  static const _unassignedFilter = '__unassigned__';
  String? filter; // null = all, _unassignedFilter = unassigned, otherwise category.id
  final searchCtrl = TextEditingController();

  @override
  void dispose() {
    searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeFilter = (filter == null ||
            filter == _unassignedFilter ||
            store.categories.any((c) => c.id == filter))
        ? filter
        : null;
    final unassigned = store.unassignedPlayers();
    final query = searchCtrl.text;
    final visiblePlayers = store.players.where((p) {
      if (!store.matchesQuery(p, query)) return false;
      if (activeFilter == null) return true;
      final cat = store.categoryFor(p);
      if (activeFilter == _unassignedFilter) return cat == null;
      return cat?.id == activeFilter;
    }).toList();

    return ListView(padding: const EdgeInsets.all(16), children: [
      TextFormField(
        initialValue: store.venue,
        decoration: const InputDecoration(labelText: 'Lieu'),
        onChanged: (v) {
          store.venue = v;
          store.changed();
        },
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('Date du test : ${frDate(store.testDate)}'),
        trailing: const Icon(Icons.calendar_today),
        onTap: () async {
          final d = await pickDate(context, store.testDate);
          if (d == null) return;
          store.testDate = d;
          store.changed();
        },
      ),
      const Divider(color: ink, thickness: 2),
      TextField(
        controller: searchCtrl,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: 'Rechercher un joueur (nom, prénom, année, catégorie)...',
          border: const OutlineInputBorder(),
          isDense: true,
          suffixIcon: query.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Effacer',
                  icon: const Icon(Icons.clear),
                  onPressed: () => setState(() => searchCtrl.clear()),
                ),
        ),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 10),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text('Toutes (${store.players.length})'),
              selected: activeFilter == null,
              onSelected: (_) => setState(() => filter = null),
            ),
          ),
          for (final c in store.categories)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text('${c.name} (${store.playersInCategory(c).length})'),
                selected: activeFilter == c.id,
                onSelected: (_) => setState(() => filter = c.id),
              ),
            ),
          if (unassigned.isNotEmpty)
            ChoiceChip(
              avatar: const Icon(Icons.warning_amber_rounded, size: 16, color: warnInk),
              label: Text('Non assignés (${unassigned.length})'),
              selected: activeFilter == _unassignedFilter,
              onSelected: (_) => setState(() => filter = _unassignedFilter),
            ),
        ]),
      ),
      const SizedBox(height: 8),
      if (visiblePlayers.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(
            query.trim().isEmpty
                ? 'Aucun joueur dans cette vue.'
                : 'Aucun joueur trouvé pour "${query.trim()}".',
            textAlign: TextAlign.center,
          ),
        ),
      for (final p in visiblePlayers) _playerTile(context, p),
      const SizedBox(height: 16),
      FilledButton(
          onPressed: () => open(context, const AddPlayerScreen()),
          child: const Text('Nouveau joueur')),
    ]);
  }

  Widget _playerTile(BuildContext context, Player p) {
    final cat = store.categoryFor(p);
    final r = store.resultFor(p);
    final done = r?.done ?? store.completedCount(p);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: cat != null
          ? CircleAvatar(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Text(cat.name),
                ),
              ),
            )
          : const CircleAvatar(
              backgroundColor: warnBg,
              child: Icon(Icons.warning_amber_rounded, color: warnInk),
            ),
      title: Text('${p.last} ${p.first}'),
      subtitle: Text(cat != null ? frDate(p.dob) : '${frDate(p.dob)} · Non assigné'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            (r != null && r.complete) ? '${r.total}/$maxTotal' : '$done/${exercises.length} tests',
          ),
          IconButton(
            tooltip: 'Modifier',
            icon: const Icon(Icons.edit, size: 20),
            onPressed: () => open(context, AddPlayerScreen(player: p)),
          ),
        ],
      ),
      onTap: () => open(context, TestScreen(p)),
    );
  }
}

class AddPlayerScreen extends StatefulWidget {
  const AddPlayerScreen({super.key, this.player});
  final Player? player;
  @override
  State<AddPlayerScreen> createState() => _AddState();
}

class _AddState extends State<AddPlayerScreen> {
  late final TextEditingController last;
  late final TextEditingController first;
  DateTime? dob;

  bool get isEdit => widget.player != null;

  @override
  void initState() {
    super.initState();
    last = TextEditingController(text: widget.player?.last ?? '');
    first = TextEditingController(text: widget.player?.first ?? '');
    dob = widget.player?.dob;
  }

  @override
  void dispose() {
    last.dispose();
    first.dispose();
    super.dispose();
  }

  void save() {
    if (last.text.trim().isEmpty || first.text.trim().isEmpty || dob == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Remplissez les trois champs.')));
      return;
    }
    final existing = widget.player;
    if (existing != null) {
      store.updatePlayer(existing, last: last.text, first: first.text, dob: dob!);
      Navigator.pop(context);
      return;
    }
    final p = Player(DateTime.now().millisecondsSinceEpoch, last.text.trim().toUpperCase(),
        first.text.trim(), dob!);
    store.players.add(p);
    store.changed();
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => TestScreen(p)));
  }

  Future<void> _confirmDelete() async {
    final existing = widget.player;
    if (existing == null) return;
    final histCount = existing.history.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Supprimer ${existing.last} ${existing.first} ?'),
        content: Text(
          histCount == 0
              ? 'Les résultats de ce joueur seront supprimés.'
              : 'Les résultats et $histCount test(s) archivé(s) de ce joueur seront supprimés.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: flag),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      store.deletePlayer(existing.id);
      Navigator.popUntil(context, (route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final matched = dob == null ? null : store.categoryForYear(dob!.year);
    final oldCat = widget.player == null ? null : store.categoryFor(widget.player!);
    final catChanged = isEdit && oldCat?.id != matched?.id && matched != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Modifier le joueur' : 'Nouveau joueur'),
        actions: [
          if (isEdit)
            IconButton(
              tooltip: 'Supprimer',
              icon: const Icon(Icons.delete),
              onPressed: _confirmDelete,
            ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: last, decoration: const InputDecoration(labelText: 'Nom')),
        TextField(controller: first, decoration: const InputDecoration(labelText: 'Prénom')),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(dob == null ? 'Date de naissance' : frDate(dob!)),
          trailing: const Icon(Icons.calendar_today),
          onTap: () async {
            final d = await pickDate(context, dob ?? DateTime(2005));
            if (d != null && mounted) setState(() => dob = d);
          },
        ),
        if (dob != null && matched != null)
          Container(
            margin: const EdgeInsets.symmetric(vertical: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              border: Border.all(color: Colors.green.shade700),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(children: [
              Icon(Icons.check_circle_outline, color: Colors.green.shade800),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  catChanged
                      ? 'Nouvelle catégorie : ${matched.name} (${matched.birthYear}). '
                          'Les scores actuels seront recalculés.'
                      : 'Catégorie attribuée automatiquement : ${matched.name} (${matched.birthYear})',
                  style: TextStyle(color: Colors.green.shade900),
                ),
              ),
            ]),
          ),
        if (dob != null && matched == null) _UnassignedWarning(dob!.year),
        const SizedBox(height: 8),
        FilledButton(onPressed: save, child: const Text('Enregistrer')),
        if (isEdit) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: flag),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Supprimer ce joueur'),
            onPressed: _confirmDelete,
          ),
        ],
      ]),
    );
  }
}

Future<void> _showArchiveDialog(BuildContext context, Player player) async {
  if (store.completedCount(player) == 0) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Saisissez au moins un résultat avant d\'archiver.')),
    );
    return;
  }
  final choice = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Archiver ce test ?'),
      content: Text(
        'Enregistre les résultats de ${player.last} ${player.first} '
        'du ${frDate(store.testDate)} (${store.venue}) dans son historique.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
        OutlinedButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Archiver et garder'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Archiver et vider'),
        ),
      ],
    ),
  );
  if (choice == null || !context.mounted) return;
  store.archivePlayerTest(player, resetCurrent: choice);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        choice
            ? 'Test archivé et champs réinitialisés.'
            : 'Test ajouté à l\'historique.',
      ),
    ),
  );
}

class TestScreen extends StatelessWidget {
  const TestScreen(this.player, {super.key});
  final Player player;

  void write(String key, int index, String value) {
    final list = player.results.putIfAbsent(key, () => []);
    while (list.length <= index) {
      list.add('');
    }
    list[index] = value;
    store.changed();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final cat = store.categoryFor(player);
          final r = store.resultFor(player);
          final done = r?.done ?? store.completedCount(player);
          return Scaffold(
            appBar: AppBar(
              title: Text('${player.last}, ${cat?.name ?? 'Non assigné'}'),
              actions: [
                IconButton(
                  tooltip: 'Modifier le joueur',
                  icon: const Icon(Icons.edit),
                  onPressed: () => open(context, AddPlayerScreen(player: player)),
                ),
                IconButton(
                  tooltip: 'Historique',
                  icon: const Icon(Icons.history),
                  onPressed: () => open(context, PlayerHistoryScreen(player)),
                ),
              ],
            ),
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (cat == null) _UnassignedWarning(player.dob.year),
                for (final e in exercises) ...[
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text(e.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text(e.arabic, textDirection: TextDirection.rtl),
                  ]),
                  Row(children: [
                    for (var i = 0; i < (e.isSum ? 2 : 3); i++)
                      Container(
                        width: 72,
                        margin: const EdgeInsets.only(right: 8, top: 6, bottom: 14),
                        child: TextFormField(
                          key: ValueKey('${player.id}_${e.key}_${i}_${player.history.length}'),
                          initialValue: i < (player.results[e.key]?.length ?? 0)
                              ? player.results[e.key]![i]
                              : '',
                          textAlign: TextAlign.center,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                              border: const OutlineInputBorder(),
                              hintText: e.isSum ? ['G', 'D'][i] : '${i + 1}'),
                          onChanged: (v) => write(e.key, i, v),
                        ),
                      ),
                    const Spacer(),
                    Text(
                      r == null
                          ? '—'
                          : (r.scores[e.key] == null ? '' : '${r.scores[e.key]!.points} pts'),
                      style: TextStyle(
                        color: r == null ? warnInk : flag,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ]),
                ],
                Text(
                  r == null
                      ? '$done/${exercises.length} tests saisis · Non assigné'
                      : '${r.done}/${exercises.length} tests · total ${r.total}/$maxTotal',
                ),
                const SizedBox(height: 8),
                FilledButton(
                    onPressed: () => open(context, ReportScreen(player)),
                    child: const Text('Voir le résultat')),
              ]),
            ),
          );
        },
      );
}

class ReportScreen extends StatelessWidget {
  const ReportScreen(this.player, {super.key});
  final Player player;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final cat = store.categoryFor(player);
          final r = store.resultFor(player);
          return Scaffold(
            appBar: AppBar(
              title: const Text('Bulletin du joueur'),
              actions: [
                IconButton(
                  tooltip: 'Modifier le joueur',
                  icon: const Icon(Icons.edit),
                  onPressed: () => open(context, AddPlayerScreen(player: player)),
                ),
              ],
            ),
            body: ListView(padding: const EdgeInsets.all(16), children: [
              Text('${player.last} ${player.first}', style: Theme.of(context).textTheme.titleLarge),
              Text('Né le ${frDate(player.dob)} · ${cat?.name ?? 'Non assigné'}'),
              if (cat == null) _UnassignedWarning(player.dob.year),
              const SizedBox(height: 16),
              Table(
                border: TableBorder.all(color: ink),
                columnWidths: const {0: FlexColumnWidth(2)},
                children: [
                  _row(['Module', 'Résultat', 'Points', 'Observation']),
                  for (final e in exercises)
                    _row([
                      e.name,
                      bestAttemptFor(e, player.results[e.key] ?? [])?.toString() ?? '-',
                      r?.scores[e.key]?.points.toString() ?? '-',
                      (r == null || r.scores[e.key] == null)
                          ? '-'
                          : observation(r.scores[e.key]!.points),
                    ]),
                ],
              ),
              const SizedBox(height: 12),
              if (r != null) ...[
                Text(
                  '${r.total}/$maxTotal (${(r.total * 100 / maxTotal).round()} %)  '
                  '${r.complete ? '★' * r.stars : ''}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                if (r.complete)
                  FilledButton(
                      onPressed: () => open(context, CertificateScreen(player)),
                      child: const Text('Certificat'))
                else
                  const Text('Complétez les six tests pour le certificat.',
                      style: TextStyle(color: flag)),
              ] else
                const Text(
                  'Créez une catégorie pour cette année de naissance afin de calculer '
                  'les points, les étoiles et le certificat.',
                  style: TextStyle(color: warnInk),
                ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.archive_outlined),
                label: const Text('Archiver ce test dans l\'historique'),
                onPressed: () => _showArchiveDialog(context, player),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.history),
                label: Text('Voir l\'historique (${player.history.length})'),
                onPressed: () => open(context, PlayerHistoryScreen(player)),
              ),
            ]),
          );
        },
      );

  TableRow _row(List<String> cells) => TableRow(children: [
        for (final c in cells)
          Padding(padding: const EdgeInsets.all(4), child: Text(c, style: const TextStyle(fontSize: 12))),
      ]);
}

class CertificateScreen extends StatelessWidget {
  const CertificateScreen(this.player, {super.key});
  final Player player;
  @override
  Widget build(BuildContext context) {
    final cat = store.categoryFor(player);
    final r = store.resultFor(player);
    if (cat == null || r == null || !r.complete) {
      return Scaffold(
        appBar: AppBar(title: const Text('Certificat')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Impossible de générer le certificat : catégorie non assignée ou tests incomplets.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Certificat')),
      body: PdfPreview(
        build: (_) => buildCertificate(player),
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        pdfFileName: 'certificat_${player.last}.pdf',
      ),
    );
  }
}

class CategoriesTab extends StatelessWidget {
  const CategoriesTab({super.key});

  Category _newTemplate({int? birthYear, Category? copyFrom}) {
    final id = 'cat_${DateTime.now().millisecondsSinceEpoch}';
    if (copyFrom != null) {
      return copyFrom.copyWith(id: id, name: '', birthYear: birthYear ?? copyFrom.birthYear + 1);
    }
    return Category(
      id: id,
      name: '',
      birthYear: birthYear ?? DateTime.now().year - 15,
      bands: defaultU15Bands(),
      starMinimums: List<int>.from(defaultStarMinimums),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unassigned = store.unassignedPlayers();
    final missingYears = unassigned.map((p) => p.dob.year).toSet().toList()..sort();

    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text(
        'Chaque catégorie est liée à une seule année de naissance. '
        'Les exercices et le calcul sont identiques ; seuls les seuils et les étoiles changent.',
      ),
      if (unassigned.isNotEmpty) ...[
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: warnBg,
            border: Border.all(color: Colors.orange.shade700),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              '${unassigned.length} joueur(s) non assigné(s)',
              style: const TextStyle(color: warnInk, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'Année(s) sans catégorie : ${missingYears.join(', ')}',
              style: const TextStyle(color: warnInk),
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              for (final y in missingYears)
                ActionChip(
                  avatar: const Icon(Icons.add, size: 16),
                  label: Text('Créer pour $y'),
                  onPressed: () => open(
                    context,
                    CategoryEditorScreen(
                      initial: _newTemplate(
                        birthYear: y,
                        copyFrom: store.categories.isEmpty ? null : store.categories.first,
                      ),
                      isNew: true,
                    ),
                  ),
                ),
            ]),
          ]),
        ),
      ],
      const SizedBox(height: 12),
      const Divider(color: ink, thickness: 2),
      for (final c in store.categories)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Text(c.name),
              ),
            ),
          ),
          title: Text(c.name),
          subtitle: Text(
            'Année : ${c.birthYear} · ${store.playersInCategory(c).length} joueur(s)',
          ),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              tooltip: 'Dupliquer',
              icon: const Icon(Icons.copy),
              onPressed: () => open(
                context,
                CategoryEditorScreen(
                  initial: _newTemplate(copyFrom: c),
                  isNew: true,
                ),
              ),
            ),
            const Icon(Icons.edit),
          ]),
          onTap: () => open(context, CategoryEditorScreen(initial: c.copyWith(), isNew: false)),
        ),
      const SizedBox(height: 16),
      FilledButton.icon(
        icon: const Icon(Icons.add),
        label: const Text('Nouvelle catégorie'),
        onPressed: () => open(
          context,
          CategoryEditorScreen(
            initial: _newTemplate(
              copyFrom: store.categories.isEmpty ? null : store.categories.first,
            ),
            isNew: true,
          ),
        ),
      ),
    ]);
  }
}

class CategoryEditorScreen extends StatefulWidget {
  const CategoryEditorScreen({super.key, required this.initial, required this.isNew});
  final Category initial;
  final bool isNew;

  @override
  State<CategoryEditorScreen> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends State<CategoryEditorScreen> {
  late final TextEditingController nameCtrl;
  late final TextEditingController yearCtrl;
  late final Map<String, List<TextEditingController>> bandCtrls;
  late final List<TextEditingController> starCtrls;

  @override
  void initState() {
    super.initState();
    nameCtrl = TextEditingController(text: widget.initial.name);
    yearCtrl = TextEditingController(text: '${widget.initial.birthYear}');
    bandCtrls = {
      for (final e in exercises)
        e.key: [
          for (var i = 0; i < points.length; i++)
            TextEditingController(text: '${widget.initial.bands[e.key]![i]}'),
        ],
    };
    starCtrls = [
      for (var i = 0; i < starCount; i++)
        TextEditingController(text: '${widget.initial.starMinimums[i]}'),
    ];
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    yearCtrl.dispose();
    for (final list in bandCtrls.values) {
      for (final c in list) {
        c.dispose();
      }
    }
    for (final c in starCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  void _save() {
    final year = int.tryParse(yearCtrl.text.trim());
    if (year == null) {
      _showError('Entrez une année de naissance valide (ex. 2005).');
      return;
    }
    final newBands = <String, List<double>>{};
    for (final e in exercises) {
      final list = <double>[];
      for (var i = 0; i < points.length; i++) {
        final v = double.tryParse(bandCtrls[e.key]![i].text.trim().replaceAll(',', '.'));
        if (v == null) {
          _showError('Valeur invalide pour "${e.name}" (${points[i]} pts).');
          return;
        }
        list.add(v);
      }
      newBands[e.key] = list;
    }
    final newStars = <int>[];
    for (var i = 0; i < starCount; i++) {
      final v = int.tryParse(starCtrls[i].text.trim());
      if (v == null || v < 0) {
        _showError('Seuil invalide pour ${starCount - i} étoile(s).');
        return;
      }
      newStars.add(v);
    }

    final draft = Category(
      id: widget.initial.id,
      name: nameCtrl.text.trim(),
      birthYear: year,
      bands: newBands,
      starMinimums: newStars,
    );
    final error = store.saveCategory(draft);
    if (error != null) {
      _showError(error);
      return;
    }
    Navigator.pop(context);
  }

  Future<void> _confirmDelete() async {
    final affected = store.playersInCategory(widget.initial).length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Supprimer ${widget.initial.name} ?'),
        content: Text(
          affected == 0
              ? 'Aucun joueur n\'est lié à cette catégorie.'
              : '$affected joueur(s) deviendront non assignés (ils ne seront déplacés '
                  'dans aucune autre catégorie).',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: flag),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      store.deleteCategory(widget.initial.id);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(widget.isNew ? 'Nouvelle catégorie' : 'Modifier ${widget.initial.name}'),
          actions: [
            if (!widget.isNew)
              IconButton(
                tooltip: 'Supprimer',
                icon: const Icon(Icons.delete),
                onPressed: _confirmDelete,
              ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Nom (ex. U15, U18)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: yearCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Année de naissance (ex. 2005)',
                helperText: 'Une seule année par catégorie.',
              ),
            ),
            const SizedBox(height: 20),
            const Text('Seuils par exercice', style: TextStyle(fontWeight: FontWeight.bold)),
            const Text('Temps : maximum. Buts et tirs : minimum.'),
            for (final e in exercises) ...[
              const SizedBox(height: 12),
              Text(e.name, style: const TextStyle(fontWeight: FontWeight.bold)),
              Row(children: [
                for (var i = 0; i < points.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: TextField(
                        controller: bandCtrls[e.key]![i],
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: '${points[i]} pts'),
                      ),
                    ),
                  ),
              ]),
            ],
            const SizedBox(height: 24),
            const Text('Total minimum pour chaque étoile',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Row(children: [
              for (var i = 0; i < starCount; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: TextField(
                      controller: starCtrls[i],
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: '${starCount - i}★'),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 24),
            FilledButton(onPressed: _save, child: const Text('Enregistrer')),
          ]),
        ),
      );
}

class HistoryTab extends StatefulWidget {
  const HistoryTab({super.key});
  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  final searchCtrl = TextEditingController();

  @override
  void dispose() {
    searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = searchCtrl.text.trim().toLowerCase();
    final entries = store.allHistoryEntries().where((item) {
      if (q.isEmpty) return true;
      final hay = [
        item.player.last,
        item.player.first,
        item.entry.categoryName ?? 'non assigné',
        item.entry.venue,
        frDate(item.entry.date),
      ].join(' ').toLowerCase();
      return hay.contains(q);
    }).toList();

    return ListView(padding: const EdgeInsets.all(16), children: [
      TextField(
        controller: searchCtrl,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: 'Rechercher dans l\'historique...',
          border: const OutlineInputBorder(),
          isDense: true,
          suffixIcon: q.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Effacer',
                  icon: const Icon(Icons.clear),
                  onPressed: () => setState(() => searchCtrl.clear()),
                ),
        ),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 12),
      if (entries.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: Text(
            q.isEmpty
                ? 'Aucun test archivé pour le moment.\n'
                    'Ouvrez le bulletin d\'un joueur puis appuyez sur "Archiver ce test".'
                : 'Aucun résultat trouvé pour "$q".',
            textAlign: TextAlign.center,
          ),
        ),
      for (final item in entries)
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: item.entry.assigned
                ? CircleAvatar(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Text(item.entry.categoryName!),
                      ),
                    ),
                  )
                : const CircleAvatar(
                    backgroundColor: warnBg,
                    child: Icon(Icons.warning_amber_rounded, color: warnInk),
                  ),
            title: Text('${item.player.last} ${item.player.first}'),
            subtitle: Text('${frDate(item.entry.date)} · ${item.entry.venue}'),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  item.entry.assigned
                      ? '${item.entry.total}/${item.entry.maxScore}'
                      : 'Non assigné',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: item.entry.assigned ? ink : warnInk,
                  ),
                ),
                if (item.entry.assigned && item.entry.complete && (item.entry.stars ?? 0) > 0)
                  Text('★' * item.entry.stars!, style: const TextStyle(color: flag, fontSize: 12)),
              ],
            ),
            onTap: () => open(context, PlayerHistoryScreen(item.player)),
          ),
        ),
    ]);
  }
}

class PlayerHistoryScreen extends StatelessWidget {
  const PlayerHistoryScreen(this.player, {super.key});
  final Player player;

  Future<void> _confirmDelete(BuildContext context, TestEntry entry) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer cette entrée ?'),
        content: Text(
          'Supprimer l\'évaluation du ${frDate(entry.date)} (${entry.venue}) '
          'de l\'historique de ${player.last} ${player.first} ?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: flag),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok == true) {
      store.deleteHistoryEntry(player, entry.id);
    }
  }

  TableRow _row(List<String> cells) => TableRow(children: [
        for (final c in cells)
          Padding(padding: const EdgeInsets.all(4), child: Text(c, style: const TextStyle(fontSize: 12))),
      ]);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final currentCat = store.categoryFor(player);
          final sorted = List<TestEntry>.from(player.history)
            ..sort((a, b) {
              final byDate = b.date.compareTo(a.date);
              return byDate != 0 ? byDate : b.id.compareTo(a.id);
            });

          return Scaffold(
            appBar: AppBar(title: Text('Historique · ${player.last}')),
            body: ListView(padding: const EdgeInsets.all(16), children: [
              Text('${player.last} ${player.first}', style: Theme.of(context).textTheme.titleLarge),
              Text('Né le ${frDate(player.dob)} · ${currentCat?.name ?? 'Non assigné'}'),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.archive_outlined),
                label: const Text('Archiver le test actuel'),
                onPressed: () => _showArchiveDialog(context, player),
              ),
              const SizedBox(height: 12),
              if (sorted.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'Aucun test archivé pour ce joueur.',
                    textAlign: TextAlign.center,
                  ),
                ),
              for (var i = 0; i < sorted.length; i++) ...[
                _entryCard(context, sorted[i], i + 1 < sorted.length ? sorted[i + 1] : null),
                const SizedBox(height: 8),
              ],
            ]),
          );
        },
      );

  Widget _entryCard(BuildContext context, TestEntry entry, TestEntry? previous) {
    final canDiff = entry.assigned && previous != null && previous.assigned;
    final diff = canDiff ? entry.total - previous.total : null;
    final diffLabel = diff == null ? '' : (diff > 0 ? ' (+$diff)' : (diff < 0 ? ' ($diff)' : ' (=)'));

    return Card(
      child: ExpansionTile(
        title: Text(
          entry.assigned
              ? '${frDate(entry.date)} · ${entry.total}/${entry.maxScore} pts$diffLabel'
              : '${frDate(entry.date)} · Non assigné',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          '${entry.venue} · ${entry.categoryName ?? 'Non assigné'}'
          '${entry.assigned && entry.complete && (entry.stars ?? 0) > 0 ? '  ${'★' * entry.stars!}' : ''}',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          Table(
            border: TableBorder.all(color: ink),
            columnWidths: const {0: FlexColumnWidth(2)},
            children: [
              _row(['Module', 'Résultat', 'Points', 'Observation']),
              for (final e in exercises)
                _row([
                  e.name,
                  (entry.scores[e.key]?.best ?? bestAttemptFor(e, entry.results[e.key] ?? []))
                          ?.toString() ??
                      '-',
                  entry.scores[e.key]?.points.toString() ?? '-',
                  entry.scores[e.key] == null ? '-' : observation(entry.scores[e.key]!.points),
                ]),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: flag),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Supprimer'),
              onPressed: () => _confirmDelete(context, entry),
            ),
          ),
        ],
      ),
    );
  }
}

class BackupTab extends StatelessWidget {
  const BackupTab({super.key});

  Future<void> exportExcel(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = buildExcelExport(store);
      final stamp =
          '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}';
      await Share.shareXFiles(
        [
          XFile.fromData(
            bytes,
            mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          ),
        ],
        fileNameOverrides: ['soccerstar-export-$stamp.xlsx'],
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Impossible de générer le fichier Excel.')),
      );
    }
  }

  Future<void> exportJson() => Share.shareXFiles(
        [XFile.fromData(utf8.encode(store.export()), mimeType: 'application/json')],
        fileNameOverrides: ['soccerstar-sauvegarde.json'],
      );

  Future<void> importJson(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await openFile();
    if (file == null) return;
    String message = 'Données restaurées.';
    try {
      store.restore(await file.readAsString());
    } catch (_) {
      message = 'Fichier de sauvegarde non valide.';
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final historyCount = store.allHistoryEntries().length;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(
        '${store.players.length} joueur(s) · $historyCount test(s) archivé(s) · '
        '${store.categories.length} catégorie(s)',
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      const SizedBox(height: 16),
      const Text('Exportation Excel (.xlsx)', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 4),
      const Text(
        'Crée un classeur Excel avec 3 feuilles : Joueurs, Historique et Catégories.',
      ),
      const SizedBox(height: 8),
      FilledButton.icon(
        icon: const Icon(Icons.table_view),
        onPressed: () => exportExcel(context),
        label: const Text('Exporter en Excel (.xlsx)'),
      ),
      const SizedBox(height: 24),
      const Divider(color: ink),
      const SizedBox(height: 12),
      const Text('Sauvegarde complète (JSON)', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 4),
      const Text('Pour restaurer intégralement toutes les données sur ce téléphone ou un autre.'),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        icon: const Icon(Icons.upload_file),
        onPressed: exportJson,
        label: const Text('Envoyer une sauvegarde (JSON)'),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        icon: const Icon(Icons.restore),
        onPressed: () => importJson(context),
        label: const Text('Restaurer une sauvegarde (JSON)'),
      ),
    ]);
  }
}
