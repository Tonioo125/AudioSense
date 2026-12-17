# Panduan memahami AudioSense dari awal sampai akhir

Dokumen ini ditujukan untuk anggota tim, dosen penguji, atau siapa pun yang baru pertama kali membuka
repositori ini. Isinya menjelaskan **masalah**, **cara kerja sistem**, **apa yang dikerjakan di tiap phase**,
**angka hasil yang nyata**, **batasan**, dan **ke mana harus melihat di notebook/dokumen**.

Referensi utama:

- `README.md` - ringkasan proyek, fitur, cara menjalankan, dan tabel hasil.
- `docs/results_summary.md` - semua angka hasil terukur dalam satu halaman.
- `docs/report.md` - pemetaan ke topik kuliah dan related work.
- `docs/phase*_results.md` - detail per phase.
- `AudioSense.ipynb` - **seluruh kode, test, eksperimen, dan aplikasi**.

> **Catatan penting:** proyek ini **tidak melatih model baru**. Semua model (TTS, ASR, UTMOS, NLI, embedding)
> adalah model pretrained/open-weight yang sudah tersedia. Kontribusi proyek ada pada perancangan alur,
> pemrosesan teks resep, prosody yang digerakkan makna, verifikasi audio round-trip, evaluasi, dan aplikasi.

---

## 1. Versi singkat (5 menit)

**Masalah.** Informasi obat dari leaflet resmi panjang, padat, dan dirancang untuk dibaca. Orang dengan
penglihatan lemah, literasi terbatas, atau lansia bisa kesulitan memahami dosis, waktu minum, dan peringatan.
Asisten suara biasa belum tentu aman: nama obat/dosis bisa salah diucapkan, dan jawaban model bahasa bisa
berhalusinasi.

**Ide AudioSense.** Ubah leaflet resmi menjadi jawaban suara pendek yang:
1. mengambil **fakta dosis hanya dari parser resep** (bukan dari LLM),
2. mengambil **informasi leaflet hanya dari knowledge base per obat** (bukan dari internet),
3. memeriksa klaim dengan model entailment (groundedness),
4. mengatur prosody (durasi, intonasi, energi) berdasarkan peran kata (obat, dosis, frekuensi, waktu, peringatan),
5. **memverifikasi audio secara round-trip** dengan ASR sebelum diputar (Whisper + wav2vec 2.0 + CTC), dan
6. menolak/merujuk ke apoteker untuk pertanyaan berisiko tinggi (interaksi obat, kehamilan, overdosis, berhenti minum obat).

**Status.** Phase 1-7 sudah dibangun dan diukur. Phase 8 menyediakan paket evaluasi manusia (form HTML lite),
script analisis, dan laporan; **data peserta belum dikumpulkan**, jadi tidak ada hasil recall/MOS/preferensi
manusia yang dilaporkan.

**Biaya API.** $0 untuk seluruh Phase 1-8; semua model berjalan lokal atau memakai bobot open-weight. LLM
client sudah ada di kode, tetapi API key/model belum dikonfigurasi.

---

## 2. Peta besar sistem

### 2.1 Persiapan offline (Phase 1-3, 5)

```text
PlainPairs v0.1.0 (leaflet pasien)
        |
        v
Pilih 50 obat umum + alias/brand/salt  --->  data/supported_drugs.csv
        |                                    data/known_drug_names.csv (blokir nama mirip berbahaya)
        v
Ambil section leaflet yang heading-nya terverifikasi
        |
        v
Chunk per section (maks 80 kata; missed-dose utuh)  ---> 864 passage / 50 leaflet
        |
        v
Embedding bge-small-en-v1.5 (ONNX CPU) + exact search NumPy  --->  data/processed/kb/
```

Lexicon pelafalan obat (`data/lexicon_v1.json`, 53 kata untuk 50 obat) juga dibuat offline dari G2P fallback
(misaki/espeak_ng).

### 2.2 Saat pengguna memakai sistem (online)

```text
Input: teks resep + (opsional) pertanyaan
        |
        v
[1] Parser resep (Phase 2)  --> ParsedPrescription:
        drug, strength, dose_amount/unit, form, frequency, period, timing,
        as_needed, duration, confidence, issues
        |
        v
[2] Cocokkan nama obat ke 50 obat didukung; kalau tidak dikenal -> pesan aman tetap
        |
        v
[3] Router pertanyaan (Phase 2-3): pertanyaan berisiko tinggi -> rujukan apoteker (pesan tetap)
        |
        v
[4] Retrieval (Phase 3): cari passage leaflet HANYA untuk obat itu, top-3
        |
        v
[5] Penyusunan jawaban (Phase 4):
        - kalimat dosis selalu dari template parser (angka tidak pernah dari LLM)
        - penjelasan leaflet: prompt reading/listening -> (opsional) LLM -> cek entailment per kalimat
          (tanpa LLM saat ini: pesan aman tetap + template dosis)
        |
        v
[6] Prosody plan (Phase 5): kata dari slot parser diberi peran
        (drug, dose, frequency, timing, warning, neutral) -> target durasi/pitch/energi/jeda
        |
        v
[7] TTS (Phase 5): FastSpeech 2 + HiFi-GAN mengubah teks+rencana prosody menjadi audio 22,05 kHz, -20 LUFS
        (Kokoro-82M hanya sebagai referensi kualitas, bukan jalur kontrol)
        |
        v
[8] Verifikasi round-trip audio (Phase 6):
        Whisper + wav2vec 2.0/CTC mengecek drug, strength, dose, frequency, timing per slot
        gagal -> satu kali regenerasi flat (kontrol dinetralkan)
               -> render template saja
               -> blokir audio (tidak ada audio yang dikembalikan)
        |
        v
Output API/web: audio, transkrip dengan highlight slot penting, sumber leaflet,
                status verifikasi per slot, latency breakdown, disclaimer
```

