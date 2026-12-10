#!/usr/bin/env bash
# SentinelOS - satu perintah untuk build, menjalankan VM, dan bekerja dengan tools keamanan
set -euo pipefail

DIR=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
ISO_BAWAAN=$DIR/sentinelos-1.0-amd64.iso
TOOLS="nmap wireshark tcpdump nikto john hydra sqlmap lynis sleuthkit autopsy testdisk foremost binwalk libimage-exiftool-perl ufw gufw"

H=$'\033[1;32m'; M=$'\033[1;31m'; N=$'\033[0m'
ok()    { printf '  %s[OK]%s    %s\n' "$H" "$N" "$*"; }
tidak() { printf '  %s[TIDAK]%s %s\n' "$M" "$N" "$*"; }
gagal() { printf '%sGAGAL:%s %s\n' "$M" "$N" "$*" >&2; exit 1; }
butuh() { command -v "$1" >/dev/null || gagal "$1 belum terpasang (coba: ./sentinelos.sh tools)"; }

bantuan() {
  cat <<EOF
SentinelOS - Cybersecurity dan Digital Forensics

Pemakaian: ./sentinelos.sh <perintah> [argumen]

  Membuat dan menjalankan
    build [iso-xubuntu]          Buat ISO SentinelOS
    vm [iso-sentinelos]          Buat VM VirtualBox lalu jalankan

  Menyiapkan sistem
    tools                        Pasang semua tools di Ubuntu yang sudah ada
    firewall                     Aktifkan firewall (tolak koneksi masuk)
    cek                          Periksa tools, parameter kernel, dan layanan

  Keamanan
    scan [target]                Pindai port dan layanan (bawaan: 127.0.0.1)
    audit                        Audit keamanan sistem dengan Lynis

  Forensik
    hash <folder>                Catat sidik jari SHA-256 semua barang bukti
    verifikasi <folder> <file>   Pastikan barang bukti tidak berubah
    pulihkan <image> [tujuan]    Pulihkan file terhapus dari disk image

Tanpa perintah, muncul menu interaktif.
EOF
}

buat_vm() {
  butuh VBoxManage
  local iso=${1:-$ISO_BAWAAN} nama=${NAMA_VM:-SentinelOS}
  [ -f "$iso" ] || gagal "ISO tidak ditemukan: $iso"
  iso=$(readlink -f "$iso")
  if VBoxManage showvminfo "$nama" >/dev/null 2>&1; then
    gagal "VM '$nama' sudah ada. Pakai nama lain: NAMA_VM=Sentinel2 ./sentinelos.sh vm"
  fi
  VBoxManage createvm --name "$nama" --ostype Ubuntu_64 --register
  VBoxManage modifyvm "$nama" --memory 4096 --cpus 2 --vram 128 --graphicscontroller vmsvga --nic1 nat
  VBoxManage storagectl "$nama" --name SATA --add sata --controller IntelAhci
  VBoxManage storageattach "$nama" --storagectl SATA --port 0 --device 0 --type dvddrive --medium "$iso"
  VBoxManage startvm "$nama" --type "${TIPE_VM:-gui}"
}

pasang_tools() {
  echo "wireshark-common wireshark-common/install-setuid boolean true" | sudo debconf-set-selections
  sudo apt-get update
  # shellcheck disable=SC2086
  sudo apt-get install -y $TOOLS
}

firewall() {
  butuh ufw
  echo "Semua koneksi masuk akan ditolak, termasuk SSH."
  local jawab
  read -rp "Lanjutkan? [y/N] " jawab
  [[ $jawab == [yY] ]] || { echo "Dibatalkan."; return; }
  sudo ufw default deny incoming
  sudo ufw default allow outgoing
  sudo ufw --force enable
  sudo ufw status verbose
}

cek() {
  local p s
  echo "Tools:"
  # periksa programnya langsung, bukan database paket
  for p in nmap wireshark tcpdump nikto john hydra sqlmap lynis fls autopsy testdisk foremost binwalk exiftool ufw gufw; do
    if PATH=$PATH:/usr/sbin command -v "$p" >/dev/null; then
      ok "$p"
    else
      tidak "$p"
    fi
  done
  echo "Parameter kernel:"
  for p in slab_nomerge init_on_free=1 page_alloc.shuffle=1; do
    if grep -qw -- "$p" /proc/cmdline; then ok "$p"; else tidak "$p"; fi
  done
  echo "Firewall:"
  if grep -q '^ENABLED=yes' /etc/ufw/ufw.conf 2>/dev/null; then ok "UFW aktif"; else tidak "UFW belum aktif"; fi
  echo "Layanan yang sebaiknya mati:"
  for s in cups cups-browsed avahi-daemon bluetooth ModemManager; do
    if systemctl is-active --quiet "$s"; then tidak "$s masih berjalan"; else ok "$s mati"; fi
  done
}

