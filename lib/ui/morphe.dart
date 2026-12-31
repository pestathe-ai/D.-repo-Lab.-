import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/morphe.dart';
import '../services/patches.dart';
import 'theme.dart';

String _count(int n, String one, String many) => n == 1 ? '1 $one' : '${thousands(n)} $many';

class SourceCard extends StatelessWidget {
  final Patches patches;
  final RankedSource x;
  const SourceCard({super.key, required this.patches, required this.x});

  @override
  Widget build(BuildContext context) {
    final s = x.source;
    final color = scoreColor(x.score.total);
    final fav = patches.isFavorite(s.repo);
    final apps = [
      ...s.apps.where(patches.selected.contains),
      ...s.apps.where((a) => !patches.selected.contains(a)),
    ];
    final appText = apps.isEmpty
        ? 'Per tutte le app'
        : apps.take(4).join(', ') +
            (apps.length > 4 ? ' e altre ${apps.length - 4}' : '');
    final what = s.about.short.isNotEmpty ? s.about.short : s.about.long;
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Marchio.blu.withValues(alpha: 0.10)),
      ),
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => SourcePage(patches: patches, source: s))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 4, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                label: 'Punteggio ${x.score.total} su 100',
                excludeSemantics: true,
                child: Container(
                  width: 52,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('${x.score.total}',
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: color)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.repo.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                    Text(
                        s.official
                            ? 'Ufficiale di Morphe'
                            : '${x.score.verdict} · di ${s.repo.owner}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: color)),
                    const SizedBox(height: 6),
                    Text(appText,
                        style: const TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.w600)),
                    if (what.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(what,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13.5, height: 1.4)),
                    ],
                    const SizedBox(height: 8),
                    Text(
                        '${patches.filtering ? _count(x.matches, 'patch adatta', 'patch adatte') : _count(x.matches, 'patch', 'patch')}'
                        '  ·  ★ ${thousands(s.repo.stars)}',
                        style: const TextStyle(
                            fontSize: 12.5, color: Marchio.tenue)),
                  ],
                ),
              ),
              IconButton(
                tooltip: fav ? 'Togli dai preferiti' : 'Salva nei preferiti',
                onPressed: () => patches.toggleFavorite(s.repo),
                icon: Icon(fav ? Icons.favorite : Icons.favorite_border,
                    color: fav ? Marchio.arancio : Marchio.tenue),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MorpheTab extends StatefulWidget {
  final Patches patches;
  final Widget signature;
  const MorpheTab({super.key, required this.patches, required this.signature});
  @override
  State<MorpheTab> createState() => _MorpheTabState();
}

class _MorpheTabState extends State<MorpheTab> {
  late final _text = TextEditingController(text: widget.patches.text);
  Patches get p => widget.patches;

  @override
  void initState() {
    super.initState();
    p.start();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Widget _chip(String label, bool on, VoidCallback f) => FilterChip(
        label: Text(label),
        labelStyle: TextStyle(
            fontFamily: 'Sora',
            fontSize: 13,
            color: on ? Colors.white : Marchio.inchiostro),
        avatar: on ? const Icon(Icons.close, size: 16, color: Colors.white) : null,
        selected: on,
        onSelected: (_) => f(),
      );

  Future<void> _allApps() => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) => _AppSheet(patches: p),
      );

  Widget _message(IconData i, String title, String body, Widget? action) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(32, 40, 32, 24),
        child: Column(children: [
          Icon(i, size: 40, color: Marchio.blu),
          const SizedBox(height: 12),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(body,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Marchio.tenue, height: 1.45)),
          if (action != null) ...[const SizedBox(height: 16), action],
        ]),
      );

  void _reset() {
    _text.clear();
    p.clear();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: p,
        builder: (_, __) {
          final l = p.results;
          final top = p.apps.keys.take(14).toList();
          final chips = [
            ...p.selected.where((a) => !top.contains(a)),
            ...top,
          ];
          final head = <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: TextField(
                controller: _text,
                textInputAction: TextInputAction.search,
                onChanged: p.search,
                decoration: InputDecoration(
                  hintText: 'Cerca un\'app o una patch',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: p.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Cancella la ricerca',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _text.clear();
                            p.search('');
                          }),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide:
                        BorderSide(color: Marchio.blu.withValues(alpha: 0.2)),
                  ),
                ),
              ),
            ),
            if (chips.isNotEmpty)
              SizedBox(
                height: 48,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: chips.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => Center(
                      child: _chip(chips[i], p.selected.contains(chips[i]),
                          () => p.toggleApp(chips[i]))),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 8, 4),
              child: Row(children: [
                Expanded(
                  child: Text(_count(l.length, 'raccolta', 'raccolte'),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                if (p.filtering)
                  TextButton(onPressed: _reset, child: const Text('Azzera')),
                if (p.apps.isNotEmpty)
                  TextButton(
                      onPressed: _allApps, child: const Text('Tutte le app')),
              ]),
            ),
            if (p.loading)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Scarico l\'elenco delle patch.',
                        style: TextStyle(fontSize: 12.5, color: Marchio.tenue)),
                    SizedBox(height: 6),
                    LinearProgressIndicator(),
                  ],
                ),
              ),
            if (p.error != null && p.catalog != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text('Elenco non aggiornato. ${p.error}',
                    style:
                        const TextStyle(fontSize: 12.5, color: Marchio.tenue)),
              ),
          ];
          final Widget? empty = l.isNotEmpty || p.loading
              ? null
              : p.catalog == null && p.error != null
                  ? _message(
                      Icons.cloud_off,
                      'Elenco non scaricato',
                      p.error!,
                      FilledButton(
                          onPressed: p.refresh, child: const Text('Riprova')))
                  : p.catalog == null
                      ? null
                      : _message(
                          Icons.search_off,
                          'Nessuna patch',
                          'Prova con il nome dell\'app o con una parola più semplice.',
                          OutlinedButton(
                              onPressed: _reset, child: const Text('Azzera')));
          final tail = [if (empty != null) empty, widget.signature];
          return RefreshIndicator(
            onRefresh: p.refresh,
            child: ListView.builder(
              key: const PageStorageKey('morphe'),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: head.length + l.length + tail.length,
              itemBuilder: (_, i) {
                if (i < head.length) return head[i];
                final j = i - head.length;
                return j < l.length
                    ? SourceCard(
                        key: ValueKey(l[j].source.repo.fullName),
                        patches: p,
                        x: l[j])
                    : tail[j - l.length];
              },
            ),
          );
        },
      );
}