### 2.3 Bentuk deliverables

- **Satu notebook** `AudioSense.ipynb` berisi semua kode, test, eksperimen, definisi API, dan aplikasi.
  Tidak ada `.py` yang di-track di repositori.
- **Aplikasi**: FastAPI + halaman web satu file, dijalankan dari notebook yang sama dalam mode
  `AUDIOSENSE_APP=1`; tersedia juga `Dockerfile` dan `docker-compose.yml` (belum diuji karena Docker tidak
  tersedia di mesin pengembangan).
- **Data & hasil**: teks leaflet mentah, bobot model, audio, dan `results/` tetap git-ignored; angka hasil
  ditulis ke `docs/`.
- **CI**: `AUDIOSENSE_CI=1` hanya memasang `requirements.txt`, menjalankan `ruff check AudioSense.ipynb`,
  dan mengeksekusi notebook tanpa mengunduh data/model.

---

## 3. Peta isi notebook (`AudioSense.ipynb`)

Notebook terdiri dari 74 cell (0-73). Nomor cell bisa bergeser sedikit jika ada editan, tetapi judul bagian
dan nama fungsi relatif stabil.

| Bagian notebook | Cell | Isi utama | Output yang dihasilkan |
|---|---:|---|---|
| 0. Setup | 1-4 | load `.env`, model konfigurasi Pydantic dari `config/settings.yaml`, `set_seeds`, `start_run`, `BudgetTracker`, `register_cell` | hash konfigurasi, folder run berversi |
| 1. Data PlainPairs | 5-10 | download v0.1.0 (commit pinned), inspeksi tabel, tulis skema | `docs/plainpairs_schema.md`, `data/raw/` |
| 2. Drug selection | 11-13 | pilih 50 obat, alias/brand, pencocokan nama + fuzzy + daftar blokir | `data/supported_drugs.csv`, `data/known_drug_names.csv` |
| 3. Parser | 14-19 | ekstensi ParseRx (commit pinned), `ParsedPrescription`, test set 347 resep, evaluasi | `results/phase2_parser_eval/` |
| 4. Normalizer | 20-21 | perluas angka/ singkatan ke kata ucapan, `SpokenText` + slot kata, `render_dose_sentence` | kalimat dosis siap ucap |
| 5. Router & retrieval | 22-29 | template pertanyaan, router aturan+klasifier, chunking KB, embedder, `KnowledgeBase`, evaluasi Recall@3 | `results/phase2_router_eval/`, `results/phase3_retrieval_eval/` |
| (Phase 4) Generation | 30-34 | `NliModel`, `check_sentence`, `GeminiClient`, `build_prompt`, `answer_question`, evaluasi groundedness | `results/phase4_checker_eval/` |
| 6. Speech engines & prosody | 35-42 | lexicon, planner prosody, utilitas audio (resample, LUFS, pitch shift, pause), FastSpeech2/Kokoro engine, kalibrasi kontrol | `results/phase5_speech/` |
| 7. Verifikasi & evaluasi | 43-54 | verifier slot, ASR stack (wav2vec2/Whisper/UTMOS), metrik CER/WER, eksperimen verifikasi, prosody, pronunciation, quality | `results/phase6_*/` |
| 8. Aplikasi & latency | 55-59 | model request/response, FastAPI app + web UI, server mode, benchmark latency | `results/phase7_latency/` |
| 9. Evaluasi manusia | 60-64 | generator paket lite, form HTML, scoring recall, analisis respons | `results/phase8_human/` (dan `results/phase8_analysis/` setelah ada respons) |
| Tests | 65-71 | test unit per komponen + `run_tests` | output PASS/SKIP dan ringkasan |
| Coverage | 72-73 | hitung baris kode & eksekusi per komponen | tabel coverage, `results/coverage/` |

Cara cepat membaca notebook: setiap bagian punya markdown penjelas sebelum cell kode. Untuk memahami alur
utama, baca berurutan `ParsedPrescription` -> `KnowledgeBase` -> `answer_question` -> `plan_script` ->
`FastSpeech2Engine` -> `verify_audio` -> `create_app` -> `run_human_package_generation` ->
`analyze_human_responses`.

---

## 4. Penjelasan tiap phase

### Phase 1 - Setup, data, dan skema

**Tujuan.** Menyiapkan repositori, konfigurasi tunggal, dan data leaflet pasien yang bisa direproduksi.

**Yang dilakukan.**
- Mengunduh dataset **PlainPairs v0.1.0** (`obadakr/plainpairs`, commit `4ee94754...`) ke `data/raw/`
  (git-ignored). Tabel yang dipakai: `labels`, `patient_texts`, `section_pairs`, `codes`, `text_patient`.
- Memeriksa skema dan menulis `docs/plainpairs_schema.md`.
- Semua pengaturan ada di `config/settings.yaml`; rahasia di `.env` (tidak di-commit).
- Setiap run eksperimen ditulis ke `results/<phase>_<nama>/<timestamp>_<config-hash>/` sehingga hasil lama
  tidak tertimpa.

**Hasil penting.** Data mentah tidak pernah masuk repositori; hanya daftar nama obat, test set, lexicon,
dan dokumen ringkasan yang di-commit.

---

### Phase 2 - Pemilihan obat, parser resep, normalizer, router

**Tujuan.** Mengubah teks resep berantakan menjadi data terstruktur yang aman, dan menyaring pertanyaan
berisiko tinggi sebelum dijawab.

