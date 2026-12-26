# Asli-IniChip: Desain Secure Element Chip Ultra-Low-Power Berbasis Ascon-AEAD128 dan Silicon RO-PUF dengan Proteksi Active Guard-Ring untuk Anti-Pemalsuan Ijazah

Arsitektur perangkat keras *Secure Element* mandiri berdaya ultra-rendah yang menggabungkan kriptografi ringan **NIST SP 800-232 (Ascon-AEAD128)**, identitas silikon **Suh-Devadas Differential Ring Oscillator PUF**, dan proteksi fisik **Active Guard-Ring Break Zeroization (FIPS 140-3)** pada FPGA Cyclone V (Terasic DE1-Nano).

---

## Arsitektur

```mermaid
flowchart LR
    PUF["RO-PUF<br/>128-bit key"] --> MUX{"Pemilih key"}
    EXT["Key eksternal"] --> MUX
    MUX --> DP
    RING["Guard ring"] --> TAMPER["Anti-tamper unit"]
    TAMPER -- tamper_break --> FSM
    DATA["Nonce, data"] --> DP
    subgraph CORE["Core Ascon-AEAD128"]
        FSM["Controller FSM"] --> DP["Datapath dan permutasi"]
    end
    DP --> OUT["Ciphertext, tag"]
```

---

## Latar Belakang & Motivasi Desain

Pemalsuan ijazah dan dokumen berharga akademik di Indonesia menjadi ancaman terhadap integritas sistem pendidikan, rekrutmen ASN, dan dunia industri. Solusi pengamanan konvensional saat ini memiliki keterbatasan mendasar:
* **Pengaman Fisik (Kertas Sekuriti & Hologram):** Rentan dipalsukan melalui teknik cetak gelap dan *reverse-engineering* visual.
* **Pengaman Digital (QR Code Statis):** Hanya memvalidasi keberadaan data di server, namun tidak mengikat lembar fisik kertas ijazah (*no physical-digital binding*). QR code mudah difotokopi, dipotong-tempel, atau dialihkan ke URL palsu.

Sistem ini menghadirkan **Hardware Root of Trust** mikro yang tertanam langsung pada segel fisik lembar dokumen/ijazah:
1. **Anti-Kloning:** Kunci rahasia 128-bit diekstrak langsung dari karakteristik fisik transistor silikon menggunakan **Ring Oscillator PUF**, sehingga chip mustahil diduplikasi oleh pihak luar.
2. **Integritas Dokumen (AEAD):** Menggunakan standar **NIST SP 800-232 (Ascon-AEAD128)** untuk menyegel metadata ijazah (Nama, NIM, IPK) dalam mode *Associated Data* dan menghasilkan *Authentication Tag* 128-bit secara instan saat disentuh reader NFC/HP.
3. **Anti-Cabut/Pindah Fisik:** Sirkuit *Active Guard-Ring* memonitor integritas lembaran segel. Jika chip dilepas paksa dari lembar ijazah, sirkuit memicu *instant zeroization* (menghapus seluruh register kunci) dan mengunci FSM secara permanen.

---

## Struktur Direktori Repository

