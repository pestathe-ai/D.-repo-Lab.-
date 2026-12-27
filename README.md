# D. Repo Lab

App Android che trova su GitHub i progetti più adatti a diventare un'app. Un'app Dom Studio.

## Come funziona
1. Scegli una categoria o cerca con parole tue (meglio in inglese) e un livello di notorietà.
2. L'app cerca su GitHub, legge i README dei primi 40 progetti e dà un punteggio da 0 a 100:
   interesse (30), salute (20), fattibilità sul telefono (30), spazio libero su Android (20).
3. Apri un progetto per vedere il perché, salvalo nei preferiti o tocca **Copia per Claude**.

La licenza non cambia il punteggio. I progetti senza licenza sono **Solo ispirazione**:
si riprende l'idea, non il codice.

Gratis, senza account, senza chiavi e senza server: i dati restano sul telefono.

## Limiti
- Gli indizi vengono da regole fisse sul testo del README: possono sbagliare, vanno verificati.
- "Non risulta un'app Android" vale solo per il README: controlla sul Play Store.
- La crescita settimanale compare dopo almeno 3 giorni tra due ricerche dello stesso progetto.
- GitHub permette 10 ricerche al minuto; una categoria ne usa 3.

## Sviluppo
Logica in `lib/core/`, test in `test/`. `android/` e `ios/` si generano con `tool/setup_platforms.sh`.
