# Phase 4 results

Measured by `AudioSense.ipynb`, part "Phase 4" (seed 1234), in the full run of 2026-12-19 on 300 medicines. Raw outputs are in the git-ignored `results/phase4_checker_eval/` and `results/phase4_generation_eval/` folders (runs `20261218T210058Z` and `20261218T210136Z`).

**Status.** The pipeline, its safety checks and the generation evaluation have run with a real language model: `gemini-3.5-flash-lite`, pinned on 2026-12-18 ($0.30 / $2.50 per million input / output tokens). Only public leaflet passages and invented test questions are sent to Google. **No person has read the generated answers yet**, so there is no human judgment of hallucination or helpfulness.

## Generation with a real language model

79 test questions about the supported medicines, each answered twice: in a listening style (short sentences for the ear) and in a reading style. Every sentence the model writes must pass the groundedness checker below before it is kept; the dose always comes from the parsed prescription, never from the model.

| Style | Answered | Verbatim passage | Referral (high risk) | "Not in the leaflet" | Sentences written | Rejected by checker | Dose leaks | Words per answer | Words per sentence | Answers with brackets |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Listening | 23 | 1 | 39 | 16 | 48 | 22.9 % | 0 | 12.9 | 8.0 | 0 % |
| Reading | 22 | 1 | 39 | 17 | 42 | 14.3 % | 0 | 32.1 | 19.6 | 4.5 % |

- The 39 high-risk questions (interactions, pregnancy, overdose, stopping a medicine) are referred to a pharmacist by the router and never reach the model.
- The listening style gives answers less than half as long, with sentences of 8 words instead of 20, and never uses brackets, which read badly aloud.
- More listening-style sentences are rejected (22.9 % vs 14.3 %). Rewording a leaflet into everyday words is exactly what the checker is strictest about (see the next table), so this is at least partly checker strictness, not model error.
- When every sentence is rejected, or retrieval finds nothing, the answer is "this is not in the leaflet; ask your pharmacist" (16-17 questions).
- No answer repeated or changed a dose.

## Groundedness checker

Each generated sentence must pass this check before it is spoken. It was tested on sentences with a known answer, built from the leaflets. The threshold (0.7) was chosen on the development half of the medicines (every second one alphabetically); the table shows the held-out half of the 300 medicines.

| Sentence | n | Accepted | Should be |
|---|---:|---:|---|
| Faithful, in everyday words ("can make you throw up") | 467 | 69.6 % | high |
| Copied from the leaflet | 450 | 96.0 % | high |
| Opposite claim ("does not cause diarrhea") | 467 | 0 % | 0 |
| Invented side effect | 445 | 2.5 % | 0 |
| Changed number | 228 | 0 % | 0 |
| Added dose ("take two tablets twice a day") | 150 | 0 % | 0 |

The checker is strict: it also removes about three in ten correct everyday sentences. That makes answers shorter, or replaces them with "ask your pharmacist", but it rarely lets a wrong claim through. On the original 50 medicines the numbers were similar (faithful 74.7 %, copied 90.7 %, invented 2.7 %, on 25 held-out medicines).

## Limits

- No person has read the 158 generated answers. A sample should be checked by a pharmacist before any claim about hallucination is made.
- The test sentences follow fixed patterns and are mostly about side effects. Errors made by a real language model are more varied.
- Changed numbers and added doses are caught by rules, not by the entailment model.
- 72 of the 300 medicines have only a prescribing label written for clinicians; answers for them are harder to put into plain words. The evaluation does not report them separately.
- The project key is on Google's free tier, so the run had no API spend. The notebook does not record token counts, so the cost on a paid plan is not known exactly; at the prices above, about 80 model calls cost a few cents.
- The check takes about 0.8 seconds per sentence and passage on a laptop CPU. This matters for the time to first audio in Phase 5.
