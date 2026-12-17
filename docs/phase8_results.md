# Phase 8 results

Phase 8 builds the human-evaluation package, the analysis script, the consolidated results summary and the
course/related-work report. **No human participant data have been collected, and no human results are reported
or fabricated.** The only participant-like data in the repository are tiny synthetic test fixtures inside the
unit tests; they exercise the analysis code and are never written to `results/`.

**Status.** The package generator, self-contained HTML form, analysis pipeline and report are built and tested.
The generated package lives under the git-ignored `results/phase8_human/<timestamp>_<config-hash>/` folder (it
contains leaflet warning text and audio, which are not committed). The analysis cell is ready for exported
responses placed under `results/phase8_human/responses/`; until then it prints that no responses were collected
and creates no analysis outputs.

## Generated package

Final full-run package: `results/phase8_human/20261217T091353Z_ce577e8944/` (git-ignored; 29 files,
15.84 MB total: 24 WAV clips = 15.72 MB, `form.html` 49.4 KB, `stimuli.json` 55.0 KB, `responses_template.json`,
`config.json`, `environment.json`). Six items were generated, giving 24 condition stimuli + 1 duplicate
attention-check trial (25 trials) and 12 preference pairs. **All 24 stimuli passed the round-trip verification
gate** and UTMOS22 was computed for every clip.

| Item | Drug | Base | Warning concept | Section / chunk id |
|---|---|---|---|---|
| item_01 | sertraline | b01 | suicidal_thoughts | `most_important`, `sertraline/most_important/1` |
| item_02 | gabapentin | b03 | stopping | `most_important`, `gabapentin/most_important/2` |
| item_03 | pregabalin | b04 | allergy | `who_should_not`, `pregabalin/who_should_not/0` |
| item_04 | omeprazole | b05 | kidney_problems | `most_important`, `omeprazole/most_important/0` |
| item_05 | fluoxetine | b06 | suicidal_thoughts | `most_important`, `fluoxetine/most_important/0` |
| item_06 | lorazepam | b09 | stopping | `most_important`, `lorazepam/most_important/3` |

The leaflet warning text itself stays only in the git-ignored manifest/audio, not in this document. Script style
metrics across the six items: reading style averaged 29.17 words/answer and 9.28 words/sentence; listening style
averaged 39.50 words/answer and 9.53 words/sentence (both 0 bracketed answers), because listening adds the
repeated main dose instruction. Mean stimulus duration and UTMOS22 predicted naturalness by condition:

| Condition | Clips | Verified | Mean duration (s) | Mean UTMOS22 |
|---|---:|---:|---:|---:|
| flat_reading | 6 | 6/6 | 12.17 | 3.377 |
| flat_listening | 6 | 6/6 | 15.46 | 3.095 |
| planned_reading | 6 | 6/6 | 14.06 | 2.436 |
| planned_listening | 6 | 6/6 | 17.73 | 2.400 |

The package generator ran in the full notebook run (cell 63) after the Phase 5/6 models were loaded; the
analysis cell (cell 64) printed that no human responses were collected yet, as expected.

The package is produced by `run_human_package_generation` (called from the notebook; it reuses the calibrated
FastSpeech 2 engine, the knowledge base and the Phase 6 verifier; it adds no new model):

- **Design.** Within-subject, randomized browser order. Six medicines selected deterministically from the
  verification base prescriptions whose leaflets contain a short mapped warning sentence. Each medicine yields
  four audio conditions: FastSpeech 2 **flat** vs **planned** realisation × **reading** vs **listening** script
  style. Every condition was checked with the frozen Phase 6 round-trip rule (`whisper_and_ctc`, CTC margin
  `-5.0`, drug-match threshold `0.60`) and UTMOS22 predicted naturalness was stored per stimulus for the later
  human-MOS correlation.
