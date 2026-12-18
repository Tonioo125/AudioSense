# Phase 6 results

Measured by `AudioSense.ipynb`, part "Phase 6" (seed 1234). Raw outputs are in the git-ignored folders:

- `results/phase6_verification/20261217T040141Z_f49a665dd0/`
- `results/phase6_prosody/20261217T040142Z_f49a665dd0/`
- `results/phase6_pronunciation/20261217T040447Z_f49a665dd0/`
- `results/phase6_quality/20261217T040540Z_f49a665dd0/`

> **Update 2026-12-19: re-run on 300 medicines.** All four Phase 6 evaluations were re-run in the full run of
> 2026-12-19 (RTX 4070 Laptop GPU, torch 2.11.0+cu126, Python 3.12.13), with the 300-medicine list, the MedlinePlus
> lexicon (`data/lexicon_v3.json`) and the app's Kokoro `apothecary` voice added to the quality comparison. The
> new numbers are in [results_summary.md](results_summary.md) and in section 7.3b below (RQ3 on 300 names).
> The tables in the other sections are the 50-medicine run of 2026-12-17 and are kept for comparison. New raw
> outputs: `results/phase6_verification/20261218T210254Z_9bd498b259/`, `results/phase6_prosody/20261218T210256Z_9bd498b259/`,
> `results/phase6_pronunciation/20261218T211705Z_9bd498b259/`, `results/phase6_quality/20261218T211800Z_9bd498b259/`.

**Status.** The round-trip verification layer (Whisper transcription, wav2vec 2.0 transcription, targeted CTC
scoring against confusion sets, forced alignment, combined decision rule and regenerate-then-fallback policy),
the prosody-plan evaluation, the pronunciation comparison and the engine quality comparison are built and run
locally on the RTX 3050 (torch 2.11.0+cu130, torchaudio 2.11.0+cu130, transformers 5.27.1, Python 3.12.10,
Windows 11). All Phase 6 models are open-weight and were verified locally before use. **No human listening
study has been run yet** (Phase 8); UTMOS is a predicted naturalness score, not a human MOS, and the
verification evaluation is a controlled synthetic error-injection study, not clinical validation.

## Models verified

| Role | Model / source | Revision | License | Storage and size | Verified check |
|---|---|---|---|---|---|
| CTC ASR, targeted scoring, alignment | `facebook/wav2vec2-base-960h` | `22aad52d435eb6dbaf354bdad9b0da84ce7d6156` | Apache-2.0 | HF cache, `model.safetensors` 377.6 MB | loaded; greedy transcript and word-level forced alignment on synthesized audio; targeted CTC slot scores |
| Comparison ASR | `openai/whisper-large-v3-turbo` | `41f01f3fe87f28c78e2fbf8b568835947dd65ed9` | MIT | HF cache, `model.safetensors` 1,617.8 MB | loaded in fp16; transcribed the Kokoro script verbatim and clean FastSpeech 2 test clips 8/8 |
| Predicted naturalness | `tarepan/SpeechMOS:v1.2.0` (`utmos22_strong`, UTMOS22) | `ed25eacbfa42b99156c36ebec67a733b5dbb9b79` | MIT | torch hub cache, 392 MB download | loaded; scored all 24 quality-evaluation clips and the earlier probe samples |

UTMOSv2 exists (arXiv:2409.09305) but was not used: the official package adds `timm`/`librosa` and its five
fold checkpoints are 818 MB each; the maintained MIT `SpeechMOS` wrapper for the strong UTMOS22 system was
verified locally with the existing torch/torchaudio stack.

## 7.1 Round-trip verification evaluation

**Setup.** Twelve clean synthetic prescriptions (`VERIFICATION_BASES`, b01-b12) were rendered with FastSpeech 2
planned prosody (label sentence + dose sentence with a sentence pause). For each base the clean clip and six
controlled text errors injected *before* parsing and synthesis were tested: wrong digits (strength changed to a
non-confusable number), sound-alike number (fifty/fifteen, thirteen/thirty, ..., eighteen/eighty), swapped
frequency (neighbouring frequency phrase), flipped meal timing (before/after/with meals), dropped timing
(phrase removed) and wrong drug (nearest supported drug by spelling or lexicon sound). 4 bases were used as the
development split (b01-b04: 28 clips) and 8 as the held-out test split (b05-b12: 56 clips = 8 clean + 48 errors,
8 per error type). A clip counts as flagged when any critical slot fails (`drug`, `strength`, `dose`, `frequency`,
`timing`). Clean-audio flagged rate is the false-alarm rate; error-clip flagged rate is the detection rate.