**1) Pemilihan 50 obat & pencocokan nama.**
- Memilih 50 obat umum yang leaflet-nya tersedia di PlainPairs.
- `match_drug` menangani alias merek, garam (salt), dan strength yang menempel ("sertraline HCl 50 mg").
- Fuzzy matching memakai rasio kemiripan ≥ 0.90, margin ≥ 0.05, panjang minimal 5, **ditambah daftar
  `data/known_drug_names.csv`** untuk memblokir nama mirip berbahaya yang sempat lolos (contoh:
  dexmethylphenidate vs methylphenidate, valsartan+HCTZ vs losartan+HCTZ).

**2) Parser resep (`parse_prescription`).**
- Memperluas parser baseline **ParseRx** (commit pinned di `vendor/parserx`, hash diverifikasi).
- Mendukung singkatan gaya US dan Latin/Eropa/Indonesia: `tid`, `bid`, `qd`, `3 dd 1`, `p.c`, angka Romawi,
  waktu makan, dll.
- Output `ParsedPrescription`: `drug`, `strength`, `dose_amount`, `dose_unit`, `form`, `frequency`,
  `period`, `timing`, `as_needed`, `duration`, `confidence`, `issues`.
- Test set berisi **347 instruksi** (107 tulisan tangan, 240 dibangkitkan).

**Hasil parser.**

| Sistem | Subset | Critical error | Silent critical error |
|---|---|---:|---:|
| Parser run pertama | hand-written | 3.7 % | 0.9 % |
| Parser run pertama | generated | 5.0 % | 0.0 % |
| Parser setelah perbaikan aturan | semua | 0.0 % | 0.0 % |
| ParseRx saja | hand-written | 49.5 % | 3.7 % |
| ParseRx saja | generated | 74.6 % | 5.8 % |

- **Critical error** = dosis, frekuensi, atau waktu salah. **Silent** = salah tetapi parser tidak memberi flag.
- **Angka yang jujur untuk data baru adalah angka run pertama** (3.7 % / 5.0 %), karena aturan kemudian
  diperbaiki berdasarkan error di test set yang sama; 0 % final hanya menunjukkan error yang diketahui sudah
  ditutup.
- ParseRx buruk karena dibuat untuk gaya US English dan tidak mendukung sekitar setengah singkatan Latin.

**3) Normalizer (`normalize_text`, `render_dose_sentence`).**
- Mengubah angka, satuan, dan singkatan menjadi kata ucapan ("50 mg" -> "fifty milligrams", "1 tab" ->
  "one tablet").
- Menghasilkan `SpokenText` dengan **slot kata**: `drug_name`, `dose_amount`, `unit`, `frequency`, `timing`,
  `warning_term`, `none`.
- Slot kata inilah yang menggerakkan prosody plan dan highlight di UI.

**4) Question router.**
- Tujuan: pertanyaan berisiko tinggi (interaksi obat, kehamilan, menyusui, overdosis, berhenti minum obat,
  dll) tidak boleh dijawab bebas, melainkan dapat pesan rujukan apoteker tetap.
- Diuji pada **39 template held-out (156 pertanyaan)**.
- Awalnya TF-IDF + rules; di Phase 3 diganti **bge-small-en-v1.5 embedding + rules**.

**Hasil router yang dipakai (held-out).**

| Metrik | Nilai |
|---|---:|
| High-risk recall | 100 % |
| High-risk precision | 71.4 % |
| Answerable topic accuracy | 75.0 % |

**Pelajaran penting.** Hanya 15 template held-out yang berisiko tinggi, dan aturan classifier-overrule
diputuskan setelah melihat skor held-out, jadi 100 % recall **bukan estimasi independen** bahwa tidak ada
pertanyaan berbahaya yang lolos. Masalah utama yang tersisa adalah **kegunaan**: sebagian pertanyaan aman
masih dirujuk ke apoteker, terutama topik storage/warnings.

---

### Phase 3 - Knowledge base dan retrieval

**Tujuan.** Menyimpan teks leaflet pasien yang terpercaya per obat dan menemukan passage yang relevan untuk
pertanyaan pengguna.

**Yang dilakukan.**
- Chunk leaflet per section: **864 passage dari 50 leaflet**, maksimal 80 kata per passage (passage
  *missed dose* diambil utuh dari bagian dosage).
- Section yang diindeks: *What it is*, *Most important information*, *Who should not take it*, *Side effects*,
  *Storage*, *Missed dose*.
- **Section dosage sengaja dikecualikan** agar tidak bertentangan dengan dosis resep pengguna; selain itu,
  tidak ada passage yang memuat strength produk ("20 mg").
- Embedding **`BAAI/bge-small-en-v1.5`** lewat ONNX Runtime di CPU, pencarian exact dengan NumPy.
- Evaluasi pada 25 obat development (memilih metode) dan 25 obat lain (melaporkan).

**Hasil retrieval (Recall@3, 25 obat held-out).**

| Metode | Pertanyaan section (n=109) | Pertanyaan fakta (n=227) | Fakta + topik router |
|---|---:|---:|---:|
| Keyword (BM25) | 80.7 % | 27.3 % | 47.6 % |
| all-MiniLM-L6-v2 | 83.5 % | 74.0 % | 77.5 % |
| **bge-small-en-v1.5 (dipakai)** | **93.6 %** | **74.9 %** | **77.5 %** |
| bge-small-en-v1.5 + keyword | 92.7 % | 51.1 % | 63.4 % |

**Kenapa keyword kalah?** Pertanyaan fakta memakai bahasa sehari-hari ("make me throw up"), sedangkan leaflet
memakai istilah klinis ("vomiting"). **Sekitar 1 dari 4 pertanyaan fakta tidak menemukan passage yang benar di
top-3**, sehingga Phase 4 harus bisa menolak menjawab jika passage tidak mendukung.

