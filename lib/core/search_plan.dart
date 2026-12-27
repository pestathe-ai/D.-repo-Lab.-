class Category {
  final String id;
  final String label;
  final List<String> topics;
  const Category(this.id, this.label, this.topics);
}

const categories = [
  Category('produttivita', 'Produttività', ['productivity', 'todo', 'note-taking']),
  Category('documenti', 'Documenti e PDF', ['pdf', 'ocr', 'markdown-editor']),
  Category('foto', 'Foto e video', ['image-editor', 'photo-gallery', 'video-editor']),
  Category('musica', 'Audio e musica', ['music-player', 'audio', 'podcast']),
  Category('salute', 'Salute e sport', ['fitness', 'health', 'habit-tracker']),
  Category('soldi', 'Soldi', ['personal-finance', 'expense-tracker', 'budget']),
  Category('casa', 'Casa e cucina', ['recipes', 'inventory', 'home-automation']),
  Category('studio', 'Studio', ['flashcards', 'language-learning', 'education']),
  Category('viaggi', 'Viaggi e mappe', ['travel', 'maps', 'gps']),
  Category('utilita', 'Utilità', ['qrcode', 'file-sharing', 'calculator']),
  Category('ia', 'IA', ['speech-recognition', 'on-device-ai', 'image-generation']),
  Category('giochi', 'Giochi', ['puzzle-game', 'chess', 'browser-game']),
];

enum Fame {
  gemme('Gemme nascoste', '100..2000'),
  medi('Conosciuti', '2000..15000'),
  famosi('Famosi', '>15000'),
  tutti('Tutti', '>100');

  final String label;
  final String range;
  const Fame(this.label, this.range);
}

String _day(DateTime d) => d.toIso8601String().substring(0, 10);

/// Una query per argomento, oppure una sola per la ricerca libera.
List<String> buildQueries({
  Category? category,
  String text = '',
  required Fame fame,
  required DateTime now,
}) {
  final since = _day(now.subtract(const Duration(days: 365)));
  final tail = 'stars:${fame.range} pushed:>$since archived:false';
  // Solo parole: niente operatori di ricerca scritti per sbaglio.
  final clean = text
      .replaceAll(RegExp(r'[^\p{L}\p{N}\s-]', unicode: true), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (clean.isNotEmpty) {
    final cut = clean.length > 100 ? clean.substring(0, 100) : clean;
    return ['$cut $tail'];
  }
  return [for (final t in category?.topics ?? const <String>[]) 'topic:$t $tail'];
}
