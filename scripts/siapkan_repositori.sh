#!/bin/bash
# Membuat ~/repositori-uas.zip dari ~/proyek-uas TANPA kunci privat TLS.
cd ~/proyek-uas || exit 1
mkdir -p data-mentah
cp -n hasil_*.csv data-mentah/ 2>/dev/null
rm -f ~/repositori-uas.zip
zip -r ~/repositori-uas.zip . -x "nginx/tls/*" "*.bak" "*.key" "abort_*.log.tmp" > /dev/null
echo "Isi yang ikut (cek tidak ada server.key):"
unzip -l ~/repositori-uas.zip | grep -ci "server.key" | sed 's/^/jumlah berkas server.key di zip: /'
ls -lh ~/repositori-uas.zip
