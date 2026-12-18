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
manusia yang dilaporkan. Phase 9 (**opsional, further expansion**, mati secara bawaan) menambahkan **scan foto leaflet (bahasa Inggris)**. Cakupan obat sudah
diperluas dari 50 menjadi **300 obat** (diurutkan menurut pemakaian nyata di AS), dan pelafalan nama obat
kini diambil dari **MedlinePlus**.

**Biaya API.** Semua model TTS, ASR, NLI, dan embedding berjalan lokal ($0). Model bahasa yang dipin adalah
**Gemini `gemini-3.5-flash-lite`** (free tier, kunci di `.env`); dipakai untuk menjawab pertanyaan, untuk evaluasi
generation Phase 4 (sudah dijalankan, 2026-12-19), dan untuk scan leaflet Phase 9.

**Full run terbaru (2026-12-19).** Seluruh notebook dijalankan ulang pada 300 obat di GPU RTX 4070 (31 menit):
132/132 test lolos atau di-skip, semua evaluasi menghasilkan folder hasil, dan RQ3 (pelafalan) diukur pada
300 nama. Angka di bagian Phase 3-7 berasal dari run ini kecuali disebut lain.

---

## 2. Peta besar sistem

### 2.1 Persiapan offline (Phase 1-3, 5)

```text
MEPS 2024 (AHRQ): urutan obat menurut jumlah resep di AS
        |
        v
Untuk tiap obat (oral, satu bahan aktif), ambil sumber teks pertama yang tersedia:
   1. leaflet pasien PlainPairs v0.1.0        (204 obat)
   2. label OTC "Drug Facts" openFDA          (24 obat)
   3. label resep (prescribing info) openFDA  (72 obat)
        |
        v
300 obat + alias/brand/salt  --->  data/supported_drugs.csv
        |                          data/known_drug_names.csv (blokir nama mirip berbahaya)
        |                          data/skipped_drugs.csv (obat yang dilewati + alasannya)
        v
Chunk per section (maks 80 kata; missed-dose utuh; nomor telepon dibuang)  ---> 3.877 passage / 300 obat
        |
        v
Embedding bge-small-en-v1.5 (ONNX CPU) + exact search NumPy  --->  data/processed/kb/
```

Lexicon pelafalan obat (`data/lexicon_v3.json`, 314 kata untuk 300 obat) juga dibuat offline: 270 kata
memakai ejaan pelafalan dari halaman obat **MedlinePlus** (NLM), sisanya dari G2P (misaki/espeak_ng).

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
[2] Cocokkan nama obat ke 300 obat didukung; kalau tidak dikenal -> pesan aman tetap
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
[7] TTS (Phase 5): suara bawaan aplikasi adalah Kokoro-82M "apothecary" (lembut, tenang);
        pengguna bisa memilih FastSpeech 2 + HiFi-GAN (bisa dikontrol per kata). Audio 22,05 kHz, -20 LUFS.
        Kedua suara memakai pelafalan nama obat dari lexicon v3 (MedlinePlus).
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

Notebook terdiri dari 78 cell (0-77). Nomor cell bisa bergeser sedikit jika ada editan, tetapi judul bagian
dan nama fungsi relatif stabil.

| Bagian notebook | Cell | Isi utama | Output yang dihasilkan |
|---|---:|---|---|
| 0. Setup | 1-4 | load `.env`, model konfigurasi Pydantic dari `config/settings.yaml`, `set_seeds`, `start_run`, `BudgetTracker`, `register_cell` | hash konfigurasi, folder run berversi |
| 1. Data PlainPairs | 5-10 | download v0.1.0 (commit pinned), inspeksi tabel, tulis skema | `docs/plainpairs_schema.md`, `data/raw/` |
| 2. Drug selection | 11-13 | urutan MEPS, pilih 300 obat dari 3 sumber (PlainPairs, openFDA OTC, openFDA resep), alias/brand, pencocokan nama + fuzzy + daftar blokir | `data/supported_drugs.csv`, `data/known_drug_names.csv`, `data/skipped_drugs.csv` |
| 3. Parser | 14-19 | ekstensi ParseRx (commit pinned), `ParsedPrescription`, test set 347 resep, evaluasi | `results/phase2_parser_eval/` |
| 4. Normalizer | 20-21 | perluas angka/ singkatan ke kata ucapan, `SpokenText` + slot kata, `render_dose_sentence` | kalimat dosis siap ucap |
| 5. Router & retrieval | 22-29 | template pertanyaan, router aturan+klasifier, chunking KB, embedder, `KnowledgeBase`, evaluasi Recall@3 | `results/phase2_router_eval/`, `results/phase3_retrieval_eval/` |
| (Phase 4) Generation | 30-34 | `NliModel`, `check_sentence`, `GeminiClient`, `build_prompt`, `answer_question`, evaluasi groundedness | `results/phase4_checker_eval/` |
| 6. Speech engines & prosody | 35-42 | lexicon (MedlinePlus + G2P), planner prosody, utilitas audio (resample, LUFS, pitch shift, pause), FastSpeech2/Kokoro engine, kalibrasi kontrol | `results/phase5_speech/` |
| 7. Verifikasi & evaluasi | 43-54 | verifier slot, ASR stack (wav2vec2/Whisper/UTMOS), metrik CER/WER, eksperimen verifikasi, prosody, pronunciation, quality | `results/phase6_*/` |
| 8. Aplikasi & latency | 55-56, 61-63 | model request/response, FastAPI app + web UI (pilihan gaya dan suara), server mode, benchmark latency | `results/phase7_latency/` |
| Phase 9. Scan leaflet (opsional) | 57-60 | OCR foto leaflet dengan Gemini, penyimpanan lokal per pengguna, jawaban yang mengutip leaflet, cek ucapan dengan Whisper, endpoint `/scan` | `data/processed/user_leaflets/` (git-ignored, satu folder per pengguna) |
| 9. Evaluasi manusia | 64-68 | generator paket lite, form HTML, scoring recall, analisis respons | `results/phase8_human/` (dan `results/phase8_analysis/` setelah ada respons) |
| Tests | 69-75 | test unit per komponen + `run_tests` | output PASS/SKIP dan ringkasan |
| Coverage | 76-77 | hitung baris kode & eksekusi per komponen | tabel coverage, `results/coverage/` |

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

