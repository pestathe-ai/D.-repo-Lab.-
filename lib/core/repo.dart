/// Un progetto GitHub, con i soli campi che servono all'app.
class Repo {
  final String fullName;
  final String description;
  final int stars;
  final int openIssues;
  final DateTime createdAt;
  final DateTime pushedAt;
  final String? language;
  final List<String> topics;

  /// Sigla SPDX. `null` = nessuna licenza, `NOASSERTION` = non riconosciuta.
  final String? license;

  const Repo({
    required this.fullName,
    required this.description,
    required this.stars,
    required this.openIssues,
    required this.createdAt,
    required this.pushedAt,
    this.language,
    this.topics = const [],
    this.license,
  });

  String get name => fullName.split('/').last;
  String get owner => fullName.split('/').first;
  Uri get url => Uri.https('github.com', '/$fullName');

  /// Legge sia la risposta di GitHub sia i dati salvati da [toJson].
  factory Repo.fromJson(Map<String, dynamic> j) => Repo(
        fullName: j['full_name'] as String,
        description: (j['description'] as String?) ?? '',
        stars: (j['stargazers_count'] as num?)?.toInt() ?? 0,
        openIssues: (j['open_issues_count'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.parse(j['created_at'] as String),
        pushedAt: DateTime.parse((j['pushed_at'] ?? j['created_at']) as String),
        language: j['language'] as String?,
        topics: [for (final t in (j['topics'] as List?) ?? const []) '$t'],
        license: (j['license'] as Map?)?['spdx_id'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'full_name': fullName,
        'description': description,
        'stargazers_count': stars,
        'open_issues_count': openIssues,
        'created_at': createdAt.toIso8601String(),
        'pushed_at': pushedAt.toIso8601String(),
        'language': language,
        'topics': topics,
        'license': license == null ? null : {'spdx_id': license},
      };
}
