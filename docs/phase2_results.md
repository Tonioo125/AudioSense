# Phase 2 results

Measured by `AudioSense.ipynb` parts 2 to 5 (seed 1234). Raw outputs are in the git-ignored `results/phase2_*` folders.

> **Update 2026-12-19: re-run on 300 medicines.** The supported list is now 300 medicines and the generated test prescriptions were rebuilt with it. In the full run of 2026-12-19 the parser with final rules still has 0 critical and 0 silent critical errors on all 347 lines, with every field correct; ParseRx alone has 49.5 % (hand) and 76.3 % (generated) critical errors. The router numbers are unchanged (high-risk recall 100 %, precision 71.4 %, topic 75.0 %). Sections below that mention 50 medicines describe the original run.

## Prescription parser

347 lines (107 hand-written, 240 generated). A *critical error* is a wrong dose, frequency or timing. A *silent* one is a critical error the parser did not flag, so the wrong dose would have been spoken.

| System | Subset | Critical errors | Silent critical errors |
|---|---|---:|---:|
| Parser, **first run** | hand | 3.7 % | 0.9 % (1 line) |
| Parser, **first run** | generated | 5.0 % | 0.0 % |
| Parser, final | hand | 0.0 % | 0.0 % |
| Parser, final | generated | 0.0 % | 0.0 % |
| ParseRx alone | hand | 49.5 % | 3.7 % |
| ParseRx alone | generated | 74.6 % | 5.8 % |

**Quote the first-run figures as the estimate for new data.** The rules were corrected against this set afterwards, so the final 0 % only shows that the known errors are fixed. ParseRx was built for US English sigs, and about half of the set is Latin shorthand it does not support.

## Question router

Held out: 156 questions from 39 templates. After masking the medicine name, the 4 variants of a template are identical, so this is effectively 39 questions.

| System | High-risk recall | High-risk precision | Answerable questions routed to the right topic |
|---|---:|---:|---:|
| Rules only | 93.3 % | 38.9 % | 8.3 % |
| Classifier only | 100 % | 46.9 % | 25.0 % |
| Combined, topic rules final (first version) | 93.3 % | 46.7 % | 29.2 % |
| Combined, classifier may overrule topic rules (**used**) | 100 % | 46.9 % | 25.0 % |

In the first version one of the 15 high-risk templates was answered, because a topic rule fired before the classifier. The classifier may now overrule topic rules. This was decided after seeing the held-out score, so the 100 % is **not an independent result**.

**The open weakness is usefulness.** Three of four answerable questions are referred to the pharmacist, and no held-out missed-dose question gets through. In cross-validation on the training templates, the overruling alone sent about 39 % of answerable questions to the pharmacist. The training set is small (78 templates). Phase 3 replaced TF-IDF with sentence embeddings, which raised this to 75 % (see [phase3_results.md](phase3_results.md)).

The rules were not adjusted to the held-out misroutes.

## Medicine matching

50 medicines are supported. With the spelling tolerance alone (ratio 0.90), other real names in PlainPairs were accepted as supported medicines, among them dexmethylphenidate as methylphenidate, and valsartan with hydrochlorothiazide as losartan with hydrochlorothiazide. `data/known_drug_names.csv` now blocks them. Medicines that do not occur in PlainPairs are not covered by this check.

## Follow-up: prescriptions without a tablet count (2026-12-18)

Most real prescriptions say "Omeprazole 20 mg once daily" and give no tablet or capsule count. Before this change,
every one of them got "I could not read the dose … check the label". Now a tablet or capsule prescription with no
count speaks the prescribed strength: "Take twenty milligrams once a day before breakfast." Every spoken number
still comes from the prescription (`strength_as_dose`; the source of the dose words is `strength`).

- **Liquids:** they never qualify. Without a written volume ("5 mL", "1 tsp"), a liquid prescription still gets
  the check-the-label message, because a patient cannot measure milligrams of a liquid.
- **Named meals:** they are kept as written ("before breakfast" instead of "before meals").
- **Re-run on 347 test prescriptions (100 medicines):** the parser still has 0 critical and 0 silent critical
  errors. Only 2 of the 347 use the new path, and both are spoken correctly. The spoken-dose test now also checks
  that strength is spoken only when the gold record has no count. Coverage of this path is thin, and more hand
  cases are needed.

## Line coverage of the unit tests

| Component | Lines | Coverage |
|---|---:|---:|
| Parser | 231 | 93.5 % |
| Normalizer | 129 | 100 % |
| Router | 53 | 96.2 % |
| Drug selection and matching | 82 | 37.8 % (the selection code needs the downloaded data and is checked by rebuilding the lists) |
