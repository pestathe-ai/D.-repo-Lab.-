/// Cosa si può fare con il codice. Non incide mai sul punteggio.
enum LicenseKind { libera, obblighi, daLeggere, ispirazione }

const _free = {
  'MIT', 'MIT-0', 'Apache-2.0', 'BSD-2-Clause', 'BSD-3-Clause', 'ISC', //
  'Unlicense', '0BSD', 'Zlib', 'CC0-1.0', 'WTFPL', 'BSL-1.0',
};

LicenseKind licenseKind(String? spdx) {
  if (spdx == null) return LicenseKind.ispirazione;
  if (_free.contains(spdx)) return LicenseKind.libera;
  if (RegExp(r'^(A?GPL|LGPL|MPL|EPL|EUPL|OSL)').hasMatch(spdx)) {
    return LicenseKind.obblighi;
  }
  return LicenseKind.daLeggere;
}

extension LicenseText on LicenseKind {
  String get label => switch (this) {
        LicenseKind.libera => 'Codice riusabile',
        LicenseKind.obblighi => 'Riusabile con obblighi',
        LicenseKind.daLeggere => 'Licenza da leggere',
        LicenseKind.ispirazione => 'Solo ispirazione',
      };

  String get explanation => switch (this) {
        LicenseKind.libera =>
          'Puoi riusare il codice, anche in un\'app a pagamento, citando gli autori e la licenza.',
        LicenseKind.obblighi =>
          'Puoi riusare il codice, ma se distribuisci l\'app di solito devi pubblicare anche le tue modifiche o tutto il codice.',
        LicenseKind.daLeggere =>
          'La licenza non è tra quelle comuni: leggila su GitHub prima di riusare il codice.',
        LicenseKind.ispirazione =>
          'Nessuna licenza trovata: il codice non si può copiare. Puoi riprendere l\'idea e creare un\'app nuova, con codice, testi, icone e nome tuoi.',
      };
}
