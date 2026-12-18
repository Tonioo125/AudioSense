# Phase 5 results

Measured by `AudioSense.ipynb`, part "Phase 5" (seed 1234). Raw outputs are in the git-ignored
`results/phase5_speech/20261217T040026Z_f49a665dd0/` folder. The speech audio was regenerated after the Phase 6
phoneme-token fix described under Deviations.

**Status.** All five Phase 5 pieces are built and tested locally: the controllable FastSpeech 2 + HiFi-GAN engine,
the Kokoro-82M quality reference, the 50-drug lexicon, the prosody planner and the realization layer (word-level
duration/pitch/energy control, pauses, SSML serializer, audio cache and 22.05 kHz / -20 LUFS output). The full
non-CI notebook run passed 99/99 tests (including Phase 6) with no skips. **No listening test has been done yet**,
the lexicon pronunciations are machine generated and unreviewed (`reviewed: false`), and there is no SSML-capable
engine configured.

> **Update 2026-12-19: re-run on 300 medicines.** In the full run of 2026-12-19 (RTX 4070 Laptop GPU, torch 2.11.0+cu126) calibration is unchanged in shape (all axes monotone; FastSpeech 2 pitch max error 0.318 st, within the 0.40 tolerance). Since 2026-12-18 the app speaks with Kokoro in the `apothecary` delivery (`af_heart`, speed 0.9, whole-sentence rendering, smooth joins) and the lexicon is `data/lexicon_v3.json` (MedlinePlus). **Kokoro speed floor:** below its base speed Kokoro adds a vowel before the first word ("a levocetirizine"), so delivery never renders slower than `min_speed_ratio` × base speed (1.0); the slowing that is skipped becomes a pause of up to `max_hold_ms` (400 ms). New raw outputs: `results/phase5_speech/20261218T210154Z_9bd498b259/`. The notebook now runs 132 tests.

**Environment of this run.** Windows 11 (`Windows-11-10.0.26300-SP0`), Python 3.12.10, CUDA device
`NVIDIA GeForce RTX 3050 6GB Laptop GPU`, torch 2.11.0+cu130, torchaudio 2.11.0+cu130, speechbrain 1.1.2,
kokoro 0.9.4, misaki 0.9.4, soundfile 0.14.0, pyloudnorm 0.1.1, praat-parselmouth 0.4.7, HyperPyYAML 1.2.3,
transformers 5.27.1, espeakng-loader 0.2.4, spacy 3.8.21. `requirements-speech.txt` pins CPU wheels
(torch 2.15.0+cpu, torchaudio 2.11.1+cpu, pyloudnorm 0.2.0, ...); those pins were not installed in a clean
environment for this run (torchaudio 2.11.1+cpu metadata only requires `torch>=2.11`).

## Engines verified

Each engine was loaded and rendered the three-sentence demo script (`script_flat.wav`, `script_planned.wav`,
`script_kokoro.wav` in the run folder). Every output is resampled to 22.05 kHz before metrics.

| Engine | Model id | Revision | License | Local source | Native rate | Verified render |
|---|---|---|---|---|---|---|
| FastSpeech 2 | `speechbrain/tts-fastspeech2-ljspeech` | `c50d854a2b3f6be0e08b694c67a92ca56228de18` | Apache-2.0 | git-ignored `models/speechbrain/tts-fastspeech2-ljspeech/` | 22050 Hz | `script_planned.wav`: 12.707 s, -20.01 LUFS, peak 0.794 |
| HiFi-GAN | `speechbrain/tts-hifigan-ljspeech` | `17fbdc3aae35b81e1554111fa54eab5f2b70cedb` | Apache-2.0 | git-ignored `models/speechbrain/tts-hifigan-ljspeech/` | 22050 Hz | vocoder paired with FastSpeech 2 in both renders |
| Kokoro-82M (`af_heart`) | `hexgrad/Kokoro-82M` | `f3ff3571791e39611d31c381e3a41a3af07b4987` | Apache-2.0 | `models/kokoro/` or pinned HF cache; **not present locally**, so weights came from the HF cache | 24000 Hz | `script_kokoro.wav`: 12.410 s, -20.02 LUFS, peak 0.999 |

