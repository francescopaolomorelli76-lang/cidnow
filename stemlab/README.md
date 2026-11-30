# StemLab — separazione, mixaggio e mastering per iPhone, iPad e Mac

App nativa SwiftUI (un solo progetto per iOS 17+ e macOS 14+) con quattro sezioni — **Separatore**,
**Mixaggio**, **Mastering**, **Strumenti** — che lavorano **interamente sul dispositivo**:
niente caricamenti, niente account, niente abbonamenti, niente limiti di durata o di download.

## Aspetto
Logo FPM come icona dell'app (iPhone e Mac) e nell'interfaccia; palette viola profondo con sfumature oro e rosse.

## Mixaggio
- Fino a **60 tracce** (multitraccia o stem, qualsiasi formato, anche dentro un **archivio ZIP**), oppure gli stem
  di un brano appena separato.
- **Tre mix in uno**: *Chiarezza*, *Punch* e *Spazio*. Si passa dall'uno all'altro mentre il brano suona, senza
  perdere il punto, e si possono scaricare tutti e tre.
- **Il tuo bilanciamento** (tiene i livelli della tua DAW) oppure **Ricostruito** (livelli da mix finito per ruolo).
- **Mixa con la chat**: «voce più alta», «batteria più incisiva», «meno riverbero sulla chitarra», «sposta le tastiere
  a sinistra», «stereo più ampio», «abbassa un po' il basso», «voce più pulita», «intona la voce», «mix spazio»…
  Ogni passaggio resta nella cronologia con **Annulla** e **Torna qui**.
- **Console a gruppi** (Voci, Batteria e percussioni, Basso, Strumenti, Effetti): regolazione, compressione e riverbero
  del gruppo, stile di compressione (Auto, Morbida, Punch, Serrata), mute/solo; **Esplodi** per i canali delle singole
  tracce: livello, pan, passa-alto, passa-basso, EQ a 4 bande, compressione, mandate di riverbero e **delay
  sincronizzato al tempo**, **carattere analogico**, **noise gate**. Stili di riverbero: stanza, plate, sala, cattedrale.
- **Correzione automatica del pitch** sulle voci: tonalità rilevata (o scelta a mano), intensità, fluidità, tipo di voce.
- Per traccia anche: de-esser, ampiezza con i bassi sempre al centro, inversione di fase, chorus/flanger/phaser/tremolo,
  e il basso che si abbassa a ogni colpo di cassa (sidechain). Riverbero e delay si abbassano mentre canta la voce
  principale e risalgono nelle pause. Controllo mono sul bus. Genere (Pop, Rock, Hip hop, Trap, EDM, Jazz…) che sposta
  i livelli per ruolo. Punti dell'intonazione da correggere con un'intensità propria.
- Loop di una sezione, preset salvabili per il brano successivo.
- «Masterizza»: il mix va al mastering in WAV 32 bit float, senza limiter, con true peak ≤ −1,2 dBTP;
  Chiarezza e Punch partono dalla versione Modern, Spazio da Open.
- Il rendering per l'esportazione usa lo stesso grafo audio dell'ascolto: il file è identico a ciò che senti.

## Mastering
- **Versioni Open, Modern e Impact**, commutabili mentre suona; **salva come nuova versione**, reimposta.
- Preset di livello: Bilanciato (−11,2 LUFS / −1 dBTP), Streaming sicuro (−14 / −1), Streaming forte (−10,5 / −1,5),
  Apple Music (−16 / −1), Club / DJ (−8 / −0,75).
- Avanzato: calore, chiarezza del mix, aria, controllo asprezza, focus vocale, peso dei bassi, pulizia dei medio-bassi,
  ampiezza dei bassi, ampiezza stereo, intensità, recupero, punch/coesione (Aperto, Bilanciato, Incisivo, Denso).
- **Chat**: «alza ancora un po' il basso», «alte più morbide», «voce più chiara», «master più ampio», con annulla.
- Ascolto **in tempo reale** attraverso la catena: EQ (bassi, presenza, aria), ampiezza stereo con bassi in mono,
  compressione, guadagno automatico verso la loudness scelta e **limiter true peak** con anticipo.
- Confronto A/B istantaneo con l'originale, **a pari volume** (così non ti inganna il "più forte = più bello").
- Stili (Bilanciato, Caldo, Brillante, Potente, Delicato) e obiettivi di loudness (Apple Music −16,
  Spotify/YouTube −14, −11, −9, Club −8). Misuratori di loudness, picco e riduzione.
- **Mastering con riferimento**: carica un brano che ti piace e il master ne segue timbro, ampiezza e loudness.
- Esporta in WAV 24/16, Apple Lossless o AAC con il rapporto finale (LUFS, true peak, LRA).

