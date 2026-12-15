# Phase 4 results

Measured by `AudioSense.ipynb`, part "Phase 4" (seed 1234). Raw outputs are in the git-ignored `results/phase4_*` folders.

**Status.** The pipeline and its safety checks are built and tested with stand-in models. **No answer has been generated with a real language model yet**, so there are no results for hallucination rate, dose leakage or listening versus reading style. These need an API key, a pinned model version and its prices in `config/settings.yaml`.

## Groundedness checker

Each generated sentence must pass this check before it is spoken. It was tested on sentences with a known answer, built from the leaflets. The threshold (0.7) was chosen on 25 development medicines; the table shows the other 25.

| Sentence | n | Accepted | Should be |
|---|---:|---:|---|
| Faithful, in everyday words ("can make you throw up") | 95 | 74.7 % | high |
| Copied from the leaflet | 75 | 90.7 % | high |
| Opposite claim ("does not cause diarrhea") | 95 | 0 % | 0 |
| Invented side effect | 73 | 2.7 % | 0 |
| Changed number | 47 | 0 % | 0 |
| Added dose ("take two tablets twice a day") | 25 | 0 % | 0 |

The checker is strict: it also removes about one in four correct everyday sentences. That makes answers shorter, or replaces them with "ask your pharmacist", but it rarely lets a wrong claim through.

## Limits

- The test sentences follow fixed patterns and are mostly about side effects. Errors made by a real language model are more varied, so a person should read a sample of real answers before any claim is made.
- Changed numbers and added doses are caught by rules, not by the entailment model.
- The check takes about 0.8 seconds per sentence and passage on a laptop CPU. This matters for the time to first audio in Phase 5.