**1) Pemilihan 300 obat & pencocokan nama.**
- Awalnya 50 obat, lalu 100, dan sekarang **300 obat** (`project.n_medicines`).
- Urutan "obat umum" diambil dari **MEPS 2024** (AHRQ, domain publik): jumlah resep terbobot di AS. Hanya obat
  dengan satu bahan aktif yang diurutkan; kata garam dibuang dulu ("metoprolol succinate" = "metoprolol").
- Untuk tiap obat dipakai sumber pertama yang tersedia: **leaflet pasien PlainPairs** (204 obat), **Drug Facts
  OTC dari openFDA** (24 obat), atau **label resep dari openFDA** (72 obat, paling teknis). Setiap jawaban
  menyebut jenis sumbernya. Produk yang bukan oral (inhaler, injeksi, semprot hidung) dilewati.
- Kalau urutan MEPS habis sebelum 300, sisanya diisi leaflet PlainPairs bahan tunggal; nama yang hanya salah
  ketik dari obat yang sudah dipilih (label menulis "ciprofolxacin") dilewati.
- `data/skipped_drugs.csv` mencatat obat yang dilewati dan alasannya; balasan openFDA disimpan sebagai snapshot
  bertanggal di `data/raw/openfda/` (git-ignored) sehingga build ulang tidak butuh jaringan.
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
- Chunk leaflet per section: awalnya **864 passage dari 50 leaflet**; dengan 300 obat sekarang **3.877 passage**
  (leaflet PlainPairs + label openFDA), maksimal 80 kata per passage (passage *missed dose* diambil utuh dari
  bagian dosage).
- Teks Drug Facts dari openFDA datang tanpa tanda bullet, jadi heading panel ("Purpose", "Uses", "Warnings")
  dibuang, peringatan umum yang mengulang sub-bagian dihapus, dan daftar dibaca sebagai satu kalimat
  ("Do not use if A, or if B").
- **Nomor telepon dibuang dari semua passage** (mis. Poison Control 1-800-222-1222): nomor itu khusus AS,
  digitnya tidak dicek verifikasi audio, dan pertanyaan overdosis sudah mendapat pesan tetap.
- Section yang diindeks: *What it is*, *Most important information*, *Who should not take it*, *Side effects*,
  *Storage*, *Missed dose*.
- **Section dosage sengaja dikecualikan** agar tidak bertentangan dengan dosis resep pengguna. Pada 50 leaflet
  awal tidak ada passage yang memuat strength produk; dengan label openFDA ada 77 passage yang memuat angka dosis
  dan ditandai `has_dose_number`.
- Embedding **`BAAI/bge-small-en-v1.5`** lewat ONNX Runtime di CPU, pencarian exact dengan NumPy.
- Heading efek samping yang oleh PlainPairs dimasukkan ke `what_is` ("What are the side effects...") kini diberi
  label `side_effects`. Passage efek samping naik dari 1.223 ke **1.307**; tinggal 5 obat tanpa passage efek
  samping (norethindrone memakai heading "What are the risks", clobazam tidak punya bagian itu, dan 3 label OTC).
- Evaluasi: separuh obat (tiap obat kedua menurut abjad) untuk memilih metode, separuh lain untuk melaporkan.

**Hasil retrieval (Recall@3, 150 obat held-out dari KB 300 obat; full run 2026-12-19).**