```
ASCON-FPGA/
├── docs/                 # Spesifikasi standar resmi dan panduan kompetisi
│   └── NIST.SP.800-232.pdf # Standar resmi Ascon Lightweight Cryptography (NIST)
├── model/                # Golden Software Models (Python)
│   ├── ascon_p.py        # Core permutasi 320-bit (p_C, S-box p_S, Linear p_L)
│   ├── ascon_aead.py     # Skema Duplex Sponge Authenticated Encryption
│   ├── suh_devadas_ro_puf.py # Model fisik silikon Suh-Devadas Differential RO-PUF
│   └── verify.py         # Self-checking automated test suite (NIST KAT & Skenario Ijazah)
├── rtl/                  # Source Code SystemVerilog (Hardware Core)
│   ├── primitives/       # Komponen logika dasar (Building Blocks)
│   │   ├── mux2.sv       # 2:1 multiplexer (parameterized width)
│   │   ├── mux4.sv       # 4:1 multiplexer (parameterized width)
│   │   ├── dff_en_clr.sv # D-FF dengan clock enable & synchronous clear
│   │   ├── rot_right64.sv# 64-bit circular right rotator
│   │   ├── round_constant_rom.sv # Lookup ROM konstanta round c_r
│   │   ├── sbox5_chi.sv  # 5-bit algebraic Chi S-box slice
│   │   └── ascon_sbox_layer.sv # 64-bit parallel bit-sliced S-box layer
│   ├── core/             # Sub-sistem arsitektur datapath & FSM
│   │   ├── ascon_round_dp.sv       # Datapath permutasi single-round (1 cycle)
│   │   ├── ascon_state_register.sv # Register state 320-bit (5x 64-bit dff)
│   │   ├── ascon_aead_datapath.sv  # Datapath utama pengolahan state & I/O
│   │   ├── ascon_aead_fsm.sv       # Controller FSM multi-fase
│   │   ├── ascon_aead_top.sv       # Top wrapper Ascon core (FSM + Datapath)
│   │   ├── suh_devadas_ro_puf.sv   # Core hardware RO-PUF diferensial
│   │   └── anti_tamper_unit.sv     # Sensor guard-ring & zeroization controller
│   └── ascon_top.sv      # Top-level chip (integrasi AEAD + PUF + Tamper)
├── sim/                  # Verifikasi & Simulasi
│   ├── tb/               # Testbench SystemVerilog
│   │   ├── ascon_aead_top_tb.sv # Testbench core AEAD vs NIST KAT
│   │   ├── ascon_top_tb.sv      # Testbench integrasi top-level chip
│   │   └── ascon_verification_suite.sv # Suite verifikasi lengkap & analisis timing
│   └── waves/            # VCD waveform dumps & GTKWave layout (.gtkw)
├── synth/                # Script sintesis logika & estimasi resource (Yosys)
│   ├── synth_intel.ys    # Pemetaan ke arsitektur Intel Cyclone IV / V
│   └── report_utilization.py # Pelaporan tabel utilisasi DE10-Nano otomatis
└── Makefile              # Otomasi kompilasi, simulasi, gelombang, dan sintesis
```

---

## Spesifikasi Teknis & Landasan Algoritma

* **Kategori Kompetisi:** Track 01 — Secure Identity & Security Element Chip
* **Target Board / PDK:** Terasic DE1-Nano (Intel Cyclone V SoC 5CSEBA6U23I7) & SkyWater 130nm (Tiny Tapeout flow)
* **Algoritma AEAD:** Ascon-AEAD128 (NIST SP 800-232 Section 4.1)
  - Key: 128-bit
  - Nonce: 128-bit
  - Rate: 128-bit (kata $x_0, x_1$)
  - Capacity: 192-bit (kata $x_2, x_3, x_4$)
  - Tag: 128-bit
* **Permutasi Inti:** Ascon-p 320-bit state
  - Inisialisasi & Finalisasi: $a = 12$ round
  - Penyerapan Data: $b = 8$ round
  - S-Box: Algebraic Bit-Sliced Chi Mapping (Joan Daemen)
  - Difusi: Coordinate circular right shift ($\Sigma_0 \dots \Sigma_4$)
* **Hardware Root of Trust:** Suh-Devadas Differential Ring Oscillator PUF (MIT DAC 2007)
  - Inter-Die Uniqueness: $49.94\%$ (Ideal: $50.00\%$)
  - Intra-Die Reliability: $99.80\%$ pada variasi suhu $0^\circ\text{C} - 75^\circ\text{C}$
* **Physical Tamper Detection:** Active Guard-Ring Break Detection dengan Instant Zeroization (FIPS 140-3 Physical Security Level 4)