- **Reading vs listening scripts without an LLM.** Both styles use the same leaflet warning sentence(s) and the
  same parser-derived label/dose template. Reading style keeps a longer paragraph; listening style splits
  clauses into short sentences and repeats the main dose instruction at the end (following the Phase 4
  listening-style rules). This mechanical style contrast avoids confounding the comparison with language-model
  variability; no LLM was configured in this environment.
- **Stimuli and form.** 24 WAV files (22.05 kHz), `stimuli.json` with item metadata, warning source chunk,
  script transcripts, style metrics, recall keyword groups, UTMOS scores and stimulus verification results; a
  single self-contained `form.html` (no external assets) with instructions, MOS anchor descriptions, replayable
  audio, three free-text recall questions per recording (dose, timing, warning), a 1-5 naturalness rating, a
  duplicate attention-check trial, 12 side-by-side preference pairs (planned vs flat, and listening vs reading,
  with balanced left/right orientation), and JSON response export; plus an empty
  `responses_template.json`. The inline JavaScript passed a `node --check` syntax check.
- **Human-study limitations.** Six items is short enough for one session (roughly 20-30 minutes) but is a
  prototype design; the anchors are text descriptions rather than recorded reference samples; MUSHRA is not
  included (the prompt marks it optional); the form runs locally with relative audio paths and expects the
  coordinator to collect the exported JSON. Ethics approval, consent forms, recruitment and compensation were
  not part of this development phase.

## Analysis script

`analyze_human_responses(responses, manifest, output_dir, exclude_flagged=True)` reads one or more exported
response JSON files and produces:

- `participants.csv`: validity flags — duplicate attention-check trial missing/inconsistent (MOS difference > 1
  or recall flip), straight-line MOS across all main trials, completed trial count.
- `recall_summary.csv` and `mos_summary.csv`: per-condition means, 95 % t-based confidence intervals, per-fact
  recall (dose, timing, warning) and MOS standard deviation.
- `contrasts.csv`: participant-level paired contrasts (planned − flat over styles; listening − reading over
  realizations) for overall recall, each fact type and MOS, with t statistics and p-values.
- `preference_summary.csv`: side-by-side preference counts (planned vs flat; listening vs reading), ties, win
  rate on non-ties and exact two-sided sign-test p-values.
- `trial_ratings.csv`, `condition_recall_mos.csv`, `correlations.csv`: trial-level recall/MOS/UTMOS rows,
  condition means, Pearson and Spearman correlations between UTMOS and human MOS (trial level and across the 4
  condition means) — answering the requested UTMOS-human correlation and whether higher-recall conditions also
  score higher on MOS once real responses exist.
- `human_recall_mos.png` and `utmos_vs_human_mos.png` figures.

Recall is scored automatically from normalized free text using keyword groups generated per item: strength
number + unit and dose amount + unit for dose, direction + meal/food synonyms for timing, and synonym groups for
the mapped warning concept. This is reproducible but lexical; manual adjudication or fuzzy semantic scoring may
be added before a full study. The analysis code is exercised by unit tests on a synthetic fixture (participants,
contrast rows, preference counts, flags, CSV/figure writing), not by fabricated study results.

## Reading the analysis outputs once data exist

Place each participant's exported file (for example `responses_P-ABC123.json`) under
`results/phase8_human/responses/` and re-run the notebook's Phase 8 analysis cell. It writes a timestamped
`results/phase8_analysis/<...>/` folder with the tables and figures above and prints excluded participants.
No network or API is needed. Do not commit response files if they contain participant identifiers.

## Tests and coverage (final full notebook run)

- **Full non-CI run:** `108/108 passed or skipped` = **107 passed, 1 skipped** (no failures). The skipped test is
  `test_phase7_http_synthesis_and_verify_unavailable`, intentionally skipped when the speech stack is available
  because `/synthesize` is covered by the Phase 7 latency benchmark.
- **CI mode (`AUDIOSENSE_CI=1`, only `requirements.txt`):** `108/108 passed or skipped` (**95 passed, 13
  skipped** needing downloaded data, models or the speech stack). `ruff check AudioSense.ipynb` passes. The
  generated form's inline JavaScript passed `node --check` (Node v20.20.2) during development.
