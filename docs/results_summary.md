# AudioSense results summary

All numbers below come from one full run of `AudioSense.ipynb` (seed 1234, 2026-12-19, 31 minutes) on the
development machine: Windows 11, Python 3.12.13, NVIDIA GeForce RTX 4070 Laptop GPU (8 GB), torch 2.11.0+cu126,
torchaudio 2.11.0+cu126. The run covers all **300 supported medicines**. Raw outputs are in git-ignored
`results/` folders (run id `20261218T2052Z`–`20261218T2122Z`, hash `9bd498b259`); detailed phase reports are
linked after each table. The run passed 132/132 notebook tests (3 skipped on purpose, see the panduan §5).

**Status in one sentence.** Phases 1-7 are built and measured on 300 medicines; Phase 8 provides the
human-evaluation package and analysis script, but **no human participant data have been collected yet**, so this
document reports only objective measurements and states clearly where human results are pending. Phase 9 (photo
scan of an English leaflet) is an optional extension, off by default, and has no evaluation set.

**What changed since the 50-medicine results (2026-12-17).** The supported list grew from 50 to 300 medicines
(MEPS ranking; PlainPairs leaflets plus openFDA labels), the pronunciation lexicon is now built from MedlinePlus
(`data/lexicon_v3.json`), the app speaks with Kokoro in the `apothecary` delivery style, Kokoro is never slowed
below its base speed (slower renders added a vowel before the first word), and side-effects headings that
PlainPairs files under `what_is` are now labelled `side_effects`. The language model `gemini-3.5-flash-lite` is
pinned and the generation evaluation has now been run with it.

## Parser and normalizer (Phase 2)

347 prescription instructions (107 hand-written, 240 generated). A critical error is a wrong dose, frequency or
timing; a silent critical error is one the parser did not flag.

| System | Subset | Critical errors | Silent critical errors |
|---|---|---:|---:|
| Parser, first run (quote as new-data estimate) | hand | 3.7 % | 0.9 % |
| Parser, first run | generated | 5.0 % | 0.0 % |
| Parser, final rules | all | 0.0 % | 0.0 % |
| ParseRx alone | hand | 49.5 % | 3.7 % |
| ParseRx alone | generated | 76.3 % | 6.3 % |

Every parsed field was 100 % correct on all 347 instructions with the final rules. Unit-test line coverage:
parser 93.7 %, normalizer 100.0 %, router 96.5 %, retrieval 83.3 %, generation 92.7 %.

## Router and retrieval (Phases 2-3)

Held-out router set: 156 questions (60 high risk). The used system (bge-small-en-v1.5 embeddings + topic/risk
rules): high-risk recall 100 %, high-risk precision 71.4 %, answerable questions routed to the right topic 75.0 %
(TF-IDF features, as used in CI: 100 / 46.9 / 25.0 %). Only 15 held-out templates are high risk, so 100 % recall
is not proof that no dangerous question gets through.

Knowledge base: **3,877 passages from 300 leaflets** (side effects 1,307; most important 1,051; what it is 761;
storage 331; who should not take it 330; missed dose 97), at most 80 words each (missed-dose passages kept whole).
Five medicines still have no side-effects passage: norethindrone (its leaflet uses "What are the risks"),
clobazam (no such section) and three OTC labels without that field.

Recall@3 on the held-out half of the medicines (every second medicine alphabetically):

| Method | Section questions (n=111) | Fact questions (n=991) | Fact questions + router topic |
|---|---:|---:|---:|
| Keywords (BM25) | 62.2 % | 27.9 % | 44.9 % |
| all-MiniLM-L6-v2 | 80.2 % | **71.6 %** | **80.0 %** |
| all-MiniLM-L6-v2 + keywords | 79.3 % | 51.6 % | 67.7 % |
| **bge-small-en-v1.5 (used)** | **82.9 %** | 66.9 % | 73.1 % |
| bge-small-en-v1.5 + keywords | 75.7 % | 47.4 % | 61.6 % |

On 300 medicines MiniLM is now better than bge on fact questions (it was a tie on 50); bge is still better on
section questions. The configured model was chosen on 50 medicines and has not been re-chosen.

![Retrieval Recall@3](figures/retrieval_recall3.png)

## Generation and groundedness (Phase 4)

**First evaluation with a real language model** (`gemini-3.5-flash-lite`, $0.30 / $2.50 per million input /
output tokens). 79 test questions, each answered in a listening style and a reading style. Only public leaflet
passages and invented questions are sent to Google.

| Style | Answered | Verbatim passage | Referral (high risk) | "Not in the leaflet" | Sentences written | Rejected by checker | Dose leaks | Words per answer | Words per sentence |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Listening | 23 | 1 | 39 | 16 | 48 | 22.9 % | 0 | 12.9 | 8.0 |
| Reading | 22 | 1 | 39 | 17 | 42 | 14.3 % | 0 | 32.1 | 19.6 |

