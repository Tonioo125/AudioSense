# Phase 7 results

Measured by `AudioSense.ipynb`, part "Phase 7" (seed 1234). Raw latency outputs are in the git-ignored
`results/phase7_latency/<timestamp>_<config-hash>/` folder. This phase adds no new model; it serves the parser,
router, knowledge base, groundedness checker, FastSpeech 2 engine and Phase 6 verifier as a local API and web page.

> **Update 2026-12-19: re-run on 300 medicines.** The latency benchmark was re-run in the full run of 2026-12-19 (RTX 4070 Laptop GPU, torch 2.11.0+cu126; `results/phase7_latency/20261218T211840Z_9bd498b259/`). The app now speaks with Kokoro (`apothecary` delivery) instead of FastSpeech 2, serves 300 medicines (3,877 passages) and answers with `gemini-3.5-flash-lite` when an API key is set. In-process means: `/parse` 4 ms; `/ask` 6-188 ms without the language model; warm dose-only `/synthesize` 2.31 s (synthesis 1.62 s + verification 0.65 s), cold 3.03 s; high-risk referral 4.38 s; missed-dose verbatim passage 9.95 s; `/verify` 0.50 s. Synthesis is about 3× slower than with FastSpeech 2 (0.71 s) in exchange for the most natural voice measured (UTMOS 4.53 vs 3.56). The tables below are the 50-medicine run of 2026-12-17; its hardware line said RTX 3050, but the development laptop has an RTX 4070 Laptop GPU.

**Status.** The REST API (`parse`, `ask`, `synthesize`, `verify`, `health`, plus source-section links), the
single-page web interface, the app-mode notebook server and the end-to-end latency benchmark are built and
tested. The local app-mode server was started and exercised over real HTTP on this machine (Windows 11, Python
3.12.10, RTX 3050, CUDA torch 2.11.0+cu130): `/health` reported `ok`, 864 leaflet passages, 50 supported drugs,
speech and ASR available, generation unavailable (no LLM API key/model configured). **Docker was not run**:
the `docker` command is not installed in this development environment, so the provided `Dockerfile` and
`docker-compose.yml` could not be built or started here. That is recorded as a deviation, not as a verified result.

## API

| Endpoint | Request | Response / behaviour |
|---|---|---|
| `GET /` | — | Self-contained HTML page: prescription, optional question, optional browser voice input, answer style, audio player, transcript with highlighted critical slots, sources with links, per-slot verification status, latency table and disclaimer |
| `GET /health` | — | Status (`ok`/`degraded`), version, modes, LLM/speech/ASR/KB availability, passage count, supported drugs, TTS engine, frozen verification rule, config hash, disclaimer |
| `POST /parse` | `{"prescription": "..."}` | Parsed JSON fields, supported flag, match method/score, confidence, issues, speakable flag, template dose sentence, dose words with word-level slots |
| `POST /ask` | `{"prescription": "...", "question": "...", "style": "listening"\|"reading"}` | Safe `Answer` fields (kind, explanation, dose sentence, sources, sentence checks), spoken transcript and weighted word slots, route/topic, parsed fields, latency breakdown |
| `POST /synthesize` | same as `/ask` | Everything from `/ask` plus base64 WAV audio (or null), sample rate, duration, render stage (`primary`/`conservative`/`template`/`blocked`) and per-slot verification report |
| `POST /verify` | `{"prescription": "...", "audio_base64": "..."}` | Round-trip verification of a supplied WAV against the parsed prescription: pass/fail, failing slot/reason, per-check and per-slot status, transcripts, latency |
| `GET /sources/{chunk_id}` | path parameter | Leaflet source section metadata and text behind the internal source links returned by `/ask` |
| `GET /docs` | — | FastAPI OpenAPI documentation |

Safety behaviour implemented in the application layer:

- Dose, frequency and timing words are rendered only from `parse_prescription` / `render_dose_sentence`
  templates; the optional LLM is never asked to write a dose.
- High-risk questions (for example "I took too much of my medicine", "Can I stop taking this medicine?")
  return the fixed referral/overdose/emergency messages from Phase 4 and never call the LLM.
- Unknown drugs return the fixed `NOT_SUPPORTED_MESSAGE`; unsupported/incomplete prescriptions return template
  messages.
- `/synthesize` calls the real Phase 6 verifier (`whisper_and_ctc`, CTC margin `-5.0`, drug-match threshold
  `0.60` frozen from the Phase 6 development tuning). If the planned render fails, it tries one conservative
  `flat=True` render, then the template-only rendering, verifying every candidate; if all fail, `audio_base64`
  is null and the response carries the failing slot/reason. Unverified audio is not returned.
