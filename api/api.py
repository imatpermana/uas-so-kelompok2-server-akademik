#!/usr/bin/env python3
"""API Mini SIAKAD - server akademik sederhana untuk praktikum Sistem Operasi.

Sengaja hanya memakai pustaka standar Python agar mudah dipasang.
Server memakai ThreadingHTTPServer: setiap permintaan dilayani satu thread,
sehingga proses dan thread-nya dapat diamati dengan ps/htop (Pertemuan 3).

Endpoint:
  GET  /api/status                 informasi server (PID, jumlah thread)
  GET  /api/mahasiswa?nim=2410001  data satu mahasiswa
  GET  /api/kelas                  daftar kelas beserta sisa kuota
  GET  /api/jadwal?hari=Senin      jadwal kuliah per hari
  POST /api/krs                    isi KRS, body JSON {"nim": "...", "kode_kelas": "..."}
"""
import json
import os
import socket
import sqlite3
import threading
import time
from datetime import datetime
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

DB = os.environ.get("SIAKAD_DB", "/opt/mini-siakad/data/siakad.db")
HOST = os.environ.get("SIAKAD_HOST", "127.0.0.1")
PORT = int(os.environ.get("SIAKAD_PORT", "5000"))
DELAY_MS = int(os.environ.get("SIAKAD_DELAY_MS", "20"))  # simulasi waktu proses per permintaan
KRS_LOCK = threading.Lock()                               # melindungi pengecekan kuota KRS


def db():
    con = sqlite3.connect(DB, timeout=10)
    con.row_factory = sqlite3.Row
    return con


class Handler(BaseHTTPRequestHandler):
    server_version = "MiniSIAKAD/1.0"

    def kirim(self, kode, data):
        body = json.dumps(data, ensure_ascii=False, indent=2).encode("utf-8")
        self.send_response(kode)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, fmt, *args):  # log ringkas, terbaca lewat journalctl
        print(f"{self.address_string()} {fmt % args}", flush=True)

    def do_GET(self):
        url = urlparse(self.path)
        q = parse_qs(url.query)
        time.sleep(DELAY_MS / 1000)
        if url.path == "/api/status":
            return self.kirim(200, {
                "layanan": "Mini SIAKAD",
                "host": socket.gethostname(),
                "pid": os.getpid(),
                "thread_aktif": threading.active_count(),
                "thread_ini": threading.current_thread().name,
                "waktu": datetime.now().isoformat(timespec="seconds"),
            })
        con = db()
        try:
            if url.path == "/api/mahasiswa":
                nim = q.get("nim", [""])[0]
                row = con.execute("SELECT * FROM mahasiswa WHERE nim=?", (nim,)).fetchone()
                if row:
                    return self.kirim(200, dict(row))
                return self.kirim(404, {"galat": "NIM tidak ditemukan"})
            if url.path in ("/api/kelas", "/api/jadwal"):
                sql = ("SELECT k.*, (SELECT COUNT(*) FROM krs WHERE krs.kode_kelas = k.kode_kelas) AS terisi "
                       "FROM kelas k")
                args = ()
                if url.path == "/api/jadwal":
                    sql += " WHERE hari = ?"
                    args = (q.get("hari", ["Senin"])[0],)
                sql += " ORDER BY hari, jam, kode_kelas"
                rows = []
                for r in con.execute(sql, args):
                    d = dict(r)
                    d["sisa_kuota"] = d["kuota"] - d["terisi"]
                    rows.append(d)
                return self.kirim(200, rows)
        finally:
            con.close()
        self.kirim(404, {"galat": "Endpoint tidak dikenal"})

    def do_POST(self):
        if urlparse(self.path).path != "/api/krs":
            return self.kirim(404, {"galat": "Endpoint tidak dikenal"})
        try:
            panjang = int(self.headers.get("Content-Length", 0))
            data = json.loads(self.rfile.read(panjang) or b"{}")
            nim, kode = data["nim"], data["kode_kelas"]
        except (ValueError, KeyError):
            return self.kirim(400, {"galat": "Body harus JSON berisi nim dan kode_kelas"})
        with KRS_LOCK:  # critical section: cek kuota lalu simpan (lihat Pertemuan 6)
            con = db()
            try:
                kls = con.execute("SELECT kuota FROM kelas WHERE kode_kelas=?", (kode,)).fetchone()
                if not kls:
                    return self.kirim(404, {"galat": "Kelas tidak ditemukan"})
                if not con.execute("SELECT 1 FROM mahasiswa WHERE nim=?", (nim,)).fetchone():
                    return self.kirim(404, {"galat": "NIM tidak ditemukan"})
                terisi = con.execute("SELECT COUNT(*) FROM krs WHERE kode_kelas=?", (kode,)).fetchone()[0]
                if terisi >= kls["kuota"]:
                    return self.kirim(409, {"galat": "Kuota kelas penuh", "terisi": terisi})
                try:
                    con.execute("INSERT INTO krs (nim, kode_kelas) VALUES (?,?)", (nim, kode))
                    con.commit()
                except sqlite3.IntegrityError:
                    return self.kirim(409, {"galat": "Mahasiswa sudah terdaftar di kelas ini"})
            finally:
                con.close()
        self.kirim(201, {"pesan": "KRS berhasil", "nim": nim, "kode_kelas": kode})


if __name__ == "__main__":
    srv = ThreadingHTTPServer((HOST, PORT), Handler)
    print(f"Mini SIAKAD API berjalan di http://{HOST}:{PORT} (PID {os.getpid()}), DB={DB}", flush=True)
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass
