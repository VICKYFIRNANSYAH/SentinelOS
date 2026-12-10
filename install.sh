#!/usr/bin/env bash
# SentinelOS - installer otomatis: mengubah ISO Xubuntu 24.04 menjadi ISO SentinelOS.
#
#   sudo ./install.sh                      # ISO Xubuntu diunduh otomatis
#   sudo ./install.sh /path/xubuntu.iso    # pakai ISO yang sudah ada
set -euo pipefail

NAMA_ISO=xubuntu-24.04.5-desktop-amd64.iso
URL_ISO=https://cdimage.ubuntu.com/xubuntu/releases/24.04/release/$NAMA_ISO
SHA_ISO=4ed869ebf2b9f2f6118c1b60b9ed07576e8fe3d5cdfe10aae06869e669878b81
PARAM_KERNEL="slab_nomerge init_on_free=1 page_alloc.shuffle=1"
HASIL=sentinelos-1.0-amd64.iso

DIR=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
KERJA=$DIR/build
ROOT=$KERJA/root

info()  { printf '\n\033[1;32m>>> %s\033[0m\n' "$*"; }
gagal() { printf '\n\033[1;31mGAGAL: %s\033[0m\n' "$*" >&2; exit 1; }

# Tambah parameter kernel, ganti judul menu, dan (opsional) pasang password GRUB
ubah_grub() {
  local file=$1 hash=${2:-}
  sed -i -E "/\/casper\/vmlinuz/ s/---/$PARAM_KERNEL ---/" "$file"
  sed -i -E '/^[[:space:]]*menuentry/ s/Xubuntu/SentinelOS/' "$file"
  if [ -n "$hash" ]; then
    sed -i -E '/^[[:space:]]*menuentry .*\{/ s/[[:space:]]*\{[[:space:]]*$/ --unrestricted {/' "$file"
    sed -i "1i set superusers=\"admin\"\npassword_pbkdf2 admin $hash" "$file"
  fi
}

lepas_mount() {
  local m
  # urut terbalik supaya mount yang paling dalam dilepas lebih dulu
  for m in $(findmnt -rn -o TARGET | grep "^$KERJA/" | sort -r); do
    umount "$m" 2>/dev/null || umount -l "$m"
  done
}

bersihkan() {
  lepas_mount
  if findmnt -rn -o TARGET | grep -q "^$KERJA/"; then
    echo "Masih ada mount di $KERJA. Restart komputer sebelum menghapus folder itu." >&2
  else
    rm -rf --one-file-system "$KERJA"
  fi
}

utama() {
  [ "$(id -u)" -eq 0 ] || gagal "jalankan dengan: sudo $0"
  [[ $DIR != *" "* ]] || gagal "lokasi folder tidak boleh mengandung spasi: $DIR"
  [ -f "$DIR/sentinel-setup.sh" ] || gagal "sentinel-setup.sh tidak ditemukan di $DIR"

  info "1/7 Memasang alat yang dibutuhkan"
  apt-get update
  apt-get install -y xorriso squashfs-tools wget grub-common

  local bebas
  bebas=$(df --output=avail -BG "$DIR" | tail -1 | tr -dc '0-9')
  [ "$bebas" -ge 20 ] || gagal "ruang kosong ${bebas} GB, minimal 20 GB"

  info "2/7 Menyiapkan ISO Xubuntu"
  local iso=${1:-$DIR/$NAMA_ISO}
  if [ ! -f "$iso" ]; then
    [ -z "${1:-}" ] || gagal "file $iso tidak ada"
    wget -c -O "$iso.part" "$URL_ISO"
    mv "$iso.part" "$iso"
  fi
  iso=$(readlink -f "$iso")
  echo "$SHA_ISO  $iso" | sha256sum -c - || gagal "checksum ISO tidak cocok, unduh ulang"

  # Password boot (opsional)
  local sandi="" ulang="" hash=""
  if [ -t 0 ]; then
    echo
    read -rsp "Password menu boot GRUB (kosongkan jika tidak perlu): " sandi; echo
    if [ -n "$sandi" ]; then
      read -rsp "Ulangi password: " ulang; echo
      [ "$sandi" = "$ulang" ] || gagal "password tidak sama"
      hash=$(printf '%s\n%s\n' "$sandi" "$sandi" | LC_ALL=C grub-mkpasswd-pbkdf2 | grep -o 'grub\.pbkdf2\.[^ ]*')
    fi
  fi

  lepas_mount
  rm -rf --one-file-system "$KERJA"
  mkdir -p "$KERJA"/{iso,min,std,ovl,files} "$ROOT"
  trap bersihkan EXIT

  info "3/7 Membuka isi ISO"
  mount -o loop,ro "$iso" "$KERJA/iso"
  mount -o loop,ro "$KERJA/iso/casper/minimal.squashfs" "$KERJA/min"
  mount -o loop,ro "$KERJA/iso/casper/minimal.standard.squashfs" "$KERJA/std"
  # lapisan Live diekstrak sebagai tempat menulis semua perubahan
  unsquashfs -d "$KERJA/live" "$KERJA/iso/casper/minimal.standard.live.squashfs"
  mount -t overlay overlay \
    -o "lowerdir=$KERJA/std:$KERJA/min,upperdir=$KERJA/live,workdir=$KERJA/ovl,index=off,redirect_dir=off,metacopy=off" \
    "$ROOT"

  info "4/7 Kustomisasi sistem (paling lama)"
  mount --bind /dev "$ROOT/dev"
  mount --bind /dev/pts "$ROOT/dev/pts"
  mount -t proc proc "$ROOT/proc"
  mount -t sysfs sysfs "$ROOT/sys"
  mount -t tmpfs tmpfs "$ROOT/run"
  mount -t tmpfs tmpfs "$ROOT/tmp"
  # akses internet di dalam chroot
  mkdir -p "$ROOT/run/systemd/resolve"
  local dns=/etc/resolv.conf
  [ -f /run/systemd/resolve/resolv.conf ] && dns=/run/systemd/resolve/resolv.conf
  cp -L "$dns" "$ROOT/run/systemd/resolve/stub-resolv.conf"
  # cegah layanan menyala saat paket dipasang
  printf '#!/bin/sh\nexit 101\n' > "$ROOT/usr/sbin/policy-rc.d"
  chmod 755 "$ROOT/usr/sbin/policy-rc.d"
  cp "$DIR/sentinel-setup.sh" "$ROOT/tmp/sentinel-setup.sh"
  chroot "$ROOT" /usr/bin/env -i HOME=/root TERM="${TERM:-xterm}" LANG=C.UTF-8 \
    PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    bash /tmp/sentinel-setup.sh
  rm -f "$ROOT/usr/sbin/policy-rc.d"

  info "5/7 Mengubah menu boot"
  local peta=() f
  for f in boot/grub/grub.cfg boot/grub/loopback.cfg; do
    [ -f "$KERJA/iso/$f" ] || continue
    install -D -m 644 "$KERJA/iso/$f" "$KERJA/files/$f"
    ubah_grub "$KERJA/files/$f" "$hash"
    grep -q "$PARAM_KERNEL" "$KERJA/files/$f" || gagal "parameter kernel tidak masuk ke $f"
    peta+=(-map "$KERJA/files/$f" "/$f")
  done

  info "6/7 Memampatkan sistem"
  # lepas semua mount di dalam root dulu, baru lapisan Live dipadatkan
  for f in tmp run sys proc dev/pts dev; do umount "$ROOT/$f" || umount -l "$ROOT/$f"; done
  umount "$ROOT" || umount -l "$ROOT"
  mksquashfs "$KERJA/live" "$KERJA/live.squashfs" -comp gzip -noappend
  rm -rf --one-file-system "$KERJA/live"
  peta+=(-map "$KERJA/live.squashfs" /casper/minimal.standard.live.squashfs)

  # perbarui daftar checksum yang diperiksa saat boot
  if [ -f "$KERJA/iso/md5sum.txt" ]; then
    cp "$KERJA/iso/md5sum.txt" "$KERJA/files/md5sum.txt"
    chmod 644 "$KERJA/files/md5sum.txt"
    local i jalur baru
    for ((i = 0; i < ${#peta[@]}; i += 3)); do
      jalur=.${peta[i+2]}
      baru=$(md5sum "${peta[i+1]}" | cut -d' ' -f1)
      sed -i -E "s|^[0-9a-f]{32}  $jalur\$|$baru  $jalur|" "$KERJA/files/md5sum.txt"
    done
    peta+=(-map "$KERJA/files/md5sum.txt" /md5sum.txt)
  fi

  info "7/7 Membuat ISO"
  rm -f "$DIR/$HASIL"
  xorriso -indev "$iso" -outdev "$DIR/$HASIL" \
    -boot_image any replay -volid "SentinelOS 1.0" "${peta[@]}"
  (cd "$DIR" && sha256sum "$HASIL" > "$HASIL.sha256")
  if [ -n "${SUDO_USER:-}" ]; then
    chown "$SUDO_USER:" "$DIR/$HASIL" "$DIR/$HASIL.sha256"
  fi

  info "SELESAI: $DIR/$HASIL"
}

# supaya fungsi bisa diuji tanpa menjalankan proses build
if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  utama "$@"
fi