Intelligibility of the regenerated FastSpeech 2 audio is measured separately in `docs/phase6_results.md`: a
fixed phoneme-stress bug (below) previously sent every stressed vowel to an unknown-token embedding.

## Lexicon

`data/lexicon_v1.json` (version `v1`) is committed with **53 entries** covering all **50 supported drugs**
(52 drug words, including the words of the two multi-word names `losartan and hydrochlorothiazide` and
`mycophenolate mofetil`, plus the connector `and`). Every entry has IPA, stress-marked ARPAbet, syllables,
a respelling, `source` and `reviewed`. Sources: **44 `espeak_ng`** and **9 `misaki`**; **all 53 have
`reviewed: false`**. All stressless phones are in the 40-token FastSpeech 2 vocabulary (tests pass), and the
r-coloured IPA vowels `ɜɹ` / `ɜːɹ` are converted to a single `ER` (for example `sertraline` ->
`S ER1 T R AH0 L AY2 N`, `SERT-ruh-lyn`).

**CMUdict cross-check.** On 31 common words (the probe vocabulary and leaflet words below), misaki G2P
converted with the same IPA -> ARPAbet rules agreed exactly (stress-stripped) with CMUdict's first
pronunciation on **24/31 words (77.4 %)**. Mismatches:

| Word | Our ARPAbet (stressless) | CMUdict |
|---|---|---|
| after | AE F T AH R | AE F T ER |
| doses | D OW S IH Z | D OW S AH Z |
| temperature | T EH M P R AH CH AH R | T EH M P R AH CH ER |
| your | Y UH R | Y AO R |
| doctor | D AA K T AH R | D AA K T ER |
| before | B AH F AO R | B IH F AO R |
| water | W AO T AH R | W AO T ER |

Most mismatches are r-coloured `AH R` vs `ER` or a vowel difference; they do not affect consonant/vowel
symbol validity. The check is reproduced by `test_lexicon_cmudict_agreement` when NLTK's `cmudict` corpus is
available (skipped otherwise).

## Control calibration

Probe sentence: "Take fifty milligrams twice a day after meals." Every requested value was rendered and
measured; values below are rounded (full precision in `calibration.json`).

| Engine | Axis | Unit | Requested -> measured | Usable range | Max abs error | Tolerance | Monotone |
|---|---|---|---|---|---|---|---|
| fastspeech2 | duration | ratio | 0.6->0.6154, 0.8->0.8148, 1.0->1.0000, 1.2->1.1855, 1.5->1.4792 | 0.6..1.5 | 0.021 | 0.10 | yes |
| fastspeech2 | pitch | semitones | -1.0->-0.930, -0.5->-0.551, 0->0.000, 0.5->0.400, 1.0->0.916, 1.5->1.450, 2.0->1.909 | -1..2 | 0.100 | 0.40 | yes |
| fastspeech2 | energy | dB | -6->-5.976, -3->-2.991, 0->0.000, 3->2.994, 6->5.990 | -6..6 | 0.024 | 1.0 | yes |
| kokoro | duration | ratio | 0.6->0.6090, 0.8->0.8647, 1.0->1.0000, 1.2->1.1203, 1.5->1.5188 | 0.6..1.5 | 0.080 | 0.10 | yes |

- **Pitch curve.** The waveform shifter input is mapped from measured anchors: realized semitones
  `[-0.930, -0.475, 0.0, 0.640, 1.089, 1.813, 2.116]` correspond to shifter inputs
  `[-1.0, -0.5, 0.0, 0.5, 1.0, 1.5, 2.0]`; requests outside the measured range are clamped.
- **Shifter implementation.** `torchaudio.functional.pitch_shift` was measured at 1-3 s per word for several
  shifts (for example 1.0 st) on this machine because its integer resampling ratio reduces to a huge filter;
  the default shifter now uses torchaudio's phase vocoder followed by `scipy.signal.resample_poly` with the
  ratio bounded to denominator 256, preserving length. On a 200 Hz probe it measured 188.78, 194.31, 205.86,
  211.90, 218.11 and 224.50 Hz for -1, -0.5, +0.5, +1, +1.5 and +2 st (expected 188.77 to 224.49 Hz), and the
  calibration table above is measured through this same default shifter. FastSpeech 2 calibration took
  16.3 s including its 10.7 s load (was 472.2 s with the stock `pitch_shift` call); Kokoro calibration took
  12.8 s including its 2.5 s load.
