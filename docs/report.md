# AudioSense report: course topics, results and related work

AudioSense is a research prototype that turns official medicine leaflet text into short, listenable spoken
answers and verifies the spoken prescription facts before playback. It is submitted for a university Speech and
Audio Processing course. The contribution is **not** a new TTS architecture, state-of-the-art naturalness or
clinical validation. It applies and evaluates existing speech methods for safety-critical medication
instructions: meaning-driven word-level prosody, round-trip speech verification, engine/pronunciation
comparison, and a human-evaluation package for comprehension and naturalness. Measured results are in
[results_summary.md](results_summary.md) and the per-phase result documents; the literature check is in
[related_work.md](related_work.md).

## 1. Mapping to course topics

| Course topic | Where it appears in AudioSense | What is measured / reported |
|---|---|---|
| TTS pipeline: text frontend (normalization, G2P), acoustic model, vocoder | Phase 2 parser + normalizer (`parse_prescription`, `normalize_text`, `render_dose_sentence`); Phase 5 FastSpeech 2 + HiFi-GAN and Kokoro adapters; Phase 6 engine comparison | Parser critical errors 3.7 % hand / 5.0 % generated first run; normalizer tests and word-level slot index; 53-word drug lexicon; calibration and CER/WER/UTMOS tables |
| Neural TTS: WaveNet, SampleRNN, DeepVoice, Tacotron, FastSpeech 2 variance adaptor | Phase 5 uses FastSpeech 2 (LJSpeech, SpeechBrain) with HiFi-GAN; Kokoro-82M as a modern reference | Duration control through the variance adaptor; pitch/energy realized on the waveform after measuring non-monotone model predictors; calibration ranges and error table; architecture/parameter table |
| Grapheme-to-phoneme: dictionary + G2P, DeepVoice analogy | Versioned `data/lexicon_v1.json` (IPA, ARPAbet, respelling) with misaki/espeak_ng fallback; FastSpeech 2 phoneme input | Lexicon covers all 50 drugs (53 words), CMUdict agreement 24/31 on ordinary words; pronunciation comparison shows no gain of this lexicon over fallback because of shared source |
| Prosody: explicit duration, F0, energy | Engine-independent planner (`plan_words`, slots → roles) and Phase 5/6 realization; forced alignment evaluation | Calibrated usable ranges: duration 0.6-1.5, pitch -1..2 st, energy -6..6 dB; per-role F0/duration/energy; F0 std/skew/kurtosis, DTW F0 and energy MAE |
| wav2vec 2.0: self-supervised pretraining, CTC fine-tuning, forced alignment | `facebook/wav2vec2-base-960h` (LibriSpeech 960h CTC) used for greedy transcription, targeted slot CTC scoring and Viterbi forced alignment | CTC forward log-likelihoods against confusion sets; forced-alignment word boundaries; limits on synthetic speech/drug names (62.5 % clean false alarms, drug WER 1.0 in quality set) |
| Whisper comparison model | `openai/whisper-large-v3-turbo` transcription check and quality comparison | Clean false alarms 0/8; detection by error type; lower CER/WER than wav2vec 2.0 on the quality set |
| Quality evaluation: MOS, CMOS/side-by-side, MUSHRA | Phase 6 UTMOS22 predicted naturalness; Phase 8 human form with MOS 1-5 anchors, 95 % CIs, side-by-side preference with sign test, duplicate attention check; MUSHRA optional and not implemented | No human data collected yet; package and analysis script are ready. UTMOS-human MOS correlation is computed by the analysis script once responses exist |
| Public datasets: LJSpeech, LibriTTS, Common Voice | FastSpeech 2/HiFi-GAN pretrained on LJSpeech; wav2vec 2.0 on LibriSpeech; Whisper large-v3-turbo is a multi-domain weakly supervised model; patient text from PlainPairs/openFDA/DailyMed | LJSpeech-trained checkpoints render synthetic speech on this machine; LibriSpeech CTC impacts synthetic speech as noted above. LibriTTS and Common Voice were not used in this project |

## 2. System components

### 2.1 Text frontend and G2P

