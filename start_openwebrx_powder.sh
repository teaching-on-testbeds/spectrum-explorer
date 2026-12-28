#!/bin/bash
# Install OpenWebRX+ on a POWDER fixed-endpoint nuc1 (Ubuntu 22.04, B210 on RX2).
# Usage: sudo bash start_openwebrx_powder.sh SETTINGS_JSON
# Receive only. The web UI listens on 127.0.0.1:8073; reach it with an SSH tunnel.
set -euo pipefail
SETTINGS=$(readlink -f "$1")
export DEBIAN_FRONTEND=noninteractive
APT="apt-get -y -o DPkg::Lock::Timeout=300 -o Acquire::Retries=5"

$APT update
$APT install wget gnupg2 ca-certificates uhd-host
wget -qO- https://luarvique.github.io/ppa/openwebrx-plus.gpg | gpg --yes --dearmor -o /usr/share/keyrings/openwebrx-plus.gpg
echo "deb [signed-by=/usr/share/keyrings/openwebrx-plus.gpg] https://luarvique.github.io/ppa/ubuntu ./" > /etc/apt/sources.list.d/openwebrx-plus.list
wget -qO- https://repo.openwebrx.de/debian/key.gpg.txt | gpg --yes --dearmor -o /usr/share/keyrings/openwebrx.gpg
echo "deb [signed-by=/usr/share/keyrings/openwebrx.gpg] https://repo.openwebrx.de/ubuntu/ jammy main" > /etc/apt/sources.list.d/openwebrx.list
# UHD images come from a separate server, so fetch them alongside the packages.
IMAGES=/usr/share/uhd/images
DOWNLOADER=/usr/lib/uhd/utils/uhd_images_downloader.py
python3 "$DOWNLOADER" --types b2xx -i "$IMAGES" & IMG=$!
$APT update
$APT install openwebrx soapysdr-module-uhd soapysdr-tools python3-uhd python3-numpy python3-scipy
wait $IMG

# The B210 enumerated before UHD's udev rule existed; reapply it so the
# unprivileged openwebrx user can open the radio.
udevadm control --reload-rules
udevadm trigger --action=add --subsystem-match=usb
udevadm settle

systemctl stop openwebrx
install -o openwebrx -g openwebrx -m 644 "$SETTINGS" /var/lib/openwebrx/settings.json
mkdir -p /etc/openwebrx/openwebrx.conf.d
printf '[web]\nport = 8073\nipv6 = false\nbind_address = 127.0.0.1\n' > /etc/openwebrx/openwebrx.conf.d/90-powder.conf
mkdir -p /etc/systemd/system/openwebrx.service.d
# Reset the B210 on every start: after a USB transfer error it stays unusable until reset.
cat > /etc/systemd/system/openwebrx.service.d/uhd.conf <<UNIT
[Service]
Environment=UHD_IMAGES_DIR=$IMAGES
ExecStartPre=-+/usr/lib/uhd/utils/b2xx_fx3_utils --reset-device
ExecStartPre=/bin/sleep 3
Restart=always
TimeoutStopSec=10
UNIT
# OpenWebRX+ does not recover from a B210 USB error by itself, so restart it when one is logged.
cat > /usr/local/sbin/openwebrx-usb-watch <<'WATCH'
#!/bin/bash
grep -q -m1 LIBUSB_TRANSFER_ < <(journalctl -f -n0 -o cat -u openwebrx) && systemctl restart openwebrx
WATCH
chmod 755 /usr/local/sbin/openwebrx-usb-watch
cat > /etc/systemd/system/openwebrx-usb-watch.service <<'UNIT'
[Unit]
Description=Restart OpenWebRX after a B210 USB error
After=openwebrx.service
[Service]
ExecStart=/usr/local/sbin/openwebrx-usb-watch
Restart=always
RestartSec=5
[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable openwebrx-usb-watch
systemctl restart openwebrx-usb-watch
systemctl daemon-reload
systemctl enable openwebrx
systemctl restart openwebrx
echo SETUP-DONE
