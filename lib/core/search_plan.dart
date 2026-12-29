class Category {
  final String id;
  final String label;
  final List<String> topics;
  const Category(this.id, this.label, this.topics);
}

const categories = [
  Category('produttivita', 'Produttività', ['productivity', 'todo', 'note-taking', 'calendar', 'kanban']),
  Category('documenti', 'Documenti e PDF', ['pdf', 'ocr', 'markdown-editor', 'ebook', 'invoice']),
  Category('foto', 'Foto e video', ['image-editor', 'photo-gallery', 'video-editor', 'image-processing', 'photography']),
  Category('musica', 'Audio e musica', ['music-player', 'audio', 'podcast', 'music', 'radio']),
  Category('salute', 'Salute e sport', ['fitness', 'health', 'habit-tracker', 'workout', 'nutrition']),
  Category('soldi', 'Soldi', ['personal-finance', 'expense-tracker', 'budget', 'finance', 'price-tracker']),
  Category('casa', 'Casa e cucina', ['recipes', 'inventory', 'home-automation', 'recipe', 'shopping-list']),
  Category('studio', 'Studio', ['flashcards', 'language-learning', 'education', 'dictionary', 'spaced-repetition']),
  Category('viaggi', 'Viaggi e mappe', ['travel', 'maps', 'gps', 'weather', 'openstreetmap']),
  Category('utilita', 'Utilità', ['qrcode', 'file-sharing', 'calculator', 'password-manager', 'converter']),
  Category('ia', 'IA', ['speech-recognition', 'on-device-ai', 'image-generation', 'text-to-speech', 'translation']),
  Category('skill', 'Skill per Claude', ['claude-skills', 'agent-skills', 'claude-code-skills', 'skills', 'ai-skills']),
  Category('giochi', 'Giochi', ['puzzle-game', 'chess', 'browser-game', 'board-game', 'sudoku']),
];

enum Fame {
  gemme('Gemme nascoste', 100, 2000),
  medi('Conosciuti', 2000, 15000),
  famosi('Famosi', 15000, null);

  final String label;
  final int from;
  final int? to; // escluso
  const Fame(this.label, this.from, this.to);

  bool has(int stars) => stars >= from && (to == null || stars < to!);
  String get range => to == null ? '>=$from' : '$from..$to';
}

String _day(DateTime d) => d.toIso8601String().substring(0, 10);

String queryTail(String range, DateTime now) =>
    'stars:$range pushed:>${_day(now.subtract(const Duration(days: 365)))} archived:false';

/// Ricerche senza categoria per la Top 100: progetti di qualunque argomento,
/// per linguaggio (i più adatti a un'app) e nati negli ultimi mesi.
List<String> generalQueries(DateTime now) {
  final recent = _day(now.subtract(const Duration(days: 180)));
  return [
    for (final l in ['TypeScript', 'JavaScript', 'HTML', 'Vue', 'Svelte', 'Python', 'Go', 'Rust'])
      for (final r in ['500..1999', '2000..14999', '>=15000'])
        'language:$l ${queryTail(r, now)}',
    for (final r in ['300..999', '1000..4999', '>=5000'])
      'created:>$recent ${queryTail(r, now)}',
  ];
}

/// Ricerca libera: solo parole, niente operatori scritti per sbaglio.
String? textQuery(String text, {Fame? fame, required DateTime now}) {
  final clean = text
      .replaceAll(RegExp(r'[^\p{L}\p{N}\s-]', unicode: true), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (clean.isEmpty) return null;
  final cut = clean.length > 100 ? clean.substring(0, 100) : clean;
  return '$cut ${queryTail(fame?.range ?? '>=100', now)}';
}
