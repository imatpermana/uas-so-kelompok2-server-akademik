#!/bin/bash
# TBP-2 R2: snapshot Btrfs terjadwal setiap jam (RPO paling lama 1 jam), simpan 24 terakhir.
# Pakai dari folder proyek-uas:  bash scripts/p2_snapshot_timer.sh pasang | status | cabut
case "$1" in
  pasang)
    sudo tee /usr/local/sbin/snap-siakad.sh >/dev/null <<'SH'
#!/bin/sh
V=/srv/data-siakad
btrfs subvolume snapshot -r "$V/data" "$V/snap/data-$(date +%Y%m%d-%H%M%S)"
ls -d "$V"/snap/data-2* 2>/dev/null | head -n -24 | xargs -r -n1 btrfs subvolume delete
SH
    sudo chmod 755 /usr/local/sbin/snap-siakad.sh
    sudo tee /etc/systemd/system/snap-siakad.service >/dev/null <<'SH'
[Unit]
Description=Snapshot Btrfs data SIAKAD
RequiresMountsFor=/srv/data-siakad
[Service]
Type=oneshot
ExecStart=/usr/local/sbin/snap-siakad.sh
SH
    sudo tee /etc/systemd/system/snap-siakad.timer >/dev/null <<'SH'
[Unit]
Description=Snapshot data SIAKAD tiap jam
[Timer]
OnCalendar=hourly
Persistent=true
[Install]
WantedBy=timers.target
SH
    sudo systemctl daemon-reload
    sudo systemctl enable --now snap-siakad.timer
    sudo systemctl start snap-siakad.service
    hostname; date
    systemctl list-timers snap-siakad.timer --no-pager
    sudo btrfs subvolume list /srv/data-siakad
    ;;
  status)
    hostname; date
    systemctl list-timers snap-siakad.timer --no-pager
    sudo btrfs subvolume list /srv/data-siakad
    ;;
  cabut)
    sudo systemctl disable --now snap-siakad.timer
    sudo rm -f /etc/systemd/system/snap-siakad.service /etc/systemd/system/snap-siakad.timer /usr/local/sbin/snap-siakad.sh
    sudo systemctl daemon-reload
    ;;
  *) echo "Pakai: bash scripts/p2_snapshot_timer.sh pasang|status|cabut" ;;
esac
