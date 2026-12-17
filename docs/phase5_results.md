# Phase 5 results

Measured by `AudioSense.ipynb`, part "Phase 5" (seed 1234). Raw outputs are in the git-ignored
`results/phase5_speech/20261216T172217Z_da3b9f0dee/` folder.

**Status.** All five Phase 5 pieces are built and tested locally: the controllable FastSpeech 2 + HiFi-GAN engine,
the Kokoro-82M quality reference, the 50-drug lexicon, the prosody planner and the realization layer (word-level
duration/pitch/energy control, pauses, SSML serializer, audio cache and 22.05 kHz / -20 LUFS output). The full
non-CI notebook run passed 90/90 tests with no skips. **No listening test has been done yet**, the lexicon
pronunciations are machine generated and unreviewed (`reviewed: false`), and there is no SSML-capable engine
configured.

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
| FastSpeech 2 | `speechbrain/tts-fastspeech2-ljspeech` | `c50d854a2b3f6be0e08b694c67a92ca56228de18` | Apache-2.0 | git-ignored `models/speechbrain/tts-fastspeech2-ljspeech/` | 22050 Hz | `script_planned.wav`: 11.755 s, -19.97 LUFS, peak 0.830 |
| HiFi-GAN | `speechbrain/tts-hifigan-ljspeech` | `17fbdc3aae35b81e1554111fa54eab5f2b70cedb` | Apache-2.0 | git-ignored `models/speechbrain/tts-hifigan-ljspeech/` | 22050 Hz | vocoder paired with FastSpeech 2 in both renders |
| Kokoro-82M (`af_heart`) | `hexgrad/Kokoro-82M` | `f3ff3571791e39611d31c381e3a41a3af07b4987` | Apache-2.0 | `models/kokoro/` or pinned HF cache; **not present locally**, so weights came from the HF cache | 24000 Hz | `script_kokoro.wav`: 11.810 s, -19.90 LUFS, peak 0.773 |

## Lexicon

`data/lexicon_v1.json` (version `v1`) is committed with **53 entries** covering all **50 supported drugs**
(52 drug words, including the words of the two multi-word names `losartan and hydrochlorothiazide` and
`mycophenolate mofetil`, plus the connector `and`). Every entry has IPA, stress-marked ARPAbet, syllables,
a respelling, `source` and `reviewed`. Sources: **44 `espeak_ng`** and **9 `misaki`**; **all 53 have
`reviewed: false`**. All stressless phones are in the 40-token FastSpeech 2 vocabulary (tests pass), and the
r-coloured IPA vowels `ɜɹ` / `ɜːɹ` are converted to a single `ER` (for example `sertraline` ->
`S ER1 T R AH0 L AY2 N`, `SERT-ruh-LEEN`).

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
| fastspeech2 | duration | ratio | 0.6->0.6149, 0.8->0.8058, 1.0->1.0000, 1.2->1.1942, 1.5->1.4926 | 0.6..1.5 | 0.015 | 0.10 | yes |
| fastspeech2 | pitch | semitones | -1.0->-0.840, -0.5->-0.491, 0->0.000, 0.5->0.497, 1.0->0.986, 1.5->1.429, 2.0->1.985 | -1..2 | 0.160 | 0.40 | yes |
| fastspeech2 | energy | dB | -6->-5.975, -3->-2.990, 0->0.000, 3->2.994, 6->5.990 | -6..6 | 0.025 | 1.0 | yes |
| kokoro | duration | ratio | 0.6->0.6090, 0.8->0.8647, 1.0->1.0000, 1.2->1.1203, 1.5->1.5188 | 0.6..1.5 | 0.080 | 0.10 | yes |

- **Pitch curve.** The waveform shifter input is mapped from measured anchors: realized semitones
  `[-1.042, -0.576, 0.0, 0.681, 1.059, 1.570, 1.985]` correspond to shifter inputs
  `[-1.0, -0.5, 0.0, 0.5, 1.0, 1.5, 2.0]`; requests outside the measured range are clamped.