**Decision rule and tuning.** The grid had 5 combination rules × 8 CTC margins (`-15` to `+4` nats) × 6
drug-match thresholds (`0.60` to `0.80`) = 240 candidates, scored on the development split by
`detection - false_alarm` with deterministic tie-breaks (configured rule order, then stricter margin, then lower
threshold). The selected, frozen rule is **`whisper_and_ctc`**: a slot passes only if both Whisper transcription
and targeted CTC confirm it (a slot fails if either flags it); CTC margin threshold **-5.0** nats and drug-name
match threshold **0.60**. On the development split this gave 0.0 % false alarms and 100.0 % error detection
(28 clips); the tuning table is `tuning.csv` (240 rows, one marked `chosen`) and the frozen settings are in
`decision.json`.

**Held-out test results** (percent of clips flagged; clean column = false alarms, other columns = detection):

| Check | Clean (false alarm) | Wrong digits | Confusable number | Swapped frequency | Flipped meal timing | Dropped timing | Wrong drug |
|---|---:|---:|---:|---:|---:|---:|---:|
| Whisper transcription | 0.0 % (0/8) | 100.0 % (8/8) | 87.5 % (7/8) | 100.0 % (8/8) | 100.0 % (8/8) | 100.0 % (8/8) | 87.5 % (7/8) |
| wav2vec 2.0 transcription | 62.5 % (5/8) | 100.0 % (8/8) | 100.0 % (8/8) | 100.0 % (8/8) | 100.0 % (8/8) | 100.0 % (8/8) | 87.5 % (7/8) |
| Targeted CTC scoring | 0.0 % (0/8) | 0.0 % (0/8) | 62.5 % (5/8) | 75.0 % (6/8) | 100.0 % (8/8) | 50.0 % (4/8) | 62.5 % (5/8) |
| **Combined rule** | **0.0 % (0/8)** | **100.0 % (8/8)** | **87.5 % (7/8)** | **100.0 % (8/8)** | **100.0 % (8/8)** | **100.0 % (8/8)** | **87.5 % (7/8)** |

- **Check notes.** The two transcription checks are complementary in practice: the small
  wav2vec 2.0 `base-960h` checkpoint misheard 5 of 8 clean FastSpeech 2 clips (mostly drug names) and is not in
  the combined rule, while Whisper was clean (`0/8` false alarms) and caught all wrong-digit, swapped-frequency,
  flipped-timing and dropped-timing errors. Targeted CTC caught 8/8 flipped timing and 6/8 swapped frequency,
  but only 5/8 confusable numbers and 5/8 wrong drugs, and it cannot detect wrong digits that are outside its
  confusion set (0/8) or reliably detect missing timing (4/8); the conjunction with Whisper covers those.
- **Remaining combined misses (2 of 48 errors):** `b10` confusable number (eighteen -> eighty; both ASR outputs
  collapsed to "18 mg" and CTC expected score was slightly higher on the used-token region) and `b11` wrong drug
  (`venlafaxine` -> `desvenlafaxine`; all three checks accepted the wrong drug because the two names differ by a
  prefix and FastSpeech 2/ASR rendered them almost identically).
- **Failing-slot counts across the 48 held-out error clips:** timing 16, strength 15, frequency 8, drug 7; the
  `dose` slot was never the first failing slot in these errors.
- **Policy.** `regenerate_then_fallback` tries the primary render, then one conservative render (`flat=True`),
  then the template render, verifying every candidate; if all fail it returns no audio and reports the last
  reason. It is tested with fakes (`test_phase6_combine_rules_and_policy`); wiring it into the Phase 7 API is
  still to do.

## 7.2 Prosody plan effectiveness

The three-sentence demo script (25 words, now including a timing phrase) was rendered flat, planned and with
Kokoro. wav2vec 2.0 forced alignment gave word boundaries; F0 was measured with Praat autocorrelation (10 ms
frames) and energy as per-word RMS dB; the reference for DTW/energy metrics is the Kokoro planned render.
`prosody_examples.png` in the run folder shows the dose-sentence mel spectrograms (flat vs planned) and F0
contours.