- Sources are restricted to the retrieved/cited leaflet chunks and expose internal `/sources/...` links rather
  than inventing external URLs. Every JSON response includes the research-prototype disclaimer, and the web
  page shows it permanently at the top.

**Optional LLM.** `LLM` is built when `LLM_API_KEY`, `llm.experiment_model` and token prices are configured in
`.env`/`config/settings.yaml`; `/ask` then uses the Phase 4 `draft_answer` + `check_draft` pipeline and drops
unsupported sentences, falling back to a fixed message when nothing survives. Without an LLM, answerable-topic
questions return a fixed safe message plus the parsed dose template; missed-dose leaflet passages and all fixed
safety paths still work. In this run no LLM was configured, so **no generative-LLM latency or cost was measured**.

## Real HTTP app-mode smoke test

Command used locally: `AUDIOSENSE_APP=1 jupyter nbconvert --to notebook --execute --output-dir <tmp> --output
app_runtime AudioSense.ipynb`, then requests with Python `urllib` to `http://127.0.0.1:8000`. Server startup to a
ready `/health` took **185.9 s** on this machine with the dataset and model weights already cached; the health
response showed `status=ok`, `kb_passages=864`, `supported_drugs=50`, `speech_available=true`,
`asr_available=true`, `generation_available=false`, `verification_rule=whisper_and_ctc`.

| Case | Status | Wall time (ms) | Server total (ms) | Result |
|---|---:|---:|---:|---|
| `GET /health` | 200 | — | — | `ok`, 864 passages, 50 drugs |
| `POST /parse` (sertraline) | 200 | 46.7 | — | parsed |
| `POST /ask` unknown drug | 200 | 64.2 | 3.3 | `not_supported` fixed message |
| `POST /ask` supported, empty question | 200 | 29.9 | 2.3 | `answer`, dose sentence "Take one capsule by mouth once a day after meals." |
| `POST /ask` side effects (no LLM) | 200 | 62.0 | 45.2 | route `side_effects` (21.9 ms), retrieval 19.3 ms, `not_in_leaflet` fixed fallback with dose sentence |
| `POST /ask` overdose question | 200 | 25.8 | 3.2 | route `high_risk`, fixed overdose referral |
| `POST /ask` missed dose (omeprazole) | 200 | 36.9 | 28.2 | route `missed_dose`, `verbatim` leaflet passage, source chunk |
| `POST /ask` "Can I stop taking this medicine?" | 200 | 28.1 | 2.4 | route `high_risk`, fixed referral |
| `POST /synthesize` dose-only, cold | 200 | 14756.9 | 14717.7 | `primary`, verification passed; synth 453.0 ms, verify 14261.7 ms (loads wav2vec2 + Whisper models); 285 KB WAV |
| `POST /synthesize` dose-only, warm | 200 | — | — | see full-run benchmark table below |
| `POST /verify` on synthesized dose WAV | 200 | 676.1 | 653.2 | passed; verify 628.4 ms |
| `POST /synthesize` overdose referral, warm | 200 | 1571.2 | 1550.2 | `primary`, verification passed (drug, strength, message slots); synth 596.0 ms, verify 948.3 ms |

The cold synthesis request is dominated by loading the Whisper and wav2vec 2.0 verification models; once
loaded, a dose-only synthesis plus verification takes roughly 1.5-2 s on this machine (see the repeated
measurements below). Localhost `urllib` wall times include HTTP/client overhead; server totals come from the
response's `latency_ms` field. The first warm dose-only synthesis after model load was not measured in this
manual smoke test, because the benchmark cell below appends that measurement on every full notebook run.

## Full-run in-process latency benchmark

The Phase 7 notebook cell runs after the Phase 6 evaluation cells in the same full-run process, so the wav2vec 2.0
and Whisper verification models are already in memory when the benchmark starts. Results are in
`results/phase7_latency/20261217T080104Z_ce577e8944/` (`latency.csv`, `latency.json`, `app_example.wav`, plus
`config.json` and `environment.json`). Wall times come from `fastapi.testclient.TestClient`; server totals and
component breakdowns come from each response's `latency_ms`.