- **Energy definition.** Energy is a smoothed per-word waveform gain. It is calibrated on **unnormalized**
  audio, because LUFS normalization rescales the whole clip to the -20 LUFS target and would mix clips'
  loudness into a single word's comparison. Normalization is a uniform scale after the gain: it keeps the
  relative dB difference between words inside one clip, while the absolute level of a boosted word shifts
  with the clip's loudness normalization. Kokoro exposes only text-level speed (clipped to 0.5-2.0) and
  pauses; its duration axis is the only calibrated axis.
- **Calibration quality test.** `test_speech_calibration_quality` checks the neutral value lies inside every
  usable range, monotonicity, and every axis' max error against its tolerance (+0.05 rounding margin); all
  four calibrated axes pass.

## Demo script renders

The script comes from Phase 4 output and the retrieved leaflet warning:

```
Sertraline fifty milligrams
Take one tablet by mouth once a day after meals.
Do not stop taking gabapentin without first talking to your healthcare provider.
```

Renders (all freshly synthesized, `cached=False`; per-span F0 lists are in `metrics.csv`):

| Render | duration_s | rms_dbfs | peak | loudness (LUFS) | f0_median (Hz) | f0_max (Hz) | voiced_frames | load_s | synth_s | RTF |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| fastspeech2_flat | 10.670 | -20.27 | 0.790 | -20.02 | 202.29 | 346.65 | 666 | 10.7 | 0.81 | 0.08 |
| fastspeech2_planned | 12.707 | -20.59 | 0.794 | -20.01 | 198.61 | 466.06 | 715 | 10.7 | 0.47 | 0.04 |
| kokoro_planned | 12.410 | -21.11 | 0.999 | -20.02 | 193.99 | 308.16 | 476 | 2.5 | 4.69 | 0.38 |

Per-word change from the uncontrolled (`flat`) to the planned FastSpeech 2 render, grouped by planner role
(`word_contrast.csv` has all 25 words):

| Role | Words | Mean duration ratio | Mean level change (dB) |
|---|---:|---:|---:|
| dose | 4 | 1.070 | +0.955 |
| drug | 2 | 1.114 | -1.655 |
| frequency | 3 | 1.017 | -0.000 |
| timing | 2 | 1.102 | -0.165 |
| warning | 3 | 1.124 | +0.023 |
| neutral | 11 | 1.014 | +0.365 |

The planned render lengthens every role on average (1.014 to 1.124) and uses per-word pitch/energy offsets;
the level column is the measured RMS change of the whole word between two separately normalized clips, so it
also includes duration, pitch-shift and global-normalization effects rather than only the requested dB offset.
All six roles are present, and `dose_flat_mel.npz` / `dose_planned_mel.npz` hold the 80-band mels,
token durations, predicted pitch/energy, token-to-word map and word spans.

The run folder also contains `script_flat.wav`, `script_planned.wav`, `script_kokoro.wav`,
`dose_flat.wav`, `dose_planned.wav`, `calibration.csv`, `calibration.json`, `calibration.png`,
`role_contrast.csv`, `word_contrast.csv`, `metrics.csv`, `script.txt`, `config.json` and `environment.json`.

## Tests and line coverage

- **Full run (this folder):** `99/99 passed` (0 failed, 0 skipped), including the Phase 5 speech tests and the
  Phase 6 verification tests.
- **CI mode (`AUDIOSENSE_CI=1`, only `requirements.txt`):** `99/99 passed or skipped` (86 passed, 13 skipped
  needing downloaded data, models or the speech stack); heavy speech packages are lazy/guarded and the notebook
  still runs. `ruff check AudioSense.ipynb` passes.
- **Line coverage measured while only the unit tests run** (cell 63; calibration and demo cells are not
  counted as test coverage, which is why those adapters show low percentages):