pindai() {
  butuh nmap
  local target=${1:-127.0.0.1}
  [[ $target != -* ]] || gagal "target tidak valid: $target"
  echo "Pindai hanya sistem milik sendiri atau yang sudah memberi izin."
  nmap -sV "$target"
}

hash_bukti() {
  local folder=${1:-}
  [ -d "$folder" ] || gagal "pemakaian: ./sentinelos.sh hash <folder>"
  local hasil
  hasil=$PWD/hash-$(basename "$(readlink -f "$folder")")-$(date +%Y%m%d-%H%M%S).sha256
  (cd "$folder" && find . -type f ! -path "./$(basename "$hasil")" -print0 | sort -z | xargs -0 -r sha256sum) > "$hasil"
  echo "$(wc -l < "$hasil") file dicatat di $hasil"
}

verifikasi() {
  local folder=${1:-} daftar=${2:-}
  [ -d "$folder" ] && [ -f "$daftar" ] || gagal "pemakaian: ./sentinelos.sh verifikasi <folder> <file.sha256>"
  daftar=$(readlink -f "$daftar")
  if (cd "$folder" && sha256sum --quiet -c "$daftar"); then
    ok "Semua barang bukti utuh"
  else
    gagal "ada barang bukti yang berubah atau hilang"
  fi
}

pulihkan() {
  butuh foremost
  local image=${1:-} tujuan=${2:-hasil-pemulihan-$(date +%Y%m%d-%H%M%S)}
  [ -f "$image" ] || gagal "pemakaian: ./sentinelos.sh pulihkan <image> [tujuan]"
  foremost -t jpg,png,pdf,zip -i "$image" -o "$tujuan"
  echo "Hasil ada di folder $tujuan"
}

jalankan() {
  local perintah=$1
  shift
  case $perintah in
    build)      sudo "$DIR/install.sh" "$@" ;;
    vm)         buat_vm "$@" ;;
    tools)      pasang_tools ;;
    firewall)   firewall ;;
    cek)        cek ;;
    scan)       pindai "$@" ;;
    audit)      butuh lynis; sudo lynis audit system ;;
    hash)       hash_bukti "$@" ;;
    verifikasi) verifikasi "$@" ;;
    pulihkan)   pulihkan "$@" ;;
    bantuan|-h|--help) bantuan ;;
    *)          bantuan; gagal "perintah tidak dikenal: $perintah" ;;
  esac
}

menu() {
  local pilih a b
  while true; do
    printf '\n%s=== SentinelOS ===%s\n' "$H" "$N"
    cat <<EOF
  1) Buat ISO               6) Pindai jaringan
  2) Jalankan di VirtualBox 7) Audit keamanan
  3) Pasang tools           8) Catat hash barang bukti
  4) Aktifkan firewall      9) Verifikasi barang bukti
  5) Cek sistem            10) Pulihkan file terhapus
  0) Keluar
EOF
    read -rp "Pilih: " pilih || break
    # tiap pilihan dijalankan sebagai proses baru supaya kegagalan tidak menutup menu
    case $pilih in
      1)  bash "$DIR/sentinelos.sh" build || true ;;
      2)  bash "$DIR/sentinelos.sh" vm || true ;;
      3)  bash "$DIR/sentinelos.sh" tools || true ;;
      4)  bash "$DIR/sentinelos.sh" firewall || true ;;
      5)  bash "$DIR/sentinelos.sh" cek || true ;;
      6)  read -rp "Target [127.0.0.1]: " a; bash "$DIR/sentinelos.sh" scan "${a:-127.0.0.1}" || true ;;
      7)  bash "$DIR/sentinelos.sh" audit || true ;;
      8)  read -rp "Folder barang bukti: " a; bash "$DIR/sentinelos.sh" hash "$a" || true ;;
      9)  read -rp "Folder barang bukti: " a; read -rp "File .sha256: " b; bash "$DIR/sentinelos.sh" verifikasi "$a" "$b" || true ;;
      10) read -rp "File disk image: " a; bash "$DIR/sentinelos.sh" pulihkan "$a" || true ;;
      0)  break ;;
      *)  echo "Pilihan tidak ada." ;;
    esac
  done
}

if [ $# -eq 0 ]; then
  menu
else
  jalankan "$@"
fi