| Metode | Pertanyaan section (n=111) | Pertanyaan fakta (n=991) | Fakta + topik router |
|---|---:|---:|---:|
| Keyword (BM25) | 62.2 % | 27.9 % | 44.9 % |
| all-MiniLM-L6-v2 | 80.2 % | **71.6 %** | **80.0 %** |
| **bge-small-en-v1.5 (dipakai)** | **82.9 %** | 66.9 % | 73.1 % |
| bge-small-en-v1.5 + keyword | 75.7 % | 47.4 % | 61.6 % |

Pada KB 50 obat lama, bge unggul (section 93.6 %, fakta 74.9 %). Dengan 300 obat **MiniLM kini lebih baik untuk
pertanyaan fakta**, sedangkan bge tetap lebih baik untuk pertanyaan section. Model yang dipakai dipilih saat 50 obat
dan belum dipilih ulang.

**Kenapa keyword kalah?** Pertanyaan fakta memakai bahasa sehari-hari ("make me throw up"), sedangkan leaflet
memakai istilah klinis ("vomiting"). **Sekitar 1 dari 3 pertanyaan fakta tidak menemukan passage yang benar di
top-3** (bge, 300 obat), sehingga Phase 4 harus bisa menolak menjawab jika passage tidak mendukung.

**Batasan KB.** 26 obat tidak punya informasi missed dose di indeks; heading "Before taking" dan "what to
avoid" tidak dipakai karena tidak diverifikasi PlainPairs; pertanyaan semua buatan sendiri (belum dari pengguna
nyata); kebenaran passage dianggap benar jika memuat istilah leaflet (belum diverifikasi manual).

---

### Phase 4 - Generation dan groundedness

**Tujuan.** Menyusun jawaban suara yang setia pada leaflet dan mencegah halusinasi, terutama pada angka dosis.

**Yang dilakukan.**
- Prompt terstruktur dengan dua gaya: **reading** dan **listening** (informasi penting lebih dulu, kalimat
  pendek, hindari tabel/singkatan).
- Klien Gemini (`GeminiClient`) dengan model yang dipin (`gemini-3.5-flash-lite`). **Evaluasi generation dengan
  LLM nyata sudah dijalankan** di full run 2026-12-19 (hasil di bawah). Yang dikirim ke Google hanya passage
  leaflet publik dan pertanyaan buatan, bukan resep pengguna.
- **Dosis tidak pernah ditulis LLM**: kalimat dosis diambil dari template parser; prompt tidak memuat teks
  resep asli (ada unit test untuk ini).
- Setiap kalimat penjelasan diperiksa:
  - **NLI entailment** (`cross-encoder/nli-deberta-v3-xsmall`, ONNX quantized, threshold 0.7): kalimat harus
    didukung passage leaflet.
  - **Aturan deterministik** untuk perubahan angka dan penambahan dosis ("take two tablets twice a day").
  - Jika tidak ada kalimat yang lolos, sistem memakai pesan aman tetap.

**Hasil generation dengan Gemini (79 pertanyaan uji, tiap pertanyaan dijawab dua gaya).**

| Gaya | Dijawab | Passage verbatim | Rujukan (risiko tinggi) | "Tidak ada di leaflet" | Kalimat ditulis | Ditolak checker | Dosis bocor | Kata per jawaban | Kata per kalimat |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Listening | 23 | 1 | 39 | 16 | 48 | 22.9 % | 0 | 12.9 | 8.0 |
| Reading | 22 | 1 | 39 | 17 | 42 | 14.3 % | 0 | 32.1 | 19.6 |

- 39 pertanyaan berisiko tinggi dirujuk ke apoteker oleh router dan **tidak pernah sampai ke LLM**.
- Gaya listening memberi jawaban kurang dari separuh panjangnya, dengan kalimat 8 kata (bukan 20), dan tanpa
  tanda kurung.
- Kalimat listening lebih sering ditolak checker (22.9 % vs 14.3 %). Menulis ulang leaflet ke bahasa sehari-hari
  memang hal yang paling ketat dinilai checker, jadi ini setidaknya sebagian karena checker, bukan kesalahan model.
- **Tidak ada jawaban yang mengulang atau mengubah dosis.**
- **Belum ada orang yang membaca jawaban-jawaban ini**, jadi belum ada penilaian manusia tentang halusinasi.

**Hasil checker groundedness (150 obat held-out dari 300, kalimat uji buatan dari leaflet).**

| Jenis kalimat | n | Diterima | Seharusnya |
|---|---:|---:|---|
| Setia, bahasa sehari-hari | 467 | 69.6 % | tinggi |
| Menyalin leaflet | 450 | 96.0 % | tinggi |
| Klaim berlawanan | 467 | 0.0 % | 0 % |
| Efek samping karangan | 445 | 2.5 % | 0 % |
| Angka diubah | 228 | 0.0 % | 0 % |
| Dosis ditambahkan | 150 | 0.0 % | 0 % |

