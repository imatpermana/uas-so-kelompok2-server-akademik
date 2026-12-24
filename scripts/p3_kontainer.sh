#!/bin/bash
# UAS: perketat container (cap_drop ALL, no-new-privileges, filesystem hanya-baca, /tmp tmpfs 16 MiB).
# Pakai dari folder proyek-uas:  bash scripts/p3_kontainer.sh sebelum | pasang | cek | cabut
cd "$(dirname "$0")/.." || exit 1
if docker info >/dev/null 2>&1; then D="docker"; else D="sudo docker"; fi
H() { echo; echo "=== $1 ==="; }
BAK=docker-compose.yml.hard.bak

bukti() {
  hostname; date
  for C in uas-api uas-nginx; do
    echo "--- $C"
    $D inspect "$C" --format 'user={{.Config.User}} readonly_rootfs={{.HostConfig.ReadonlyRootfs}} cap_drop={{.HostConfig.CapDrop}} security_opt={{.HostConfig.SecurityOpt}}'
    echo "capability efektif PID 1:"; $D exec "$C" sh -c 'grep -E "^(CapEff|NoNewPrivs)" /proc/1/status'
  done
}

sebelum() { H "Bukti SEBELUM"; bukti; }

patch() {
  [ -f "$BAK" ] || cp docker-compose.yml "$BAK"
  if grep -q 'cap_drop' docker-compose.yml; then echo "compose sudah diperketat, dilewati"; return; fi
  sed -i '/restart: unless-stopped/a\    read_only: true\n    tmpfs:\n      - /tmp:size=16m\n    cap_drop:\n      - ALL\n    security_opt:\n      - no-new-privileges:true' docker-compose.yml
}

pasang() {
  hostname; date
  patch
  H "Compose sesudah diubah"
  grep -nE 'read_only|tmpfs|cap_drop|ALL|no-new-privileges|/tmp' docker-compose.yml
  H "Nyalakan ulang"
  $D compose up -d
  sleep 10
  $D compose ps
  echo
  echo "Lanjut: bash scripts/p3_kontainer.sh cek"
}

cek() {
  H "Bukti SESUDAH"; bukti
  H "Uji hanya-baca (harus ditolak)"
  $D exec uas-api sh -c 'touch /uji-tulis 2>&1; echo "kode keluar: $?"'
  $D exec uas-nginx sh -c 'touch /uji-tulis 2>&1; echo "kode keluar: $?"'
  H "Layanan tetap jalan"
  curl -s -o /dev/null -w 'HTTP  8081 /api/status : %{http_code}\n' http://127.0.0.1:8081/api/status
  curl -sk -o /dev/null -w 'HTTPS 8443 /api/status : %{http_code}\n' https://127.0.0.1:8443/api/status
  curl -s "http://127.0.0.1:8081/api/mahasiswa?nim=2410001"; echo
  H "Uji tulis ke volume data (harus berhasil, database tidak disentuh)"
  $D exec uas-api sh -c 'touch /data/.uji-tulis && rm /data/.uji-tulis && echo "volume /data bisa ditulis: ya"'
  H "Log kesalahan 20 baris terakhir"
  $D logs --tail 20 uas-api 2>&1 | tail -20
  $D logs --tail 10 uas-nginx 2>&1 | tail -10
}

cabut() {
  H "Kembalikan konfigurasi"
  [ -f "$BAK" ] && cp "$BAK" docker-compose.yml
  $D compose up -d
  $D compose ps
}

case "$1" in
  sebelum) sebelum ;; pasang) pasang ;; cek) cek ;; cabut) cabut ;;
  *) echo "Pakai: bash scripts/p3_kontainer.sh sebelum|pasang|cek|cabut" ;;
esac
