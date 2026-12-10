#!/usr/bin/env bash
# SentinelOS - skrip remastering, dijalankan DI DALAM terminal Cubic (chroot)
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

if [ "$(id -u)" -ne 0 ]; then
  echo "Skrip ini harus dijalankan sebagai root di terminal Cubic."
  exit 1
fi

BUKTI=/usr/share/sentinelos
mkdir -p "$BUKTI"

echo ">>> 1. Repositori Indonesia"
for f in /etc/apt/sources.list /etc/apt/sources.list.d/ubuntu.sources; do
  [ -f "$f" ] && sed -i -E 's#http://([a-z]{2}\.)?archive\.ubuntu\.com#http://id.archive.ubuntu.com#g' "$f"
done
apt-get update

echo ">>> 2. Hapus bloatware"
KANDIDAT="thunderbird rhythmbox hexchat pidgin transmission-gtk parole gnome-mines sgt-puzzles gnome-sudoku simple-scan xfburn gimp"
HAPUS=""
for p in $KANDIDAT; do
  if dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q "install ok installed"; then
    HAPUS="$HAPUS $p"
  fi
done
echo "$HAPUS" | tr ' ' '\n' | sed '/^$/d' > "$BUKTI/paket-dihapus.txt"
if [ -n "$HAPUS" ]; then
  apt-get purge -y $HAPUS
fi

echo ">>> 3. Pasang tools keamanan dan forensik"
TAMBAH="nmap wireshark tcpdump nikto john hydra sqlmap lynis sleuthkit autopsy testdisk foremost binwalk libimage-exiftool-perl ufw gufw"
echo "wireshark-common wireshark-common/install-setuid boolean true" | debconf-set-selections
apt-get install -y $TAMBAH librsvg2-bin
echo "$TAMBAH" | tr ' ' '\n' > "$BUKTI/paket-ditambah.txt"

echo ">>> 4. Pengerasan keamanan"
sed -i -E 's/^UMASK[[:space:]]+.*/UMASK 027/' /etc/login.defs
cat > /etc/sysctl.d/99-sentinelos.conf <<'EOF'
kernel.dmesg_restrict=1
kernel.kptr_restrict=2
net.ipv4.conf.all.accept_redirects=0
net.ipv4.conf.all.send_redirects=0
net.ipv4.tcp_syncookies=1
EOF
mkdir -p /etc/default/grub.d
echo 'GRUB_CMDLINE_LINUX="slab_nomerge init_on_free=1 page_alloc.shuffle=1"' \
  > /etc/default/grub.d/99-sentinelos.cfg

echo ">>> 5. Identitas distro"
sed -i -E 's/^PRETTY_NAME=.*/PRETTY_NAME="SentinelOS 1.0"/; s/^NAME=.*/NAME="SentinelOS"/' /etc/os-release
sed -i -E 's/^DISTRIB_DESCRIPTION=.*/DISTRIB_DESCRIPTION="SentinelOS 1.0"/' /etc/lsb-release
cat > /etc/casper.conf <<'EOF'
export USERNAME="sentinel"
export USERFULLNAME="Sentinel Live User"
export HOST="sentinelos"
export BUILD_SYSTEM="Ubuntu"
export FLAVOUR="SentinelOS"
EOF
printf 'SentinelOS 1.0 \\n \\l\n\n' > /etc/issue

cat > "$BUKTI/logo.svg" <<'EOF'
<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">
  <path d="M128 12 L228 50 V122 C228 184 186 226 128 246 C70 226 28 184 28 122 V50 Z" fill="#0f2a3f" stroke="#2ee6a6" stroke-width="10"/>
  <circle cx="128" cy="112" r="34" fill="none" stroke="#2ee6a6" stroke-width="12"/>
  <path d="M153 137 L184 168" stroke="#2ee6a6" stroke-width="14" stroke-linecap="round"/>