| Component | Lines | Executed | % |
|---|---:|---:|---:|
| drugs | 82 | 31 | 37.8 |
| parser | 231 | 216 | 93.5 |
| normalizer | 129 | 129 | 100.0 |
| router | 57 | 55 | 96.5 |
| retrieval | 132 | 107 | 81.1 |
| generation | 109 | 89 | 81.7 |
| speech_lexicon | 108 | 77 | 71.3 |
| speech_prosody | 44 | 42 | 95.5 |
| speech_audio | 143 | 128 | 89.5 |
| speech_engines | 237 | 163 | 68.8 |
| speech_calibration | 85 | 18 | 21.2 |
| speech_demo | 13 | 0 | 0.0 |
| speech_verify | 267 | 227 | 85.0 |
| speech_asr | 146 | 0 | 0.0 |
| speech_eval | 494 | 104 | 21.1 |

The coverage gates pass: parser 93.5 %, normalizer 100.0 %, router 96.5 % and verifier `speech_verify` 85.0 %
are above 80 %, and the SSML serializer (`render_ssml`, tested by `test_ssml_renderer`) is fully covered.

## Deviations from the original plan

1. **SpeechBrain's G2P front-end is bypassed.** `FastSpeech2.from_hparams` builds a `soundchoice-g2p` front-end
   that calls `BertTokenizer.encode_plus`, which installed `transformers` 5 no longer provides. Both
   checkpoints are loaded directly with `hyperpyyaml` and `pretrainer.load_collected()`, and phonemes come
   from the versioned lexicon first and misaki/espeak G2P otherwise.
2. **Phoneme stress digits are stripped before FastSpeech 2 tokenization (fixed in Phase 6).** The lexicon and
   G2P helper return stress-marked ARPAbet (`EY1`, `IH0`, ...). The first Phase 5 implementation checked the
   stressless symbol against the 40-token vocabulary but passed the unstripped string to the encoder, so every
   stressed vowel became the unknown-token embedding and the audio was unintelligible to ASR. `word_phonemes`
   now strips the stress digit first and keeps only vocabulary phones; a regression test
   (`test_phase6_fastspeech2_phonemes_and_lexicon_toggle`) checks it. All numbers in this document are from the
   regenerated run.
3. **Pitch is a waveform phase-vocoder shift, not the model pitch predictor.** The model's own pitch
   predictor moved the median F0 by only 0.35 semitones in a non-monotone way (180.3-186.8 Hz) in the sweep
   recorded in the notebook, so per-word waveform pitch shifting with the measured curve is used instead.
   The shifter also avoids `torchaudio.functional.pitch_shift`'s pathological slow resampling ratios by
   using its phase vocoder with a bounded-denominator scipy polyphase resample (see calibration notes).
4. **Energy is a waveform gain, not the model energy predictor.** The model energy predictor was measured
   non-monotonic in loudness; the smoothed per-word waveform gain is calibrated on unnormalized audio and the
   delivered clip is then normalized to -20 LUFS.
5. **Kokoro is text-level only.** It has speed per clause (clipped to 0.5-2.0) and pauses, no word-level
   pitch or energy; it is a listening reference, not the controllable path.
6. **SSML is a serializer only.** No SSML-capable local engine is configured (`models.tts_cloud_ssml` is
   null); a cloud SSML voice was not evaluated.
7. **Lexicon pronunciations are unreviewed.** All entries are machine G2P (`reviewed: false`), 44/53 from
   espeak-ng and 9/53 from misaki, with 24/31 CMUdict agreement on ordinary words. Phase 6 intelligibility
   results show that several espeak-derived pronunciations are hard for ASR (see `docs/phase6_results.md`).
8. **Measured environment vs pinned requirements.** These measurements ran on CUDA with torch 2.11.0+cu130,
   torchaudio 2.11.0+cu130 and pyloudnorm 0.1.1, while `requirements-speech.txt` pins CPU wheels
   (torch 2.15.0+cpu, torchaudio 2.11.1+cpu, pyloudnorm 0.2.0, ...). The pinned CPU set was not executed in a
   clean environment for this report; CI installs only `requirements.txt` and skips the speech engines.
9. **Kokoro weights were not placed in `models/kokoro/`.** The engine falls back to the pinned Hugging Face
   cache revision (`f3ff357...`); weights and all audio stay git-ignored.