**Pelajaran.** Checker cenderung **ketat**: sekitar 3 dari 10 kalimat benar dengan bahasa sehari-hari ikut
ditolak (jawaban jadi lebih pendek atau fallback), tetapi hampir tidak pernah meloloskan klaim salah. Angka
yang diubah dan dosis tambahan ditangkap oleh aturan, bukan oleh model entailment. Waktu cek sekitar
**0.8 detik per kalimat-passage di CPU**. Pada 50 obat lama angkanya mirip (setia 74.7 %, menyalin 90.7 %,
karangan 2.7 %).

---

### Phase 5 - Lexicon, mesin suara, prosody, kalibrasi

**Tujuan.** Menghasilkan suara yang jelas dan bisa diatur pada kata-kata penting: nama obat, dosis,
frekuensi, waktu minum, dan peringatan.

**1) Lexicon pelafalan (`data/lexicon_v3.json`).**
- Versi: v1 = 50 obat / 53 kata, v2 = 100 obat / 111 kata, **v3 = 300 obat / 314 kata**. Tiap entri berisi IPA,
  ARPAbet ber-stress, syllable, dan respelling.
- v1 dan v2 dibangun dari G2P misaki dengan fallback espeak-ng. Sebagian besar nama obat jatuh ke fallback, yang
  menebak dari ejaan dan sering salah: levocetirizine diucapkan *LE-vohs-ti-ri-zeen* (seharusnya
  *lee-voe-se-TIR-i-zeen*), dan stress escitalopram/esomeprazole jatuh di suku kata pertama.
- **v3 mengambil pelafalan dari MedlinePlus** (NLM, domain publik). Tiap halaman obat menulis ejaan pelafalan
  dengan tanda stress, mis. "(lee'' voe se tir' i zeen)": `'` = stress utama, `''` = stress kedua.
  `medlineplus_arpabet` mengubahnya menjadi ARPAbet (e diam di akhir memanjangkan vokal; suku kata terbuka
  tanpa stress menjadi schwa).
- Halaman hanya dipakai jika judulnya menyebut nama obat (alias merek sempat mengarahkan "estradiol" ke
  halaman *Estrogen*). **270 dari 314 kata** memakai MedlinePlus; sisanya (kata garam seperti "potassium",
  dan 8 nama seperti spironolactone yang tidak punya ejaan di MedlinePlus) tetap memakai G2P. Versi G2P
  disimpan di `g2p_arpabet` untuk perbandingan.
- FastSpeech 2 membaca ARPAbet langsung; **Kokoro menerima pelafalan yang sama** lewat override fonem inline
  misaki (`[levocetirizine](/lˌivOsətˈɪɹɪzin/)`).
- Entri masih `reviewed: false`: MedlinePlus sumber resmi, tetapi pembacaan ejaannya belum disahkan klinisi.

**2) Mesin TTS.**

| Engine | Model | Lisensi | Ukuran | Sample rate | Peran |
|---|---|---|---:|---:|---|
| FastSpeech 2 + HiFi-GAN | `speechbrain/tts-fastspeech2-ljspeech` + `tts-hifigan-ljspeech` | Apache-2.0 | 75,3 M param / 313 MB | 22.05 kHz | engine yang bisa dikontrol per kata |
| Kokoro-82M (`af_heart`) | `hexgrad/Kokoro-82M` | Apache-2.0 | 81,8 M param / 327 MB | 24 kHz (resample ke 22.05) | referensi kualitas/naturalness |
| Kokoro "apothecary" | bobot Kokoro yang sama, `af_heart`, speed 0.90 | Apache-2.0 | (sama) | 22.05 kHz | **suara bawaan aplikasi**: render per kalimat, sambungan halus, nada tinggi dilembutkan |

- FastSpeech 2 adalah model non-autoregresif dengan variance adaptor (durasi, pitch, energi) dan HiFi-GAN
  sebagai vocoder neural.
- **Durasi** direalisasikan lewat variance adaptor (frame per token).
- **Pitch dan energi** direalisasikan lewat **post-processing waveform** (phase-vocoder pitch shift dan
  smoothed gain), karena predictor pitch/energi bawaan checkpoint ternyata tidak monotonik saat diukur. Ini
  deviasi sadar dari deskripsi ideal "sebelum length regulator" dan dilaporkan terbuka.
- Kokoro tidak punya antarmuka durasi/pitch/energi per kata, jadi hanya bisa diatur kecepatan per klausa +
  jeda; di eksperimen ia dipakai sebagai pembanding kualitas, bukan jalur kontrol utama. Karena paling natural,
  versi "apothecary"-nya menjadi suara yang didengar pengguna di aplikasi.