**Batasan KB.** 26 obat tidak punya informasi missed dose di indeks; heading "Before taking" dan "what to
avoid" tidak dipakai karena tidak diverifikasi PlainPairs; pertanyaan semua buatan sendiri (belum dari pengguna
nyata); kebenaran passage dianggap benar jika memuat istilah leaflet (belum diverifikasi manual).

---

### Phase 4 - Generation dan groundedness

**Tujuan.** Menyusun jawaban suara yang setia pada leaflet dan mencegah halusinasi, terutama pada angka dosis.

**Yang dilakukan.**
- Prompt terstruktur dengan dua gaya: **reading** dan **listening** (informasi penting lebih dulu, kalimat
  pendek, hindari tabel/singkatan).
- Klien Gemini tersedia (`GeminiClient`), tetapi **belum ada API key atau model yang dipin** di lingkungan
  pengembangan, sehingga belum ada jawaban LLM nyata yang diukur.
- **Dosis tidak pernah ditulis LLM**: kalimat dosis diambil dari template parser; prompt tidak memuat teks
  resep asli (ada unit test untuk ini).
- Setiap kalimat penjelasan diperiksa:
  - **NLI entailment** (`cross-encoder/nli-deberta-v3-xsmall`, ONNX quantized, threshold 0.7): kalimat harus
    didukung passage leaflet.
  - **Aturan deterministik** untuk perubahan angka dan penambahan dosis ("take two tablets twice a day").
  - Jika tidak ada kalimat yang lolos, sistem memakai pesan aman tetap.

**Hasil checker groundedness (25 obat held-out, kalimat uji buatan dari leaflet).**

| Jenis kalimat | n | Diterima | Seharusnya |
|---|---:|---:|---|
| Setia, bahasa sehari-hari | 95 | 74.7 % | tinggi |
| Menyalin leaflet | 75 | 90.7 % | tinggi |
| Klaim berlawanan | 95 | 0.0 % | 0 % |
| Efek samping karangan | 73 | 2.7 % | 0 % |
| Angka diubah | 47 | 0.0 % | 0 % |
| Dosis ditambahkan | 25 | 0.0 % | 0 % |

**Pelajaran.** Checker cenderung **ketat**: sekitar 1 dari 4 kalimat benar dengan bahasa sehari-hari ikut
ditolak (jawaban jadi lebih pendek atau fallback), tetapi hampir tidak pernah meloloskan klaim salah. Angka
yang diubah dan dosis tambahan ditangkap oleh aturan, bukan oleh model entailment. Waktu cek sekitar
**0.8 detik per kalimat-passage di CPU**. Efek nyata LLM (halusinasi, bocornya dosis, perbedaan gaya
reading vs listening) **belum terukur** karena LLM belum dikonfigurasi.

---

### Phase 5 - Lexicon, mesin suara, prosody, kalibrasi

**Tujuan.** Menghasilkan suara yang jelas dan bisa diatur pada kata-kata penting: nama obat, dosis,
frekuensi, waktu minum, dan peringatan.

**1) Lexicon pelafalan (`data/lexicon_v1.json`).**
- 50 obat, 53 kata, berisi IPA, ARPAbet ber-stress, syllable, respelling.
- Dibangun dari route G2P yang sama dengan fallback runtime (misaki/espeak_ng), dan belum direview manusia.
- FastSpeech 2 memakai ARPAbet tanpa stress (inventori 40 token); kata di luar lexicon memakai fallback.
- Kesesuaian dengan CMUdict pada kata umum: 24/31.

**2) Mesin TTS.**

| Engine | Model | Lisensi | Ukuran | Sample rate | Peran |
|---|---|---|---:|---:|---|
| FastSpeech 2 + HiFi-GAN | `speechbrain/tts-fastspeech2-ljspeech` + `tts-hifigan-ljspeech` | Apache-2.0 | 75,3 M param / 313 MB | 22.05 kHz | engine yang bisa dikontrol per kata |
| Kokoro-82M (`af_heart`) | `hexgrad/Kokoro-82M` | Apache-2.0 | 81,8 M param / 327 MB | 24 kHz (resample ke 22.05) | referensi kualitas/naturalness |

- FastSpeech 2 adalah model non-autoregresif dengan variance adaptor (durasi, pitch, energi) dan HiFi-GAN
  sebagai vocoder neural.
- **Durasi** direalisasikan lewat variance adaptor (frame per token).
- **Pitch dan energi** direalisasikan lewat **post-processing waveform** (phase-vocoder pitch shift dan
  smoothed gain), karena predictor pitch/energi bawaan checkpoint ternyata tidak monotonik saat diukur. Ini
  deviasi sadar dari deskripsi ideal "sebelum length regulator" dan dilaporkan terbuka.
- Kokoro tidak punya antarmuka durasi/pitch/energi per kata, jadi hanya bisa diatur kecepatan per klausa +
  jeda; ia dipakai sebagai pembanding kualitas, bukan jalur kontrol utama.
- Semua audio dinormalisasi ke target **-20 LUFS**, 22.05 kHz, dan disimpan di cache berdasarkan rencana
  prosody.

**3) Prosody planner (`plan_script`, `plan_words`).**
- Kata dari slot parser diberi peran: `drug`, `dose`, `frequency`, `timing`, `warning`, `neutral`.
- Target awal (dapat dikalibrasi): durasi lebih panjang untuk obat (1.10x), peringatan (1.12x), dosis (1.06x),
  dsb.; pitch +0.5 st untuk obat, +0.8 st untuk warning; energi +0.5 dB dosis, +2 dB warning; jeda klausa
  180 ms, jeda kalimat 420 ms, kata terakhir 1.15x.
