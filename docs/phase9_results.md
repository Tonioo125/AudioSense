# Phase 9 results: leaflet photo scan

> **Optional extension.** Phase 9 is a further expansion beyond the core research questions and is off by default
> (`scan.enabled: false`). Start the app with `AUDIOSENSE_SCAN=1` to turn on `/scan`; it needs `LLM_API_KEY` (Gemini).

Phase 9 lets a patient photograph the printed English leaflet (package insert or patient information) that came
with a medicine, then ask about it or ask for a short spoken summary. Prescriptions are **not** scanned; doses
still come only from the patient's own label.

**Status.** Built and unit-tested (124/124 notebook tests pass in CI mode, 10 of them Phase 9). It was checked by
hand against the running app with one invented leaflet photo. There is no evaluation set yet, so the thresholds
below are reasoned defaults, not tuned values.

## What was built

| Part | How it works |
|---|---|
| Photo reading | Pillow checks and shrinks the photo (longest side 2000 px, at most 8 MB). Gemini `gemini-3.5-flash-lite` transcribes it into sections (what it is for, how to take, warnings, side effects, storage, missed dose, ingredients) as JSON. Unreadable words are marked `[?]`; the model is told never to guess a number. A leaflet in another language is refused. |
| Storage | One folder per anonymous user id (made in the browser, kept in `localStorage`) under the git-ignored `data/processed/user_leaflets/`. A user sees and deletes only their own leaflets. |
| Answers | The leaflet is split into numbered passages. Gemini writes at most 4 short sentences, and each one must carry a word-for-word quote and its passage number. |
| Answer check | A sentence is spoken only if: it states no dose; its quote is really in the cited passage (match ≥ 0.9); every number in it, including numbers written as words ("thirty"), is in the quote; it agrees with the quote on negation; and the Phase 4 entailment model finds it supported by the quote. If that model is not loaded, content-word overlap ≥ 0.6 is used instead, which is a weaker check. |
| Fixed replies | High-risk questions (Phase 2 router) get the Phase 4 referral. Dose questions ("how many", "what dose") get "follow the dose on your label". Unanswerable questions get "not in the leaflet". |
| Speech | The `apothecary` Kokoro voice. Whisper transcribes the clip, and it is played only if ≥ 80% of the words and every number are heard, with few extra words. |
| Web page | `/scan`: photo upload, "my leaflets", questions, summary, and a privacy note. |
| Quota handling | A daily Gemini quota error fails at once with a clear message instead of retrying. |

## What the hand check showed

The OCR and answer pipeline was first checked with an invented leaflet photo ("Contohmin": a rendered page, tilted
1.5° and blurred). All 7 sections were read correctly, with nothing unreadable, in 2-5 s. One attempt got HTTP 503
from Gemini and passed on retry.

On that leaflet, answers about side effects, alcohol and what the medicine is for were all supported. The dose
question got the label reply, the pregnancy question got the referral, and the price question got "not in the
document". That check ran in the Indonesian version (see below). The English-only code uses the same OCR,
quote, number, negation and dose checks, and uses the entailment model in place of word overlap. The English path
has not yet been re-run live.

Problems found and fixed along the way:
- A dose question was answered "not in the document". It now gets the dose reply.
- A number written as a word could slip past the number check. Number words are now converted to digits first.
- A daily-quota error was retried for 14 s. It now fails at once.

## Indonesian version: tried and dropped

An Indonesian version was built and tested on 2026-12-18, then removed at the project owner's request. It used:
- the BINUS "Indonesian Pharmaceutical Dataset" (2172 medicines scraped from Alodokter, CC BY 4.0)
- Gemini TTS (`gemini-3.8-flash-tts`) for speech
- a word-overlap check with a light Indonesian stemmer

Findings worth keeping:
- **Speech quality.** Gemini TTS Indonesian speech passed Whisper verification on every clip (word recall
  0.86-1.0).
- **Free-tier quota.** The free tier allows only 10 TTS requests per day per model, which makes it unusable without
  a paid key.
- **Dataset quality.** The dataset's columns are unreliable (for example, side-effect text that spilled over from
  other sections). It is article text, not official BPOM package inserts.
- **No local voice.** Neither local engine (FastSpeech 2 on LJSpeech, Kokoro-82M) has an Indonesian voice.

## Limits

- **Data leaves the machine.** Photos and leaflet passages are sent to Google. The page says so before upload. Do not
  scan anything with a name or address on it.
- **OCR is not measured.** It was tested on one clean printed photo. Real photos (glare, folds, small print, two
  columns) are untested, and the "check numbers against the paper" label stays on every scanned answer.
- **The router refers some harmless questions.** "What does it cost?" and "How many tablets should I take?" are
  referred to the pharmacist. That is safe, but less helpful than the dose reply.
- **Latency.** Each spoken answer takes several seconds: Gemini, then Kokoro, then Whisper on CPU.

## Next steps

1. Make an evaluation set: about 20 photos of real English leaflets (public packaging, no patient data), with
   sections and numbers written down by hand, to measure OCR word and number errors.
2. Re-run the English path live and record pass rates of the answer check.
