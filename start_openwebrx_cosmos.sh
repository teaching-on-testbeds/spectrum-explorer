#!/bin/bash
# Install OpenWebRX+ on a COSMOS bed sdr2-* node (Ubuntu 24.04, USRP-2974).
# Usage, as root: bash start_openwebrx_cosmos.sh SETTINGS_JSON
# Receive only. The web UI listens on 127.0.0.1:8073; reach it with an SSH tunnel.
set -euo pipefail
SETTINGS=$(readlink -f "$1")
export DEBIAN_FRONTEND=noninteractive
APT="apt-get -y -o DPkg::Lock::Timeout=300 -o Acquire::Retries=5"
OWN_UHD=$(command -v uhd_config_info >/dev/null && uhd_config_info --version | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || true)
OWN_IMAGES=$(command -v uhd_config_info >/dev/null && uhd_config_info --images-dir 2>/dev/null | sed 's/.*: *//' | tail -1 || true)
echo "UHD on the disk image: ${OWN_UHD:-none} (images: ${OWN_IMAGES:-none})"

rm -rf /var/lib/apt/lists/*
$APT update || true   # the testbed's own package server can have certificate errors; a real problem shows up in the next step
$APT install wget gnupg2 ca-certificates
wget -qO- https://luarvique.github.io/ppa/openwebrx-plus.gpg | gpg --yes --dearmor -o /usr/share/keyrings/openwebrx-plus.gpg
echo "deb [signed-by=/usr/share/keyrings/openwebrx-plus.gpg] https://luarvique.github.io/ppa/noble ./" > /etc/apt/sources.list.d/openwebrx-plus.list
$APT update || true
$APT install openwebrx soapysdr-module-uhd soapysdr-tools

# Build the radio plugin against the UHD that is already on the disk image, with one fix.
MODULE=/usr/lib/x86_64-linux-gnu/SoapySDR/modules0.8/libuhdSupport.so
$APT install git cmake g++ make libsoapysdr-dev libboost-dev
rm -rf /tmp/SoapyUHD
git clone --depth 1 https://github.com/pothosware/SoapyUHD.git /tmp/SoapyUHD
# The X310 has no automatic gain, and UHD raises an error even when OpenWebRX+ asks to turn it off. Ignore that.
sed -i 's|if (dir == SOAPY_SDR_RX) return _dev->set_rx_agc(automatic, channel);|if (dir == SOAPY_SDR_RX) { try { _dev->set_rx_agc(automatic, channel); } catch (const std::exception \&) { if (automatic) throw; } return; }|' /tmp/SoapyUHD/SoapyUHDDevice.cpp
grep -q 'if (automatic) throw' /tmp/SoapyUHD/SoapyUHDDevice.cpp
cmake -S /tmp/SoapyUHD -B /tmp/SoapyUHD/build -DCMAKE_BUILD_TYPE=Release -DBUILD_SOAPY_SUPPORT=OFF > /dev/null
make -C /tmp/SoapyUHD/build -j"$(nproc)" uhdSupport
install -m 644 "$(find /tmp/SoapyUHD/build -name libuhdSupport.so | head -1)" "$MODULE"
IMAGES=$OWN_IMAGES

# Ubuntu's liquid-dsp library crashes on processors without AVX-512, so FM station names would not show. Build it for this one.
if ! grep -q avx512f /proc/cpuinfo; then
  rm -rf /tmp/liquid
  git clone --depth 1 -b v1.7.0 https://github.com/jgaeddert/liquid-dsp.git /tmp/liquid
  cmake -S /tmp/liquid -B /tmp/liquid/build -DCMAKE_BUILD_TYPE=Release -DBUILD_EXAMPLES=OFF -DBUILD_AUTOTESTS=OFF -DBUILD_BENCHMARKS=OFF > /dev/null
  make -C /tmp/liquid/build -j"$(nproc)" > /dev/null
  mkdir -p /usr/local/lib/liquid-native
  cp -a /tmp/liquid/build/libliquid.so* /usr/local/lib/liquid-native/
fi
ldd "$MODULE" | grep libuhd

systemctl stop openwebrx
install -o openwebrx -g openwebrx -m 644 "$SETTINGS" /var/lib/openwebrx/settings.json
mkdir -p /etc/openwebrx/openwebrx.conf.d /etc/systemd/system/openwebrx.service.d
printf '[web]\nport = 8073\nipv6 = false\nbind_address = 127.0.0.1\n' > /etc/openwebrx/openwebrx.conf.d/90-testbed.conf
# Root, because the radio's PCIe device files are normally only open to root.
cat > /etc/systemd/system/openwebrx.service.d/uhd.conf <<UNIT
[Service]
User=root
Group=root
Environment=UHD_IMAGES_DIR=$IMAGES
Environment=LD_LIBRARY_PATH=/usr/local/lib/liquid-native
Restart=always
TimeoutStopSec=10
UNIT
sysctl -qw net.core.rmem_max=25000000 net.core.wmem_max=25000000 || true   # only needed for the N310
systemctl daemon-reload
systemctl enable openwebrx
systemctl restart openwebrx
echo SETUP-DONE