- **Shifter implementation.** `torchaudio.functional.pitch_shift` was measured at 1-3 s per word for several
  shifts (for example 1.0 st) on this machine because its integer resampling ratio reduces to a huge filter;
  the default shifter now uses torchaudio's phase vocoder followed by `scipy.signal.resample_poly` with the
  ratio bounded to denominator 256, preserving length. On a 200 Hz probe it measured 188.78, 194.31, 205.86,
  211.90, 218.11 and 224.50 Hz for -1, -0.5, +0.5, +1, +1.5 and +2 st (expected 188.77 to 224.49 Hz), and the
  calibration table above is measured through this same default shifter. FastSpeech 2 calibration took
  71.0 s including its 44.8 s load (was 472.2 s with the stock `pitch_shift` call).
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
Take one tablet by mouth once a day.
Do not stop taking gabapentin without first talking to your healthcare provider.
```

Renders (all freshly synthesized, `cached=False`; per-span F0 lists are in `metrics.csv`):

| Render | duration_s | rms_dbfs | peak | loudness (LUFS) | f0_median (Hz) | f0_max (Hz) | voiced_frames | load_s | synth_s | RTF |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| fastspeech2_flat | 9.718 | -20.74 | 0.962 | -20.02 | 194.98 | 332.98 | 523 | 44.8 | 2.25 | 0.23 |
| fastspeech2_planned | 11.755 | -20.85 | 0.830 | -19.97 | 196.66 | 332.35 | 584 | 44.8 | 1.53 | 0.13 |
| kokoro_planned | 11.810 | -21.19 | 0.773 | -19.90 | 195.12 | 312.12 | 451 | 6.9 | 23.45 | 1.99 |

Per-word change from the uncontrolled (`flat`) to the planned FastSpeech 2 render, grouped by planner role
(`word_contrast.csv` has all 23 words):

| Role | Words | Mean duration ratio | Mean level change (dB) |
|---|---:|---:|---:|
| dose | 4 | 1.070 | +1.882 |
| drug | 2 | 1.119 | -1.765 |
| frequency | 3 | 1.084 | -0.050 |
| warning | 3 | 1.126 | -0.267 |
| neutral | 11 | 1.016 | +0.582 |

The planned render lengthens every role on average (1.016 to 1.126) and uses per-word pitch/energy offsets;
the level column is the measured RMS change of the whole word between two separately normalized clips, so it
also includes duration, pitch-shift and global-normalization effects rather than only the requested dB offset.
All five roles are present, and `dose_flat_mel.npz` / `dose_planned_mel.npz` hold the 80-band mels,
token durations, predicted pitch/energy, token-to-word map and word spans.

The run folder also contains `script_flat.wav`, `script_planned.wav`, `script_kokoro.wav`,
`dose_flat.wav`, `dose_planned.wav`, `calibration.csv`, `calibration.json`, `calibration.png`,
`role_contrast.csv`, `word_contrast.csv`, `metrics.csv`, `script.txt`, `config.json` and `environment.json`.

## Tests and line coverage

- **Full run (this folder):** `90/90 passed` (0 failed, 0 skipped), including real-engine duration/pitch/energy
  control, intermediates, cache round-trip, calibration quality and the CMUdict lexicon cross-check.
- **CI mode (`AUDIOSENSE_CI=1`, only `requirements.txt`):** `90/90 passed or skipped` (78 passed, 12 skipped
  needing downloaded data, models or the speech stack); heavy speech packages are lazy/guarded and the notebook
  still runs. `ruff check AudioSense.ipynb` passes.
- **Line coverage measured while only the unit tests run** (cell 51; calibration and demo cells are not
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
| speech_audio | 143 | 129 | 90.2 |
| speech_engines | 235 | 163 | 69.4 |
| speech_calibration | 85 | 18 | 21.2 |
| speech_demo | 13 | 0 | 0.0 |

The coverage gates pass: parser 93.5 %, normalizer 100.0 % and router 96.5 % are above 80 %, and the SSML
serializer (`render_ssml`, tested by `test_ssml_renderer`) is fully covered.

## Deviations from the original plan

1. **SpeechBrain's G2P front-end is bypassed.** `FastSpeech2.from_hparams` builds a `soundchoice-g2p` front-end
   that calls `BertTokenizer.encode_plus`, which installed `transformers` 5 no longer provides. Both
   checkpoints are loaded directly with `hyperpyyaml` and `pretrainer.load_collected()`, and phonemes come
   from the versioned lexicon first and misaki/espeak G2P otherwise.
2. **Pitch is a waveform phase-vocoder shift, not the model pitch predictor.** The model's own pitch
   predictor moved the median F0 by only 0.35 semitones in a non-monotone way (180.3-186.8 Hz) in the sweep
   recorded in the notebook, so per-word waveform pitch shifting with the measured curve is used instead.
   The shifter also avoids `torchaudio.functional.pitch_shift`'s pathological slow resampling ratios by
   using its phase vocoder with a bounded-denominator scipy polyphase resample (see calibration notes).
3. **Energy is a waveform gain, not the model energy predictor.** The model energy predictor was measured
   non-monotonic in loudness; the smoothed per-word waveform gain is calibrated on unnormalized audio and the
   delivered clip is then normalized to -20 LUFS.
4. **Kokoro is text-level only.** It has speed per clause (clipped to 0.5-2.0) and pauses, no word-level
   pitch or energy; it is a listening reference, not the controllable path.
5. **SSML is a serializer only.** No SSML-capable local engine is configured (`models.tts_cloud_ssml` is
   null); a cloud SSML voice was not evaluated.
6. **Lexicon pronunciations are unreviewed.** All entries are machine G2P (`reviewed: false`), 44/53 from
   espeak-ng and 9/53 from misaki, with 24/31 CMUdict agreement on ordinary words.
7. **Measured environment vs pinned requirements.** These measurements ran on CUDA with torch 2.11.0+cu130,
   torchaudio 2.11.0+cu130 and pyloudnorm 0.1.1, while `requirements-speech.txt` pins CPU wheels
   (torch 2.15.0+cpu, torchaudio 2.11.1+cpu, pyloudnorm 0.2.0, ...). The pinned CPU set was not executed in a
   clean environment for this report; CI installs only `requirements.txt` and skips the speech engines.
8. **Kokoro weights were not placed in `models/kokoro/`.** The engine falls back to the pinned Hugging Face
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
- Phase 6 ASR evaluation is still to be added; the TTS outputs above are the first audio inputs it can use.

## Costs

- **API spend: $0.** Only open-weight models (Apache-2.0) were downloaded; no paid TTS, LLM or ASR API was
  called and no API key was needed for Phase 5.
- **Compute measured here:** FastSpeech 2 load 44.8 s and calibration cell 71.0 s total; Kokoro load 6.9 s
  and calibration cell 59.3 s total; demo synthesis 2.25 s (FastSpeech 2 flat, RTF 0.23), 1.53 s
  (FastSpeech 2 planned, RTF 0.13) and 23.45 s (Kokoro, RTF 1.99). The local run folder is about 1.9 MB;
  model weights sit in the git-ignored `models/` and Hugging Face cache.