Per-word mean measurements by planner group:

| Condition | Group | Words | Mean duration (s) | Mean F0 (Hz) | Mean energy (dBFS) |
|---|---|---:|---:|---:|---:|
| fastspeech2_flat | dose | 4 | 0.395 | 216.405 | -20.800 |
| fastspeech2_flat | timing | 2 | 0.410 | 195.200 | -21.415 |
| fastspeech2_flat | warning | 3 | 0.200 | 261.180 | -17.547 |
| fastspeech2_flat | other | 16 | 0.312 | 199.896 | -19.759 |
| fastspeech2_planned | dose | 4 | 0.400 | 212.165 | -19.438 |
| fastspeech2_planned | timing | 2 | 0.330 | 185.795 | -22.040 |
| fastspeech2_planned | warning | 3 | 0.207 | 266.627 | -17.310 |
| fastspeech2_planned | other | 16 | 0.330 | 201.735 | -19.761 |
| kokoro_planned | dose | 4 | 0.350 | 219.872 | -19.402 |
| kokoro_planned | timing | 2 | 0.270 | 195.355 | -22.855 |
| kokoro_planned | warning | 3 | 0.167 | 244.917 | -16.650 |
| kokoro_planned | other | 16 | 0.266 | 198.745 | -19.776 |

Script-level F0/energy metrics against the Kokoro reference (F0 in semitones relative to 100 Hz; DTW mean
absolute cost along the optimal path; energy MAE is DTW-aligned dB MAE with 20 ms frames):

| Condition | F0 std (st) | F0 skew | F0 kurtosis | DTW F0 (st) | Energy MAE (dB) |
|---|---:|---:|---:|---:|---:|
| fastspeech2_flat | 4.098 | -1.166 | 3.548 | 0.924 | 13.341 |
| fastspeech2_planned | 3.920 | -0.193 | 1.932 | 0.890 | 5.289 |
| kokoro_planned | 3.061 | -0.509 | 4.084 | 0.000 | 0.000 |

The planned render increased mean duration for dose (0.395 -> 0.400 s), warning (0.200 -> 0.207 s) and other
words (0.312 -> 0.330 s), raised warning mean F0 (261.2 -> 266.6 Hz), and reduced energy MAE to the Kokoro
reference from 13.34 to 5.29 dB and F0 DTW from 0.924 to 0.890 st. Timing word duration did not increase in the
forced-alignment measurement (0.410 -> 0.330 s) despite a 1.04 duration target; this is reported as measured.

## 7.3 Pronunciation comparison

Every one of the 50 supported drug names was rendered in the carrier phrase "Take {drug}." for each engine
condition: FastSpeech 2 fallback G2P (`no_intervention`), versioned lexicon phoneme input (`lexicon`), and
text respelling substitution (`respelling`); Kokoro plain text (`no_intervention`) and respelling (Kokoro has no
phoneme interface). Whisper and wav2vec 2.0 transcripts were scored with number/unit normalization; WER can
exceed 1.0 because insertions count. Number metrics are 0 for all conditions because the carrier contains no
numbers.

| Engine | Condition | Clips | Whisper WER | Whisper CER | Whisper drug WER | Whisper drug CER | wav2vec2 WER | wav2vec2 CER | wav2vec2 drug WER | wav2vec2 drug CER |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| fastspeech2 | no_intervention | 50 | 1.1117 | 0.2629 | 0.7767 | 0.4712 | 1.2950 | 0.2880 | 0.9933 | 0.5957 |
| fastspeech2 | lexicon | 50 | 1.1117 | 0.2629 | 0.7767 | 0.4712 | 1.2950 | 0.2880 | 0.9933 | 0.5957 |
| fastspeech2 | respelling | 50 | 1.1567 | 0.2686 | 0.8633 | 0.4861 | 1.4433 | 0.3102 | 0.9933 | 0.6364 |
| kokoro | no_intervention | 50 | 0.3367 | 0.0906 | 0.5100 | 0.1680 | 0.6633 | 0.2150 | 0.9933 | 0.3681 |
| kokoro | respelling | 50 | 1.3533 | 0.2520 | 0.9533 | 0.5746 | 1.5067 | 0.3409 | 0.9933 | 0.6120 |

