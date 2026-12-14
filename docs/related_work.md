# Related work

Status: **preliminary (Phase 1).** This check used web search over arXiv, the ISCA archive, PubMed and publisher pages. It did not yet include a systematic Google Scholar sweep or a full read of the Interspeech and ICASSP proceedings. Entries marked *(to confirm)* need their author list or venue checked against the paper's PDF before the report cites them. The search must be repeated before Phase 8, because several relevant preprints appeared in 2026.

## 1. Word-level prosody and emphasis control in TTS

- **FastSpeech 2.** Ren, Y., Hu, C., Tan, X., Qin, T., Zhao, S., Zhao, Z., Liu, T.-Y. *FastSpeech 2: Fast and High-Quality End-to-End Text to Speech.* ICLR 2021. arXiv:2006.04558. The variance adaptor predicts duration, pitch and energy, and the predicted values can be changed at inference. AudioSense uses this mechanism as is.
- **Emphasis control for parallel neural TTS.** Seshadri, S., et al. *(to confirm full author list)*. Interspeech 2022. arXiv:2110.03012. A hierarchical parallel TTS learns a latent space tied to emphasis. At inference, raising the latent values of chosen words produces perceived word-level emphasis with little quality loss.
- **Hierarchical prosody modeling and control in non-autoregressive parallel neural TTS.** arXiv:2110.02952 *(to confirm authors and venue)*. Conditions a non-autoregressive model on utterance-level pitch, pitch range, duration, energy and spectral tilt, and shows word-wise emphasis control.
- **Controllable emphasis with zero data for text-to-speech.** arXiv:2307.07062, submitted to Interspeech 2023 *(to confirm authors)*. Produces emphasis without recordings or annotations by increasing the predicted phoneme durations of the emphasized word. This is the closest prior work to the duration part of the AudioSense prosody plan.
- **EE-TTS: Emphatic expressive TTS with linguistic information.** arXiv:2305.12107 *(to confirm authors and venue)*. Predicts emphasis positions from text and conditions the acoustic model on them.
- **ProTTS: Prominence-aware natural and controllable TTS via automatic word stress discovery.** arXiv:2611.19832 (2026) *(to confirm authors)*. Adds a clustering head to the FastSpeech 2 variance adaptor that discovers word stress, then drives emphasis predictors for pitch, energy and duration.

**Gap.** These works control emphasis on words chosen by a user, a learned predictor, or unsupervised stress discovery. None found here derives which words to slow or emphasize from a structured, safety-critical parse (dose, frequency, timing, warning). AudioSense applies the existing inference-time controls (closest: 2307.07062 for duration, FastSpeech 2 for pitch and energy) and contributes the meaning-driven plan and its evaluation for medication instructions. It does not contribute a new control method.

## 2. ASR-based checking of synthesized speech

- **ASR word error rate as a TTS intelligibility metric.** Common practice in TTS evaluation. For example, the Seed-TTS evaluation set computes WER with Whisper-large-v3 for English (github.com/BytedanceSpeech/seed-tts-eval). This is an offline, utterance-level metric.
- **Round-trip WER pitfalls.** arXiv:2605.26978 (2026) *(to confirm title and authors)* shows that a single ASR round-trip WER can mislead TTS evaluation (missing audio, wrong language, transcripts that hide errors), which supports using more than one check.
- **Lost in Speech: trilingual spoken hallucination detection across audio and transcripts.** Aristombayeva, M., Lucas, J. S., Chun, C., Lee, D. arXiv:2608.24707. Renders hallucinated news text through a TTS and ASR pipeline and finds transcript-based detection generally beats direct audio processing. Its task is reference-free detection of false content, unlike AudioSense, which checks audio against a known reference.
- **wav2vec 2.0.** Baevski, A., Zhou, H., Mohamed, A., Auli, M. *wav2vec 2.0: A Framework for Self-Supervised Learning of Speech Representations.* NeurIPS 2020. arXiv:2006.11477. The CTC model used for transcription, targeted scoring and forced alignment.

