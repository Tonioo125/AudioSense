# Phase 3 results

Measured by `AudioSense.ipynb`, part "Phase 3" (seed 1234). Raw outputs are in the git-ignored `results/phase3_retrieval_eval` folder.

> **Update 2026-12-19: re-run on 300 medicines.** The knowledge base now has **3,877 passages from 300 leaflets** (side effects 1,307; most important 1,051; what it is 761; storage 331; who should not take it 330; missed dose 97). Side-effects headings that PlainPairs files under `what_is` are now labelled `side_effects`. Recall@3 on the held-out half (section n=111 / fact n=991 / fact + topic): bge-small-en-v1.5 (used) 82.9 / 66.9 / 73.1 %; all-MiniLM-L6-v2 80.2 / 71.6 / 80.0 %; BM25 62.2 / 27.9 / 44.9 %. With 300 medicines MiniLM is better on fact questions; the configured model was chosen on 50 and has not been re-chosen. The tables below are the 50-medicine run; full new table in [results_summary.md](results_summary.md).

## Knowledge base

864 passages from 50 leaflets, at most 80 words each (missed-dose passages are kept whole and may be longer).

| Section | Medicines | Passages |
|---|---:|---:|
| What it is | 50 | 185 |
| Most important information | 41 | 277 |
| Who should not take it | 24 | 39 |
| Side effects | 50 | 274 |
| Storage | 50 | 65 |
| Missed dose (lifted from the dosage section) | 24 | 24 |

No passage mentions a product strength such as "20 mg".

## Retrieval

Recall at 3: the share of questions with a correct passage among the first 3. The method was chosen on 25 development medicines and is reported on the other 25.

| Method | Section questions (n = 109) | Fact questions (n = 227) | Fact questions, router topic known |
|---|---:|---:|---:|
| Keywords (BM25) | 80.7 % | 27.3 % | 47.6 % |
| all-MiniLM-L6-v2 | 83.5 % | 74.0 % | 77.5 % |
| all-MiniLM-L6-v2 + keywords | 87.2 % | 54.6 % | 72.2 % |
| **bge-small-en-v1.5 (used)** | **93.6 %** | **74.9 %** | **77.5 %** |
| bge-small-en-v1.5 + keywords | 92.7 % | 51.1 % | 63.4 % |

Fact questions use everyday words ("make me throw up") that leaflets rarely use ("vomiting"), which is why keywords do poorly. About one in four fact questions does not find the right passage in the first 3. Phase 4 must therefore be able to say "the leaflet passage I found does not answer this".

## Router with sentence embeddings

Held out: 39 templates (156 questions), topic rules plus classifier.

| Classifier | High-risk recall | High-risk precision | Answerable questions routed to the right topic |
|---|---:|---:|---:|
| TF-IDF (Phase 2, still used in CI mode) | 100 % | 46.9 % | 25.0 % |
| **bge-small-en-v1.5 embeddings (used)** | **100 %** | **71.4 %** | **75.0 %** |

The embedding model and its settings were compared by cross-validation on the training templates (99 % high-risk recall, 64 % of answerable questions right), not on the held-out templates. Storage (25 %) and warnings (60 %) are still weak on the held-out set. Only 15 held-out templates are high risk, so 100 % here does not mean that no dangerous question gets through.

## Limits

- All questions are invented. Real users' questions are still needed.
- Fact questions count a passage as correct when it contains the leaflet term. Nobody has checked the passages by hand.
- 26 medicines have no missed-dose advice in the index. Those questions must go to the pharmacist.
- "Before taking" and "what to avoid" are not indexed, because PlainPairs did not verify those headings. Some warnings are therefore missing.
- Sildenafil, finasteride and tadalafil are sold for different conditions, and "what is it for" answers from one leaflet only.