The lexicon condition equals fallback G2P for FastSpeech 2 because the versioned lexicon was built from the
same misaki/espeak_ng fallback routing; it did not improve intelligibility over the fallback in this test.
Respelling substitution made both engines worse under these ASR metrics (for example Kokoro Whisper CER
0.0906 -> 0.2520). Several espeak-derived pronunciations are poor (for example `citalopram` pronounced
"sit-uh-lop-ram", `gabapentin` and `citalopram` were frequent ASR misses), so clinical/phonetic review of the
lexicon is still needed before claiming a pronunciation benefit. Per-drug transcripts are in
`pronunciation_clips.csv`.

## 7.3b Pronunciation on all 300 medicines (RQ3, 2026-12-19)

The comparison was re-run on all 300 supported names (1,800 clips) after the lexicon was rebuilt from MedlinePlus
pronunciation guides (`data/lexicon_v3.json`: MedlinePlus for 270 names, G2P for 30). Kokoro now also has a
lexicon condition: the lexicon pronunciation is passed to Kokoro's phonemizer with misaki markup
(`[word](/phonemes/)`).

| Engine | Condition | Clips | Whisper WER | Whisper CER | Whisper drug WER | Whisper drug CER | wav2vec2 CER | wav2vec2 drug CER |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| fastspeech2 | no_intervention | 300 | 0.8971 | 0.2094 | 0.7283 | 0.4038 | 0.2676 | 0.5700 |
| fastspeech2 | lexicon | 300 | 0.8571 | 0.1780 | 0.6917 | 0.3581 | 0.2474 | 0.5520 |
| fastspeech2 | respelling | 300 | 1.1210 | 0.2507 | 0.8408 | 0.4686 | 0.2979 | 0.6252 |
| kokoro | no_intervention | 300 | 0.3367 | 0.0920 | 0.5150 | 0.1557 | 0.2119 | 0.3893 |
| kokoro | **lexicon** | 300 | **0.2544** | **0.0560** | **0.4167** | **0.0911** | **0.1892** | **0.3338** |
| kokoro | respelling | 300 | 1.4256 | 0.2801 | 0.9758 | 0.6299 | 0.3578 | 0.6433 |

![Pronunciation by engine and condition](figures/pronunciation_rq3.png)

- **The lexicon now helps.** Kokoro's Whisper drug CER falls from 0.156 to 0.091 (-41 %); the name is heard
  exactly in 173 of 300 clips instead of 143. Per name, the lexicon is better for 103, worse for 49 and the same
  for 148. FastSpeech 2 improves less (0.404 -> 0.358; better for 99 names, worse for 72). On 50 names the old
  espeak-built lexicon gave no gain at all, because it came from the same G2P the engine already used.
- **Only the MedlinePlus entries help.** For the 30 names whose entry came from G2P, Kokoro's drug CER rose from
  0.047 to 0.077; for the 270 MedlinePlus names it fell from 0.168 to 0.093. A next step is to use the lexicon
  only where MedlinePlus has an entry.
- **Respelling hurts both engines**, Kokoro most (drug CER 0.630).
- **Remaining misses** with the lexicon include alprazolam ("all praise Olem"), ubrogepant, chlordiazepoxide,
  cefdinir and capecitabine. Some misses are scoring artifacts: "dimethyl fumarate" scores CER 1.0 only because
  Whisper wrote it as one word.
- An ASR error rate is a proxy: a name Whisper recognizes is not necessarily pronounced the way a pharmacist
  would say it. No pharmacist has reviewed the lexicon.

## 7.4 Speech quality per engine and condition

Eight held-out clean prescriptions (b05-b12, same text as in 7.1 without errors) were rendered with FastSpeech 2
flat, FastSpeech 2 planned and Kokoro planned. CER/WER were computed overall and on drug-name and dose-number
reference tokens; naturalness is UTMOS22 strong; RTF is mean synthesis time / audio duration; time to first
audio is the non-streaming time until the full waveform is returned on a warm engine (no streaming interface
exists yet); checkpoint size is the sum of local weight files.

