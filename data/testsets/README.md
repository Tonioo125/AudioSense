# Test sets

Written for this project and licensed under CC BY 4.0. No leaflet text and no real prescriptions or patient data.

## prescriptions_v1.csv (347 rows)

| Subset | Rows | Origin |
|---|---:|---|
| `hand` | 107 | Written row by row in US style (`style:us`) and European/Indonesian Latin style (`style:eu`). The expected values were fixed before the parser was first run. Drafted by an AI coding assistant. **Not yet reviewed by a pharmacist.** |
| `generated` | 240 | Built by `generate_prescriptions` (seed 1234). The expected values are the slots the text was built from, never parser output. |

Drug, strength and dose are combined freely, so many rows are not clinically realistic. The set tests reading, not prescribing.

Columns: `id`, `subset`, `source_note`, `text` (the prescription line), then the expected values. Empty means "not stated".

| Column | Meaning |
|---|---|
| `drug` | Generic name without salt words, also for unsupported medicines |
| `strength`, `strength_unit` | Product strength, for example `50`, `mg` or `200`, `mg/5ml` |
| `dose_amount`, `dose_amount_max`, `dose_unit` | Amount per intake. `_max` is filled for ranges such as 1-2 tablets. A teaspoon (`cth`) is 5 ml |
| `form`, `route` | Dosage form and route, only when written in the line |
| `frequency`, `period`, `period_unit` | `frequency` times per `period` units: `tid` is 3 per 1 day, `q8h` is 1 per 8 hours |
| `timing` | `before_meal`, `after_meal`, `with_meal`, `bedtime`, `morning`, `night` or `none` |
| `as_needed` | 1 for `prn` or `s.n.s`, otherwise 0 |
| `duration`, `duration_unit` | Length of treatment |

## router_questions_v1.csv (468 rows)

117 question templates, each filled with 4 supported medicines. Templates were drafted by an AI coding assistant, not collected from real users. Built by `build_router_set` (seed 1234).

Columns: `id`, `template_id` (paraphrase family, the unit of the train/test split), `label` (`purpose`, `side_effects`, `warnings`, `storage`, `missed_dose`, `high_risk`), `high_risk_type` (`interactions`, `pregnancy_breastfeeding`, `overdose`, `stopping_changing`, `emergency`, or empty), `drug`, `question`.