</svg>
EOF
cat > "$BUKTI/wallpaper.svg" <<'EOF'
<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1080" viewBox="0 0 1920 1080">
  <rect width="1920" height="1080" fill="#08131f"/>
  <g stroke="#12324a" stroke-width="1">
    <path d="M0 180H1920M0 360H1920M0 540H1920M0 720H1920M0 900H1920"/>
    <path d="M240 0V1080M480 0V1080M720 0V1080M960 0V1080M1200 0V1080M1440 0V1080M1680 0V1080"/>
  </g>
  <g transform="translate(832 250)">
    <path d="M128 12 L228 50 V122 C228 184 186 226 128 246 C70 226 28 184 28 122 V50 Z" fill="#0f2a3f" stroke="#2ee6a6" stroke-width="10"/>
    <circle cx="128" cy="112" r="34" fill="none" stroke="#2ee6a6" stroke-width="12"/>
    <path d="M153 137 L184 168" stroke="#2ee6a6" stroke-width="14" stroke-linecap="round"/>
  </g>
  <text x="960" y="640" font-family="DejaVu Sans" font-size="96" font-weight="bold" fill="#ffffff" text-anchor="middle">SentinelOS</text>
  <text x="960" y="710" font-family="DejaVu Sans" font-size="34" fill="#2ee6a6" text-anchor="middle">Cybersecurity and Digital Forensics</text>
</svg>
EOF
rsvg-convert "$BUKTI/logo.svg" -o "$BUKTI/logo.png"
rsvg-convert "$BUKTI/wallpaper.svg" -o "$BUKTI/wallpaper.png"

# Layar login
mkdir -p /etc/lightdm/lightdm-gtk-greeter.conf.d
cat > /etc/lightdm/lightdm-gtk-greeter.conf.d/99-sentinelos.conf <<EOF
[greeter]
background=$BUKTI/wallpaper.png
default-user-image=$BUKTI/logo.png
EOF

# Splash screen: ganti gambar logo pada tema Plymouth yang aktif
TEMA=$(readlink -f /usr/share/plymouth/themes/default.plymouth || true)
if [ -n "$TEMA" ] && [ -d "$(dirname "$TEMA")" ]; then
  find "$(dirname "$TEMA")" -maxdepth 1 -name '*logo*.png' -exec cp "$BUKTI/logo.png" {} \;
  ls "$(dirname "$TEMA")" > "$BUKTI/plymouth-files.txt"
fi

echo ">>> 6. Skrip first boot"
cat > /usr/local/sbin/sentinel-firstboot <<'EOF'
#!/usr/bin/env bash
# Konfigurasi otomatis saat boot pertama
LOG=/var/log/sentinel-firstboot.log
exec >> "$LOG" 2>&1
echo "== SentinelOS first boot: $(date) =="

ufw default deny incoming
ufw default allow outgoing
ufw --force enable

for svc in cups cups-browsed avahi-daemon bluetooth ModemManager; do
  # service dan socket diproses terpisah: tidak semua layanan punya socket
  systemctl disable --now "$svc.socket" 2>/dev/null
  systemctl disable --now "$svc.service" 2>/dev/null && echo "Layanan dimatikan: $svc"
done

sysctl --system > /dev/null
mkdir -p /var/lib/sentinelos
touch /var/lib/sentinelos/firstboot.done
chmod 644 "$LOG"
echo "== Selesai =="
EOF
chmod 755 /usr/local/sbin/sentinel-firstboot

cat > /etc/systemd/system/sentinel-firstboot.service <<'EOF'
[Unit]
Description=SentinelOS first boot configuration
After=network.target
ConditionPathExists=!/var/lib/sentinelos/firstboot.done

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/sentinel-firstboot

[Install]
WantedBy=multi-user.target
EOF
systemctl enable sentinel-firstboot.service

# Saat user masuk desktop: pasang wallpaper dan buat folder kerja forensik
cat > /usr/local/bin/sentinel-welcome <<'EOF'
#!/usr/bin/env bash
mkdir -p "$HOME/Forensik/bukti" "$HOME/Forensik/hasil" "$HOME/Forensik/laporan"
sleep 5
for prop in $(xfconf-query -c xfce4-desktop -l | grep '/last-image$'); do
  xfconf-query -c xfce4-desktop -p "$prop" -s /usr/share/sentinelos/wallpaper.png
done
notify-send -i /usr/share/sentinelos/logo.png "Selamat datang di SentinelOS" "Folder kerja forensik ada di ~/Forensik. Gunakan tools hanya pada sistem yang Anda miliki izinnya."
EOF
chmod 755 /usr/local/bin/sentinel-welcome
cat > /etc/xdg/autostart/sentinel-welcome.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=SentinelOS Welcome
Exec=/usr/local/bin/sentinel-welcome
OnlyShowIn=XFCE;
EOF

update-initramfs -u
apt-get clean

echo
echo "=== SentinelOS: kustomisasi selesai ==="
echo "Paket dihapus : $(wc -l < "$BUKTI/paket-dihapus.txt")"
echo "Paket ditambah: $(wc -l < "$BUKTI/paket-ditambah.txt")"
