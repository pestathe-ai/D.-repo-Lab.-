# D. Repo Lab

App Android che trova su GitHub i progetti più adatti a diventare un'app. Un'app Dom Studio.

## Novità v0.2
- **Catalogo giornaliero**: le categorie filtrano all'istante, senza limiti di ricerca.
- **Top 100**: i migliori progetti di qualunque argomento, senza categorie.
- Categorie, notorietà e filtri si accendono e si spengono; le categorie si possono combinare.
- Nella ricerca libera, se GitHub chiede una pausa l'app aspetta e riprova da sola.

## Come funziona
1. Ogni giorno GitHub Actions (`.github/workflows/catalogo.yml`) cerca i progetti di tutte le
   categorie, legge i README, segna le stelle e pubblica l'elenco nel ramo `catalogo`.
2. L'app scarica l'elenco una volta al giorno e lo ordina con un punteggio da 0 a 100:
   interesse (30), salute (20), fattibilità sul telefono (30), spazio libero su Android (20).
3. La ricerca libera guarda il catalogo e poi tutto GitHub (una richiesta per ricerca).
4. Apri un progetto per vedere il perché, salvalo o tocca **Copia per Claude**.

La licenza non cambia il punteggio. I progetti senza licenza sono **Solo ispirazione**:
si riprende l'idea, non il codice.

Gratis, senza account, senza chiavi e senza server: i dati restano sul telefono.

## Limiti
- Gli indizi vengono da regole fisse sul testo del README: possono sbagliare, vanno verificati.
- "Non risulta un'app Android" vale solo per il README: controlla sul Play Store.
- La crescita settimanale compare quando il catalogo ha almeno 3 giorni di storico.
- Le ricerche libere sono al massimo 10 al minuto (limite di GitHub): oltre, l'app aspetta.
- GitHub può sospendere gli automatismi giornalieri nei repository senza attività da 60 giorni.

## Sviluppo
Logica in `lib/core/`, test in `test/`. `android/` e `ios/` si generano con `tool/setup_platforms.sh`.
