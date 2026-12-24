#!/bin/bash
# Praktik TBP-1 Proyek UAS SO. Jalankan dari folder proyek-uas:  bash scripts/p1_praktik.sh <perintah>
# Perintah: cek | nilai | naik | bukti | klien | turun | bersih
cd "$(dirname "$0")/.." || exit 1
IMG=/var/lib/proyek-uas/data-siakad.img
MNT=/srv/data-siakad
H() { echo; echo "=== $1 ==="; }

k_cek() {
  H "Prasyarat"
  hostname; date
  echo "docker   : $(docker --version 2>&1)"
  echo "compose  : $(sudo docker compose version 2>&1)"
  echo "btrfs    : $(btrfs --version 2>&1)"
  echo "ab       : $(command -v ab || echo 'belum ada, pasang: sudo apt install -y apache2-utils')"
  H "Ruang disk dan memori"
  df -h / | tail -1
  free -h | head -2
  H "Port yang sudah dipakai (8081 harus kosong)"
  ss -ltn | grep -E ':(8081|8080|80)\b' || echo "8081 kosong"
  H "Akun saat ini"
  id
}

k_nilai() {
  H "Membuat volume Btrfs 512 MB di berkas loop"
  if mountpoint -q "$MNT"; then echo "sudah terpasang di $MNT"; else
    sudo mkdir -p "$(dirname "$IMG")" "$MNT"
    [ -f "$IMG" ] || sudo truncate -s 512M "$IMG"
    sudo blkid "$IMG" >/dev/null 2>&1 || sudo mkfs.btrfs -q -L data-siakad "$IMG"
    sudo mount -o loop,compress=zstd "$IMG" "$MNT" || exit 1
  fi
  sudo chown 10001:10001 "$MNT"
  H "Hasil"
  df -hT "$MNT"
  findmnt "$MNT"
  sudo btrfs filesystem show "$MNT" | head -3
}

k_naik() {
  mountpoint -q "$MNT" || { echo "Jalankan dulu: bash scripts/p1_praktik.sh nilai"; exit 1; }
  H "sudo docker compose up (build pertama bisa beberapa menit)"
  sudo docker compose up -d --build
  sleep 10
  H "Cek kesehatan"
  curl -s http://127.0.0.1:8081/api/status; echo
}

k_bukti() {
  H "Bukti integrasi awal TBP-1"
  hostname; date
  H "sudo docker compose ps"
  sudo docker compose ps
  H "sudo docker stats (sekali ambil)"
  sudo docker stats --no-stream --format 'table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.MemPerc}}'
  H "Batas sumber daya terpasang"
  sudo docker inspect uas-api uas-nginx --format '{{.Name}} nanocpus={{.HostConfig.NanoCpus}} mem={{.HostConfig.Memory}} user={{.Config.User}}'
  H "Pengguna proses di dalam container"
  sudo docker exec uas-api id
  sudo docker exec uas-nginx id
  H "Volume penyimpanan"
  df -hT "$MNT"
  ls -la "$MNT"
  H "Uji endpoint lewat Nginx"
  curl -s http://127.0.0.1:8081/api/status; echo
  curl -s "http://127.0.0.1:8081/api/mahasiswa?nim=2410001"; echo
  curl -s "http://127.0.0.1:8081/api/jadwal?hari=Senin" | head -c 300; echo
  curl -sI http://127.0.0.1:8081/ | grep -iE '^(HTTP|server)'
  H "Memori VM"
  free -h | head -2
}

k_klien() {
  H "Simulasi klien perangkat dari VM (kiosk informasi)"
  curl -s "http://127.0.0.1:8081/api/jadwal?hari=Senin" | head -c 250; echo
  echo
  echo "Dari tamu Alpine QEMU (K-6) jalankan ini di dalam tamu:"
  echo "wget -qO- 'http://10.0.2.2:8081/api/jadwal?hari=Senin' | head -c 250"
  H "Uji tulis KRS lewat Nginx"
  curl -s -X POST http://127.0.0.1:8081/api/krs -H 'Content-Type: application/json' \
    -d '{"nim":"2410001","kode_kelas":"IF201-A"}'; echo
}

k_turun() { sudo docker compose down; }

k_bersih() {
  sudo docker compose down -v 2>/dev/null
  sudo umount "$MNT" 2>/dev/null
  sudo rm -f "$IMG"
  echo "bersih"
}

case "$1" in
  cek) k_cek ;; nilai) k_nilai ;; naik) k_naik ;; bukti) k_bukti ;;
  klien) k_klien ;; turun) k_turun ;; bersih) k_bersih ;;
  *) echo "Pakai: bash scripts/p1_praktik.sh cek|nilai|naik|bukti|klien|turun|bersih" ;;
esac
