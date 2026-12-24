#!/bin/bash
# TBP-2 R2: snapshot Btrfs dan uji pemulihan.
# Pakai dari folder proyek-uas:  bash scripts/p2_pulih.sh siapkan | snap | uji | status
cd "$(dirname "$0")/.." || exit 1
V=/srv/data-siakad
DATA=$V/data
SNAP=$V/snap
if docker info >/dev/null 2>&1; then D="docker"; else D="sudo docker"; fi
H() { echo; echo "=== $1 ==="; }
ok_api() { curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:8081/api/mahasiswa?nim=2410001"; }

siapkan() {
  H "Pindahkan data ke subvolume Btrfs"
  hostname; date
  $D compose down
  if ! sudo btrfs subvolume show "$DATA" >/dev/null 2>&1; then
    sudo btrfs subvolume create "$DATA"
    [ -f $V/siakad.db ] && sudo mv $V/siakad.db "$DATA"/
    sudo chown -R 10001:10001 "$DATA"
  fi
  sudo mkdir -p "$SNAP"
  sed -i 's#/srv/data-siakad:/data#/srv/data-siakad/data:/data#' docker-compose.yml
  grep -n 'data-siakad' docker-compose.yml
  $D compose up -d
  sleep 8
  echo "status API: $(ok_api)"
  sudo btrfs subvolume list "$V"
}

snap() {
  N=data-$(date +%Y%m%d-%H%M%S)
  sudo btrfs subvolume snapshot -r "$DATA" "$SNAP/$N" && echo "snapshot dibuat: $N"
}

status() {
  H "Subvolume dan snapshot"
  hostname; date
  sudo btrfs subvolume list "$V"
  ls -la "$DATA"
}

uji() {
  OUT=hasil_pulih_final.csv
  echo "ulang,rpo_terukur_detik,baris_hilang,rto_detik,berhasil" > $OUT
  hostname; date
  for R in 1 2 3 4 5 6; do
    H "Ulangan $R"
    for old in "$SNAP"/data-uji-*; do [ -d "$old" ] && sudo btrfs subvolume delete "$old" >/dev/null; done
    SN=$SNAP/data-uji-$R
    sudo btrfs subvolume snapshot -r "$DATA" "$SN" >/dev/null
    S=$(date +%s.%N)
    # data baru sesudah snapshot (akan hilang bila snapshot dipulihkan)
    $D exec uas-api python -c "
import sqlite3
c=sqlite3.connect('/data/siakad.db')
for k in ('IF201-A','IF202-A','IF203-A'):
    c.execute('insert or ignore into krs (nim,kode_kelas) values (?,?)',('UJI-$R',k))
c.commit()"
    ANTE=$($D exec uas-api python -c "import sqlite3;print(sqlite3.connect('/data/siakad.db').execute('select count(*) from krs').fetchone()[0])")
    sleep 2
    F=$(date +%s.%N)
    echo "KERUSAKAN: siakad.db dihapus pada $(date +%T), baris krs sebelum rusak: $ANTE"
    sudo rm -f "$DATA/siakad.db"
    echo "kode API saat rusak: $(ok_api)"
    # pemulihan
    $D compose stop api >/dev/null
    sudo btrfs subvolume delete "$DATA" >/dev/null
    sudo btrfs subvolume snapshot "$SN" "$DATA" >/dev/null
    $D compose start api >/dev/null
    for i in $(seq 1 60); do [ "$(ok_api)" = "200" ] && break; sleep 1; done
    E=$(date +%s.%N)
    KODE=$(ok_api)
    POST=$($D exec uas-api python -c "import sqlite3;print(sqlite3.connect('/data/siakad.db').execute('select count(*) from krs').fetchone()[0])")
    RPO=$(awk -v f=$F -v s=$S 'BEGIN{printf "%.1f", f-s}')
    RTO=$(awk -v e=$E -v f=$F 'BEGIN{printf "%.1f", e-f}')
    HIL=$((ANTE - POST))
    BER=$([ "$KODE" = "200" ] && echo ya || echo tidak)
    echo "pulih: kode API $KODE, baris krs sesudah pulih: $POST"
    echo "$R,$RPO,$HIL,$RTO,$BER" | tee -a $OUT
  done
  H "Hasil"
  cat $OUT
}

case "$1" in
  siapkan) siapkan ;; snap) snap ;; uji) uji ;; status) status ;;
  *) echo "Pakai: bash scripts/p2_pulih.sh siapkan|snap|uji|status" ;;
esac