- **Batas bawah kecepatan Kokoro.** Jika dirender lebih lambat dari kecepatan dasarnya (0.9), Kokoro
  menambahkan bunyi vokal sebelum kata pertama kalimat ("a levocetirizine", "esertraline"). Karena itu
  `speech.delivery.min_speed_ratio: 1.0` melarang render di bawah kecepatan dasar; perlambatan yang dilewati
  diganti jeda, maksimal `max_hold_ms: 400` ms. Dicek pada 10 obat: setelah perbaikan tidak ada lagi bunyi vokal tambahan di depan nama obat.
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
| FastSpeech 2 | pitch (semitones) | -1..2 | 0.318 | 0.40 | ya |
| FastSpeech 2 | energy (dB) | -6..6 | 0.023 | 1.0 | ya |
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
| Whisper transcription | 1/8 | 8/8 | 8/8 | 8/8 | 8/8 | 8/8 | 6/8 |
| wav2vec 2.0 transcription | 4/8 | 8/8 | 8/8 | 8/8 | 8/8 | 8/8 | 7/8 |
| Targeted CTC scoring | 0/8 | 0/8 | 4/8 | 6/8 | 8/8 | 3/8 | 4/8 |
| **Gabungan (dipakai)** | **1/8** | **8/8** | **8/8** | **8/8** | **8/8** | **8/8** | **6/8** |

- Dibanding run 50 obat (false alarm 0/8, confusable 7/8, wrong drug 7/8), sekarang semua angka mirip tertangkap
  tetapi ada 1 false alarm pada klip benar dan 2 pertukaran nama obat lolos. Dengan 8 klip per sel, selisih satu
  klip = 12.5 poin, jadi perbedaan ini masih dalam noise.
- wav2vec2 base-960h terlalu lemah pada suara sintetis (4/8 false alarm bersih) sehingga **tidak masuk
  rule gabungan**, hanya dipakai untuk CTC evidence/alignment.
- Di aplikasi, kegagalan verifikasi memicu: regenerasi flat sekali -> render template -> blokir audio.

**2) Efektivitas prosody.**
- Diuji pada script demo 32 kata dengan forced alignment; Kokoro planned menjadi referensi untuk DTW F0 dan
  energy MAE.

| Kondisi | F0 std (st) | F0 skew | F0 kurtosis | DTW F0 (st) | Energy MAE (dB) |
|---|---:|---:|---:|---:|---:|
| FastSpeech 2 flat | 4.017 | -1.400 | 4.394 | 1.184 | 12.268 |
| FastSpeech 2 planned | 3.536 | -0.290 | 1.839 | 1.114 | 4.580 |
| Kokoro planned | 4.770 | -1.375 | 2.640 | 0.000 | 0.000 |

- Rencana prosody menurunkan energy MAE ke referensi dari **12.27 -> 4.58 dB**, dengan perubahan DTW F0
  kecil (1.184 -> 1.114 st).
- Kata dosis (0.36 -> 0.385 s) dan peringatan (0.58 -> 0.66 s) memanjang sesuai rencana, tetapi **kata timing
  justru memendek** (0.41 -> 0.33 s) di pengukuran forced alignment.

**3) Perbandingan pelafalan 300 nama obat (RQ3)** (kalimat "Take {drug}.", 1.800 klip, lexicon v3 MedlinePlus):

| Engine | Tanpa bantuan | Lexicon | Respelling |
|---|---:|---:|---:|
| Kokoro: Whisper CER nama obat | 0.156 | **0.091** | 0.630 |
| FastSpeech 2: Whisper CER nama obat | 0.404 | 0.358 | 0.469 |
| Kokoro: Whisper CER kalimat | 0.092 | **0.056** | 0.280 |
| FastSpeech 2: Whisper CER kalimat | 0.209 | 0.178 | 0.251 |

- **Lexicon MedlinePlus sekarang membantu.** Kesalahan nama obat Kokoro turun **41 %** (0.156 -> 0.091); nama
  terdengar persis di 173 dari 300 klip (sebelumnya 143). Per nama: lebih baik 103, lebih buruk 49, sama 148.
  FastSpeech 2 membaik lebih sedikit (0.404 -> 0.358).
- Pada 50 nama lama, lexicon v1 (sumber G2P) **tidak memberi perbaikan sama sekali** karena sumbernya sama dengan
  fallback engine.
- **Hanya entri MedlinePlus yang membantu.** Untuk 30 nama yang entrinya dari G2P, Kokoro malah sedikit memburuk
  (0.047 -> 0.077); untuk 270 nama MedlinePlus turun dari 0.168 ke 0.093. Langkah berikutnya: pakai lexicon hanya
  jika ada entri MedlinePlus.
- **Respelling memperburuk kedua engine**, terutama Kokoro.
- Yang masih salah dengan lexicon, mis. alprazolam ("all praise Olem"), ubrogepant, chlordiazepoxide, cefdinir.
  "dimethyl fumarate" bernilai CER 1.0 hanya karena Whisper menulisnya sebagai satu kata.
- CER dari ASR hanya proksi: nama yang dikenali Whisper belum tentu diucapkan seperti apoteker mengucapkannya.
  Lexicon belum ditinjau apoteker.

**4) Kualitas suara pada 8 resep bersih held-out (b05-b12).**

