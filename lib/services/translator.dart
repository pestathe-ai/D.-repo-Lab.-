import 'package:google_mlkit_translation/google_mlkit_translation.dart';

/// Traduce sul telefono, per i progetti che non sono nel catalogo.
abstract class Translator {
  Future<String> toItalian(String text);
  Future<String> toEnglish(String text);
}

/// Traduttore gratuito di Google che funziona sul telefono (ML Kit).
/// I modelli si scaricano una volta, circa 30 MB per lingua.
class PhoneTranslator implements Translator {
  final _manager = OnDeviceTranslatorModelManager();
  final Map<String, Future<OnDeviceTranslator>> _open = {};

  Future<OnDeviceTranslator> _get(TranslateLanguage a, TranslateLanguage b) {
    final id = '${a.bcpCode}-${b.bcpCode}';
    final f = _open[id] ??= () async {
      for (final l in {a, b}) {
        if (await _manager.isModelDownloaded(l.bcpCode)) continue;
        final ok = await _manager
            .downloadModel(l.bcpCode, isWifiRequired: false)
            .timeout(const Duration(minutes: 3));
        if (!ok) throw StateError('modello ${l.bcpCode} non scaricato');
      }
      return OnDeviceTranslator(sourceLanguage: a, targetLanguage: b);
    }();
    // Se non riesce, la prossima volta si riprova.
    f.then((_) {}, onError: (_) {
      _open.remove(id);
    });
    return f;
  }

  static TranslateLanguage language(String t) {
    bool many(String range) => RegExp('[$range]').allMatches(t).length >= 3;
    if (many(r'\uac00-\ud7af')) return TranslateLanguage.korean;
    if (many(r'\u3040-\u30ff')) return TranslateLanguage.japanese;
    if (many(r'\u4e00-\u9fff')) return TranslateLanguage.chinese;
    if (many(r'\u0400-\u04ff')) return TranslateLanguage.russian;
    return TranslateLanguage.english;
  }

  @override
  Future<String> toItalian(String text) async =>
      (await _get(language(text), TranslateLanguage.italian))
          .translateText(text);

  @override
  Future<String> toEnglish(String text) async =>
      (await _get(TranslateLanguage.italian, TranslateLanguage.english))
          .translateText(text);
}
