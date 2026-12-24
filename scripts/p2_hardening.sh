#!/bin/bash
# TBP-2 R3: hardening terverifikasi (5 temuan I-7). Pakai dari folder proyek-uas:
#   bash scripts/p2_hardening.sh sebelum | terapkan | sesudah
# Simpan sebelum dan sesudah ke berkas dengan tee supaya bisa ditangkap layar.
cd "$(dirname "$0")/.." || exit 1
if docker info >/dev/null 2>&1; then D="docker"; else D="sudo docker"; fi
H() { echo; echo "=== $1 ==="; }

bukti() {
  hostname; date
  H "T9 izin siakad.db (target -rw-r-----)"
  ls -l /srv/data-siakad/data/siakad.db 2>/dev/null || ls -l /srv/data-siakad/siakad.db
  H "T3 banner Nginx host port 80 dan container port 8081"
  curl -sI http://127.0.0.1:80/ | grep -i '^server'
  curl -sI http://127.0.0.1:8081/ | grep -i '^server'
  H "T2 SSH (nilai efektif)"
  sudo sshd -T 2>/dev/null | grep -E '^(x11forwarding|maxauthtries|logingracetime|clientaliveinterval|clientalivecountmax) '
  H "T8 AppArmor pada container"
  $D inspect uas-api uas-nginx --format '{{.Name}} apparmor={{.AppArmorProfile}}'
  sudo aa-status 2>/dev/null | grep -E 'docker-default|profiles are in enforce' | head -3
  H "T1 firewall"
  sudo ufw status verbose
}

terapkan() {
  hostname; date
  H "T9 batasi izin basis data"
  F=/srv/data-siakad/data/siakad.db; [ -f $F ] || F=/srv/data-siakad/siakad.db
  sudo chmod 640 "$F"; ls -l "$F"

  H "T3 sembunyikan versi Nginx pada host"
  if ! grep -qE '^\s*server_tokens off;' /etc/nginx/nginx.conf; then
    sudo sed -i 's/^\s*#\s*server_tokens off;/\tserver_tokens off;/' /etc/nginx/nginx.conf
  fi
  grep -n 'server_tokens' /etc/nginx/nginx.conf
  sudo nginx -t && sudo systemctl reload nginx

  H "T2 kuatkan SSH (tanpa mematikan sandi, agar tidak terkunci)"
  sudo tee /etc/ssh/sshd_config.d/99-hardening.conf >/dev/null <<'CONF'
X11Forwarding no
MaxAuthTries 3
LoginGraceTime 30
ClientAliveInterval 300
ClientAliveCountMax 2
CONF
  sudo sshd -t && sudo systemctl restart ssh && echo "ssh dimuat ulang (jangan tutup sesi ini sebelum menguji login baru)"

  H "T1 aktifkan firewall dengan jalur yang diperlukan dibuka lebih dulu"
  sudo ufw allow 22/tcp
  sudo ufw allow 80/tcp
  sudo ufw allow 8081/tcp
  sudo ufw --force enable
  sudo ufw status verbose
}

case "$1" in
  sebelum) bukti ;; sesudah) bukti ;; terapkan) terapkan ;;
  *) echo "Pakai: bash scripts/p2_hardening.sh sebelum|terapkan|sesudah" ;;
esac
