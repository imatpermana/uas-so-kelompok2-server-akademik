#!/bin/sh
# Buat data dummy hanya bila basis data belum ada, jadi data di volume Btrfs tidak ditimpa
if [ ! -f "$SIAKAD_DB" ]; then
  python generate_data.py "$SIAKAD_DB" 500
fi
# BACKLOG (opsional) memperbesar antrean koneksi server tanpa mengubah api.py
if [ -n "$BACKLOG" ]; then
  exec python -c "import socketserver,runpy;socketserver.TCPServer.request_queue_size=int('$BACKLOG');runpy.run_path('api.py',run_name='__main__')"
fi
exec python api.py
