#!/bin/bash
# UAS: tambah HTTPS (TLS) di Nginx dengan sertifikat tanda tangan sendiri.
# Pakai dari folder proyek-uas:  bash scripts/p3_tls.sh pasang | cek | cabut
# pasang = buat sertifikat, tulis nginx/tls.conf, ubah compose, nyalakan ulang Nginx, buka port 8443
# cek    = bukti HTTPS (versi TLS, sertifikat, kode HTTP, banner)
# cabut  = kembalikan compose dari cadangan dan hapus berkas TLS
cd "$(dirname "$0")/.." || exit 1
if docker info >/dev/null 2>&1; then D="docker"; else D="sudo docker"; fi
H() { echo; echo "=== $1 ==="; }
BAK=docker-compose.yml.tls.bak

siapkan() {
  mkdir -p nginx/tls
  if [ ! -f nginx/tls/server.crt ]; then
    H "Buat sertifikat (berlaku 365 hari)"
    HN=$(hostname)
    openssl req -x509 -nodes -newkey rsa:2048 -days 365 \
      -keyout nginx/tls/server.key -out nginx/tls/server.crt \
      -subj "/CN=$HN" \
      -addext "subjectAltName=DNS:$HN,DNS:localhost,IP:127.0.0.1" 2>/dev/null
  fi
  chmod 644 nginx/tls/server.crt
  chmod 755 nginx/tls
  # Nginx tanpa hak root berjalan sebagai uid ini, jadi dialah pemilik kunci
  U=${NGINX_UID:-101}
  sudo chown "$U":"$U" nginx/tls/server.key
  sudo chmod 600 nginx/tls/server.key
  cat > nginx/tls.conf <<'CONF'
# HTTPS di port 8443 dalam container, TLS 1.2 dan 1.3 saja
server {
    listen 8443 ssl;
    server_name _;
    server_tokens off;

    ssl_certificate     /etc/nginx/tls/server.crt;
    ssl_certificate_key /etc/nginx/tls/server.key;
    ssl_protocols       TLSv1.2 TLSv1.3;
    ssl_session_cache   shared:SSL:1m;
    ssl_session_timeout 10m;

    root /usr/share/nginx/html;
    index index.html;

    location /api/ {
        proxy_pass http://api:5000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-Proto https;
    }
}
CONF
  [ -f "$BAK" ] || cp docker-compose.yml "$BAK"
  if ! grep -q 'nginx/tls.conf' docker-compose.yml; then
    sed -i '/\.\/web:\/usr\/share\/nginx\/html:ro/a\      - ./nginx/tls.conf:/etc/nginx/conf.d/tls.conf:ro\n      - ./nginx/tls:/etc/nginx/tls:ro' docker-compose.yml
  fi
  if ! grep -q '8443:8443' docker-compose.yml; then
    sed -i '/"8081:8080"/a\      - "8443:8443"' docker-compose.yml
  fi
}

pasang() {
  hostname; date
  # uid pengguna Nginx didapat dari container yang sedang berjalan
  U=$($D exec uas-nginx id -u 2>/dev/null)
  [ -n "$U" ] && export NGINX_UID=$U
  echo "uid Nginx di container: ${NGINX_UID:-101}"
  siapkan
  H "Bagian compose yang berubah"
  grep -nE 'tls|8443|8081' docker-compose.yml
  H "Nyalakan ulang Nginx"
  $D compose up -d
  sleep 6
  $D compose ps
  H "Uji sintaks konfigurasi Nginx"
  $D exec uas-nginx nginx -t 2>&1
  H "Buka port 8443 di ufw"
  sudo ufw allow 8443/tcp
  sudo ufw status | grep 8443
  echo
  echo "Lanjut: bash scripts/p3_tls.sh cek"
}

cek() {
  H "Bukti HTTPS"
  hostname; date
  echo "port 8443 mendengar:"; ss -ltn | grep 8443
  echo
  curl -sk -o /dev/null -w 'HTTPS /api/status : kode %{http_code}\n' https://127.0.0.1:8443/api/status
  curl -sk -o /dev/null -w 'HTTP  /api/status : kode %{http_code} (port 8081, tetap hidup)\n' http://127.0.0.1:8081/api/status
  echo
  echo "data lewat HTTPS:"
  curl -sk "https://127.0.0.1:8443/api/mahasiswa?nim=2410001"; echo
  echo
  echo "banner server:"
  curl -skI https://127.0.0.1:8443/ | grep -iE '^(HTTP|server)'
  echo
  echo "negosiasi TLS (otomatis):"
  openssl s_client -connect 127.0.0.1:8443 -brief </dev/null 2>&1 | grep -E 'Protocol version|Ciphersuite|Peer certificate|Verification'
  echo "dipaksa TLS 1.2:"
  openssl s_client -connect 127.0.0.1:8443 -tls1_2 -brief </dev/null 2>&1 | grep -E 'Protocol version|Ciphersuite'
  echo "sertifikat:"
  openssl x509 -in nginx/tls/server.crt -noout -subject -dates -ext subjectAltName 2>/dev/null
}

cabut() {
  H "Kembalikan konfigurasi"
  if [ -f "$BAK" ]; then cp "$BAK" docker-compose.yml; fi
  rm -f nginx/tls.conf
  sudo rm -rf nginx/tls
  $D compose up -d
  sudo ufw delete allow 8443/tcp
  $D compose ps
}

case "$1" in
  pasang) pasang ;; cek) cek ;; cabut) cabut ;; siapkan) siapkan ;;
  *) echo "Pakai: bash scripts/p3_tls.sh pasang|cek|cabut" ;;
esac
