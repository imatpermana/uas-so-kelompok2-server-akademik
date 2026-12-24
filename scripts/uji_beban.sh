#!/bin/bash
# Uji beban v3 ke /api/ lewat Nginx. Tiap tingkat diulang 3 kali.
# Pakai: bash scripts/uji_beban.sh <label>
# Beda dari v2: keluaran ab disimpan ke abort_<label>_<C>_<R>.log bila putaran ABORT.
LABEL=${1:-uji}
URL="http://127.0.0.1:8081/api/jadwal?hari=Senin"
OUT="hasil_${LABEL}.csv"
N=3000
echo "label,konkuren,ulang,status,rata_ms,p95_ab_ms,p95_total_ms,gagal,rps" > "$OUT"
hostname; date
for C in 100 200 300; do
  for R in 1 2 3; do
    T=$(mktemp); G=$(mktemp)
    ab -n $N -c $C -s 30 -g "$G" "$URL" > "$T" 2>&1 < /dev/null
    RATA=$(awk '/Time per request:.*\(mean\)$/ {print $4; exit}' "$T")
    if [ -z "$RATA" ]; then
      cp "$T" "abort_${LABEL}_${C}_${R}.log"
      echo "$LABEL,$C,$R,ABORT,,,,," | tee -a "$OUT"
    else
      P95=$(awk '$1=="95%" {print $2}' "$T")
      GAGAL=$(awk '/Failed requests:/ {print $3}' "$T")
      RPS=$(awk '/Requests per second:/ {print $4}' "$T")
      P95T=$(tail -n +2 "$G" | cut -f5 | sort -n | awk '{a[NR]=$1} END {print a[int(NR*0.95)]}')
      echo "$LABEL,$C,$R,OK,$RATA,$P95,$P95T,$GAGAL,$RPS" | tee -a "$OUT"
    fi
    rm -f "$T" "$G"
    sleep 3
  done
done
echo; echo "Selesai, hasil di $OUT"
free -h | head -2