The frontend is the Phase 2 prescription parser plus the normalizer. The parser extends ParseRx with US and
Latin shorthand rules (`tid`, `bid`, `3 dd 1`, Roman numerals, meal timing) and outputs a validated
`ParsedPrescription` JSON (drug, strength, dose amount/unit, form, frequency, period, timing, as-needed, duration,
confidence, issues). The normalizer expands abbreviations and numbers into spoken words and attaches a word-level
slot (`drug_name`, `dose_amount`, `unit`, `frequency`, `timing`, `warning_term`, `none`), which drives both
prosody planning and the web UI highlight.

For G2P, the drug-name lexicon is a phoneme dictionary with IPA, stress-marked ARPAbet, syllables and respelling,
mirroring the dictionary-plus-G2P design discussed in DeepVoice. FastSpeech 2 takes stressless ARPAbet (the
checkpoint uses a 40-token inventory) and misaki/espeak_ng is the fallback for out-of-lexicon words. The lexicon
was built from the same misaki/espeak_ng routing used by the runtime fallback; therefore the Phase 6
pronunciation test found the lexicon condition identical to no intervention (`no_intervention`) for FastSpeech 2
(Whisper CER 0.2629, drug CER 0.4712 for both), while respelling substitution made both engines worse. This is a
limitation of the current lexicon source, not evidence that a reviewed lexicon cannot help.

### 2.2 TTS models and prosody realization

**FastSpeech 2 + HiFi-GAN (controllable engine).** `speechbrain/tts-fastspeech2-ljspeech` (Apache-2.0) has a
4-layer transformer encoder/decoder, a variance adaptor with duration, pitch and energy predictors, a length
regulator and a postnet; `speechbrain/tts-hifigan-ljspeech` is the matching neural vocoder on the LJSpeech mel
contract (80 mel bands, hop 256 at 22.05 kHz). The model was trained on LJSpeech; the checkpoint is loaded
without its broken `soundchoice-g2p` front end because transformers 5 removed `BertTokenizer.encode_plus`.
Compared with Tacotron (autoregressive decoder with attention), FastSpeech 2 is non-autoregressive and predicts
durations for parallel mel generation; HiFi-GAN replaces the WaveNet/autoregressive waveform decoder with a
feed-forward GAN generator. The implementation uses the variance adaptor for **duration** (scaling predicted
per-token frames, respecting the mel-frame contract), and uses **waveform phase-vocoder pitch shifting** and
**smoothed waveform gain** for pitch and energy instead of the model predictors: the checkpoint's own pitch
predictor moved median F0 by only 0.35 semitones non-monotonically and its energy predictor was non-monotonic in
loudness, so those predictors were not used. This is a deliberate deviation from the prompt's "before the length
regulator" realization description; the signal-level controls are calibrated and reported honestly.

**Kokoro-82M (quality reference).** `hexgrad/Kokoro-82M` with voice `af_heart` (Apache-2.0, 81.8 M parameters,
327 MB checkpoint, 24 kHz resampled to 22.05 kHz) is a StyleTTS2-family model with an ISTFTNet decoder. It has no
word-level phoneme/duration/pitch/energy interface, so only text-level speed per clause and pauses were mapped
(usable duration ratio 0.6-1.5, max error 0.080). It serves as the modern reference for naturalness and
intelligibility, not as the controllable path.

**Calibration and prosody evaluation.** Every control was swept before use; the usable ranges were duration
0.6-1.5, pitch -1..2 semitones and energy -6..6 dB for FastSpeech 2, all monotone within tolerance (max errors
0.021, 0.100 and 0.024). In the demo script the planned render lengthened dose, warning and other words and
reduced energy MAE to the Kokoro reference from 13.34 to 5.29 dB, with a small DTW F0 change (0.924 -> 0.890
semitones); timing-word duration did not increase in the forced-alignment measurement. UTMOS22 predicted
naturalness was lower for planned than flat FastSpeech 2 (2.875 vs 3.539), while Whisper WER was lower
(0.0282 vs 0.0955); the human study is needed to resolve this naturalness/comprehension trade-off.

### 2.3 ASR and round-trip verification

