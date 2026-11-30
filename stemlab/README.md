# StemLab — separatore di stem per iPhone, iPad e Mac

App nativa SwiftUI (un solo progetto per iOS 17+ e macOS 14+) che divide un brano in stem
**interamente sul dispositivo**: niente caricamenti, niente account, niente limiti di durata o di download.

## Cosa fa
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
StemLab/Model        Project, Library (archivio, pipeline di elaborazione)
StemLab/DSP          FFT, separatore a segmenti, motore spettrale, motore Core ML, analisi BPM/tonalità
StemLab/Audio        decodifica, mixer AVAudioEngine, metronomo, esportazione, MIDI
StemLab/UI           SwiftUI: libreria, lettore/mixer, esercizi, esportazione, impostazioni
tools/               conversione dei modelli Open-Unmix in Core ML
```