- Planner menghasilkan rencana yang **engine-independent**; ada serializer SSML untuk mesin SSML di masa depan
  (belum ada engine SSML yang dipakai).

**4) Kalibrasi kontrol (diukur dulu sebelum dipakai).**

| Engine | Axis | Rentang terpakai | Error maksimum | Toleransi | Monotonik |
|---|---|---|---:|---:|---|
| FastSpeech 2 | duration ratio | 0.6-1.5 | 0.021 | 0.10 | ya |
| FastSpeech 2 | pitch (semitones) | -1..2 | 0.100 | 0.40 | ya |
| FastSpeech 2 | energy (dB) | -6..6 | 0.024 | 1.0 | ya |
| Kokoro | duration ratio | 0.6-1.5 | 0.080 | 0.10 | ya |

---

### Phase 6 - Verifikasi round-trip dan evaluasi suara

**Tujuan.** Memastikan audio yang akan diputar benar-benar mengucapkan obat, dosis, frekuensi, dan waktu
yang benar; serta mengevaluasi kualitas suara dan pelafalan.

**1) Verifikasi round-trip audio.**
- **Whisper** `openai/whisper-large-v3-turbo` (seq2seq) dan **wav2vec 2.0** `facebook/wav2vec2-base-960h`
  (CTC) mentranskripsi audio.
- Per slot (drug, strength, dose amount, frequency, timing) dicek:
  - kecocokan transkripsi terhadap target;
  - **targeted CTC scoring** pada region slot hasil forced alignment, membandingkan expected phrase dengan
    alternatif yang mudah tertukar (angka mirip seperti eighteen/eighty, dosis tetangga, frekuensi tertukar,
    timing makan berlawanan, nama obat mirip).
- Rule gabungan dipilih dengan tuning pada 4 resep development (240 kombinasi rule/margin/threshold), lalu
  **dibekukan**: `whisper_and_ctc`, CTC margin -5.0, drug-match threshold 0.60.
- Diuji pada **8 klip bersih + 48 klip error terkontrol** (8 per jenis error).

**Hasil verifikasi (held-out).**

| Pengecekan | False alarm bersih | Wrong digits | Confusable number | Swapped frequency | Flipped meal timing | Dropped timing | Wrong drug |
|---|---:|---:|---:|---:|---:|---:|---:|
| Whisper transcription | 0/8 | 8/8 | 7/8 | 8/8 | 8/8 | 8/8 | 7/8 |
| wav2vec 2.0 transcription | 5/8 | 8/8 | 8/8 | 8/8 | 8/8 | 8/8 | 7/8 |
| Targeted CTC scoring | 0/8 | 0/8 | 5/8 | 6/8 | 8/8 | 4/8 | 5/8 |
| **Gabungan (dipakai)** | **0/8** | **8/8** | **7/8** | **8/8** | **8/8** | **8/8** | **7/8** |

- Dua error yang lolos: `b10` (eighteen/eighty) dan `b11` (venlafaxine/desvenlafaxine).
- wav2vec2 base-960h terlalu lemah pada suara sintetis (5/8 false alarm bersih) sehingga **tidak masuk
  rule gabungan**, hanya dipakai untuk CTC evidence/alignment.
- Di aplikasi, kegagalan verifikasi memicu: regenerasi flat sekali -> render template -> blokir audio.

**2) Efektivitas prosody.**
- Diuji pada script demo 25 kata dengan forced alignment; Kokoro planned menjadi referensi untuk DTW F0 dan
  energy MAE.

| Kondisi | F0 std (st) | F0 skew | F0 kurtosis | DTW F0 (st) | Energy MAE (dB) |
|---|---:|---:|---:|---:|---:|
| FastSpeech 2 flat | 4.098 | -1.166 | 3.548 | 0.924 | 13.341 |
| FastSpeech 2 planned | 3.920 | -0.193 | 1.932 | 0.890 | 5.289 |
| Kokoro planned | 3.061 | -0.509 | 4.084 | 0.000 | 0.000 |

- Rencana prosody menurunkan energy MAE ke referensi dari **13.34 -> 5.29 dB**, dengan perubahan DTW F0
  kecil (0.924 -> 0.890 st).
- Kata dosis/peringatan/other memanjang sesuai rencana, tetapi **kata timing tidak terbukti memanjang** di
  pengukuran forced alignment meskipun targetnya 1.04x.

**3) Perbandingan pelafalan 50 nama obat** (kalimat "Take {drug}.", Whisper CER):

| Engine / metode | Whisper CER | Drug CER |
|---|---:|---:|
| Kokoro plain text | **0.0906** | **0.1680** |
| FastSpeech 2 fallback | 0.2629 | 0.4712 |
| FastSpeech 2 lexicon | 0.2629 | 0.4712 |
| Kokoro respelling | 0.2520 | - |
| FastSpeech 2 respelling | 0.2686 | - |

- Lexicon **tidak memberi perbaikan** dibanding fallback untuk FastSpeech 2 karena sumber G2P-nya sama;
  respelling justru memperburuk. Beberapa pelafalan espeak buruk (mis. citalopram) dan perlu review ahli.

**4) Kualitas suara pada 8 resep bersih held-out (b05-b12).**

