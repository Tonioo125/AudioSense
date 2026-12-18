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
| CMU Pronouncing Dictionary (via NLTK `cmudict`) | Cross-check of the Phase 5 lexicon on ordinary words; not redistributed | BSD-2-Clause | Carnegie Mellon University |

## Code

| Project | Used for | License |
|---|---|---|
| ParseRx (github.com/coderxio/parserx) | Parser baseline and fallback (Phase 2). Fetched at commit 85d213c into the git-ignored `vendor/`, not redistributed | Apache 2.0 |
| ONNX Runtime | Runs the embedding models (Phase 3) | MIT |
| tokenizers (Hugging Face) | Tokenization for the embedding models (Phase 3) | Apache 2.0 |
| scikit-learn | Question router classifier (Phase 2) | BSD-3-Clause |
| SpeechBrain | Loads and runs the FastSpeech 2 and HiFi-GAN checkpoints (Phase 5) | Apache 2.0 |
| misaki | English G2P for the drug lexicon and for out-of-vocabulary words (Phase 5) | Apache 2.0 |
| espeak-ng (via `espeakng-loader`) | G2P fallback while building the lexicon (Phase 5). Installed as a wheel, not vendored or redistributed | GPL-3.0 |
| Kokoro | Runs the Kokoro-82M quality reference (Phase 5) | Apache 2.0 |
| PyTorch / torchaudio | Speech model runtime (Phase 5-6, `requirements-speech.txt`); CTC forced alignment (Phase 6) | BSD-3-Clause |
| SciPy | Polyphase resampling for the Phase 5 speech audio; contour statistics (Phase 6) | BSD-3-Clause |
| Hugging Face Transformers | Loads and runs the Phase 6 wav2vec 2.0 and Whisper checkpoints | Apache 2.0 |
| SpeechMOS (`tarepan/SpeechMOS:v1.2.0`) | Loads the UTMOS22 strong naturalness predictor (Phase 6) | MIT |
| FastAPI / Starlette | REST API for the local application (Phase 7) | MIT / BSD-3-Clause |
| Uvicorn | ASGI server for the local application (Phase 7) | BSD-3-Clause |
| HTTPX | In-process HTTP client used for Phase 7 latency tests (Phase 7) | BSD-3-Clause |
| SoundFile (libsndfile) | Writes the Phase 5 audio samples | BSD-3-Clause |
| Praat / Parselmouth | F0 measurement for control calibration (Phase 5, optional import) | GPL-3.0 |
| pyloudnorm | Integrated loudness measurement and normalization (Phase 5, optional import) | MIT |
| HyperPyYAML | Loads the SpeechBrain checkpoint configuration without its G2P front-end (Phase 5) | Apache 2.0 |
| Pillow | Checks, shrinks and re-encodes leaflet photos before OCR (Phase 9) | MIT-CMU (HPND) |
| NLTK | One-off `cmudict` cross-check of the Phase 5 lexicon (optional, not a runtime dependency) | Apache 2.0 |

## Models

| Model | Revision | Used for | License |
|---|---|---|---|
| BAAI/bge-small-en-v1.5 (ONNX) | 5c38ec7 | Retrieval and question router (Phase 3) | MIT |
| sentence-transformers/all-MiniLM-L6-v2 (ONNX) | 1110a24 | Retrieval comparison (Phase 3) | Apache 2.0 |
| cross-encoder/nli-deberta-v3-xsmall (ONNX, quantized) | a150876 | Groundedness check (Phase 4) | Apache 2.0 |
| speechbrain/tts-fastspeech2-ljspeech | c50d854 | Controllable TTS engine (Phase 5), weights in git-ignored `models/` | Apache 2.0 |
| speechbrain/tts-hifigan-ljspeech | 17fbdc3 | Vocoder paired with FastSpeech 2 (Phase 5) | Apache 2.0 |
| hexgrad/Kokoro-82M (`af_heart`) | f3ff357 | Quality reference voice (Phase 5), weights in git-ignored `models/kokoro/` or the HF cache | Apache 2.0 |
| facebook/wav2vec2-base-960h | 22aad52 | CTC transcription, targeted slot scoring and forced alignment (Phase 6), weights in the HF cache | Apache 2.0 |
| openai/whisper-large-v3-turbo | 41f01f3 | Comparison transcription model (Phase 6), weights in the HF cache | MIT |
| tarepan/SpeechMOS (`utmos22_strong`, UTMOS22) | ed25eac | Predicted naturalness MOS (Phase 6), weights in the torch hub cache | MIT |

Phase 7-8 models are added when those phases use them.

Phase 9 also calls a Google service through the Gemini API (not downloaded, used under the Gemini API terms): `gemini-3.5-flash-lite` reads leaflet photos and writes quoted answers. Photos and leaflet passages leave the machine.

## Disclaimer carried from the sources

Do not rely on openFDA to make decisions regarding medical care. AudioSense is not made, endorsed or checked by the FDA, the National Library of Medicine, or any company whose labels it uses.
