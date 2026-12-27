import 'package:flutter/material.dart';

import '../core/license.dart';
import '../core/search_plan.dart';
import '../services/scout.dart';
import 'detail.dart';
import 'repo_card.dart';
import 'theme.dart';

class HomePage extends StatefulWidget {
  final Scout scout;
  const HomePage({super.key, required this.scout});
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

  Widget _card(Ranked x) => RepoCard(
        key: ValueKey(x.repo.fullName),
        repo: x.repo,
        score: x.score,
        favorite: s.isFavorite(x.repo),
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

  Widget _chip(String label, bool on, VoidCallback f) => ChoiceChip(
        label: Text(label),
        labelStyle: TextStyle(
            fontFamily: 'Sora',
            fontSize: 13,
            color: on ? Colors.white : Marchio.inchiostro),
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
                    _chip('Tutti', s.license == null, () => s.setLicense(null)),
                    for (final k in LicenseKind.values)
                      _chip(k.label, s.license == k, () => s.setLicense(k)),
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

  Widget _searchTab() {
    final list = s.results;
    final filtered = s.license != null || s.hideMobile;
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            controller: _text,
            textInputAction: TextInputAction.search,
            onSubmitted: s.searchText,
            decoration: InputDecoration(
              hintText: 'Es. meal planner',
              prefixIcon: const Icon(Icons.search),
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
            _chip(c.label, s.category?.id == c.id, () {
              _text.clear();
              s.searchCategory(c);
            }),
        ]),
        _chips([
          for (final f in Fame.values)
            _chip(f.label, s.fame == f, () => s.setFame(f)),
        ]),
        const SizedBox(height: 8),
        if (s.error != null && s.hasResults)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Text(s.error!, style: const TextStyle(color: Marchio.rosso)),
          ),
        if (s.readingReadmes)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Leggo i README: ${s.readmeDone} di ${s.readmeTotal}. '
                    'Poi aggiorno la classifica.',
                    style: const TextStyle(fontSize: 12.5, color: Marchio.tenue)),
                const SizedBox(height: 6),
                LinearProgressIndicator(value: s.readmeDone / s.readmeTotal),
              ],
            ),
          ),
        if (s.hasResults && !s.searching)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
            child: Row(children: [
              Expanded(
                child: Text(
                    '${list.length == 1 ? '1 progetto' : '${list.length} progetti'}'
                    '${s.category != null ? ' · ${s.category!.label}' : ''}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              TextButton.icon(
                onPressed: _filters,
                icon: Icon(filtered ? Icons.filter_alt : Icons.filter_alt_outlined),
                label: Text(filtered ? 'Filtri attivi' : 'Filtri'),
              ),
            ]),
          ),
        for (final x in list) _card(x),
        if (s.searching)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (!s.hasResults && s.error != null)
          _message(Icons.cloud_off, 'Ricerca non riuscita', s.error!,
              action: FilledButton(
                  onPressed: s.repeat, child: const Text('Riprova')))
        else if (!s.hasResults && s.category == null && s.text.isEmpty)
          _message(Icons.travel_explore, 'Scegli una categoria',
              'Cerco i progetti su GitHub, leggo i README e li ordino in base a quanto si prestano a diventare un\'app Android.')
        else if (list.isEmpty)
          _message(
              Icons.search_off,
              'Nessun progetto',
              filtered
                  ? 'I filtri nascondono tutti i risultati.'
                  : 'Prova con altre parole o con un altro livello di notorietà.')
        else if (s.canLoadMore && !s.readingReadmes)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: OutlinedButton(
                onPressed: s.loadMore, child: const Text('Cercane altri')),
          ),
        _signature,
      ],
    );
  }

  Widget _favoritesTab() {
    final l = s.favorites;
    return ListView(
      padding: const EdgeInsets.only(top: 8),
      children: [
        if (l.isEmpty)
          _message(Icons.favorite_border, 'Nessun preferito',
              'Tocca il cuore su un progetto per ritrovarlo qui.'),
        for (final x in l) _card(x),
        _signature,
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: s,
        builder: (_, __) => Scaffold(
          appBar: AppBar(title: Text(_tab == 0 ? 'D. Repo Lab' : 'Preferiti')),
          body: _tab == 0 ? _searchTab() : _favoritesTab(),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.search), label: 'Cerca'),
              NavigationDestination(
                  icon: Icon(Icons.favorite_border),
                  selectedIcon: Icon(Icons.favorite),
                  label: 'Preferiti'),
            ],
          ),
        ),
      );
}