| Kondisi | Whisper WER / CER | Whisper drug WER / CER | wav2vec2 WER / CER | UTMOS mean ± std | RTF | Time to first audio |
|---|---:|---:|---:|---:|---:|---:|
| FastSpeech 2 flat | 0.0955 / 0.0243 | 0.625 / 0.215 | 0.3674 / 0.1208 | 3.539 ± 0.331 | 0.032 | 0.117 s |
| FastSpeech 2 planned | 0.0282 / 0.0126 | 0.375 / 0.085 | 0.3791 / 0.1271 | 2.875 ± 0.158 | 0.030 | 0.130 s |
| Kokoro planned | 0.0185 / 0.0071 | 0.250 / 0.048 | 0.2260 / 0.0731 | 4.515 ± 0.010 | 0.381 | 1.547 s |

**Trade-off penting.** FastSpeech 2 planned punya **Whisper WER lebih rendah** dari flat (0.0282 vs 0.0955)
tetapi **UTMOS (prediksi naturalness) lebih rendah** (2.875 vs 3.539). Kokoro paling mudah dipahami dan
paling natural, tetapi jauh lebih lambat (RTF 0.381 vs 0.030). Ini yang perlu dijawab studi manusia.

---

### Phase 7 - API, antarmuka web, dan latency

**Tujuan.** Menjadikan seluruh pipeline sebagai aplikasi nyata yang bisa dipakai dan diukur.

**Yang dibuat.**
- Aplikasi **FastAPI** didefinisikan di notebook (`register_cell("app")`), dijalankan dengan mode
  `AUDIOSENSE_APP=1`: cell server menjalankan uvicorn di thread daemon dan menahan kernel (karena
  `uvicorn.run` gagal di event loop Jupyter).
- Endpoint:
  - `GET /` - halaman web satu file (audio player, transkrip dengan highlight slot, sumber, status
    verifikasi, latency, disclaimer; input suara opsional memakai speech recognition browser, bukan endpoint
    upload server).
  - `GET /health`, `GET /sources/{chunk_id}`, `/docs` (OpenAPI).
  - `POST /parse`, `POST /ask`, `POST /synthesize`, `POST /verify`.
- `Dockerfile`, `docker-compose.yml`, `.dockerignore` tersedia; **belum dibuild/dijalankan** karena binary
  Docker tidak ada di mesin pengembangan (dicatat sebagai deviasi).
- `requirements.txt` berisi dependensi dasar + FastAPI/uvicorn/httpx; dependensi speech/ASR berat ada di
  `requirements-speech.txt` dan diimpor secara lazy.

**Hasil latency (diukur di laptop RTX 3050, models sudah termuat kecuali disebutkan).**

| Operasi | Waktu |
|---|---:|
| App-mode startup sampai `/health` siap (cached) | 185.9 s |
| `/ask` server-side (in-process) | 1.3-32.8 ms |
| `/parse` wall in-process / real HTTP | 13.8 ms / 46.7 ms |
| Warm `/synthesize` dosis saja (mean) | 712.4 ms (synth 210.8 + verify 489.8) |
| High-risk referral | 1115.8 ms |
| Missed-dose verbatim | 2503.6 ms |
| `/verify` | 494.8 ms |
| Cold real-HTTP synthesis (termasuk load ASR) | 14.76 s |
| Real-HTTP high-risk referral | 1.57 s |

**Status LLM di aplikasi.** Karena tidak ada API key, pertanyaan yang bisa dijawab mengembalikan pesan aman
tetap + template dosis; pertanyaan berisiko tinggi tetap mendapat rujukan apoteker; tidak ada latency generasi
LLM yang diukur.

---

### Phase 8 - Paket evaluasi manusia, analisis, dan laporan

**Tujuan.** Menyiapkan studi pendengaran untuk mengukur pemahaman (recall dosis/waktu/peringatan),
naturalness (MOS), preferensi, dan korelasi UTMOS dengan MOS manusia.

**Desain lite (default, dipakai di notebook).**
- **4 obat × 4 kondisi** = 16 stimulus audio:
  - realisasi FastSpeech 2 **flat** vs **planned** (prosody),
  - gaya script **reading** vs **listening**.
- Gaya reading/listening dibuat **mekanis/extractive dari kalimat leaflet** (bukan LLM): reading = paragraf;
  listening = klausa pendek + instruksi dosis utama diulang di akhir.
- **17 trial** = 16 stimulus + 1 trial duplikat sebagai attention check.
- **4 pasangan preferensi** (2 planned vs flat, 2 listening vs reading), orientasi kiri/kanan seimbang.
- Recall berupa **pilihan ganda 4 opsi** untuk dose, timing, warning (1 benar + 3 pengecoh, urutan diacak
  deterministik), lalu rating MOS 1-5. Perkiraan durasi 7-10 menit.
- Semua 16 audio lolos verifikasi round-trip; UTMOS22 disimpan per klip.
- Form HTML mandiri (`form.html`, tanpa aset eksternal) dengan audio replay, randomisasi urutan, dan export
  JSON. JS sudah lulus `node --check`.
- Varian penuh (`lite=False`) tetap ada: 6 obat, free-text recall, 12 pasang preferensi.

**Paket final (git-ignored).** `results/phase8_human/20261217T101951Z_ce577e8944/`: 21 file, 11.29 MB
(16 WAV = 11.19 MB, `form.html` 41 KB, `stimuli.json` 44 KB). Empat item: sertraline, gabapentin,
pregabalin, omeprazole. UTMOS rata-rata: flat_reading 3.236, flat_listening 2.950, planned_reading 2.377,
planned_listening 2.329.