| Kondisi | Whisper WER / CER | Whisper drug WER / CER | wav2vec2 WER / CER | UTMOS mean ± std | RTF | Time to first audio |
|---|---:|---:|---:|---:|---:|---:|
| FastSpeech 2 flat | 0.0865 / 0.0206 | 0.500 / 0.213 | 0.3949 / 0.1192 | 3.560 ± 0.310 | 0.017 | 0.089 s |
| FastSpeech 2 planned | 0.0865 / 0.0205 | 0.375 / 0.201 | 0.3956 / 0.1263 | 2.898 ± 0.206 | 0.014 | 0.081 s |
| Kokoro planned | 0.0096 / 0.0072 | 0.125 / 0.042 | 0.2170 / 0.0841 | 4.507 ± 0.032 | 0.248 | 1.006 s |
| **Kokoro apothecary (suara aplikasi)** | **0.0096 / 0.0072** | **0.125 / 0.042** | 0.2555 / 0.0819 | **4.529 ± 0.012** | 0.302 | 1.020 s |

**Trade-off penting.** Pada run 300 obat, FastSpeech 2 planned punya Whisper WER yang **sama** dengan flat
(0.0865; pada run 50 obat planned lebih rendah, 0.0282 vs 0.0955) tetapi **UTMOS lebih rendah** (2.898 vs 3.560).
Kokoro paling mudah dipahami dan paling natural, tetapi lebih lambat (RTF 0.25-0.30 vs 0.02). Suara aplikasi
(apothecary) sama jelasnya dengan Kokoro biasa dan UTMOS-nya sedikit lebih tinggi. Apakah prosody planned membantu
pemahaman tetap harus dijawab studi manusia.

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
- **Pilihan suara.** Halaman web punya dropdown *Voice*: "Gentle (Kokoro)" (bawaan) atau "FastSpeech2".
  `/synthesize` menerima field `voice`, menolak nilai yang tidak dikenal (422), dan melaporkan suara yang
  dipakai; `/health` mendaftar suara yang tersedia. Kedua suara melewati verifikasi audio yang sama.
- **Kecepatan TTS** (RTX 4070 Laptop, real-time factor): FastSpeech 2 ≈ 0.02 (jawaban 10 detik ≈ 0.2 detik),
  Kokoro apothecary ≈ 0.30 (≈ 3 detik).
- `Dockerfile`, `docker-compose.yml`, `.dockerignore` tersedia; **belum dibuild/dijalankan** karena binary
  Docker tidak ada di mesin pengembangan (dicatat sebagai deviasi).
- `requirements.txt` berisi dependensi dasar + FastAPI/uvicorn/httpx; dependensi speech/ASR berat ada di
  `requirements-speech.txt` dan diimpor secara lazy.

**Hasil latency (full run 2026-12-19, laptop RTX 4070, suara Kokoro apothecary, models sudah termuat kecuali
disebutkan).**

| Operasi | Waktu |
|---|---:|
| `/parse` (in-process) | 4 ms |
| `/ask` tanpa LLM (obat tidak dikenal, pertanyaan kosong, risiko tinggi, missed dose) | 6-188 ms |
| Warm `/synthesize` dosis saja (mean) | 2.31 s (synth 1.62 + verify 0.65) |
| Cold `/synthesize` dosis saja | 3.03 s |
| High-risk referral (diucapkan) | 4.38 s |
| Missed-dose verbatim (diucapkan) | 9.95 s |
| `/verify` | 0.50 s |

Sintesis sekitar 3× lebih lambat dibanding run 50 obat (0.71 s) karena aplikasi sekarang memakai Kokoro, bukan
FastSpeech 2; imbalannya suara paling natural yang terukur (UTMOS 4.53 vs 3.56). Angka lama yang diukur lewat
HTTP nyata: startup app-mode 185.9 s (cached), cold synthesis termasuk load ASR 14.76 s.

**Status LLM di aplikasi.** Benchmark latency ini memakai kasus tanpa LLM; waktu generasi Gemini belum diukur
terpisah. Dengan API key, pertanyaan yang bisa dijawab dikirim ke Gemini; tanpa key, aplikasi mengembalikan pesan
aman tetap + template dosis.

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

### Phase 9 - Scan foto leaflet (bahasa Inggris) - opsional

**Status: opsional (further expansion).** Phase 9 berada di luar pertanyaan riset inti dan **mati secara bawaan**
(`scan.enabled: false`). Saat mati, `/scan` dan endpoint `/leaflet/*` menjawab 404 dan halaman utama tidak menampilkan
link scan. Test Phase 9 tetap berjalan. Untuk mencobanya lihat bagian 7.

**Tujuan.** Mengetik resep atau pertanyaan adalah hambatan bagi pengguna yang paling butuh bantuan. Pengguna bisa
memotret leaflet berbahasa Inggris yang ikut dengan obatnya, lalu bertanya atau meminta ringkasan suara.

**Yang dibuat.**
- Halaman `/scan`: foto dicek dan diperkecil (Pillow), lalu **Gemini `gemini-3.5-flash-lite`** membaca foto
  menjadi section leaflet (what it is, warnings, side effects, storage, dsb.). Leaflet non-Inggris ditolak.