class _AppSheet extends StatefulWidget {
  final Patches patches;
  const _AppSheet({required this.patches});
  @override
  State<_AppSheet> createState() => _AppSheetState();
}

class _AppSheetState extends State<_AppSheet> {
  String q = '';
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.patches,
        builder: (_, __) {
          final l = widget.patches.apps.entries
              .where((e) => e.key.toLowerCase().contains(q))
              .toList();
          return Padding(
            padding:
                EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.7,
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: TextField(
                    onChanged: (t) => setState(() => q = t.trim().toLowerCase()),
                    decoration: const InputDecoration(
                        hintText: 'Nome dell\'app',
                        prefixIcon: Icon(Icons.search)),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: l.length,
                    itemBuilder: (_, i) => CheckboxListTile(
                      title: Text(l[i].key),
                      subtitle: Text(_count(l[i].value, 'raccolta', 'raccolte')),
                      value: widget.patches.selected.contains(l[i].key),
                      onChanged: (_) => widget.patches.toggleApp(l[i].key),
                    ),
                  ),
                ),
              ]),
            ),
          );
        },
      );
}

class SourcePage extends StatelessWidget {
  final Patches patches;
  final PatchSource source;
  const SourcePage({super.key, required this.patches, required this.source});

  Future<void> _open(BuildContext context, Uri u) async {
    final m = ScaffoldMessenger.of(context);
    var ok = false;
    try {
      ok = await launchUrl(u, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok) {
      m.showSnackBar(
          const SnackBar(content: Text('Non riesco ad aprire il link.')));
    }
  }

  Future<void> _copy(BuildContext context) async {
    final m = ScaffoldMessenger.of(context);
    final one = patches.selected.length == 1 ? patches.selected.single : null;
    await Clipboard.setData(ClipboardData(
        text: morphePrompt(source,
            app: one != null && source.apps.contains(one) ? one : null)));
    m.showSnackBar(const SnackBar(
        content: Text('Copiato. Ora incollalo in una chat con Claude.')));
  }

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 8),
        child: Text(t,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      );