| Condition | Clips | Whisper WER / CER | Whisper drug WER / CER | Whisper number WER / CER | wav2vec2 WER / CER | wav2vec2 drug WER / CER | wav2vec2 number WER / CER |
|---|---:|---:|---:|---:|---:|---:|---:|
| fastspeech2_flat | 8 | 0.0955 / 0.0243 | 0.6250 / 0.2148 | 0.0000 / 0.0000 | 0.3674 / 0.1208 | 1.0000 / 0.7593 | 0.2500 / 0.2348 |
| fastspeech2_planned | 8 | 0.0282 / 0.0126 | 0.3750 / 0.0847 | 0.0000 / 0.0000 | 0.3791 / 0.1271 | 1.0000 / 0.7565 | 0.1875 / 0.2121 |
| kokoro_planned | 8 | 0.0185 / 0.0071 | 0.2500 / 0.0479 | 0.0000 / 0.0000 | 0.2260 / 0.0731 | 1.0000 / 0.2948 | 0.0000 / 0.0000 |

| Condition | UTMOS mean ± std | Mean synth (s) | RTF mean | Time to first audio (s) | Load (s) | Mean duration (s) |
|---|---:|---:|---:|---:|---:|---:|
| fastspeech2_flat | 3.539 ± 0.331 | 0.182 | 0.032 | 0.117 | 10.66 | 5.695 |
| fastspeech2_planned | 2.875 ± 0.158 | 0.202 | 0.030 | 0.130 | 10.66 | 6.867 |
| kokoro_planned | 4.515 ± 0.010 | 2.732 | 0.381 | 1.547 | 2.53 | 7.171 |

Architecture and footprint (measured parameter counts and checkpoint sizes):

| Engine | Model id / revision | License | Acoustic model / decoder | Vocoder | Native rate | Controls | Parameters | Checkpoint |
|---|---|---|---|---|---|---:|---:|---:|
| fastspeech2 | `speechbrain/tts-fastspeech2-ljspeech` `c50d854...` | Apache-2.0 | FastSpeech 2, 4-layer transformer encoder/decoder + variance adaptor | `speechbrain/tts-hifigan-ljspeech` | 22050 Hz | word-level duration, pitch, energy, pauses | 75,320,773 | 313.0 MB |
| kokoro | `hexgrad/Kokoro-82M` `f3ff357...` | Apache-2.0 | Kokoro-82M StyleTTS2-family TTS | built-in ISTFTNet decoder | 24000 Hz | text-level speed per clause + pauses | 81,810,022 | 327.2 MB |

Whisper gives the planned FastSpeech 2 render a lower WER than flat (0.0955 -> 0.0282) and lower drug-name
error, while UTMOS predicts lower naturalness for the planned render (3.539 -> 2.875); Kokoro is the most
intelligible and highest predicted naturalness. The small wav2vec 2.0 checkpoint failed every drug-name token
in the 8-sentence set (`drug WER 1.0`) in all conditions, emphasising that ASR-based drug-name checks need a
stronger CTC model or Whisper; its number errors are lower than Whisper's only because its transcripts omit
more words overall. These results are on 8 synthetic sentences and are exploratory. Per-clip rows are in
`quality_clips.csv`.

## Tests and line coverage

- **Full run (this folder):** `99/99 passed` (0 failed, 0 skipped), including the Phase 6 verification tests,
  real-engine pitch/energy control, calibration quality and the FastSpeech 2 phoneme-token regression test.
- **CI mode (`AUDIOSENSE_CI=1`, only `requirements.txt`):** `99/99 passed or skipped` (86 passed, 13 skipped
  needing downloaded data, models or the speech stack); the notebook still runs with no torch/transformers
  installed. `ruff check AudioSense.ipynb` passes.
- **Coverage measured in the coverage cell:** the verifier `speech_verify` reaches **85.0 %** (227/267 lines),
  above the 80 % gate; parser 93.5 %, normalizer 100.0 %, router 96.5 % also pass, and `render_ssml` is fully
  covered. `speech_asr` (0.0 % in the test-only replay) and `speech_eval` (21.1 %) are heavy evaluation cells
  reported for information, not gated; the full table is in the notebook output and `results/coverage/`.

## Deviations

1. **Phase 5 FastSpeech 2 stress-token bug fixed in Phase 6.** Phoneme tokens with stress digits (`EY1`,
   `IH0`, ...) were passed unstripped to the TextEncoder and mapped to the unknown token; every stressed vowel
   was lost. `FastSpeech2Engine.word_phonemes` now strips the stress digit and keeps only vocabulary phones;
   `test_phase6_fastspeech2_phonemes_and_lexicon_toggle` checks stressless vocabulary tokens. Phase 5 results
   were regenerated (new run folder and numbers in `docs/phase5_results.md`).
