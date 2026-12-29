import 'package:flutter/material.dart';

import '../core/about.dart';
import '../core/license.dart';
import '../core/repo.dart';
import '../core/score.dart';
import 'theme.dart';

class RepoCard extends StatelessWidget {
  final Repo repo;
  final Score score;
  final bool favorite;
  final About? about;

  /// Posizione nella Top 100.
  final int? rank;
  final VoidCallback onTap;
  final VoidCallback onFavorite;

  const RepoCard({
    super.key,
    required this.repo,
    required this.score,
    required this.favorite,
    this.rank,
    this.about,
    required this.onTap,
    required this.onFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final color = scoreColor(score.total);
    final kind = licenseKind(repo.license);
    final a = about;
    // La descrizione breve; se manca, l'inizio della spiegazione.
    final what = a?.short.isNotEmpty == true
        ? a!.short
        : a?.long.isNotEmpty == true
            ? a!.long
            : plain(repo.description);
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
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 4, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                label: 'Punteggio ${score.total} su 100',
                excludeSemantics: true,
                child: Container(
                  width: 52,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('${score.total}',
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
                    Text(rank == null ? repo.name : '$rank. ${repo.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                    Text(score.verdict,
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: color)),
                    if (what.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(what,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13.5, height: 1.4)),
                    ],
                    const SizedBox(height: 8),
                    Text.rich(
                      TextSpan(children: [
                        TextSpan(text: '★ ${thousands(repo.stars)}  ·  '),
                        TextSpan(
                            text: kind.label,
                            style: TextStyle(
                                color: licenseColor(kind),
                                fontWeight: FontWeight.w600)),
                        if ((a?.skillCount ?? 0) > 1)
                          TextSpan(text: '  ·  ${a!.skillCount} skill'),
                        if (score.hasMobileApp && !score.skill)
                          const TextSpan(text: '  ·  Già su telefono'),
                      ]),
                      style: const TextStyle(
                          fontSize: 12.5, height: 1.5, color: Marchio.tenue),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: favorite ? 'Togli dai preferiti' : 'Salva nei preferiti',
                onPressed: onFavorite,
                icon: Icon(
                    favorite ? Icons.favorite : Icons.favorite_border,
                    color: favorite ? Marchio.arancio : Marchio.tenue),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
