# Server Layanan Akademik Kampus (Mini SIAKAD dalam container)

Proyek UAS Sistem Operasi (USA-WP2260110) Kelas A, Kelompok 2, Universitas Sebelas April, Desember 2026.
Anggota: Imat Permana (250660121088), Virgy Muhammad Fairuz (250660121083), Muhammad Rizki Maulana (250660121039).

## Isi
- `docker-compose.yml`: dua layanan (Nginx dan API Python), batas CPU dan memori, `BACKLOG=512`, `init: true`, root read-only, `cap_drop: ALL`, `no-new-privileges`.
- `api/`, `nginx/`, `web/`: Dockerfile, entrypoint, konfigurasi Nginx (HTTP 8081, HTTPS 8443), halaman statis.
- `scripts/`: `uji_beban.sh` (ApacheBench), `p3_pulih_final.sh` (uji pemulihan), `p3_tls.sh`, `p3_kontainer.sh`, `p2_*.sh` (hardening, snapshot, optimasi).
- `data-mentah/`: berkas CSV hasil uji (uji beban, pemulihan) dan log kernel yang bertepatan.

## Menjalankan
```
sudo docker compose up -d
bash scripts/uji_beban.sh coba
```
Volume Btrfs `/srv/data-siakad` harus sudah terpasang (lihat laporan Bab 3.3).

## Catatan penting
- **Kunci privat TLS (`nginx/tls/server.key`) tidak disertakan.** Buat ulang dengan `bash scripts/p3_tls.sh pasang`.
- Sertifikat HTTPS adalah tanda tangan sendiri, hanya untuk praktik.
- Semua data mahasiswa fiktif (starter kit dosen).
- Kolom CSV uji beban: `label,konkuren,ulang,status,rata_ms,p95_ab_ms,p95_total_ms,gagal,rps`. Status ABORT berarti `ab` tidak mencetak ringkasan.
- Hasil terukur pada VM 2 vCPU dan RAM 1,9 GiB yang beberapa kali tersendat (peringatan `rcu_preempt kthread starved`). Lihat Bab 5.3 laporan.