2. **Demo script now includes a timing phrase.** The dose sentence was changed from "...once a day." to
   "...once a day after meals." so the prosody evaluation covers the `timing` role required by the evaluation
   suite. The regenerated Phase 5 run and tables reflect this.
3. **Verification is tested on synthetic controlled prescriptions.** 12 base prescriptions, 4 tuning bases
   and 8 held-out bases, eight examples per error type; this is an error-injection benchmark, not a clinical
   trial. The 240-candidate tuning grid and chosen rule are stored in `tuning.csv` and `decision.json`.
4. **wav2vec 2.0 `base-960h` is weak on synthetic speech and drug names.** It had 62.5 % clean false alarms in
   the verification test set and 100 % drug WER in the quality comparison, so it is not part of the combined
   gate (`whisper_and_ctc`); it is still reported as a separate check. A stronger CTC checkpoint or a tuned
   drug-name head is an open improvement.
5. **CTC scoring limitations.** The region is padded by 4 frames (80 ms) on each side so a wrong onset is not
   cropped away; the margin is relative to the confusion set, so non-confusable wrong digits score 0/8
   detection and missing timing 4/8; `b10` eighteen/eighty and `b11` venlafaxine/desvenlafaxine were missed by
   the combined rule.
6. **UTMOS22 strong rather than UTMOSv2.** UTMOSv2 was not used because of its extra dependencies and five
   818 MB fold checkpoints; UTMOS22 strong via `tarepan/SpeechMOS:v1.2.0` was verified locally and used as the
   predicted naturalness metric. It is not a substitute for the human MOS study (Phase 8).
7. **Pronunciation conditions are limited by the lexicon and engine interfaces.** The FastSpeech 2 lexicon
   condition equals fallback G2P because the lexicon was built from the same misaki/espeak_ng fallback;
   respelling substitution worsened ASR CER/WER for both engines; Kokoro has no phoneme input condition.
8. **Non-streaming latency definition.** Time to first audio is the complete warm-clip synthesis time; no
   streaming API exists in this phase. All models are run locally on CUDA (RTX 3050); `requirements-speech.txt`
   still pins CPU wheels and was not installed in a clean environment for this run.
9. **Model weights are cached outside the repository.** wav2vec 2.0 and Whisper weights are in the HF cache
   and UTMOS22 weights in the torch hub cache; none are committed. The measured environment is recorded in
   each run's `environment.json`/`config.json`.

## Open questions

- Human evaluation (Phase 8) is needed to test whether the lower Whisper WER of planned FastSpeech 2 also
  improves listener recall, and whether UTMOS predicts the same ranking as human MOS for these prosody
  conditions.
- Should the lexicon be revised with clinician/phonetician review (or another G2P source) after the poor
  espeak-derived pronunciations found here, and then re-run the pronunciation comparison?
- Should the Phase 7 application use Whisper + targeted CTC as the gate (as selected here) while reporting
  wav2vec 2.0 separately, or upgrade the wav2vec 2.0 checkpoint for synthetic speech?
- How should the gate handle the two remaining miss types (confusable eighteen/eighty and minimally different
  drug names such as venlafaxine/desvenlafaxine): extra absolute confidence thresholds, broader confusion sets,
  or an automatic regenerate/fallback threshold?
- Streaming synthesis and real time-to-first-audio measurement are still open for Phase 7.

## Costs

- **API spend: $0.** All Phase 6 models are open-weight and run locally; no paid API or key was used.
  Additional local disk: wav2vec 2.0 377.6 MB + Whisper 1,617.8 MB + UTMOS22 392 MB ≈ **2.4 GB** in user caches.
- **Compute measured here:** the Phase 6 evaluation cells ran in roughly five minutes on the RTX 3050
  (result-folder timestamps 04:00:26-04:05:40 UTC); FastSpeech 2 planned quality synthesis averaged 0.202 s
  per clip (RTF 0.030) and Kokoro 2.732 s (RTF 0.381), with warm non-streaming time to first audio 0.130 s and
  1.547 s respectively. Human evaluation and Phase 7 API hosting costs are not included.
