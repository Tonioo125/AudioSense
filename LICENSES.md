# Third-party data, code and models

The project code is under the repository `LICENSE` (MIT). Everything below keeps its own terms. Entries are added in the phase that first uses them; nothing is listed before it is verified.

## Data

| Source | Used for | Terms | Credit |
|---|---|---|---|
| PlainPairs v0.1.0 (huggingface.co/datasets/obadakr/plainpairs) | Patient leaflet text for the knowledge base | Per-source terms in the dataset's LICENSES.md; project additions CC0 1.0; label text from openFDA. Text of labels with a company copyright mark is not released. | Kraishan, O. (2026). arXiv:2611.21160 |
| openFDA drug labels (via PlainPairs) | Label text | Public domain, CC0 1.0 | Data provided by the U.S. Food and Drug Administration (https://open.fda.gov) |
| DailyMed (via PlainPairs) | Text structure of `current` labels | U.S. National Library of Medicine | Courtesy of the National Library of Medicine |
| `data/testsets/` | Parser and router evaluation | CC BY 4.0 | Written for this project |
| LJSpeech | Training data of the pretrained TTS checkpoints (Phase 5) | Public domain | Ito, K. and Johnson, L. (2017) |

## Code

| Project | Used for | License |
|---|---|---|
| ParseRx (github.com/coderxio/parserx) | Parser baseline and fallback (Phase 2). Fetched at commit 85d213c into the git-ignored `vendor/`, not redistributed | Apache 2.0 |
| ONNX Runtime | Runs the embedding models (Phase 3) | MIT |
| tokenizers (Hugging Face) | Tokenization for the embedding models (Phase 3) | Apache 2.0 |
| scikit-learn | Question router classifier (Phase 2) | BSD-3-Clause |

## Models

| Model | Revision | Used for | License |
|---|---|---|---|
| BAAI/bge-small-en-v1.5 (ONNX) | 5c38ec7 | Retrieval and question router (Phase 3) | MIT |
| sentence-transformers/all-MiniLM-L6-v2 (ONNX) | 1110a24 | Retrieval comparison (Phase 3) | Apache 2.0 |
| cross-encoder/nli-deberta-v3-xsmall (ONNX, quantized) | a150876 | Groundedness check (Phase 4) | Apache 2.0 |

Speech models are added in Phases 5 and 6.

## Disclaimer carried from the sources

Do not rely on openFDA to make decisions regarding medical care. AudioSense is not made, endorsed or checked by the FDA, the National Library of Medicine, or any company whose labels it uses.
