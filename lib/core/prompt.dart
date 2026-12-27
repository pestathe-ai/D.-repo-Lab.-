import 'license.dart';
import 'repo.dart';
import 'score.dart';

/// Testo del tasto "Copia per Claude".
String claudePrompt(Repo r, Score s) {
  final kind = licenseKind(r.license);
  final rule = switch (kind) {
    LicenseKind.libera =>
      'La licenza (${r.license}) permette di riusare il codice: controllala e dimmi come citare gli autori.',
    LicenseKind.obblighi =>
      'La licenza (${r.license}) impone obblighi: spiegameli e dimmi se conviene riusare il codice o rifarlo da zero.',
    LicenseKind.daLeggere =>
      'La licenza non è riconosciuta: leggila per prima e dimmi cosa permette. Nel dubbio, non riusare il codice.',
    LicenseKind.ispirazione =>
      'Il progetto NON ha una licenza: usalo solo come ispirazione. Progetta un\'app nuova e originale, senza copiare codice, testi, icone, grafica o nome.',
  };
  final why = [for (final x in s.reasons) '- ${x.text}'].join('\n');
  return '''
Vorrei creare un'app Android partendo da questo progetto GitHub.

Progetto: ${r.fullName}
Link: ${r.url}
Descrizione: ${r.description.isEmpty ? '(nessuna)' : r.description}
Linguaggio: ${r.language ?? 'non indicato'} | Stelle: ${r.stars}
Punteggio D. Repo Lab: ${s.total}/100 (${s.verdict})

Indizi automatici, da verificare:
$why

Regola sul codice: $rule

Leggi il progetto e dimmi in italiano, in modo semplice:
1. a cosa serve e per chi sarebbe utile;
2. se esistono già app Android simili e cosa potremmo fare meglio;
3. se può funzionare tutto sul telefono e gratis, senza server;
4. le 3-5 funzioni di una prima versione;
5. se ne vale la pena, sì o no, e perché.
Non iniziare a creare l'app finché non te lo confermo.''';
}
