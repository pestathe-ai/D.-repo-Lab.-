import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/license.dart';
import '../core/prompt.dart';
import '../core/repo.dart';
import '../core/score.dart';
import '../services/scout.dart';
import 'theme.dart';

class DetailPage extends StatelessWidget {
  final Scout scout;
  final Repo repo;
  const DetailPage({super.key, required this.scout, required this.repo});

  Future<void> _open(BuildContext context, Uri u) async {
    final m = ScaffoldMessenger.of(context);
    var ok = false;
    try {
      ok = await launchUrl(u, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok) m.showSnackBar(const SnackBar(content: Text('Non riesco ad aprire il link.')));
  }

  Future<void> _copy(BuildContext context, Score s) async {
    final m = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: claudePrompt(repo, s)));
    m.showSnackBar(
        const SnackBar(content: Text('Copiato. Ora incollalo in una chat con Claude.')));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: scout,
        builder: (context, _) {
          final s = scout.score(repo);
          final fav = scout.isFavorite(repo);
          final kind = licenseKind(repo.license);
          final color = scoreColor(s.total);
          return Scaffold(
            appBar: AppBar(
              title: Text(repo.name, overflow: TextOverflow.ellipsis),
              actions: [
                IconButton(
                  tooltip: fav ? 'Togli dai preferiti' : 'Salva nei preferiti',
                  onPressed: () => scout.toggleFavorite(repo),
                  icon: Icon(fav ? Icons.favorite : Icons.favorite_border,
                      color: fav ? Marchio.arancio : null),
                ),
              ],
            ),
            bottomNavigationBar: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  onPressed: () => _copy(context, s),
                  icon: const Icon(Icons.copy),
                  label: const Text('Copia per Claude'),
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52)),
                ),
              ),
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                Text('di ${repo.owner}',
                    style: const TextStyle(color: Marchio.tenue)),
                if (repo.description.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(repo.description,
                      style: const TextStyle(fontSize: 15.5, height: 1.45)),
                ],
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text('${s.total}',
                        style: TextStyle(
                            fontSize: 44,
                            fontWeight: FontWeight.w800,
                            color: color)),
                    const Text(' /100',
                        style: TextStyle(color: Marchio.tenue)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(s.verdict,
                          style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: color)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _Bar('Interesse', s.interesse, Score.maxInteresse),
                _Bar('Salute del progetto', s.salute, Score.maxSalute),
                _Bar('Fattibile sul telefono', s.fattibilita, Score.maxFattibilita),
                _Bar('Spazio libero su Android', s.spazio, Score.maxSpazio),
                const _Title('Perché'),
                for (final r in s.reasons) _ReasonRow(r),
                const _Title('Cosa puoi farci'),
                Text(kind.label,
                    style: TextStyle(
                        fontWeight: FontWeight.w600, color: licenseColor(kind))),
                const SizedBox(height: 4),
                Text(kind.explanation, style: const TextStyle(height: 1.45)),
                if (repo.license != null && repo.license != 'NOASSERTION')
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('Licenza: ${repo.license}',
                        style: const TextStyle(color: Marchio.tenue)),
                  ),
                const _Title('Controlla tu'),
                OutlinedButton.icon(
                  onPressed: () => _open(context, repo.url),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Apri su GitHub'),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48)),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _open(
                      context,
                      Uri.https('play.google.com', '/store/search',
                          {'q': repo.name.replaceAll(RegExp('[-_]'), ' '), 'c': 'apps'})),
                  icon: const Icon(Icons.search),
                  label: const Text('Cerca sul Play Store'),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48)),
                ),
              ],
            ),
          );
        },
      );
}

class _Title extends StatelessWidget {
  final String text;
  const _Title(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 8),
        child: Text(text,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      );
}

class _Bar extends StatelessWidget {
  final String label;
  final int value;
  final int max;
  const _Bar(this.label, this.value, this.max);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            Row(children: [
              Expanded(child: Text(label, style: const TextStyle(fontSize: 13.5))),
              Text('$value/$max',
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 5),
            ExcludeSemantics(
              child: LinearProgressIndicator(
                value: value / max,
                minHeight: 7,
                borderRadius: BorderRadius.circular(4),
                backgroundColor: Marchio.blu.withValues(alpha: 0.10),
              ),
            ),
          ],
        ),
      );
}

class _ReasonRow extends StatelessWidget {
  final Reason r;
  const _ReasonRow(this.r);
  @override
  Widget build(BuildContext context) {
    final (icon, color, label) = switch (r.tone) {
      Tone.pro => (Icons.check_circle, Marchio.verde, 'A favore'),
      Tone.contro => (Icons.remove_circle, Marchio.rosso, 'Contro'),
      Tone.nota => (Icons.info, Marchio.tenue, 'Nota'),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color, semanticLabel: label),
          const SizedBox(width: 10),
          Expanded(child: Text(r.text, style: const TextStyle(height: 1.4))),
        ],
      ),
    );
  }
}
