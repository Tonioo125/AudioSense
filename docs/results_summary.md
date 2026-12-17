# AudioSense results summary

All numbers below are measured by `AudioSense.ipynb` (seed 1234) on the development machine: Windows 11, Python
3.12.10, NVIDIA GeForce RTX 3050 6GB Laptop GPU, torch 2.11.0+cu130, torchaudio 2.11.0+cu130. Raw outputs are in
git-ignored `results/` folders; detailed phase reports are linked after each table.

**Status in one sentence.** Phases 1-7 are built and measured; Phase 8 provides the human-evaluation package and
analysis script, but **no human participant data have been collected yet**, so this document reports only
objective measurements and states clearly where human results are pending.

## Parser and normalizer (Phase 2)

347 prescription instructions (107 hand-written, 240 generated). A critical error is a wrong dose, frequency or
timing; a silent critical error is one the parser did not flag.

| System | Subset | Critical errors | Silent critical errors |
|---|---|---:|---:|
| Parser, first run (quote as new-data estimate) | hand | 3.7 % | 0.9 % |
| Parser, first run | generated | 5.0 % | 0.0 % |
| Parser, final rules | all | 0.0 % | 0.0 % |
| ParseRx alone | hand | 49.5 % | 3.7 % |
| ParseRx alone | generated | 74.6 % | 5.8 % |

Unit-test coverage: parser 93.5 %, normalizer 100.0 %, router 96.5 %.

## Router and retrieval (Phases 2-3)

Held-out router set: 39 templates / 156 questions. The used system (bge-small-en-v1.5 embeddings + topic/risk
rules): high-risk recall 100 %, high-risk precision 71.4 %, answerable questions routed to the right topic 75.0 %
(TF-IDF router in CI: 100 / 46.9 / 25.0 %; classifier only: 100 / 46.9 / 25.0 %). Only 15 held-out templates are
high risk, so 100 % recall is not proof that no dangerous question gets through.

Knowledge base: **864 passages from 50 leaflets**, at most 80 words each (missed-dose passages kept whole).

| Method | Section questions (n=109) Recall@3 | Fact questions (n=227) Recall@3 | Fact questions + router topic |
|---|---:|---:|---:|
| Keywords (BM25) | 80.7 % | 27.3 % | 47.6 % |
| all-MiniLM-L6-v2 | 83.5 % | 74.0 % | 77.5 % |
| all-MiniLM-L6-v2 + keywords | 87.2 % | 54.6 % | 72.2 % |
| **bge-small-en-v1.5 (used)** | **93.6 %** | **74.9 %** | **77.5 %** |
| bge-small-en-v1.5 + keywords | 92.7 % | 51.1 % | 63.4 % |

![Retrieval Recall@3](figures/retrieval_recall3.png)

## Generation and groundedness (Phase 4)

No real language-model answer has been generated yet (no API key/model pinned in this environment). The
groundedness checker was measured on sentences built from leaflets (threshold 0.7, held-out 25 medicines):

| Sentence type | n | Accepted | Should be |
|---|---:|---:|---|
| Faithful, everyday words | 95 | 74.7 % | high |
| Copied from leaflet | 75 | 90.7 % | high |
| Opposite claim | 95 | 0.0 % | 0 % |
| Invented side effect | 73 | 2.7 % | 0 % |
| Changed number | 47 | 0.0 % | 0 % |
| Added dose ("take two tablets twice a day") | 25 | 0.0 % | 0 % |

Changed numbers and added doses are caught by deterministic rules, not by the entailment model.

## Speech control calibration and prosody (Phase 5-6)

| Engine | Axis | Usable range | Max abs error | Tolerance | Monotone |
|---|---|---|---:|---:|---|
| FastSpeech 2 | duration ratio | 0.6..1.5 | 0.021 | 0.10 | yes |
| FastSpeech 2 | pitch (semitones) | -1..2 | 0.100 | 0.40 | yes |
| FastSpeech 2 | energy (dB) | -6..6 | 0.024 | 1.0 | yes |
| Kokoro | duration ratio | 0.6..1.5 | 0.080 | 0.10 | yes |

![Control calibration](figures/calibration.png)

Prosody effectiveness on the 25-word demo script (forced alignment, Kokoro planned as DTW/energy reference):

| Condition | F0 std (st) | F0 skew | F0 kurtosis | DTW F0 (st) | Energy MAE (dB) |
|---|---:|---:|---:|---:|---:|
| FastSpeech 2 flat | 4.098 | -1.166 | 3.548 | 0.924 | 13.341 |
| FastSpeech 2 planned | 3.920 | -0.193 | 1.932 | 0.890 | 5.289 |
| Kokoro planned | 3.061 | -0.509 | 4.084 | 0.000 | 0.000 |

Planned FastSpeech 2 lengthened dose, warning and other words on average and reduced energy MAE to the reference
(13.34 -> 5.29 dB); the timing-word duration did not increase in the forced-alignment measurement despite a 1.04
target. See [phase6_results.md](phase6_results.md) for per-word tables and [phase5_results.md](phase5_results.md)
for calibration and rendering details.

![Prosody examples](figures/prosody_examples.png)

## Round-trip verification (Phase 6)

Model-based checks: Whisper `openai/whisper-large-v3-turbo` and wav2vec 2.0 `facebook/wav2vec2-base-960h` (CTC,
targeted slot scoring and forced alignment). Held-out test set: 8 clean clips and 48 controlled-error clips
(8 per error type). The frozen rule is `whisper_and_ctc` (CTC margin -5.0, drug-match threshold 0.60).