## Open questions

- Who signs off the clinical/pharmacist pronunciation review of the 53 lexicon entries, especially the 44
  espeak-ng entries and the multi-word drug names? Until then `reviewed` stays false.
- How do FastSpeech 2 flat/planned renders compare with Kokoro in a human listening or MOS test? No listener
  panel was run in this phase.
- Should the product path add an SSML-capable engine/cloud voice, or stay with local FastSpeech 2 + SSML
  serialization for a future engine?
- Which environment is canonical for the team: the pinned CPU `requirements-speech.txt` set or the CUDA
  versions used here? The pins should be smoke-tested in a clean venv before submission.
- Phase 6 ASR results show that the current espeak-built lexicon is not yet better than the fallback G2P for
  drug names; the lexicon needs review or a better pronunciation source before it can be claimed as an
  improvement.

## Costs

- **API spend: $0.** Only open-weight models (Apache-2.0) were downloaded; no paid TTS, LLM or ASR API was
  called and no API key was needed for Phase 5.
- **Compute measured here:** FastSpeech 2 load 10.7 s and calibration cell 16.3 s total; Kokoro load 2.5 s
  and calibration cell 12.8 s total; demo synthesis 0.81 s (FastSpeech 2 flat, RTF 0.08), 0.47 s
  (FastSpeech 2 planned, RTF 0.04) and 4.69 s (Kokoro, RTF 0.38). The local run folder is under 2 MB;
  model weights sit in the git-ignored `models/` and Hugging Face cache.

## Delivery voice (follow-up, 2026-12-18)

Listeners found the app voice robotic. The app spoke through FastSpeech 2 + HiFi-GAN (LJSpeech) with
per-word phase-vocoder pitch shifts, which puts artefacts and steps at word boundaries. The app now speaks
through a separate delivery engine, `apothecary` (`models.tts_delivery`). FastSpeech 2 stays the
controllable engine for the Phase 5-6 experiments, and Kokoro `af_heart` stays the unchanged quality reference.

- **Same pinned Kokoro-82M weights, voice `af_heart`, base speed 0.90.** The planner's duration scales still
  slow sentences that carry drug names, doses and warnings.
- **Whole-sentence rendering.** Commas stay inside one Kokoro call, so Kokoro phrases them itself. The
  reference engine instead cuts at every clause and restarts.
- **Smooth joins.** Each sentence is trimmed of leading and trailing silence, raised-cosine faded (12 ms),
  then followed by the planner's sentence pause and a 250 ms tail.
- **Softer highs.** A -2 dB high shelf above 4.5 kHz softens sibilants (`speech.delivery`).
- **Voice blends.** The `voice` field accepts weighted blends such as `af_heart:0.8+af_bella:0.2`.

Scratch measurements were taken on CPU with UTMOS22-strong (16 kHz) and Whisper base.en. These are not the
held-out Phase 6 set.

| Comparison | UTMOS | WER |
|---|---|---|
| Three app-style scripts: FastSpeech 2 planned (old app voice) | 3.263 | 0.078 |
| Three app-style scripts: Kokoro reference, clause rendering | 4.514 | 0.039 |
| Three app-style scripts: apothecary delivery (speed 0.92) | 4.497 | 0.039 |
| Three app-style scripts: apothecary delivery (final, speed 0.90) | 4.534 | 0.039 |
| Four sentences, plain Kokoro: af_heart at 1.00 / 0.92 / 0.88 | 4.533 / 4.540 / 4.546 | 0.031 each |
| Four sentences, plain Kokoro: af_bella / af_sarah / bf_emma / af_nicole at 0.92 | 4.425 / 4.524 / 4.425 / 3.313 | 0.062 / 0.062 / 0.094 / 0.031 |
| Four sentences, plain Kokoro: af_heart blends with bella / nicole / emma at 0.92 | 4.519 / 4.505 / 4.522 | 0.031 each |

The apothecary voice spends about the same time speaking as the reference (5.5 s against 5.2 s on the first
script), but about 2-3 s less in silence per script, because clause restarts no longer add Kokoro's own
leading and trailing silence. No other voice or blend beat `af_heart`, so it stays. A listener test of the
gentler delivery is still open.
