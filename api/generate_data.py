#!/usr/bin/env python3
"""Generator data dummy Mini SIAKAD.

Membuat basis data SQLite berisi mahasiswa, kelas, dan tabel KRS.
SEMUA DATA FIKTIF - tidak ada data pribadi sungguhan.

Pemakaian:  python3 generate_data.py [path_db] [jumlah_mahasiswa]
"""
import os
import random
import sqlite3
import sys

DB = sys.argv[1] if len(sys.argv) > 1 else os.environ.get("SIAKAD_DB", "../data/siakad.db")
JUMLAH_MHS = int(sys.argv[2]) if len(sys.argv) > 2 else 500
random.seed(2026)

NAMA_DEPAN = ["Adi", "Ayu", "Bayu", "Citra", "Dewi", "Dimas", "Eka", "Fajar", "Fitri", "Galih",
              "Hana", "Indra", "Intan", "Joko", "Kiki", "Lestari", "Maya", "Nanda", "Nur", "Putri",
              "Rani", "Reza", "Rizky", "Sari", "Tegar", "Tia", "Wahyu", "Wulan", "Yoga", "Yuni"]
NAMA_BELAKANG = ["Pratama", "Saputra", "Lestari", "Hidayat", "Nugraha", "Permana", "Kurniawan",
                 "Rahmawati", "Setiawan", "Maulana", "Ramdani", "Firmansyah", "Suryana", "Gunawan"]
PRODI = ["Informatika", "Sistem Informasi", "Teknik Industri", "Manajemen", "Akuntansi"]
MATKUL = [("IF201", "Sistem Operasi", 3), ("IF202", "Basis Data", 3), ("IF203", "Struktur Data", 3),
          ("IF204", "Jaringan Komputer", 3), ("IF205", "Pemrograman Web", 3), ("IF206", "Statistika", 2),
          ("IF207", "Rekayasa Perangkat Lunak", 3), ("IF208", "Interaksi Manusia dan Komputer", 2),
          ("IF209", "Matematika Diskrit", 3), ("IF210", "Pemrograman Berorientasi Objek", 3),
          ("IF211", "Kecerdasan Buatan", 3), ("IF212", "Keamanan Informasi", 2),
          ("IF213", "Grafika Komputer", 2), ("IF214", "Kewirausahaan", 2), ("IF215", "Bahasa Inggris", 2),
          ("IF216", "Pendidikan Pancasila", 2), ("IF217", "Metodologi Penelitian", 2),
          ("IF218", "Organisasi dan Arsitektur Komputer", 3), ("IF219", "Aljabar Linear", 3),
          ("IF220", "Analisis Algoritma", 3)]
HARI = ["Senin", "Selasa", "Rabu", "Kamis", "Jumat"]
JAM = ["07:30", "09:30", "13:00", "15:00"]
RUANG = ["A101", "A102", "A201", "B101", "B202", "Lab-1", "Lab-2"]
DOSEN = ["Dr. Ahmad S.", "Budi H., M.T.", "Clara W., M.Kom.", "Dedi K., M.T.", "Eni R., M.Kom.",
         "Feri A., M.Cs.", "Gita P., M.T.", "Hendra L., M.Kom."]

os.makedirs(os.path.dirname(os.path.abspath(DB)), exist_ok=True)
if os.path.exists(DB):
    os.remove(DB)
con = sqlite3.connect(DB)
cur = con.cursor()
cur.executescript("""
CREATE TABLE mahasiswa (nim TEXT PRIMARY KEY, nama TEXT, prodi TEXT, angkatan INTEGER, ipk REAL);
CREATE TABLE kelas (kode_kelas TEXT PRIMARY KEY, kode_mk TEXT, nama_mk TEXT, sks INTEGER,
                    dosen TEXT, hari TEXT, jam TEXT, ruang TEXT, kuota INTEGER);
CREATE TABLE krs (id INTEGER PRIMARY KEY AUTOINCREMENT, nim TEXT, kode_kelas TEXT,
                  waktu TEXT DEFAULT CURRENT_TIMESTAMP, UNIQUE(nim, kode_kelas));
""")

mhs = []
urut = {2023: 0, 2024: 0, 2025: 0}
for i in range(JUMLAH_MHS):
    angkatan = [2023, 2024, 2025][i % 3]
    urut[angkatan] += 1
    nim = f"{angkatan % 100}{10000 + urut[angkatan]:05d}"   # contoh: 2410001
    nama = f"{random.choice(NAMA_DEPAN)} {random.choice(NAMA_BELAKANG)}"
    mhs.append((nim, nama, random.choice(PRODI), angkatan, round(random.uniform(2.5, 4.0), 2)))
cur.executemany("INSERT INTO mahasiswa VALUES (?,?,?,?,?)", mhs)

kelas = []
for kode, nama, sks in MATKUL:
    for huruf in "AB":
        kelas.append((f"{kode}-{huruf}", kode, nama, sks, random.choice(DOSEN), random.choice(HARI),
                      random.choice(JAM), random.choice(RUANG), random.choice([30, 35, 40])))
cur.executemany("INSERT INTO kelas VALUES (?,?,?,?,?,?,?,?,?)", kelas)

# Sebagian kelas dibuat hampir penuh agar simulasi "rebutan kursi" terasa.
krs = set()
for kk in kelas:
    isi = random.randint(0, kk[8] - 2)
    for nim, *_ in random.sample(mhs, isi):
        krs.add((nim, kk[0]))
cur.executemany("INSERT INTO krs (nim, kode_kelas) VALUES (?,?)", sorted(krs))
con.commit()
print(f"Basis data dibuat: {DB}")
print(f"  mahasiswa : {len(mhs)}")
print(f"  kelas     : {len(kelas)}")
print(f"  krs       : {len(krs)}")
con.close()