- Hasil scan disimpan **lokal per pengguna** di `data/processed/user_leaflets/` (git-ignored).
- Jawaban harus **mengutip leaflet kata demi kata** dan lolos cek entailment; angka (termasuk angka yang ditulis
  dengan kata, "thirty" -> 30) harus cocok dengan leaflet.
- Pertanyaan berisiko tinggi mendapat pesan rujukan (router Phase 2); pertanyaan dosis ("how many tablets")
  dikembalikan ke label resep.
- Jawaban diucapkan dengan suara `apothecary` dan **hanya diputar jika Whisper mendengarnya dengan benar**.
- **Privasi:** foto dan passage leaflet dikirim ke Google; halaman memberi tahu hal ini. Resep pengguna tidak
  dikirim.

**Hasil.** Baru diuji pada satu leaflet buatan (OCR terbaca sempurna dalam 2-5 detik); belum ada set evaluasi.
Versi bahasa Indonesia sempat dicoba (dataset, Gemini TTS) lalu dihentikan: TTS Gemini free tier hanya
10 permintaan per hari dan tidak ada suara Indonesia lokal. Detail di `docs/phase9_results.md`.

---

## 5. Test, CI, dan coverage

- **CI mode terbaru (`AUDIOSENSE_CI=1`, hanya `requirements.txt`):** `132/132 passed or skipped`, 0 gagal,
  setelah ekspansi 300 obat, pilihan suara, lexicon MedlinePlus, penghapusan nomor telepon, Phase 9 opsional,
  batas bawah kecepatan Kokoro, dan perbaikan heading efek samping. `ruff check AudioSense.ipynb` bersih.
- **Full run terakhir (2026-12-19, 300 obat, GPU RTX 4070, 31 menit):** `132/132 passed or skipped`, 0 error,
  0 gagal. Tiga test di-skip dengan sengaja: cek kosakata lexicon (butuh folder checkpoint FastSpeech 2 lokal;
  model dimuat dari cache Hugging Face), cek CMUdict (butuh korpus nltk), dan test latency HTTP (diukur oleh
  benchmark Phase 7). Semua evaluasi menulis folder hasil.
- **Catatan GPU.** Saat Kokoro dipasang (2026-12-18), pip mengganti torch CUDA dengan versi CPU, sehingga run
  sempat jalan di CPU. Sekarang `.venv` memakai `torch 2.11.0+cu126`; build cu130 butuh driver NVIDIA ≥ 580
  (driver laptop 561.03).
- **Coverage komponen utama (full run 2026-12-19):** parser 93.7 %, normalizer 100 %, router 96.5 %, retrieval
  83.3 %, generation 92.7 %, speech_prosody 95.5 %, speech_verify 85.2 %, app 58.9 %, human_eval 66.4 %,
  scan 83.0 %.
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

# 4. Full run (download data/model bila belum ada; di mesin pengembangan ± 31 menit dengan GPU)
jupyter nbconvert --to notebook --execute --inplace AudioSense.ipynb
```

Menjalankan API/web dari notebook yang sama:

```bash
# Linux/macOS; di PowerShell: $env:AUDIOSENSE_APP="1"
AUDIOSENSE_APP=1 jupyter nbconvert --to notebook --execute --output-dir /tmp --output app_runtime AudioSense.ipynb
# buka http://localhost:8000
```

Mencoba scan leaflet (Phase 9, opsional). Perlu `LLM_API_KEY` (Gemini) di `.env`:

```bash
# PowerShell: $env:AUDIOSENSE_APP="1"; $env:AUDIOSENSE_SCAN="1"
AUDIOSENSE_APP=1 AUDIOSENSE_SCAN=1 jupyter nbconvert --to notebook --execute --output-dir /tmp --output app_runtime AudioSense.ipynb
# buka http://localhost:8000/scan, foto leaflet obat berbahasa Inggris, lalu tanya atau minta ringkasan suara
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
2. **LLM dipin ke Gemini `gemini-3.5-flash-lite`** (free tier) dan dipakai untuk menjawab pertanyaan dan untuk scan
   Phase 9. Hanya passage publik dan pertanyaan buatan yang dikirim; resep pengguna tidak. Evaluasi generation
   Phase 4 dengan Gemini sudah dijalankan (79 pertanyaan × 2 gaya).
3. **Kontrol pitch/energi FastSpeech 2 lewat waveform post-processing**, bukan predictor model, karena
   predictor checkpoint tidak monotonik; durasi tetap lewat variance adaptor.
4. **Lexicon v1 tidak meningkatkan intelligibility** karena sumber G2P sama dengan fallback. Karena itu
   lexicon v3 mengambil pelafalan dari **MedlinePlus** (270 dari 314 entri), sumber yang independen dari G2P,
   dan dipakai di **kedua** engine (Kokoro lewat markup fonem misaki). Hasilnya pada 300 nama: kesalahan nama
   obat Kokoro turun 41 %.