| Check | Clean false alarms | Wrong digits | Confusable number | Swapped frequency | Flipped meal timing | Dropped timing | Wrong drug |
|---|---:|---:|---:|---:|---:|---:|---:|
| Whisper transcription | 0.0 % (0/8) | 100 % | 87.5 % | 100 % | 100 % | 100 % | 87.5 % |
| wav2vec 2.0 transcription | 62.5 % (5/8) | 100 % | 100 % | 100 % | 100 % | 100 % | 87.5 % |
| Targeted CTC scoring | 0.0 % (0/8) | 0.0 % | 62.5 % | 75.0 % | 100 % | 50.0 % | 62.5 % |
| **Combined rule** | **0.0 % (0/8)** | **100 %** | **87.5 %** | **100 %** | **100 %** | **100 %** | **87.5 %** |

Two held-out errors were missed by the combined rule: `b10` eighteen/eighty and `b11`
venlafaxine/desvenlafaxine. The small wav2vec 2.0 checkpoint had 62.5 % clean false alarms on synthetic FastSpeech
2 speech and is therefore not part of the combined gate.

![Verification by error type](figures/verification_by_error.png)

## Speech quality, pronunciation and engines (Phases 5-6)

Eight held-out clean prescriptions (b05-b12); CER/WER from both ASR models; UTMOS22 strong predicted naturalness:

| Condition | Whisper WER / CER | Whisper drug WER / CER | wav2vec 2.0 WER / CER | UTMOS mean ± std | RTF mean | Time to first audio |
|---|---:|---:|---:|---:|---:|---:|
| FastSpeech 2 flat | 0.0955 / 0.0243 | 0.625 / 0.215 | 0.3674 / 0.1208 | 3.539 ± 0.331 | 0.032 | 0.117 s |
| FastSpeech 2 planned | 0.0282 / 0.0126 | 0.375 / 0.085 | 0.3791 / 0.1271 | 2.875 ± 0.158 | 0.030 | 0.130 s |
| Kokoro planned | 0.0185 / 0.0071 | 0.250 / 0.048 | 0.2260 / 0.0731 | 4.515 ± 0.010 | 0.381 | 1.547 s |

Measured model footprint: FastSpeech 2 + HiFi-GAN 75,320,773 parameters / 313.0 MB checkpoint; Kokoro-82M
81,810,022 parameters / 327.2 MB checkpoint. Kokoro is the most intelligible and highest predicted naturalness;
planned FastSpeech 2 has lower Whisper WER than flat but lower UTMOS.

Pronunciation over all 50 drug names in the carrier "Take {drug}." (Whisper CER; full table in
[phase6_results.md](phase6_results.md)): Kokoro plain text was best (Whisper CER 0.0906, drug CER 0.1680);
FastSpeech 2 fallback G2P and the versioned lexicon gave identical results (Whisper CER 0.2629, drug CER 0.4712)
because the lexicon was built from the same misaki/espeak fallback routing; respelling substitution made both
engines worse (Kokoro Whisper CER 0.2520; FastSpeech 2 0.2686). Several espeak-derived drug pronunciations are
poor and need clinical/phonetic review.

![Speech quality comparison](figures/speech_quality.png)

## Application and latency (Phase 7)

The FastAPI app (`/parse`, `/ask`, `/synthesize`, `/verify`, `/health`, `/sources/...`, `/`) and web page are
built; app-mode startup to a ready `/health` took 185.9 s with cached data/weights, and real HTTP calls returned
`/health` = ok with 864 passages and 50 drugs. Full-run in-process latency (models already loaded; mean of 1-5
repeats): `/ask` 1.3-32.8 ms server-side; `/parse` wall 13.8 ms in-process / 46.7 ms real HTTP; warm dose-only
`/synthesize` 712.4 ms mean (synth 210.8 + verify 489.8); high-risk referral 1115.8 ms; missed-dose verbatim
2503.6 ms; `/verify` 494.8 ms. Cold real-HTTP synthesis including loading Whisper/wav2vec 2.0 took 14.76 s.
**Docker was not built or run** because no Docker binary was available in the development environment.

![Application latency](figures/app_latency.png)

## Human evaluation (Phase 8)

The lite package generates 4 medicines × 4 conditions (FastSpeech 2 flat/planned × reading/listening style),
16 verified audio stimuli, 17 trials including one duplicate attention check, and 4 side-by-side preference
pairs; recall questions are clickable four-option choices; a self-contained HTML form exports JSON responses,
and the analysis cell computes recall, MOS with 95 % CIs, paired contrasts, sign-test preferences, UTMOS-human
MOS correlation and figures once real responses are placed under `results/phase8_human/responses/`. **No
participant data exist yet; no human results are reported or fabricated.** The full 6-item free-text version is
available with `lite=False`. See [phase8_results.md](phase8_results.md).

## Costs

API spend is **$0** for Phases 1-8: all models and the language-model client path are local/open-weight or unused
in this environment (no LLM key configured). Local model/cache footprint: wav2vec 2.0 378 MB, Whisper 1.62 GB,
UTMOS22 392 MB, FastSpeech 2 + HiFi-GAN 313 MB, Kokoro 327 MB, plus embeddings/leaves (~0.2 GB).

Details and deviations: [phase2_results.md](phase2_results.md), [phase3_results.md](phase3_results.md),
[phase4_results.md](phase4_results.md), [phase5_results.md](phase5_results.md),
[phase6_results.md](phase6_results.md), [phase7_results.md](phase7_results.md),
[phase8_results.md](phase8_results.md), and the course/related-work report [report.md](report.md).
