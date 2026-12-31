import 'package:flutter/material.dart';

import '../core/license.dart';
import '../core/search_plan.dart';
import '../services/patches.dart';
import '../services/scout.dart';
import 'detail.dart';
import 'morphe.dart';
import 'repo_card.dart';
import 'theme.dart';

class HomePage extends StatefulWidget {
  final Scout scout;
  final Patches patches;
  const HomePage({super.key, required this.scout, required this.patches});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _text = TextEditingController();
  int _tab = 0;

  Scout get s => widget.scout;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Widget _card(Ranked x, {int? rank}) => RepoCard(
        rank: rank,
        key: ValueKey(x.repo.fullName),
        repo: x.repo,
        score: x.score,
        favorite: s.isFavorite(x.repo),
        about: s.about(x.repo),
        onFavorite: () => s.toggleFavorite(x.repo),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => DetailPage(scout: s, repo: x.repo))),
      );

  Widget _chips(List<Widget> c) => SizedBox(
        height: 48,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: c.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) => Center(child: c[i]),
        ),
      );

  /// Acceso mostra una X: un altro tocco lo spegne.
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

  Future<void> _filters() => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) => ListenableBuilder(
          listenable: s,
          builder: (_, __) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Cosa posso farne',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, children: [
                    for (final k in LicenseKind.values)
                      _chip(k.label, s.license == k, () => s.toggleLicense(k)),
                  ]),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Nascondi quelli già su telefono'),
                    value: s.hideMobile,
                    onChanged: s.setHideMobile,
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _message(IconData i, String title, String body, {Widget? action}) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(32, 48, 32, 24),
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

  Widget get _signature => const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Text("un'app Dom Studio",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Marchio.tenue)),
      );

  Widget _note(String t, {Color color = Marchio.tenue, double? progress, bool bar = false}) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t, style: TextStyle(fontSize: 12.5, height: 1.4, color: color)),
            if (bar) ...[
              const SizedBox(height: 6),
              LinearProgressIndicator(value: progress),
            ],
          ],
        ),
      );

  void _reset() {
    _text.clear();
    s.clearAll();
  }

  List<Widget> _header(int count) => [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            controller: _text,
            textInputAction: TextInputAction.search,
            onSubmitted: s.searchText,
            decoration: InputDecoration(
              hintText: 'Es. ricette, spese, allenamento',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: ListenableBuilder(
                listenable: _text,
                builder: (_, __) => _text.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        tooltip: 'Cancella la ricerca',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _text.clear();
                          s.clearText();
                        }),
              ),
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
        _chips([
          for (final c in categories)
            _chip(c.label, s.selected.contains(c), () {
              _text.clear();
              s.toggleCategory(c);
            }),
        ]),
        _chips([
          for (final f in Fame.values)
            _chip(f.label, s.fame == f, () => s.toggleFame(f)),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          child: Row(children: [
            Expanded(
              child: Text(
                  count == 1 ? '1 progetto' : '${thousands(count)} progetti',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
            if (s.hasSelection)
              TextButton(onPressed: _reset, child: const Text('Azzera')),
            IconButton(
              tooltip: 'Altri filtri',
              onPressed: _filters,
              color: Marchio.blu,
              icon: Icon(s.license != null || s.hideMobile
                  ? Icons.filter_alt
                  : Icons.filter_alt_outlined),
            ),
          ]),
        ),
        if (s.loadingCatalog)
          _note(
              s.hasCatalog
                  ? 'Aggiorno il catalogo.'
                  : 'Scarico il catalogo dei progetti. Serve solo la prima volta e una volta al giorno.',
              bar: true),
        if (s.catalogError != null && s.hasCatalog)
          _note('Catalogo non aggiornato. ${s.catalogError}'),
        if (s.waitSeconds > 0)
          _note(
              'GitHub chiede una pausa: riprovo da solo tra ${s.waitSeconds} secondi. '
              'Intanto vedi i risultati del catalogo.',
              bar: true)
        else if (s.searching)
          _note(
              s.english != null && s.english!.toLowerCase() != s.text.toLowerCase()
                  ? 'Cerco anche su tutto GitHub: "${s.english}".'
                  : 'Cerco anche su tutto GitHub.',
              bar: true),
        if (s.translating)
          _note(
              'Traduco le descrizioni in italiano. La prima volta scarico il traduttore, circa 30 MB.',
              bar: true),
        if (s.translateError != null) _note(s.translateError!),
        if (s.readingReadmes)
          _note(
              'Leggo i README: ${s.readmeDone} di ${s.readmeTotal}. '
              'Poi aggiorno la classifica.',
              bar: true,
              progress: s.readmeDone / s.readmeTotal),
        if (s.error != null && count > 0) _note(s.error!, color: Marchio.rosso),
      ];

  Widget? _empty() {
    if (!s.hasCatalog && s.catalogError != null && s.text.isEmpty) {
      return _message(Icons.cloud_off, 'Catalogo non scaricato', s.catalogError!,
          action:
              FilledButton(onPressed: s.refresh, child: const Text('Riprova')));
    }
    if (s.searching || (s.loadingCatalog && !s.hasCatalog)) return null;
    if (s.error != null) {
      return _message(Icons.cloud_off, 'Ricerca non riuscita', s.error!,
          action:
              FilledButton(onPressed: s.repeat, child: const Text('Riprova')));
    }
    return _message(Icons.search_off, 'Nessun progetto',
        'Togli qualche filtro o prova con altre parole.',
        action: OutlinedButton(onPressed: _reset, child: const Text('Azzera')));
  }

  Widget _searchTab() {
    final list = s.results;
    final head = _header(list.length);
    final empty = list.isEmpty ? _empty() : null;
    final tail = [if (empty != null) empty, _signature];
    return RefreshIndicator(
      onRefresh: s.refresh,
      child: ListView.builder(
        key: const PageStorageKey('cerca'),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        itemCount: head.length + list.length + tail.length,
        itemBuilder: (_, i) {
          if (i < head.length) return head[i];
          final j = i - head.length;
          return j < list.length ? _card(list[j]) : tail[j - list.length];
        },
      ),
    );
  }

  Widget _topTab() {
    final l = s.top;
    final Widget? empty = l.isNotEmpty
        ? null
        : s.catalogError != null
            ? _message(Icons.cloud_off, 'Catalogo non scaricato', s.catalogError!,
                action: FilledButton(
                    onPressed: s.refresh, child: const Text('Riprova')))
            : _note('Scarico il catalogo dei progetti.', bar: true);
    return RefreshIndicator(
      onRefresh: s.refresh,
      child: ListView.builder(
        key: const PageStorageKey('top'),
        itemCount: l.length + 2,
        itemBuilder: (_, i) => i == 0
            ? empty ??
                _note('I migliori di tutte le categorie, aggiornati ogni giorno.')
            : i <= l.length
                ? _card(l[i - 1], rank: i)
                : _signature,
      ),
    );
  }

  Widget _favoritesTab() {
    final l = s.favorites, m = widget.patches.favorites;
    return ListView(
      padding: const EdgeInsets.only(top: 8),
      children: [
        if (l.isEmpty && m.isEmpty)
          _message(Icons.favorite_border, 'Nessun preferito',
              'Tocca il cuore su un progetto o su una raccolta di patch per ritrovarli qui.'),
        if (m.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Text('Patch per Morphe',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
          for (final x in m) SourceCard(patches: widget.patches, x: x),
          if (l.isNotEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Text('Progetti',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ),
        ],
        for (final x in l) _card(x),
        _signature,
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([s, widget.patches]),
        builder: (_, __) => Scaffold(
          appBar: AppBar(
              title: Text(const [
            'D. Repo Lab',
            'Top 100',
            'Patch per Morphe',
            'Preferiti'
          ][_tab])),
          body: switch (_tab) {
            0 => _searchTab(),
            1 => _topTab(),
            2 => MorpheTab(patches: widget.patches, signature: _signature),
            _ => _favoritesTab(),
          },
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) {
              // I preferiti di Morphe hanno bisogno dell'elenco.
              if (i == 3 && widget.patches.hasFavorites) widget.patches.start();
              setState(() => _tab = i);
            },
            destinations: const [
              NavigationDestination(icon: Icon(Icons.search), label: 'Cerca'),
              NavigationDestination(
                  icon: Icon(Icons.emoji_events_outlined),
                  selectedIcon: Icon(Icons.emoji_events),
                  label: 'Top 100'),
              NavigationDestination(
                  icon: Icon(Icons.extension_outlined),
                  selectedIcon: Icon(Icons.extension),
                  label: 'Morphe'),
              NavigationDestination(
                  icon: Icon(Icons.favorite_border),
                  selectedIcon: Icon(Icons.favorite),
                  label: 'Preferiti'),
            ],
          ),
        ),
      );
}
