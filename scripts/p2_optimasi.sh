#!/bin/bash
# TBP-2 R4: variasi optimasi. Pakai dari folder proyek-uas:
#   bash scripts/p2_optimasi.sh indeks     (tambah indeks krs(kode_kelas), compose baseline)
#   bash scripts/p2_optimasi.sh lengkap    (indeks + cache Nginx + 2 replika API)
#   bash scripts/p2_optimasi.sh kembali    (balik ke compose baseline)
cd "$(dirname "$0")/.." || exit 1
if docker info >/dev/null 2>&1; then D="docker"; else D="sudo docker"; fi
H() { echo; echo "=== $1 ==="; }
SQL="import sqlite3;c=sqlite3.connect('/data/siakad.db');c.execute('create index if not exists idx_krs_kelas on krs(kode_kelas)');c.commit();print([r[1] for r in c.execute('pragma index_list(krs)')])"

indeks() {
  hostname; date
  H "Tambah indeks pada krs(kode_kelas)"
  $D exec uas-api python -c "$SQL"
  $D exec uas-api python -c "import sqlite3;c=sqlite3.connect('/data/siakad.db');print(c.execute(\"explain query plan select count(*) from krs where kode_kelas='IF201-A'\").fetchall())"
}

lengkap() {
  hostname; date
  $D compose down
  $D compose -f docker-compose.opt.yml up -d --build --scale api=2
  sleep 10
  $D compose -f docker-compose.opt.yml ps
  H "Cek cache (panggil dua kali, baris kedua harus HIT)"
  curl -sI "http://127.0.0.1:8081/api/jadwal?hari=Senin" | grep -i x-cache
  curl -sI "http://127.0.0.1:8081/api/jadwal?hari=Senin" | grep -i x-cache
  $D stats --no-stream --format 'table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}'
}

kembali() {
  $D compose -f docker-compose.opt.yml down
  $D compose up -d
  sleep 8
  curl -s http://127.0.0.1:8081/api/status | head -3
}

case "$1" in
  indeks) indeks ;; lengkap) lengkap ;; kembali) kembali ;;
  *) echo "Pakai: bash scripts/p2_optimasi.sh indeks|lengkap|kembali" ;;
esac