| Case | Status | Repeats | Wall mean / median (ms) | Wall min-max (ms) | Server total (ms) | Server breakdown (ms) | Result |
|---|---:|---:|---:|---:|---:|---|---|
| `health` | 200 | 5 | 13.1 / 6.2 | 5.2-29.9 | — | — | `ok` |
| `parse` | 200 | 5 | 13.8 / 13.4 | 12.5-15.9 | — | — | parsed |
| `ask_unknown_drug` | 200 | 3 | 17.3 / 16.7 | 14.5-20.8 | 6.19 | parse 6.14 | `not_supported` |
| `ask_empty_question` | 200 | 3 | 12.7 / 12.4 | 11.3-14.4 | 1.32 | parse 1.09 | `answer` |
| `ask_side_effects_no_llm` | 200 | 2 | 121.0 / 121.0 | 50.1-191.8 | 32.82 | parse 2.49, route 12.72, retrieve 17.33 | `not_in_leaflet` fallback |
| `ask_high_risk` | 200 | 2 | 12.8 / 12.8 | 12.6-13.1 | 1.91 | parse 1.22, route 0.63 | `referral` |
| `ask_missed_dose` | 200 | 2 | 35.8 / 35.8 | 34.1-37.5 | 24.28 | parse 1.39, route 10.05, retrieve 11.68 | `verbatim` |
| `synthesize_dose_cold` | 200 | 1 | 887.4 / 887.4 | — | 871.15 | parse 0.81, synth 395.67, verify 472.34 | `primary`, verification passed; first request in this already-warm process |
| `synthesize_dose_warm` | 200 | 3 | 712.4 / 710.1 | 707.2-719.7 | 702.85 (last) | parse 0.94, synth 210.81, verify 489.80 | `primary`, passed; 383,618-byte response |
| `verify_synthesized_wav` | 200 | 2 | 494.8 / 494.8 | 482.7-506.8 | 454.52 (last) | verify 450.94 | passed |
| `synthesize_high_risk` | 200 | 2 | 1115.8 / 1115.8 | 1042.3-1189.3 | 1032.01 (last) | parse 0.83, route 0.40, synth 367.12, verify 661.37 | `primary`, passed; 778,168-byte response |
| `synthesize_missed_dose` | 200 | 1 | 2503.6 / 2503.6 | — | 2487.54 | parse 1.27, route 15.82, retrieve 20.08, synth 941.67, verify 1496.87 | `primary`, passed; 1,644,718-byte response |

All 12 cases returned status 200 and all four synthesis/verification cases passed the round-trip gate on the
primary render (no fallback stage needed). The first dose-only synthesis in the full run took 0.89 s wall because
the verification models had already been loaded by the Phase 6 cells; the genuine cold-start cost when the server
starts without those models is the app-mode HTTP smoke test above (14.76 s, of which 14.26 s was verification
model loading). `latency.csv` notes the full-run cold row as including model loading, which is only true for a
process where Phase 6 cells did not run first; both measurements are reported here. The `ask_side_effects_no_llm`
wall time (50-192 ms) is higher than its server total (32.8 ms) because TestClient overhead and the embedding
router call vary between calls; with an LLM configured the generation stage would add the provider latency.

## Web interface and deployment

- `GET /` serves one self-contained HTML page (no CDN or external assets). It shows the persistent disclaimer,
  prescription and question fields, a style selector, a "Voice input" button that uses the browser's
  `SpeechRecognition`/`webkitSpeechRecognition` API when available (disabled with a message otherwise), "Check
  prescription" (`/parse`) and "Get spoken answer" (`/synthesize`). The response renders the transcript with
  critical slots highlighted (drug, strength, dose, frequency, timing, safety message), an audio player from the
  returned base64 WAV, a source list with links to `/sources/...`, per-slot verification status, latency
  breakdown, and the parsed prescription details. The page never displays audio when `audio_base64` is null.
- `AUDIOSENSE_APP=1` starts uvicorn in a daemon thread from the final notebook cell after all state is loaded and
  blocks the kernel so the container/process stays alive. The notebook stays the single source of code.
- `Dockerfile`, `docker-compose.yml` and `.dockerignore` are provided for `docker compose up --build` on
  `python:3.12-slim` with the pinned CPU requirements; named volumes persist the HF/torch caches and downloaded
  data/vendor folders so later starts skip downloads. The container is CPU-only by default (GPU use would need a
  CUDA base image/torch wheels); **the Docker image was not built or run here because Docker is not installed**
  (see Deviations).
- Configuration is in `config/settings.yaml` (`app` block) and `.env`/environment variables (`AUDIOSENSE_SETTINGS`,
  `AUDIOSENSE_APP`, `AUDIOSENSE_HOST`, `AUDIOSENSE_PORT`; sample values in `.env.example`). No secrets are
  committed.

## Tests and coverage

- **Full non-CI run (this benchmark):** `104/104 passed or skipped` = **103 passed, 1 skipped**. The skipped test is
  `test_phase7_http_synthesis_and_verify_unavailable`, which is intentionally skipped when the speech stack is
  available because the full `/synthesize` endpoint is exercised by the latency benchmark above.