`facebook/wav2vec2-base-960h` is a wav2vec 2.0 model fine-tuned with CTC on LibriSpeech 960h. AudioSense uses it
as (a) a greedy CTC transcription check, (b) a targeted CTC scorer over forced-aligned slot regions comparing
the expected phrase with confusable alternatives (sound-alike numbers, neighbour doses/frequencies, opposite
meal timing, similar drug names), and (c) a Viterbi forced aligner for word boundaries and prosody measurement.
`openai/whisper-large-v3-turbo` is the encoder-decoder comparison transcription model. A per-slot decision
rule was tuned on 4 development prescriptions (240 candidate rule/margin/threshold combinations) and frozen as
`whisper_and_ctc` (CTC margin -5.0 nats, drug threshold 0.60). On the held-out 8 clean + 48 error clips the
combined rule had 0/8 clean false alarms and detected wrong digits 8/8, confusable numbers 7/8, swapped
frequency 8/8, flipped meal timing 8/8, dropped timing 8/8 and wrong drug 7/8. The base-960h model was weak on
synthetic speech and drug names (62.5 % clean false alarms, drug WER 1.0 in the quality set) and is therefore
not part of the combined gate; this is reported as a limitation. The application wires this gate into
`/synthesize`: planned -> one conservative flat regeneration -> template-only render -> blocked with no audio.

### 2.4 Application

The FastAPI application serves the same notebook code in app mode (`AUDIOSENSE_APP=1`) with `/parse`, `/ask`,
`/synthesize`, `/verify`, `/health`, `/sources/...` and a self-contained web page. Dose text comes only from the
parser template; high-risk questions and unknown drugs return fixed safety messages; the LLM generation path is
optional and was not configured in this environment, so answerable-topic questions currently return a fixed safe
message plus the parse template. Measured local app-mode startup was 185.9 s with cached data/weights (models are
loaded in the notebook); warm dose-only `/synthesize` + verification was 0.71 s in-process (1.57 s for a real
HTTP overdose-referral request including localhost overhead), and cold model loading added 14.76 s on the first
real-HTTP synthesis. Docker files are provided but were not built or run because Docker was unavailable on the
development machine (see [phase7_results.md](phase7_results.md)).

### 2.5 Evaluation

Objective evaluation covers every suite item available without external keys: parser error rates, retrieval
Recall@3 variants, groundedness-checker acceptance on known-answer sentences, control calibration, prosody
metrics (F0 std/skew/kurtosis, DTW F0, energy MAE, per-role forced-alignment table), pronunciation comparisons
across all 50 drugs, engine quality (CER/WER from both ASR models, UTMOS22, RTF, time-to-first-audio, parameter
count/checkpoint size), verification detection/false alarms by error type, and API latency. The **human
evaluation package** (Phase 8) adds a within-subject, randomized-order lite form comparing flat vs planned and
reading vs listening on 4 medicines: clickable four-option recall of dose, timing and a warning (primary outcome),
MOS naturalness 1-5 with anchor descriptions and 95 % t-based confidence intervals, 4 side-by-side preference
pairs with exact sign tests, attention checks (duplicate trial consistency and straight-line detection), and
UTMOS-human MOS / recall-MOS correlations. Multiple-choice recall is cued recognition rather than free recall;
a full 6-item free-text variant remains available. MUSHRA is optional and not implemented. No participant data
have been collected yet, so no human results are claimed.

## 3. Relation to prior work

The literature check in [related_work.md](related_work.md) covers word-level prosody and emphasis control,
ASR-based checking of synthesized speech, likelihood comparison against confusable alternatives, and
comprehension of synthetic health information. The closest references and how this work is positioned:

- **Word-level prosody.** FastSpeech 2 (Ren et al., ICLR 2021, arXiv:2006.04558) supplies inference-time
  variance controls; Seshadri et al. (arXiv:2110.03012), Raitio et al. (ICASSP 2022, arXiv:2110.02952), Joly et
  al. (SSW 2023, arXiv:2307.07062), Zhong et al. (Interspeech 2023, arXiv:2305.12107), ProTTS (Aluru & Yarra,
  arXiv:2611.19832, 2026) and Ould Ouali et al. (ICNLSP 2025, arXiv:2508.17494) study emphasis, learned/unsupervised
  stress or SSML prosody control. AudioSense does not propose a new control mechanism; it derives which words to
  slow or emphasize from a structured prescription parse (dose, frequency, timing, warning) and evaluates the
  result for medication instructions. Its SSML serializer is only a future-engine interface, matching the
  text-level SSML baseline evaluated by Ould Ouali et al.
