<div align="center">

<img src="docs/logo.svg" width="120" alt="Logo SentinelOS">

# SentinelOS

**Distribusi Linux Live untuk Cybersecurity dan Digital Forensics**

![Basis](https://img.shields.io/badge/basis-Xubuntu%2024.04%20LTS-0f2a3f?style=for-the-badge&logo=xubuntu&logoColor=white)
![Desktop](https://img.shields.io/badge/desktop-XFCE-2ee6a6?style=for-the-badge&logo=xfce&logoColor=black)
![Bash](https://img.shields.io/badge/skrip-Bash-4EAA25?style=for-the-badge&logo=gnubash&logoColor=white)
![Arsitektur](https://img.shields.io/badge/arsitektur-amd64-555555?style=for-the-badge)

[Fitur](#-fitur) •
[Mulai cepat](#-mulai-cepat) •
[Perintah](#-semua-perintah) •
[Tools](#-tools-bawaan) •
[Keamanan](#-pengerasan-keamanan) •
[Pengujian](#-hasil-pengujian)

<img src="docs/desktop.png" width="800" alt="Desktop SentinelOS">

</div>

---

## ✨ Fitur

| | Fitur | Keterangan |
|:-:|---|---|
| 💿 | **Build ISO otomatis** | Satu perintah mengubah ISO Xubuntu menjadi ISO SentinelOS |
| 🖥️ | **VM sekali jalan** | Membuat dan menyalakan VM VirtualBox secara otomatis |
| 🌐 | **Analisis jaringan** | Pemindaian port, penangkapan, dan analisis paket |
| 🛡️ | **Audit keamanan** | Pemeriksaan kerentanan sistem dan web server |
| 🔍 | **Forensik digital** | Analisis disk image, metadata, dan file biner |
| ♻️ | **Pemulihan file** | Mengembalikan file yang sudah terhapus |
| 🔒 | **Integritas bukti** | Mencatat dan memverifikasi hash SHA-256 barang bukti |
| 🧱 | **Sistem diperkeras** | Firewall, parameter kernel, sysctl, dan password boot |
| ✅ | **Cek mandiri** | Memeriksa apakah tools dan pengamanan sudah aktif |

## 🚀 Mulai cepat

**Kebutuhan:** Ubuntu 24.04, ruang kosong minimal 20 GB, RAM 8 GB, dan koneksi internet.

```bash
git clone https://github.com/VICKYFIRNANSYAH/SentinelOS.git
```

```bash
cd SentinelOS
```

```bash
./sentinelos.sh
```

Menu interaktif akan muncul:

```text
=== SentinelOS ===
  1) Buat ISO               6) Pindai jaringan
  2) Jalankan di VirtualBox 7) Audit keamanan
  3) Pasang tools           8) Catat hash barang bukti
  4) Aktifkan firewall      9) Verifikasi barang bukti
  5) Cek sistem            10) Pulihkan file terhapus
  0) Keluar
```

## 📋 Semua perintah

### Membuat dan menjalankan

| Perintah | Fungsi |
|---|---|
| `./sentinelos.sh build` | Unduh Xubuntu, kustomisasi, dan hasilkan ISO |
| `./sentinelos.sh build xubuntu.iso` | Sama, memakai ISO Xubuntu 24.04.5 yang sudah ada |
| `./sentinelos.sh vm` | Buat VM VirtualBox dari ISO hasil build lalu jalankan |

### Menyiapkan sistem

| Perintah | Fungsi |
|---|---|
| `./sentinelos.sh tools` | Pasang semua tools di Ubuntu yang sudah terpasang, tanpa membuat ISO |
| `./sentinelos.sh firewall` | Aktifkan UFW dan tolak semua koneksi masuk |
| `./sentinelos.sh cek` | Periksa tools, parameter kernel, firewall, dan layanan |

### Keamanan

| Perintah | Fungsi |
|---|---|
| `./sentinelos.sh scan 192.168.1.10` | Pindai port dan versi layanan dengan Nmap |
| `./sentinelos.sh audit` | Audit keamanan sistem dengan Lynis |

### Forensik

| Perintah | Fungsi |
|---|---|
| `./sentinelos.sh hash bukti/` | Catat hash SHA-256 semua file barang bukti |
| `./sentinelos.sh verifikasi bukti/ hash-bukti.sha256` | Pastikan tidak ada bukti yang berubah atau hilang |
| `./sentinelos.sh pulihkan disk.img` | Pulihkan file JPG, PNG, PDF, dan ZIP yang terhapus |

## 🧰 Tools bawaan

| Kategori | Tools | Kegunaan |
|---|---|---|
| Jaringan | **Nmap** | Memindai port dan layanan |
| Jaringan | **Wireshark**, **tcpdump** | Menangkap dan menganalisis paket |
| Kerentanan | **Nikto** | Memindai web server |
| Kerentanan | **Lynis** | Mengaudit keamanan sistem |
| Kerentanan | **SQLmap** | Menguji celah SQL injection |
| Password | **John the Ripper**, **Hydra** | Menguji kekuatan password |
| Forensik | **Sleuth Kit**, **Autopsy** | Menganalisis disk image |
| Forensik | **Binwalk**, **ExifTool** | Memeriksa file biner dan metadata |
| Pemulihan | **TestDisk / PhotoRec**, **Foremost** | Memulihkan partisi dan file |
| Pertahanan | **UFW**, **Gufw** | Firewall |

<div align="center">
<img src="docs/wireshark.png" width="800" alt="Wireshark menangkap paket ICMP di SentinelOS">
<br><sub>Wireshark menangkap paket ICMP di SentinelOS</sub>
</div>

## 🔐 Pengerasan keamanan

| Lapisan | Konfigurasi |
|---|---|
| Kernel | `slab_nomerge` `init_on_free=1` `page_alloc.shuffle=1` |
| Sysctl | Log kernel dan alamat pointer dibatasi, ICMP redirect ditolak, SYN cookies aktif |
| Firewall | UFW aktif otomatis saat boot pertama |
| Layanan | CUPS, Avahi, Bluetooth, dan ModemManager dimatikan |
| Hak akses | `UMASK 027` |
| Boot | Password GRUB (opsional, ditanyakan saat build) |

## ⚙️ Cara kerja build

```mermaid
flowchart LR
    A[ISO Xubuntu 24.04] --> B[Cek SHA-256]
    B --> C[Buka lapisan squashfs]
    C --> D[Kustomisasi di chroot]
    D --> E[Atur menu GRUB]
    E --> F[Susun ulang ISO]
    F --> G([sentinelos-1.0-amd64.iso])
```

Kustomisasi diterapkan pada mode **Live**.

## 🧪 Hasil pengujian

Diuji di VirtualBox 7.2 dengan RAM 4 GB dan 2 CPU, memakai ISO yang dirakit dengan Cubic dari skrip `sentinel-setup.sh` yang sama.

| Pengujian | Hasil |
|---|:-:|
| Booting ISO ke desktop | ✅ |
| Parameter kernel aktif | ✅ |
| Firewall dan skrip first boot | ✅ |
| Repositori APT Indonesia | ✅ |
| Pemindaian Nmap | ✅ |
| Analisis paket Wireshark | ✅ |
| Audit Lynis (skor 67/100) | ✅ |
| Pemulihan file terhapus | ✅ |

> Installer `build` otomatis belum diuji penuh dari awal sampai akhir. Jika menemui masalah, silakan buat *issue*.

## 📁 Struktur proyek

```text
SentinelOS/
├── sentinelos.sh       # menu dan semua perintah
├── install.sh          # pembuat ISO otomatis
├── sentinel-setup.sh   # kustomisasi di dalam sistem
└── docs/               # logo dan screenshot
```

## ⚠️ Peringatan

Gunakan tools keamanan **hanya** pada sistem milik sendiri atau yang sudah memberi izin tertulis. Penyalahgunaan dapat melanggar hukum.

---

<div align="center">
<sub>Proyek Akhir Mata Kuliah Sistem Operasi</sub>
</div>
