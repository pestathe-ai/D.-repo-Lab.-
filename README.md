# D. Repo Lab

App Android che trova su GitHub i progetti più adatti a diventare un'app. Un'app Dom Studio.

## Novità v0.4
- **Morphe**: le raccolte di patch per [Morphe](https://github.com/MorpheApp) in classifica, con filtro
  per app, ogni patch spiegata in italiano e il tasto "Aggiungi a Morphe".
- Non sono mostrate le patch che sbloccano funzioni a pagamento, aggirano licenze o barano nei giochi,
  né le raccolte copiate da altre. Il filtro usa regole fisse sul testo: può sbagliare.
- Il punteggio (seguito 40, aggiornamenti 35, numero di patch 25) non misura la sicurezza.

## Novità v0.3
- **Tutto in italiano**: descrizioni e spiegazioni di ogni progetto del catalogo.
- **Cosa fa**: ogni progetto ha una spiegazione presa dal suo README.
- **Skill**: categoria "Skill per Claude" e, per ogni progetto, l'elenco delle skill con a cosa servono.
- La ricerca libera si scrive in italiano: l'app la traduce per GitHub.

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

## Traduzioni
- Catalogo: `tool/translate.py`, con i modelli aperti [OPUS-MT](https://huggingface.co/Helsinki-NLP)
  dell'Università di Helsinki (CC-BY 4.0 / Apache 2.0), eseguiti su GitHub Actions.
- Progetti fuori catalogo: Google ML Kit, sul telefono. Scarica i modelli una volta, circa 30 MB per lingua.

## Limiti
- Le traduzioni sono automatiche: possono contenere errori, soprattutto con i termini tecnici.
- Gli indizi vengono da regole fisse sul testo del README: possono sbagliare, vanno verificati.
- "Non risulta un'app Android" vale solo per il README: controlla sul Play Store.
- La crescita settimanale compare quando il catalogo ha almeno 3 giorni di storico.
- Le ricerche libere sono al massimo 10 al minuto (limite di GitHub): oltre, l'app aspetta.
- GitHub può sospendere gli automatismi giornalieri nei repository senza attività da 60 giorni.

## Sviluppo
Logica in `lib/core/`, test in `test/`. `android/` e `ios/` si generano con `tool/setup_platforms.sh`.