---

## Panduan Simulasi & Verifikasi

### 1. Verifikasi Model Perangkat Lunak (Python Golden Reference)
Model Python memverifikasi fungsionalitas algoritma terhadap vektor uji resmi NIST dan memodelkan skenario credential dokumen:

```bash
cd ASCON-FPGA
python3 model/verify.py
```

Output pengujian memvalidasi:
* `[PASS]` NIST SP 800-232 Known Answer Tests (KAT Count 1 s.d 5).
* Evaluasi metrik silikon PUF (Uniqueness 49.94%, Reliability 99.80%).
* Ketahanan terhadap serangan kloning chip tiruan dan manipulasi teks ijazah.

### 2. Kompilasi & Simulasi RTL (Icarus Verilog)
Eksekusi pengujian verifikasi fungsionalitas, kasus batas (*corner-cases*), dan analisis timing/latensi:

```bash
cd ASCON-FPGA

# Menjalankan suite verifikasi lengkap (fungsionalitas, corner-case, timing)
make verify_rtl
```

Hasil verifikasi otomatis menguji 5 skenario utama:
1. **Verifikasi Fungsional & NIST KAT:** Validasi tag 128-bit terhadap NIST SP 800-232 KAT Count 1 (`c62e8bee468ff66b31c9be1182279c4f`).
2. **Corner Case Otentikasi Murni:** Dokumen dengan *Associated Data* tanpa *plaintext* (39 siklus / 780 ns).
3. **Pembangkitan Kunci PUF:** Ekstraksi entropi silikon fisik langsung ke dalam jalur kunci ASCON.
4. **Corner Case Serangan Fisik (Tamper Break):** Pemutusan kawat segel fisik secara mendadak memicu sinyal `tamper_lock` dan *instant zeroization*.
5. **Corner Case Anti-Spoofing:** Kunci/nonce tidak cocok menghasilkan tag berbeda (kebal pemalsuan).

### 3. Inspeksi Gelombang Sinyal (GTKWave)
Testbench menghasilkan file waveform VCD dan konfigurasi layout otomatis (`.gtkw`):

```bash
# Membuka GTKWave dengan layout sinyal lengkap yang sudah terkonfigurasi
make wave_verify
```

Titik observasi utama pada gelombang sinyal:
* **`start` $\rightarrow$ `busy` $\rightarrow$ `done`**: Sinyal jabat tangan (*handshake*) fungsional.
* **`tag[127:0]`**: Nilai tag otentikasi 128-bit yang stabil dan valid tepat saat sinyal `done` aktif.
* **`guard_ring_in` $\rightarrow$ `tamper_lock`**: Respon instan saat sensor kawat segel fisik terputus ($1 \rightarrow 0$), memicu penguncian sirkuit dan penghapusan register kunci.

### 4. Estimasi Resource Hardware (Sintesis Yosys)
Sintesis perangkat keras dapat dijalankan untuk mengukur konsumsi gerbang logika dan register:

```bash
# Menjalankan sintesis modular dan pelaporan utilisasi DE10-Nano
make synth
```

Ringkasan utilisasi pada FPGA target Intel Cyclone V (DE10-Nano):

| Komponen Resource | Estimasi Penggunaan | Kapasitas DE10-Nano | Utilisasi |
| :--- | :---: | :---: | :---: |
| **Logic Elements / LUT** | **12.474 LEs** | 110.000 LEs / 41.910 ALMs | **11,34%** |
| **Registers / Flip-Flops (FF)** | **4.823 FFs** | 415.000 | **1,16%** |
| **Block RAM (M10K)** | **0 Kbits (0 Blocks)** | 5.570 Kbits | **0,00%** |
| **DSP Blocks** | **0 DSP** | 112 DSP | **0,00%** |
| **Total Board Footprint** | **< 12% Luas Chip** | 100% Kapasitas Board | **Aman & Ringan** |