- **Coverage from the final full run:**

| Component | Lines | Executed | % |
|---|---:|---:|---:|
| parser | 231 | 216 | 93.5 |
| normalizer | 129 | 129 | 100.0 |
| router | 57 | 55 | 96.5 |
| retrieval | 132 | 107 | 81.1 |
| generation | 109 | 89 | 81.7 |
| speech_lexicon | 108 | 77 | 71.3 |
| speech_prosody | 44 | 42 | 95.5 |
| speech_audio | 143 | 128 | 89.5 |
| speech_engines | 241 | 163 | 67.6 |
| speech_calibration | 85 | 18 | 21.2 |
| speech_demo | 13 | 0 | 0.0 |
| speech_verify | 270 | 230 | 85.2 |
| speech_asr | 146 | 1 | 0.7 |
| speech_eval | 494 | 104 | 21.1 |
| app | 299 | 163 | 54.5 |
| human_eval | 422 | 275 | 65.2 |

The gates pass (parser, normalizer, router, prosody planner and verifier ≥80 %, SSML serializer fully covered).
`human_eval`, `app`, `speech_asr` and `speech_eval` are reported for information; their heavy paths are exercised
by the full-run package/latency cells and tests rather than the unit-test replay.

## Deviations

1. **No human results yet.** The primary comprehension/recall and MOS/preference outcomes remain unmeasured;
   the package is ready for data collection, but no claims about listener recall, naturalness or UTMOS-human
   correlation are made.
2. **Deterministic extractive style rewriting.** Reading vs listening scripts are generated mechanically from
   leaflet sentences rather than by an LLM; this is a different (more controlled) manipulation than the Phase 4
   LLM prompt styles and should be described that way in the study write-up.
3. **Optional MUSHRA omitted.** The form implements MOS (1-5 with 95 % CIs), side-by-side preference with a
   sign test and recall; MUSHRA (optional in the prompt) is not implemented.
4. **Short prototype study.** Six items, text-only anchors, browser speech order randomization and JSON export;
   a full study would add more items, audio anchors, an online host with consent/ethics, and counterbalancing.
5. **Automated recall matching is lexical.** Synonyms not listed in the item groups can be scored wrong; manual
   review of free-text answers is recommended.
6. **Warning selection is heuristic.** The generator picks a short leaflet sentence matching a mapped warning
   concept and preferring a warning cue; the selected source chunk and sentence are stored in the manifest for
   transparency and clinical review.
7. **Docker still unverified.** As reported in Phase 7, Docker could not be built/run in this environment; the
   Phase 8 package runs from the notebook itself and does not depend on Docker.

## Open questions

- Obtain ethics/consent approval and recruit participants; decide sample size and power for the within-subject
  contrasts, and whether to run on Prolific/lab/classroom with headphones or speakers.
- Review the six selected item warnings (their chunk ids are listed above) with a clinician/pharmacist and
  confirm recall keyword synonyms before recruitment.
- Decide whether to add optional MUSHRA, recorded anchor examples and counterbalanced item presentation across
  participants.
- Decide whether real LLM-style listening/reading scripts should also be included once an LLM key/model is
  configured, and compare mechanical vs LLM style effects.
- After data collection, report the UTMOS-human MOS correlation and the recall-MOS association; the current
  synthetic UTMOS scores of the six items show planned speech scoring lower than flat, so the human study is
  needed to test whether that predicted naturalness drop is audible or clinically meaningful.

## Costs

- **API spend: $0.** Package generation uses local FastSpeech 2, the Phase 6 verifier and local UTMOS22 weights;
  no LLM or paid service was called. Generation takes roughly 1-2 minutes on the RTX 3050 once models are loaded
  (24 audio clips + verification + UTMOS scoring); the form and analysis script are pure Python/HTML/JS.
- Participant compensation and hosting costs are not incurred in this phase and remain for the study execution.