- **CI mode (`AUDIOSENSE_CI=1`, only `requirements.txt`):** `104/104 passed or skipped` = **91 passed, 13 skipped**
  (skips need downloaded leaflet data, models or the speech stack). The new Phase 7 API tests run in CI with
  FastAPI/httpx and no model weights; the notebook still executes. `ruff check AudioSense.ipynb` passes.
- **Line coverage measured while only the unit tests run** (cell 68):

| Component | Lines | Executed | % |
|---|---:|---:|---:|
| drugs | 82 | 31 | 37.8 |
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
| app | 299 | 162 | 54.2 |

The coverage gates pass: parser 93.5 %, normalizer 100.0 %, router 96.5 %, prosody planner `speech_prosody` 95.5 %
and verifier `speech_verify` 85.2 % are above 80 %, and the SSML serializer (`render_ssml`) is fully covered. The
`app` cell is measured for information (54.2 % in the unit-test replay); the latency benchmark and app-mode HTTP
smoke test cover the remaining server paths outside the unit-test coverage replay.

## Deviations

1. **Docker not verified.** No Docker binary exists on the development machine, so the Dockerfile and compose
   file were not built or started; only their file contents and the app-mode command they invoke were checked.
   The local app-mode server itself was started and exercised over real HTTP.
2. **Optional voice input is browser-side.** The web page uses the browser Web Speech API when available; there
   is no server `/transcribe` audio-upload endpoint and voice recognition may depend on the browser's online
   service and is unavailable in some browsers. This is an optional input convenience; the typed question field
   is always present.
3. **LLM path not exercised live.** No `LLM_API_KEY` and no pinned `llm.experiment_model`/prices were configured
   in this environment, so `/ask` with a supported drug and an answerable question returns the fixed safe
   message plus the parsed dose template. The conditional `draft_answer`/`check_draft` branch is implemented and
   unit-tested only indirectly through Phase 4 tests; generative latency and API cost are not measured.
4. **App-mode startup is a full notebook load.** The one-command local/Docker mode runs notebook loading cells
   (data download/load, KB embeddings, NLI load, router, FastSpeech 2 calibration) before serving; recorded
   startup was 185.9 s with cached data/weights (longer on a fresh machine/first Docker start). Evaluation,
   demo, latency and test cells are skipped or occur after the blocking server cell in app mode, but the
   pre-existing parser/router eval cells still run in app mode.
5. **CPU Docker image.** The Dockerfile installs the pinned CPU wheels (`requirements-speech.txt`); Whisper
   verification on CPU is expected to be much slower than the measured CUDA latencies. A GPU container setup
   was not added or tested.
6. **Internal source links.** Source links point to the API's `/sources/{chunk_id}` endpoint rather than
   unverified external DailyMed/openFDA URLs, so every link returned by the API resolves locally.
7. **FastAPI/uvicorn/httpx added to `requirements.txt`.** They are small pure-Python/application dependencies so
   the notebook and HTTP tests run in CI without the heavy speech stack; speech/ASR packages remain optional.

## Open questions

- Verify `docker compose up --build` in an environment with Docker (and decide whether to add a CUDA image or
  accept CPU inference for verification in the container).
- Decide the production LLM provider, pinned model string and prices, then measure `/ask` generation latency and
  cost with a real key.
- Should server-side voice transcription be added (e.g., an authenticated `/transcribe` endpoint using the local
  ASR) instead of relying on browser speech recognition?
- Production hardening is out of scope but open: authentication/rate limiting, request logging without storing
  leaflet text or audio, HTTPS/TLS, privacy notice, and a deployment-sized model/cache strategy.
- Streaming synthesis was not implemented; time to first audio is currently the full-clip synthesis time.

## Costs

- **API spend: $0.** No LLM or cloud TTS/ASR API was called; all models run locally. FastAPI, uvicorn and httpx
  are open-source Python packages installed from the pinned requirements.
- **Local compute measured:** app-mode startup 185.9 s with cached data/weights; real-HTTP warm overdose
  referral synthesis + verification 1.57 s (cold dose-only synthesis 14.76 s including ASR model load);
  in-process full-run warm dose-only synthesis + verification 0.71 s, overdose referral 1.12 s, missed-dose
  verbatim 2.50 s; `/ask` server totals 1.3-32.8 ms (real-HTTP wall 25.8-64.2 ms for fixed paths), real-HTTP
  `/parse` wall 46.7 ms, and `/verify` 0.45-0.68 s warm. Docker image build and CPU/GPU container runtime costs
  were not measured.