  Widget _patch(Patch p) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(p.title, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (p.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(p.text, style: const TextStyle(height: 1.45)),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                  [
                    if (p.nameIt.isNotEmpty) 'In Morphe: ${p.name}',
                    if (p.version.isNotEmpty) 'versione app ${p.version}',
                    if (!p.on) 'da attivare a mano',
                  ].join('  ·  '),
                  style: const TextStyle(fontSize: 12, color: Marchio.tenue)),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: patches,
        builder: (context, _) {
          final s = source;
          final score = scorePatches(s, patches.clock());
          final color = scoreColor(score.total);
          final fav = patches.isFavorite(s.repo);
          final shown = patches.matching(s);
          final groups = <String, List<Patch>>{};
          for (final p in shown) {
            final apps = patches.selected.isEmpty
                ? p.apps
                : p.apps.where(patches.selected.contains);
            if (p.apps.isEmpty) (groups['Per tutte le app'] ??= []).add(p);
            for (final a in apps) {
              (groups[a] ??= []).add(p);
            }
          }
          final order = groups.entries.toList()
            ..sort((a, b) => b.value.length.compareTo(a.value.length));
          return Scaffold(
            appBar: AppBar(
              title: Text(s.repo.name, overflow: TextOverflow.ellipsis),
              actions: [
                IconButton(
                  tooltip: fav ? 'Togli dai preferiti' : 'Salva nei preferiti',
                  onPressed: () => patches.toggleFavorite(s.repo),
                  icon: Icon(fav ? Icons.favorite : Icons.favorite_border,
                      color: fav ? Marchio.arancio : null),
                ),
              ],
            ),
            bottomNavigationBar: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  onPressed: () => _open(context, s.addUrl),
                  icon: const Icon(Icons.add),
                  label: const Text('Aggiungi a Morphe'),
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52)),
                ),
              ),
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                Text(
                    s.official
                        ? 'Raccolta ufficiale di Morphe'
                        : 'di ${s.repo.owner}, non ufficiale',
                    style: const TextStyle(color: Marchio.tenue)),
                if (s.about.short.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(s.about.short,
                      style: const TextStyle(fontSize: 15.5, height: 1.45)),
                ],
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text('${score.total}',
                        style: TextStyle(
                            fontSize: 44,
                            fontWeight: FontWeight.w800,
                            color: color)),
                    const Text(' /100', style: TextStyle(color: Marchio.tenue)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(score.verdict,
                          style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: color)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                    '★ ${thousands(s.repo.stars)}  ·  '
                    '${score.days == 0 ? 'aggiornata oggi' : score.days == 1 ? 'aggiornata ieri' : 'aggiornata ${score.days} giorni fa'}'
                    '  ·  ${_count(s.patches.length, 'patch', 'patch')} per ${_count(s.apps.length, 'app', 'app')}',
                    style: const TextStyle(
                        fontSize: 13, height: 1.5, color: Marchio.tenue)),
                if (s.about.long.isNotEmpty) ...[
                  _title('Cosa fa'),
                  Text(s.about.long, style: const TextStyle(height: 1.5)),
                ],
                _title(patches.filtering
                    ? 'Patch che cercavi (${shown.length} di ${s.patches.length})'
                    : 'Patch e a cosa servono'),
                for (final (i, g) in order.indexed)
                  Theme(
                    data: Theme.of(context)
                        .copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      key: PageStorageKey('${s.repo.fullName}/${g.key}'),
                      initiallyExpanded: i == 0,
                      tilePadding: EdgeInsets.zero,
                      childrenPadding: const EdgeInsets.only(top: 4),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      title: Text(g.key,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, color: Marchio.blu)),
                      subtitle: Text(_count(g.value.length, 'patch', 'patch')),
                      children: [for (final p in g.value) _patch(p)],
                    ),
                  ),
                if (s.hidden > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                        '${_count(s.hidden, 'patch non mostrata', 'patch non mostrate')}: '
                        'sbloccano funzioni a pagamento, aggirano licenze o barano nei giochi.',
                        style: const TextStyle(
                            fontSize: 12.5, height: 1.4, color: Marchio.tenue)),
                  ),
                _title('Prima di usarle'),
                const Text(
                    'Le patch cambiano il codice di app di altri. Usa solo raccolte di cui ti fidi: '
                    'il punteggio misura quanto sono seguite, non se sono sicure. '
                    'Il servizio può non permetterle e bloccare l\'account.',
                    style: TextStyle(height: 1.45)),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () => _copy(context),
                  icon: const Icon(Icons.copy),
                  label: const Text('Copia per Claude'),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48)),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _open(context, s.repo.url),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Apri su GitHub'),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48)),
                ),
                const SizedBox(height: 10),
                const Text('Traduzione automatica',
                    style: TextStyle(fontSize: 12, color: Marchio.tenue)),
              ],
            ),
          );
        },
      );
}