- **ASR-based verification.** Inference-time ASR selection of TTS candidates already exists (Best-of-N with an ASR
  verifier; Yu & Kang, arXiv:2607.08256, 2026). Seed-TTS evaluation uses Whisper WER (ByteDance), and
  PashtoTTS-Bench (arXiv:2605.26978) and Lost in Speech (arXiv:2608.24707) document round-trip pitfalls and
  hallucination detection. AudioSense does not claim the online gate itself as new; it applies verification per
  fact of a prescription record, adds targeted CTC scoring of expected values versus confusable alternatives in
  the GOP tradition (Witt & Young, 2000), uses two ASR families, and evaluates detection and false alarms per
  injected error type.
- **Confusable scoring.** Goodness of Pronunciation (Witt & Young, 2000), wav2vec 2.0 mispronunciation detection
  (Shahin et al., arXiv:2311.07037) and CTC keyword spotting (KFC-KWS, arXiv:2606.10365) motivate likelihood
  comparisons; AudioSense uses slot-level confusion sets built from the prescription rather than phone-level
  scoring.
- **Comprehension of synthetic health information.** Wolters et al. (JAMIA 2015, PMID 25080534), DiDonato &
  Surprenant (Frontiers in Psychology 2015) and Habibullah et al. (2026) motivate listening comprehension for
  older/low-vision users; Hjuler et al. (arXiv:2611.40840, 2026) is closest to the reading/listening style
  comparison. AudioSense's contribution is applying these questions to a verified, meaning-driven prosody plan
  and a controlled human-evaluation package; results are pending data collection.

## 4. Limitations, deviations and open questions

- **Research prototype, not medical advice or clinical validation.** Leaflet text and prescription parsing can
  be wrong; the app always displays the transcript, sources and disclaimer, and the safety messages are fixed.
- **Human evaluation not yet run.** No recall, MOS, preference or correlation numbers exist; the package is
  ready and must be executed with ethics/consent and participant recruitment. MUSHRA is omitted (optional).
- **Lexicon quality.** Machine G2P entries are unreviewed; the current espeak_ng-derived lexicon did not improve
  ASR intelligibility over fallback and produced poor pronunciations for some drug names (for example
  citalopram). Clinical/phonetic review or a better G2P source is needed.
- **wav2vec 2.0 base checkpoint limits.** It is weak on synthetic FastSpeech 2 speech and drug names; a larger
  CTC checkpoint or stronger drug-name scoring should be evaluated. The combined rule still missed two held-out
  error cases (eighteen/eighty and venlafaxine/desvenlafaxine).
- **Prosody realization differs from the prompt.** Duration uses FastSpeech 2's variance-adaptor frames, but pitch
  and energy are waveform post-processing because the checkpoint's predictors were non-monotone. The timing-word
  duration increase was not observed in the forced-alignment measurement.
- **LLM generation path unmeasured.** No API key/experiment model was configured, so grounded generation latency,
  dose-leakage and hallucination rates with a real LLM are not measured; the retrieval/checker pieces are.
- **Docker unverified** (no Docker binary in the development environment) and **streaming synthesis not
  implemented** (time to first audio = full clip).
- **Data and licenses.** Raw leaflet text, model weights, audio and results stay git-ignored; see
  [LICENSES.md](../LICENSES.md) for PlainPairs/openFDA/DailyMed, ParseRx, LJSpeech, models and libraries.

## 5. Reproducibility

The whole project lives in `AudioSense.ipynb`. `AUDIOSENSE_CI=1 jupyter nbconvert --to notebook --execute
AudioSense.ipynb` runs lint-compatible tests without downloads; the normal full run downloads PlainPairs/ParseRx
and model weights and writes versioned `results/phase*_*` folders. Commands for the local API/app mode and Docker,
the endpoints and environment variables are in the [README](../README.md) and
[phase7_results.md](phase7_results.md). Human-evaluation package generation and analysis instructions are in
[phase8_results.md](phase8_results.md).
