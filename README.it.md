# <a href="https://github.com/mdrzn/voicebar/releases"><img align="right" height="20" src="https://img.shields.io/github/downloads/mdrzn/voicebar/total?color=2ea44f" alt="Download delle release"></a> <a href="README.it.md" title="Italiano"><img align="right" width="22" height="22" src="https://github.githubassets.com/images/icons/emoji/unicode/1f1ee-1f1f9.png?v8" alt="IT"></a><a href="README.md" title="English"><img align="right" width="22" height="22" src="https://github.githubassets.com/images/icons/emoji/unicode/1f1ec-1f1e7.png?v8" alt="EN"></a>&nbsp; VoiceBar

VoiceBar ti avvisa quando Codex o Claude Code finiscono, anche mentre lavori in un’altra finestra. Si trova nella barra dei menu del Mac e può leggere ad alta voce le nuove risposte abbassando per un attimo la musica.

[**Scarica VoiceBar per macOS**](https://github.com/mdrzn/voicebar/releases/latest/download/VoiceBar.zip) · [Rilasci](https://github.com/mdrzn/voicebar/releases) · [Voce opzionali](#optional-voices)

<img src="docs/panel.png" alt="VoiceBar con sorgenti locali, velocità di riproduzione e attenuazione degli altri suoni" width="346"> <img src="docs/models.png" alt="Gestione dei modelli Phonon" width="346">

## Primi passi

1. Su macOS 14 Sonoma o versioni successive, estrai l'archivio scaricato, sposta VoiceBar nella cartella Applicazioni e aprilo. La versione universale supporta Apple Silicon e Intel. Non sono necessari Python o strumenti di sviluppo per la voce predefinita.
2. L'app è firmata ad hoc e non è stata certificata da Apple. Se macOS non può verificare lo sviluppatore, controlla che tu abbia scaricato il rilascio ufficiale e verifica il suo SHA-256. Se ti fidi di esso, apri **Impostazioni di sistema → Privacy e sicurezza → Apri comunque**, poi conferma. [Istruzioni di Apple](https://support.apple.com/en-us/102445)
3. Clicca l'icona dell'onda sonora nella barra dei menu. Attiva uno o entrambi gli assistenti, prova la voce con ▶ e seleziona **Inizia ad ascoltare**. Invia un nuovo prompt in una sessione CLI locale.

**Avvisi** annuncia il nome dell’assistente e l’evento. **Leggi risposte** legge la risposta finale ripulita. Con ⌥⌘J interrompi la riproduzione e svuoti la coda, se la scorciatoia è disponibile. Il blocco dello schermo ferma la riproduzione e cancella l’ultima risposta. Il pannello segue la lingua del Mac e supporta italiano e inglese.

Il volume degli altri suoni si abbassa e poi risale in 150 ms per ciascuna transizione. VoiceBar usa una funzione non documentata di Core Audio quando disponibile. Il risultato dipende dal dispositivo e dalla versione di macOS. Il volume hardware resta invariato.

<a id="optional-voices"></a>

## Voci opzionali

VoiceBar inizia con la voce locale di macOS. Non è necessario un account o un download aggiuntivo per questa opzione.

### Phonon

Clicca **Modelli vocali** per scegliere una lingua. L'app include il [runtime ptts 0.9.0](https://github.com/gradium-ai/xn-ptts/releases/tag/v0.9.0). I file modello sono opzionali e scaricati separatamente.

| Modello | Lingue | Scarica | Licenza |
| --- | --- | --- | --- |
| [Phonon 40M Italiano](https://huggingface.co/gradium/phonon-40m-it) | Italiano | 75,2 MB | [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/) |
| [Phonon 40M Multilingue](https://huggingface.co/gradium/phonon-40m-multilingual) | Inglese, Francese, Tedesco, Spagnolo, Portoghese | 75,2 MB condiviso | [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/) |

1. Apri il link del modello nel pannello, accedi a Hugging Face e accetta le sue condizioni di accesso. Rispetta le restrizioni non commerciali di Gradium.
2. Crea un [token di lettura](https://huggingface.co/settings/tokens) con accesso al repository selezionato (gated). Incollalo nel campo sicuro e clicca **Scarica e usa**. VoiceBar utilizza il token solo per quel download e non lo salva nelle preferenze o nel Keychain.
3. VoiceBar scarica i pesi Q8 fissati, i file del tokenizer, la voce predefinita e la configurazione, poi verifica ogni file prima dell'attivazione. Premi ▶ per ascoltare un test. La sintesi avviene localmente. La selezione della lingua cambia la voce e le frasi di avviso, ma non traduce le risposte dell'assistente.
4. Per cambiare lingua, riapri **Modelli vocali** e seleziona **Usa voce** per i pacchetti installati. Il pulsante spazzolino elimina l'intero pacchetto condiviso dopo la conferma. Rimuovere il pacchetto attivo ripristina la voce di macOS.

I file gestiti risiedono in `~/Library/Application Support/io.github.mdrzn.VoiceBar/Models`. Per un'installazione manuale, seleziona Phonon, importa una cartella locale con `config.json`, `tokenizer.json`, `tokenizer.model`, `default-voice.safetensors` e `model.q8.gguf`, poi scegli la lingua corrispondente. Le cartelle importate rimangono sotto il tuo controllo.

### Motori esterni

- **Kokoro / Personalizzato** accetta un eseguibile locale. Riceve una frase UTF-8 in ingresso standard e un percorso assoluto WAV di uscita come unico argomento. Esce con zero dopo aver chiuso il WAV. L'[esempio Kokoro italiano](examples/kokoro-it) richiede un ambiente Python fratello chiamato `.venv` e entrambi i file locali del modello descritti nella [configurazione kokoro-onnx italiana](https://github.com/thewh1teagle/kokoro-onnx/blob/main/examples/italian.py). Rendi lo script eseguibile e selezionalo in VoiceBar. Questo adattatore sperimentale avvia un processo per frase.

## Privacy e limitazioni

Dopo l’avvio dell’ascolto, VoiceBar legge i nuovi eventi nei registri locali delle sessioni abilitate in `~/.codex/sessions` e `~/.claude/projects`. Ignora la cronologia precedente. Formati ed eventi disponibili dipendono dalla versione delle CLI. Un avviso può indicare la fine di un turno, una richiesta di input o di autorizzazione oppure un errore supportato. Verifica a parte l’esito dell’intero lavoro.

La pulizia del testo può essere imperfetta. La modalità di lettura integrale può pronunciare anche dati sensibili. Negli spazi condivisi usa la modalità Avvisi. La coda e l’ultima risposta rimangono in memoria. I file audio temporanei vengono rimossi dopo la sintesi e gli eventuali residui al successivo avvio. Il testo passato alla CLI di Phonon come argomento del processo può essere visibile a chi ispeziona i processi locali. Scegli solo programmi affidabili. Un programma esterno può accedere al testo e usare la rete autonomamente.

Sparkle controlla GitHub per aggiornamenti quotidianamente. Sia il feed degli aggiornamenti che lo ZIP sono firmati. I riavvii automatici attendono almeno 30 secondi di inattività dell'utente con il pannello chiuso e la riproduzione inattiva. Modifica queste opzioni nelle Impostazioni.

## Compilazione

Con gli Apple Command Line Tools installati, esegui `./build.sh` o `./build.sh --universal`. Lo script recupera le release di Sparkle e ptts con checksum fissato. Per un fork, sostituisci l'identificativo del bundle, aggiorna il feed e la chiave di firma prima di distribuire i build. Lo script di mantenimento `./prepare-release.sh` esegue i test e imballa il codice sorgente commitment utilizzando una chiave di firma conservata nel Keychain.

## Licenza

[GNU AGPL versione 3 solo](LICENSE) per VoiceBar. [Sparkle](https://github.com/sparkle-project/Sparkle) mantiene la propria licenza, inclusa nell'app. L'eseguibile ptts incluso è disponibile sotto MIT o Apache-2.0. I pesi del modello e le voci sono distribuiti separatamente secondo i rispettivi termini.
