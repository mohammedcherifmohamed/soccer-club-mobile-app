import 'dart:convert';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'certificate.dart';
import 'model.dart';

const ink = Color(0xFF12286B);
const flag = Color(0xFFC8101B);

void open(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));

Future<DateTime?> pickDate(BuildContext context, DateTime initial) => showDatePicker(
    context: context, initialDate: initial, firstDate: DateTime(1990), lastDate: DateTime(2100));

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
          builder: (context, _) => [PlayersTab(), BandsTab(), BackupTab()][tab],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.groups), label: 'Joueurs'),
            NavigationDestination(icon: Icon(Icons.table_chart), label: 'Barème'),
            NavigationDestination(icon: Icon(Icons.save), label: 'Sauvegarde'),
          ],
        ),
      );
}

class PlayersTab extends StatelessWidget {
  const PlayersTab({super.key});
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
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
        for (final p in store.players)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(child: Text(store.category(p))),
            title: Text('${p.last} ${p.first}'),
            subtitle: Text(frDate(p.dob)),
            trailing: Text(store.result(p).complete
                ? '${store.result(p).total}/60'
                : '${store.result(p).done}/6 tests'),
            onTap: () => open(context, TestScreen(p)),
          ),
        const SizedBox(height: 16),
        FilledButton(
            onPressed: () => open(context, const AddPlayerScreen()),
            child: const Text('Nouveau joueur')),
      ]);
}

class AddPlayerScreen extends StatefulWidget {
  const AddPlayerScreen({super.key});
  @override
  State<AddPlayerScreen> createState() => _AddState();
}

class _AddState extends State<AddPlayerScreen> {
  final last = TextEditingController();
  final first = TextEditingController();
  DateTime? dob;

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
    final p = Player(DateTime.now().millisecondsSinceEpoch, last.text.trim().toUpperCase(),
        first.text.trim(), dob!);
    store.players.add(p);
    store.changed();
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => TestScreen(p)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Nouveau joueur')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(controller: last, decoration: const InputDecoration(labelText: 'Nom')),
          TextField(controller: first, decoration: const InputDecoration(labelText: 'Prénom')),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(dob == null ? 'Date de naissance' : frDate(dob!)),
            trailing: const Icon(Icons.calendar_today),
            onTap: () async {
              final d = await pickDate(context, dob ?? DateTime(2012));
              if (d != null && mounted) setState(() => dob = d);
            },
          ),
          FilledButton(onPressed: save, child: const Text('Enregistrer')),
        ]),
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
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('${player.last}, ${store.category(player)}')),
        body: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final r = store.result(player);
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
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
                    Text(r.scores[e.key] == null ? '' : '${r.scores[e.key]!.points} pts',
                        style: const TextStyle(color: flag, fontWeight: FontWeight.bold)),
                  ]),
                ],
                Text('${r.done}/6 tests · total ${r.total}/60'),
                const SizedBox(height: 8),
                FilledButton(
                    onPressed: () => open(context, ReportScreen(player)),
                    child: const Text('Voir le résultat')),
              ]),
            );
          },
        ),
      );
}

class ReportScreen extends StatelessWidget {
  const ReportScreen(this.player, {super.key});
  final Player player;

  @override
  Widget build(BuildContext context) {
    final r = store.result(player);
    return Scaffold(
      appBar: AppBar(title: const Text('Bulletin du joueur')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('${player.last} ${player.first}', style: Theme.of(context).textTheme.titleLarge),
        Text('Né le ${frDate(player.dob)} · ${store.category(player)}'),
        const SizedBox(height: 16),
        Table(
          border: TableBorder.all(color: ink),
          columnWidths: const {0: FlexColumnWidth(2)},
          children: [
            _row(['Module', 'Résultat', 'Points', 'Observation']),
            for (final e in exercises)
              _row([
                e.name,
                r.scores[e.key]?.best.toString() ?? '-',
                r.scores[e.key]?.points.toString() ?? '-',
                r.scores[e.key] == null ? '-' : observation(r.scores[e.key]!.points),
              ]),
          ],
        ),
        const SizedBox(height: 12),
        Text('${r.total}/60 (${(r.total / 0.6).round()} %)  ${r.complete ? '★' * r.stars : ''}',
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        if (r.complete)
          FilledButton(
              onPressed: () => open(context, CertificateScreen(player)),
              child: const Text('Certificat'))
        else
          const Text('Complétez les six tests pour le certificat.', style: TextStyle(color: flag)),
      ]),
    );
  }

  TableRow _row(List<String> cells) => TableRow(children: [
        for (final c in cells)
          Padding(padding: const EdgeInsets.all(4), child: Text(c, style: const TextStyle(fontSize: 12))),
      ]);
}

class CertificateScreen extends StatelessWidget {
  const CertificateScreen(this.player, {super.key});
  final Player player;
  @override
  Widget build(BuildContext context) => Scaffold(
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

class BandsTab extends StatelessWidget {
  const BandsTab({super.key});
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Barème provisoire. Temps : maximum. Buts et tirs : minimum.'),
          for (final e in exercises) ...[
            const SizedBox(height: 16),
            Text(e.name, style: const TextStyle(fontWeight: FontWeight.bold)),
            Row(children: [
              for (var i = 0; i < points.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: TextFormField(
                      initialValue: '${store.bands[e.key]![i]}',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: '${points[i]} pts'),
                      onChanged: (v) {
                        final n = double.tryParse(v.replaceAll(',', '.'));
                        if (n == null) return;
                        store.bands[e.key]![i] = n;
                        store.changed();
                      },
                    ),
                  ),
                ),
            ]),
          ],
        ]),
      );
}

class BackupTab extends StatelessWidget {
  const BackupTab({super.key});

  Future<void> export() => Share.shareXFiles(
        [XFile.fromData(utf8.encode(store.export()), mimeType: 'application/json')],
        fileNameOverrides: ['soccerstar-sauvegarde.json'],
      );

  Future<void> import(BuildContext context) async {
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
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        FilledButton(onPressed: export, child: const Text('Envoyer une sauvegarde')),
        OutlinedButton(onPressed: () => import(context), child: const Text('Restaurer un fichier')),
      ]);
}