**Script analisis (`analyze_human_responses`).** Setelah file JSON peserta diletakkan di
`results/phase8_human/responses/`, cell analisis menghasilkan:
- flag peserta: duplicate trial hilang/tidak konsisten (selisih MOS > 1 atau recall berubah), MOS garis lurus;
- recall & MOS per kondisi dengan 95 % CI;
- paired contrast (planned-flat, listening-reading) + t-test;
- preferensi: hitungan menang/seri + exact sign test;
- korelasi Pearson/Spearman UTMOS-MOS manusia (trial dan rata-rata kondisi);
- CSV tabel dan dua figure.

**Penting.** **Belum ada data peserta yang dikumpulkan**; tidak ada hasil manusia yang dilaporkan atau
dibuat-buat. Ethics approval, consent, rekrutmen, dan kompensasi belum ada. MUSHRA opsional tidak
diimplementasikan.

---

## 5. Test, CI, dan coverage

- **Full run terakhir:** `109/109 passed or skipped` = **108 passed, 1 skipped** (0 gagal). Satu test Phase 7
  sengaja di-skip ketika speech stack tersedia karena `/synthesize` diuji di benchmark latency.
- **CI mode (`AUDIOSENSE_CI=1`, hanya `requirements.txt`):** `109/109 passed or skipped` = **96 passed,
  13 skipped**. `ruff check AudioSense.ipynb` bersih.
- **Coverage componente utama (full run):** parser 93.5 %, normalizer 100 %, router 96.5 %, retrieval 81.1 %,
  generation 81.7 %, speech_prosody 95.5 %, speech_verify 85.2 %, app 54.5 %, human_eval 66.4 %.
- **Tidak ada `.py` yang di-track**; semua kode dan test ada di notebook.

---

## 6. Cara membaca hasil dan file

1. Mulai dari `README.md` (ringkasan + tabel hasil).
2. Lihat `docs/results_summary.md` untuk semua angka + figure.
3. Baca detail di `docs/phase2_results.md` ... `docs/phase8_results.md`.
4. `docs/report.md` menghubungkan komponen ke topik kuliah (TTS pipeline, FastSpeech 2, G2P, prosody,
   wav2vec 2.0/CTC, Whisper, evaluasi MOS/CMOS/MUSHRA, dataset publik) dan posisi terhadap riset terkait
   (`docs/related_work.md`).
5. Angka mentah ada di folder `results/` yang **tidak di-commit** (setiap run punya timestamp + hash
   konfigurasi). Jangan mengutip angka yang tidak ada di dokumen hasil.

Istilah metrik penting:

- **Critical error parser:** field dosis/frekuensi/timing salah. **Silent critical error:** salah dan tidak
  diberi flag.
- **Recall@3:** proporsi pertanyaan yang passage benarnya muncul di 3 teratas.
- **WER/CER:** word/character error rate dari transkripsi ASR terhadap teks yang diucapkan.
- **UTMOS22:** prediksi naturalness MOS (skala 1-5) dari model `tarepan/SpeechMOS`; bukan penilaian manusia.
- **RTF:** real-time factor = waktu sintesis / durasi audio.
- **LUFS:** satuan loudness audio; target proyek -20 LUFS.
- **F0:** frekuensi dasar (pitch); **DTW F0:** jarak kontur pitch setelah dynamic time warping.
- **CTC:** Connectionist Temporal Classification (dipakai wav2vec 2.0 untuk skor kemiripan per region).
- **NLI/entailment:** model yang menilai apakah kalimat didukung passage.

---

## 7. Cara menjalankan proyek

```bash
# 1. Clone dan buat virtual environment
git clone https://github.com/Tonioo125/AudioSense.git
cd AudioSense
python -m venv .venv
.venv/Scripts/activate        # Windows; .venv/bin/activate di Linux/macOS

# 2. Pasang dependensi
pip install -r requirements.txt
pip install -r requirements-speech.txt   # opsional: engine speech/ASR (CPU wheels untuk CI)

# 3. Tes cepat tanpa model/download
AUDIOSENSE_CI=1 jupyter nbconvert --to notebook --execute --allow-errors --output /tmp/ci AudioSense.ipynb
# PowerShell: $env:AUDIOSENSE_CI="1"

# 4. Full run (download data/model bila belum ada; di mesin pengembangan ± 36 menit)
jupyter nbconvert --to notebook --execute --inplace AudioSense.ipynb
```

Menjalankan API/web dari notebook yang sama:

```bash
# Linux/macOS; di PowerShell: $env:AUDIOSENSE_APP="1"
AUDIOSENSE_APP=1 jupyter nbconvert --to notebook --execute --output-dir /tmp --output app_runtime AudioSense.ipynb
# buka http://localhost:8000
```

Dengan Docker (jika tersedia): `docker compose up --build`.

Menggunakan form evaluasi manusia:
1. Buka `results/phase8_human/20261217T101951Z_ce577e8944/form.html` di browser (folder `audio/` harus di
   sebelahnya), atau unggah seluruh folder itu ke hosting statis.
2. Kumpulkan JSON hasil export peserta ke `results/phase8_human/responses/`.
3. Jalankan ulang cell analisis Phase 8; hasil muncul di `results/phase8_analysis/<timestamp>_<hash>/`.

---

## 8. Keputusan desain penting dan deviasi yang harus diketahui

1. **Dosis tidak pernah dari LLM.** LLM hanya untuk kalimat penjelasan; dosis dari parser; pemeriksaan NLI +
   aturan angka/dosis.
2. **LLM opsional dan belum dikonfigurasi.** semua angka generation dengan LLM belum ada.
3. **Kontrol pitch/energi FastSpeech 2 lewat waveform post-processing**, bukan predictor model, karena
   predictor checkpoint tidak monotonik; durasi tetap lewat variance adaptor.
4. **Lexicon tidak meningkatkan intelligibility** karena sumber G2P sama dengan fallback; ini keterbatasan
   sumber, bukan bukti lexicon yang direview tidak berguna.