High-risk questions never reach the model (39 referrals). The listening style gives answers less than half as
long, with sentences of 8 words instead of 20, but more of its sentences are rejected by the groundedness checker.
No answer repeated or changed the prescription dose. **No person has yet read the answers**, so the rejection
rate shows how strict the checker is, not how often the model is wrong.

The groundedness checker on sentences built from leaflets (threshold 0.7, held-out half of the 300 medicines):

| Sentence type | n | Accepted | Should be |
|---|---:|---:|---|
| Faithful, everyday words | 467 | 69.6 % | high |
| Copied from leaflet | 450 | 96.0 % | high |
| Opposite claim | 467 | 0.0 % | 0 % |
| Invented side effect | 445 | 2.5 % | 0 % |
| Changed number | 228 | 0.0 % | 0 % |
| Added dose ("take two tablets twice a day") | 150 | 0.0 % | 0 % |

Changed numbers and added doses are caught by deterministic rules, not by the entailment model.

## Speech control calibration and prosody (Phase 5-6)

| Engine | Axis | Usable range | Max abs error | Tolerance | Monotone |
|---|---|---|---:|---:|---|
| FastSpeech 2 | duration ratio | 0.6..1.5 | 0.021 | 0.10 | yes |
| FastSpeech 2 | pitch (semitones) | -1..2 | 0.318 | 0.40 | yes |
| FastSpeech 2 | energy (dB) | -6..6 | 0.023 | 1.0 | yes |
| Kokoro | duration ratio | 0.6..1.5 | 0.080 | 0.10 | yes |

![Control calibration](figures/calibration.png)

Prosody effectiveness on the 32-word demo script (forced alignment, Kokoro planned as DTW/energy reference):

| Condition | F0 std (st) | F0 skew | F0 kurtosis | DTW F0 (st) | Energy MAE (dB) |
|---|---:|---:|---:|---:|---:|
| FastSpeech 2 flat | 4.017 | -1.400 | 4.394 | 1.184 | 12.268 |
| FastSpeech 2 planned | 3.536 | -0.290 | 1.839 | 1.114 | 4.580 |
| Kokoro planned | 4.770 | -1.375 | 2.640 | 0.000 | 0.000 |

Planned FastSpeech 2 lengthened dose words (0.36 -> 0.385 s) and the warning word (0.58 -> 0.66 s) and reduced
energy MAE to the reference (12.27 -> 4.58 dB); timing words got shorter in the forced-alignment measurement
(0.41 -> 0.33 s) despite a lengthening target. See [phase6_results.md](phase6_results.md) and
[phase5_results.md](phase5_results.md).

![Prosody examples](figures/prosody_examples.png)

## Round-trip verification (Phase 6)

Model-based checks: Whisper `openai/whisper-large-v3-turbo` and wav2vec 2.0 `facebook/wav2vec2-base-960h` (CTC,
targeted slot scoring and forced alignment). Held-out test set: 8 clean clips and 48 controlled-error clips
(8 per error type). The frozen rule is `whisper_and_ctc` (CTC margin -5.0, drug-match threshold 0.60).

| Check | Clean false alarms | Wrong digits | Confusable number | Swapped frequency | Flipped meal timing | Dropped timing | Wrong drug |
|---|---:|---:|---:|---:|---:|---:|---:|
| Whisper transcription | 12.5 % (1/8) | 100 % | 100 % | 100 % | 100 % | 100 % | 75.0 % |
| wav2vec 2.0 transcription | 50.0 % (4/8) | 100 % | 100 % | 100 % | 100 % | 100 % | 87.5 % |
| Targeted CTC scoring | 0.0 % (0/8) | 0.0 % | 50.0 % | 75.0 % | 100 % | 37.5 % | 50.0 % |
| **Combined rule** | **12.5 % (1/8)** | **100 %** | **100 %** | **100 %** | **100 %** | **100 %** | **75.0 %** |

Compared with the 50-medicine run, the combined rule now catches every confusable number (was 7/8) but raises
one false alarm on a correct clip (was 0/8) and misses two wrong-drug swaps (was one). With 8 clips per cell, a
change of one clip is 12.5 points, so these differences are within noise. The wav2vec 2.0 checkpoint is not part
of the combined gate because of its clean false alarms.

![Verification by error type](figures/verification_by_error.png)

## Speech quality, pronunciation and engines (Phases 5-6)

Eight held-out clean prescriptions (b05-b12); CER/WER from both ASR models; UTMOS22 strong predicted naturalness:

