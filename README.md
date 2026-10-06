# Peruri-SmartCert: Ultra-Low-Power ASCON-AEAD128 & Silicon PUF Core (FPGA DE1-Nano)
**PERURI Chip Hackathon 2026 — Area Inovasi: 01. Secure Identity & Security Element Chip**

Arsitektur perangkat keras *Secure Element* mandiri berdaya ultra-rendah yang menggabungkan kriptografi ringan **NIST SP 800-232 (Ascon-AEAD128)**, identitas silikon **Suh-Devadas Differential Ring Oscillator PUF**, dan proteksi fisik **Active Guard-Ring Break Zeroization (FIPS 140-3)** pada FPGA Cyclone V (Terasic DE1-Nano).

---

## Latar Belakang & Motivasi Desain

Pemalsuan ijazah dan dokumen berharga akademik di Indonesia menjadi ancaman terhadap integritas sistem pendidikan, rekrutmen ASN, dan dunia industri. Solusi pengamanan konvensional saat ini memiliki keterbatasan mendasar:
* **Pengaman Fisik (Kertas Sekuriti & Hologram):** Rentan dipalsukan melalui teknik cetak gelap dan *reverse-engineering* visual.
* **Pengaman Digital (QR Code Statis):** Hanya memvalidasi keberadaan data di server, namun tidak mengikat lembar fisik kertas ijazah (*no physical-digital binding*). QR code mudah difotokopi, dipotong-tempel, atau dialihkan ke URL palsu.

Peruri-SmartCert menghadirkan **Hardware Root of Trust** mikro yang tertanam langsung pada segel fisik lembar ijazah:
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
│   │   └── ascon_top_tb.sv      # Testbench integrasi top-level chip
│   └── waves/            # VCD waveform dumps untuk GTKWave
└── Makefile              # Otomasi kompilasi simulasi dan visualisasi gelombang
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

## Arsitektur Hardware & Datapath

Datapath dirancang modular berbasis komponen terisolasi (*building blocks*):

```
                                  +-----------------------+
                                  |   anti_tamper_unit    |
                                  +-----------+-----------+
                                              | tamper_break
                                              v
+------------------------+        +-----------+-----------+
|  suh_devadas_ro_puf    |        |    ascon_aead_fsm     |
+-----------+------------+        +-----------+-----------+
            | puf_key                         | control signals
            v                                 v
+-----------+---------------------------------+-----------+
|                   ascon_aead_datapath                   |
|                                                         |
|  +-------------------+      +------------------------+  |
|  |    mux2 / mux4    | ---> | ascon_state_register   |  |
|  +-------------------+      | (5x 64-bit dff_en_clr) |  |
|           ^                 +-----------+------------+  |
|           | feedback                    | state_q       |
|  +--------+----------+                  v               |
|  |  ascon_round_dp   | <----------------+               |
|  | - round_const_rom |                                  |
|  | - ascon_sbox_layer| ---> Tag Output Register         |
|  | - rot_right64 (10)| ---> Ciphertext Output Register  |
|  +-------------------+                                  |
+---------------------------------------------------------+
```

1. **`ascon_round_dp.sv`**: Mengeksekusi permutasi 1 putaran penuh per siklus clock. Menghubungkan ROM konstanta ronde, layer 64 S-box paralel, dan 10 unit rotator kawat.
2. **`ascon_state_register.sv`**: Wadah 320-bit yang terdiri dari 5 buah register `dff_en_clr` 64-bit independen.
3. **`ascon_aead_fsm.sv`**: Pengendali alur status inisialisasi, penyerapan AD, enkripsi data, dan finalisasi tag. Dilengkapi *immediate override* yang langsung melompat ke status `S_TAMPER_LOCK` saat jalur guard-ring terputus.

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
Eksekusi simulasi RTL hardware menggunakan Makefile yang telah disediakan:

```bash
cd ASCON-FPGA

# Menjalankan seluruh testbench (core AEAD dan top-level chip)
make sim
```

Atau jalankan per modul:
```bash
# Simulasi core Ascon-AEAD128
make sim_aead

# Simulasi top-level chip (AEAD + PUF + Anti-Tamper)
make sim_top
```

Hasil eksekusi:
```text
------------------------------------------------------------
 [TB] Running Test 1: NIST SP 800-232 KAT Count 1
  DUT Tag Out:  c62e8bee468ff66b31c9be1182279c4f
  Expected Tag: c62e8bee468ff66b31c9be1182279c4f
  -> [PASS] NIST SP 800-232 KAT Count 1 Tag Matched!
------------------------------------------------------------
 [TB] Running Test 2: Active Tamper Break & Zeroization
  -> [PASS] Tamper Break Triggered: Core locked!
------------------------------------------------------------
 [TB] ALL RTL HARDWARE TESTS PASSED!
```

### 3. Inspeksi Gelombang Sinyal (GTKWave)
Testbench secara otomatis menghasilkan file waveform VCD di direktori `sim/waves/`. Buka visualisasi gelombang dengan perintah:

```bash
# Melihat gelombang Ascon-AEAD128 core
make wave_aead

# Melihat gelombang Top-Level Chip (PUF + AEAD + Tamper break)
make wave_top
```

Titik observasi pada GTKWave:
* **`state_q` (`u_dut.u_fsm`)**: Transisi status FSM dari inisialisasi (`1`), kalkulasi putaran (`2`), penyerapan data, hingga status selesai (`12`).
* **`round_cnt_q`**: Pencacah 12 putaran permutasi ($0 \dots 11$).
* **`tag[127:0]`**: Penguncian nilai tag otentikasi 128-bit saat FSM mencapai status `S_DONE`.
* **`guard_ring_in` $\rightarrow$ `tamper_lock`**: Saat sinyal input sensor turun ke `0`, FSM seketika melompat ke `S_TAMPER_LOCK (13)` dan seluruh isi register state kembali ke nol (*instant zeroization*).