5. **wav2vec 2.0 base tidak dipakai di gate akhir** karena false alarm tinggi pada suara sintetis; diganti
   peran menjadi CTC evidence + alignment, sementara gate memakai Whisper + CTC targeted.
6. **SSML hanya serializer** untuk mesin masa depan; playback nyata memakai kontrol durasi/audio di atas.
7. **Tidak ada streaming synthesis**; time-to-first-audio = waktu render klip penuh.
8. **Form lite memakai cued recognition (pilihan ganda)**, bukan free recall murni; varian free-text tetap
   tersedia dengan `lite=False`.
9. **Docker belum diverifikasi** di lingkungan pengembangan (tidak ada Docker), meskipun aplikasi lokal
   sudah diuji lewat HTTP nyata.
10. **Belum ada data manusia / MUSHRA**; semua klaim tentang pemahaman pendengar masih menunggu studi.

---

## 9. Batasan dan pekerjaan yang tersisa

- **Evaluasi manusia:** perlu ethics/consent, rekrutmen, keputusan ukuran sampel/power, review klinis 4 item
  lite (warning dan pilihan pengecoh), lalu jalankan form dan analisis.
- **Docker:** build dan uji `docker compose up --build` di mesin ber-Docker; putuskan image CPU/GPU.
- **LLM:** isi `LLM_API_KEY`, pin model + harga di `config/settings.yaml`, lalu ukur groundedness, dose
  leakage, gaya reading vs listening, dan latency dengan LLM nyata.
- **Lexicon:** review pelafalan 53 kata obat; perbaiki sumber G2P; ulangi evaluasi pronunciation dan
  verifikasi.
- **ASR:** pertimbangkan checkpoint wav2vec2 CTC lebih besar atau scoring nama obat yang lebih kuat; dua
  error lolos masih perlu ditangani.
- **Timing prosody:** perbaiki realisasi durasi kata timing yang belum terbukti di pengukuran.
- **Streaming TTS** untuk time-to-first-audio nyata.
- **Cakupan data:** 50 obat, bahasa Inggris; bukan nasihat medis dan belum validasi klinis.

---

## 10. Glossary singkat

| Istilah | Arti |
|---|---|
| TTS | Text-to-speech, teks menjadi audio |
| ASR | Automatic speech recognition, audio menjadi teks |
| G2P | Grapheme-to-phoneme, ejaan menjadi fonem |
| SSML | XML untuk instruksi sintesis suara (di sini baru serializer) |
| NLI | Natural language inference; dipakai untuk mengecek dukungan kalimat ke passage |
| CTC | Loss/decoding ASR tanpa alignment eksplisit; dipakai untuk skor per region |
| Forced alignment | Penyelarasan paksa kata ke frame audio |
| Prosody | Durasi, pitch (F0), energi, dan jeda bicara |
| MOS | Mean opinion score, penilaian naturalness skala 1-5 |
| CMOS / side-by-side | Perbandingan preferensi dua klip secara langsung |
| MUSHRA | Metode rating kualitas audio dengan anchor (opsional, tidak dipakai) |
| UTMOS | Model prediksi naturalness TTS, bukan manusia |
| LUFS | Ukuran loudness audio |
| RTF | Real-time factor |
| Recall@3 | Proporsi pertanyaan dengan passage relevan di 3 hasil teratas |
| ParseRx | Parser resep baseline yang diperluas |

---

## 11. Urutan belajar dan tips presentasi

**Urutan membaca yang disarankan (1-2 jam):**
1. `README.md` - 10 menit.
2. Dokumen ini bagian 1-4 - 30 menit.
3. `docs/results_summary.md` + figure - 15 menit.
4. Jalankan/lihat bagian notebook sesuai urutan: parser -> normalizer -> router/retrieval -> generation ->
   speech planner/engine -> verifier -> app -> human eval.
5. `docs/report.md` dan `docs/related_work.md` untuk konteks akademik.

**Alur demo yang meyakinkan:**
1. Tunjukkan satu resep di `/parse` -> data terstruktur.
2. Tunjukkan `/synthesize` -> audio + transkrip + status verifikasi per slot + latency breakdown.
3. Jelaskan fallback: rencana awal -> regenerasi flat -> template -> blokir.
4. Tunjukkan tabel verifikasi error dan trade-off kualitas (planned WER lebih rendah, UTMOS lebih rendah;
   Kokoro lebih bagus tapi RTF 0.381).
5. Buka form lite `form.html` untuk menunjukkan rencana studi manusia, lalu tegaskan data manusia belum ada.

**Pertanyaan penguji yang mungkin dan jawaban singkat:**
- *Apakah ini melatih model?* Tidak; memakai model pretrained dan fokus pada perancangan sistem, kontrol
  prosody, verifikasi, dan evaluasi.
- *Kenapa FastSpeech 2 dan bukan Kokoro untuk kontrol?* FastSpeech 2 punya variance adaptor dan input fonem
  per kata; Kokoro tidak punya antarmuka kontrol per kata, jadi dijadikan referensi kualitas.
- *Kenapa pitch/energi di waveform?* Predictor checkpoint tidak monotonik saat dikalibrasi; waveform
  post-processing terkalibrasi dan diukur.
- *Apa bukti verifikasi bekerja?* 0/8 false alarm pada klip bersih, deteksi 7/8-8/8 pada 6 jenis error
  held-out; dua kasus lolos dilaporkan.
- *Apakah hasil manusia sudah ada?* Belum; paket dan script analisis siap, tidak ada data yang dibuat-buat.
- *Berapa biaya API?* $0; semua lokal, LLM belum dikonfigurasi.