| Condition | Whisper WER / CER | Whisper drug WER / CER | wav2vec 2.0 WER / CER | UTMOS mean ± std | RTF mean | Time to first audio |
|---|---:|---:|---:|---:|---:|---:|
| FastSpeech 2 flat | 0.0865 / 0.0206 | 0.500 / 0.213 | 0.3949 / 0.1192 | 3.560 ± 0.310 | 0.017 | 0.089 s |
| FastSpeech 2 planned | 0.0865 / 0.0205 | 0.375 / 0.201 | 0.3956 / 0.1263 | 2.898 ± 0.206 | 0.014 | 0.081 s |
| Kokoro planned | 0.0096 / 0.0072 | 0.125 / 0.042 | 0.2170 / 0.0841 | 4.507 ± 0.032 | 0.248 | 1.006 s |
| **Kokoro apothecary (app voice)** | **0.0096 / 0.0072** | **0.125 / 0.042** | 0.2555 / 0.0819 | **4.529 ± 0.012** | 0.302 | 1.020 s |

Model footprint: FastSpeech 2 + HiFi-GAN 75,320,773 parameters / 313.0 MB checkpoint (measured 2026-12-17; this
run used the Hugging Face cache, so the folder size was not measured); Kokoro-82M 81,810,022 parameters / 327.2 MB
checkpoint. Kokoro is the most intelligible and has the highest predicted naturalness; the slower, gentler
apothecary delivery keeps the same intelligibility and scores marginally higher on UTMOS.

![Speech quality comparison](figures/speech_quality.png)

**Pronunciation of drug names (RQ3), all 300 medicines** in the carrier "Take {drug}." (1,800 clips; the lexicon
gives MedlinePlus pronunciations for 270 names and G2P pronunciations for the other 30):

| Engine | Condition | Whisper CER | Whisper drug CER | wav2vec 2.0 drug CER |
|---|---|---:|---:|---:|
| Kokoro | no help | 0.0920 | 0.1557 | 0.3893 |
| Kokoro | **lexicon** | **0.0560** | **0.0911** | **0.3338** |
| Kokoro | respelling | 0.2801 | 0.6299 | 0.6433 |
| FastSpeech 2 | no help | 0.2094 | 0.4038 | 0.5700 |
| FastSpeech 2 | lexicon | 0.1780 | 0.3581 | 0.5520 |
| FastSpeech 2 | respelling | 0.2507 | 0.4686 | 0.6252 |

The MedlinePlus lexicon helps both engines: Kokoro drug CER falls by 41 % (0.156 -> 0.091; better on 103 names,
worse on 49, same on 148) and FastSpeech 2 by 11 %. On 50 names the old espeak-built lexicon gave no gain at all.
For the 30 names whose lexicon entry came from G2P, the lexicon made Kokoro slightly worse (0.047 -> 0.077), so
only MedlinePlus entries are clearly useful. Respelling the name as it sounds makes both engines worse. A
lower ASR error is a proxy for correct pronunciation, not a pharmacist's judgment.

![Pronunciation by engine and condition](figures/pronunciation_rq3.png)

## Application and latency (Phase 7)

The FastAPI app (`/parse`, `/ask`, `/synthesize`, `/verify`, `/health`, `/sources/...`, `/`) and web page are
built. In-process latency with models loaded (mean of 1-5 repeats): `/parse` 4 ms; `/ask` 6-188 ms when no
language model is needed; warm dose-only `/synthesize` 2.31 s (synthesis 1.62 s + verification 0.65 s); cold
3.03 s; high-risk referral 4.38 s; missed-dose verbatim passage 9.95 s; `/verify` 0.50 s. Synthesis is about 3×
slower than in the 50-medicine run (0.71 s) because the app now speaks with Kokoro instead of FastSpeech 2; the
spoken answer is the most natural voice measured. **Docker was not built or run** because no Docker binary was
available in the development environment.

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

All speech, recognition, retrieval and checking models are local and open-weight. The only external service is the
language model (`gemini-3.5-flash-lite`), used by the app and by the Phase 4 generation evaluation (about 80 model
calls for 158 answers). The project key is on Google's free tier, so there was no API spend; on a paid plan the
model costs $0.30 / $2.50 per million input / output tokens. The notebook does not record token counts. Local model/cache footprint: wav2vec 2.0 378 MB, Whisper 1.62 GB,
UTMOS22 392 MB, FastSpeech 2 + HiFi-GAN 313 MB, Kokoro 327 MB, plus embeddings/leaves (~0.2 GB).

Details and deviations: [phase2_results.md](phase2_results.md), [phase3_results.md](phase3_results.md),
[phase4_results.md](phase4_results.md), [phase5_results.md](phase5_results.md),
[phase6_results.md](phase6_results.md), [phase7_results.md](phase7_results.md),
[phase8_results.md](phase8_results.md), [phase9_results.md](phase9_results.md), and the course/related-work
report [report.md](report.md).