5. **wav2vec 2.0 base tidak dipakai di gate akhir** karena false alarm tinggi pada suara sintetis; diganti
   peran menjadi CTC evidence + alignment, sementara gate memakai Whisper + CTC targeted.
6. **SSML hanya serializer** untuk mesin masa depan; playback nyata memakai kontrol durasi/audio di atas.
7. **Tidak ada streaming synthesis**; time-to-first-audio = waktu render klip penuh.
8. **Form lite memakai cued recognition (pilihan ganda)**, bukan free recall murni; varian free-text tetap
   tersedia dengan `lite=False`.
9. **Docker belum diverifikasi** di lingkungan pengembangan (tidak ada Docker), meskipun aplikasi lokal
   sudah diuji lewat HTTP nyata.
10. **Belum ada data manusia / MUSHRA**; semua klaim tentang pemahaman pendengar masih menunggu studi.
11. **Suara aplikasi bawaan adalah Kokoro `apothecary`** (lebih natural); FastSpeech 2 tetap tersedia sebagai
    pilihan dan tetap menjadi engine untuk eksperimen kontrol prosody.
12. **Nomor telepon dihapus dari passage** (mis. poison control 1-800-222-1222): nomor itu khusus AS, sulit
    didengar sekali lewat, dan bukan informasi obat. Kalimatnya tetap ("call poison control"), nomornya hilang.
13. **Kokoro tidak pernah dirender di bawah kecepatan dasarnya** (`min_speed_ratio: 1.0`): render lebih lambat
    menambahkan bunyi vokal di depan kata pertama ("a levocetirizine"). Perlambatan yang dilewati diganti jeda
    (maksimal 400 ms).
14. **Heading efek samping di `what_is` diberi label `side_effects`.** PlainPairs memasukkan heading "What are
    the side effects..." milik 11 leaflet (mis. metformin, bupropion) ke `what_is`; tanpa perbaikan ini 16 obat
    tidak punya passage efek samping dan pembuatan set uji checker gagal.

---

## 9. Batasan dan pekerjaan yang tersisa

- **Evaluasi manusia:** perlu ethics/consent, rekrutmen, keputusan ukuran sampel/power, review klinis 4 item
  lite (warning dan pilihan pengecoh), lalu jalankan form dan analisis.
- **Docker:** build dan uji `docker compose up --build` di mesin ber-Docker; putuskan image CPU/GPU.
- **LLM:** jawaban Gemini sudah diukur secara otomatis, tetapi **belum dibaca orang**; minta apoteker menilai
  sampel jawaban. Waktu generasi Gemini di aplikasi belum diukur terpisah.
- **Lexicon:** pakai lexicon hanya untuk entri MedlinePlus (entri G2P membuat Kokoro sedikit lebih buruk);
  review 44 entri yang masih dari G2P (mis. spironolactone, estradiol) dan nama yang masih salah (mis.
  alprazolam, ubrogepant); minta apoteker meninjau lexicon.
- **Retrieval:** pada KB 300 obat MiniLM lebih baik dari bge untuk pertanyaan fakta; pilih ulang model embedding
  pada separuh development.
- **Scan Phase 9 (opsional):** buat set evaluasi foto leaflet nyata sebelum diaktifkan untuk pengguna.
- **ASR:** pertimbangkan checkpoint wav2vec2 CTC lebih besar atau scoring nama obat yang lebih kuat; dua
  error lolos (2 pertukaran nama obat) dan 1 false alarm pada run terbaru masih perlu ditangani.
- **Timing prosody:** perbaiki realisasi durasi kata timing yang belum terbukti di pengukuran.
- **Streaming TTS** untuk time-to-first-audio nyata.
- **Cakupan data:** 300 obat (sumber AS: PlainPairs, openFDA, MedlinePlus), bahasa Inggris; bukan nasihat
  medis dan belum validasi klinis.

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
- *Apa bukti verifikasi bekerja?* Pada run 300 obat: 1/8 false alarm pada klip bersih, deteksi 8/8 pada 5 jenis
  error dan 6/8 pada pertukaran nama obat (held-out); kasus yang lolos dilaporkan.
- *Apakah hasil manusia sudah ada?* Belum; paket dan script analisis siap, tidak ada data yang dibuat-buat.
- *Berapa biaya API?* $0; speech dan ASR lokal, Gemini memakai free tier (hanya untuk scan foto).
- *Kenapa suara bawaan Kokoro?* Lebih natural (UTMOS 4.53 vs 3.56) dan cukup cepat (≈ 3 detik untuk jawaban
  10 detik di RTX 4070). FastSpeech 2 jauh lebih cepat (≈ 0.2 detik) dan bisa dikontrol per kata, jadi tetap
  jadi pilihan.
- *Bagaimana nama obat diucapkan benar?* Lexicon v3 memakai respelling pelafalan MedlinePlus (mis.
  levocetirizine = "lee'' voe se tir' i zeen"), dikonversi ke fonem dan dipaksakan ke kedua engine.