**Gap.** Prior use of ASR on TTS output found here is either an offline quality metric or reference-free hallucination detection. No work found here gates playback online on per-slot facts of a structured record. Rejection or reranking of TTS samples by ASR may exist in TTS training or data-filtering pipelines; this needs a targeted search before the report claims anything about online gating.

## 3. Likelihood comparison against confusable alternatives

- **Goodness of Pronunciation (GOP).** Witt, S. M., Young, S. J. *Phone-level pronunciation scoring and assessment for interactive language learning.* Speech Communication 30 (2000) 95 to 108. Scores a canonical phone against competing phones using acoustic likelihoods. The AudioSense targeted CTC score applies the same idea at the level of slot values (fifteen versus fifty) instead of phones.
- **wav2vec 2.0 mispronunciation detection.** *Phonological level wav2vec2-based mispronunciation detection and diagnosis method.* arXiv:2311.07037 *(to confirm authors and venue)*. Uses wav2vec 2.0 with a multi-label CTC variant for speech attributes.
- **Keyword spotting on confusable keywords.** *KFC-KWS: Keyframe Fusion with CTC for user-defined keyword spotting.* arXiv:2606.10365 (2026) *(to confirm authors)*. Reports results on the hard subset of LibriPhrase, which contains confusable keyword pairs.

**Gap.** GOP and CTC keyword scoring are established. AudioSense applies CTC likelihood comparison to verify synthesized (not human) speech against confusion sets built from the prescription's slot types. Framing: application and evaluation of an existing scoring idea to a new setting.

## 4. Comprehension of synthetic speech for health information

- **Medication reminders and older adults.** Wolters, M. K., et al. *Can older people remember medication reminders presented using synthetic speech?* Journal of the American Medical Informatics Association, 2015. PMID 25080534. Reports that older listeners can understand synthetic speech as well as younger listeners when prompts use familiar words and contextual cues.
- **Listening effort and recall of medical instructions.** DiDonato, R. M., Surprenant, A. M. *Relatively effortless listening promotes understanding and recall of medical instructions in older adults.* Frontiers in Psychology 6:778, 2015. doi:10.3389/fpsyg.2015.00778.
- **Listenability and register.** *Listenability of synthetic speech: on the effect of linguistic registers in text-to-speech input.* arXiv:2611.40840 (2026) *(to confirm authors)*. Compares how listenable synthesized speech is across text sources, including LLM-generated text. Closest prior work to the reading-style versus listening-style comparison.

**Gap.** Recall of synthesized medication information has been studied, but not, in what was found here, with meaning-driven prosody on a controllable neural TTS combined with listening-optimized LLM scripts.

## 5. Data

- **PlainPairs.** Kraishan, O. *PlainPairs: A corpus pairing the prescriber and patient texts of U.S. prescription medicine labels.* arXiv:2611.21160, 2026. doi:10.48550/arXiv.2611.21160. Dataset version used: 0.1.0 (Hugging Face tag `v0.1.0`, commit 4ee94754872214eb9f00e0a9a5b5f359cb431241).

## How each contribution is phrased relative to this work

1. **Round-trip slot verification:** applies CTC likelihood comparison (in the GOP tradition) and dual-ASR transcription to synthesized medication instructions, as an online playback gate evaluated per error type. Novelty of the online gate is unconfirmed until the targeted search in section 2 is done.
2. **Meaning-driven word-level prosody:** applies existing inference-time duration, pitch and energy control (FastSpeech 2; 2307.07062) with word selection derived from a prescription parse. Not a new control method.
3. **Comprehension as primary outcome:** follows the recall-based evaluation of Wolters et al. (2015) and DiDonato and Surprenant (2015).
4. **Listening-optimized generation:** related to 2611.40840; AudioSense tests it on recall of dose, timing and warnings.