## Strumenti gratuiti
Misuratore LUFS e true peak (EBU R128, con LRA), tonalità e BPM, convertitore audio (anche dall'audio dei video),
vocal remover, da audio a MIDI, da MIDI a WAV (sintetizzatore integrato con batteria GM), de-esser,
rimozione dei click, rimozione delle plosive, enhancer vocale.

## Separatore
- **Separazione in 4 stem** (voce, batteria, basso, altro) o **2 stem** (voce + base strumentale).
  Gli stem sommati ridanno esattamente il brano originale (allineati al campione).
- **Due motori**
  - *Spettrale integrato* (pronto subito, nessun download): HPSS armonico/percussivo con filtri mediani,
    voce dal centro dell'immagine stereo nella banda vocale, basso dalla parte armonica sotto 250 Hz.
    Regolabile (estrazione prudente/bilanciata/aggressiva). Funziona meglio sui brani stereo.
  - *Neurale Core ML*: importa i modelli Open-Unmix convertiti con `tools/convert_openunmix.py`
    per una qualità molto più alta (vedi sotto). Gira su Neural Engine/GPU.
- **Mixer multitraccia**: solo, mute, volume (fino a 150%) e pan per ogni stem, forme d'onda
  con avanzamento, tocco sulla forma d'onda per spostarsi. Preset: Brano completo, Solo voce,
  Karaoke, Batteria + basso, Senza batteria, Senza basso. Il mix viene salvato per ogni brano.
- **Esercitati**: velocità 50–150% senza cambiare intonazione, tonalità ±12 semitoni senza cambiare
  velocità (con la nuova tonalità e il codice Camelot), **loop A-B**, metronomo che segue il brano
  (BPM e primo battito rilevati in automatico, correggibili, tap tempo, ×2 ÷2).
- **Analisi**: BPM e tonalità (con ruota Camelot).
- **Accordi** sincronizzati con la riproduzione (vista semplice o dettagliata, capotasto, copia, tocca un accordo per
  andarci); seguono anche la trasposizione.
- **Esportazione** gratuita: WAV 24/16 bit, Apple Lossless, AAC 256 kbps; stem singoli, mix attuale
  (rispetta solo/mute/volume/pan), traccia clic, **MIDI** (melodia di voce e basso con YIN, batteria su
  cassa/rullante/charleston), tutto in un **ZIP**. Condivisione con il foglio di sistema;
  su Mac i file finiscono in *Download › StemLab*, su iPhone in *File › StemLab › Esportazioni*.
- **Importazione**: MP3, WAV, AIFF, FLAC, M4A/AAC, ALAC e l'audio dei video MP4/MOV;
  pulsante, trascinamento (Mac), «Apri con StemLab» da File/Mail/AirDrop.
- Riproduzione in background su iPhone, scorciatoie da tastiera (spazio, ←/→, L, ⌘O).

## Confronto con i servizi web
| | StemLab | servizi online tipici |
|---|---|---|
| Dove avviene | sul dispositivo | sui loro server (carichi il brano) |
| Account | no | sì per scaricare |
| Download | gratis, illimitati, WAV/ALAC/AAC/MIDI/ZIP | a pagamento |
| Durata massima | nessuna | 15–60 min |
| Loop A-B, volume e pan per stem, mix esportabile | sì | no |
| Funziona offline | sì | no |
| Stem | 4 (o 2) | 6 e oltre |
| Mixaggio e mastering | inclusi, illimitati | abbonamento (≈ 14–18 €/mese) |
| Ascolto del master | in tempo reale, A/B a pari volume | anteprima online |

La qualità della separazione dipende dal motore: quello spettrale integrato è più "artigianale" delle
reti neurali dei servizi online; con i modelli Core ML ci si avvicina molto. Chitarra e piano separati
(6 stem) richiedono un modello a 6 sorgenti (es. HTDemucs 6s), non ancora incluso.

## Compilare
1. Su un Mac con **Xcode 16** apri `stemlab/StemLab.xcodeproj`.
2. Target StemLab › *Signing & Capabilities*: scegli il tuo Team e cambia il Bundle Identifier
   (`com.example.stemlab` → per esempio `it.tuonome.stemlab`).
3. Scegli la destinazione (*My Mac* oppure il tuo iPhone collegato) e premi ▶︎.
   Su iPhone la prima volta: *Impostazioni › Generali › VPN e gestione dispositivi* → autorizza lo sviluppatore.

In alternativa: `brew install xcodegen && cd stemlab && xcodegen` rigenera il progetto da `project.yml`.

L'ottimizzazione del compilatore è attiva anche in Debug: il motore DSP è scritto in Swift e senza `-O`
sarebbe molto più lento.

## Modelli neurali (opzionale, qualità superiore)
```bash
python3 -m venv venv && source venv/bin/activate
pip install "openunmix>=1.2" "coremltools>=7" torch torchaudio
python3 stemlab/tools/convert_openunmix.py
```
Crea `umx_vocals`, `umx_drums`, `umx_bass`, `umx_other` (`.mlpackage`). Importali da
*Impostazioni › Modelli neurali* (l'app li compila e li conserva) oppure trascinali nella cartella
`StemLab/` del progetto per includerli nell'app. Il modello `umxhq` è MIT; `umxl` (migliore) è solo
per uso non commerciale. Lo script non è stato provato in questo ambiente: se la conversione fallisce
per la versione di coremltools/torch, prova `torch==2.2` e `coremltools==7.2`.

## Struttura
```
StemLab/App          avvio dell'app, comandi del Mac
StemLab/Model        Project, Library (separazioni), MixSession (mixaggio), MasteringSession, Router
StemLab/DSP          FFT, separatore, motore spettrale e Core ML, analisi BPM/tonalità, filtri biquad,
                     loudness EBU R128 e true peak, catena di mastering, restauro (de-esser, click, plosive), MIDI → audio
StemLab/Audio        decodifica, lettori multitraccia, lettore del mastering in tempo reale, metronomo, esportazione, MIDI
StemLab/UI           SwiftUI: Separatore, Mixaggio, Mastering, Strumenti, impostazioni
tools/               conversione dei modelli Open-Unmix in Core ML
```
