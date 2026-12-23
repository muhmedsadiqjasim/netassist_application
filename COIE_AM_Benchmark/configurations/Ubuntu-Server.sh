#!/usr/bin/env bash
# ==============================================================================
# COIE_AM_NETWORK_benchmark — Persistent Setup Script: Ubuntu-Server (Node ID: 7)
# ==============================================================================
# Role:       DMZ Infrastructure Server (NTP, Syslog, DNS, HTTP/HTTPS, opt. DHCP)
# PNETLab:    Node ID 7 | QEMU + VNC | NIC e0 -> HQ-R1 e0/2 (Zone: DMZ)
# IPv4 / GW:  192.168.50.10/24  -> 192.168.50.1
# IPv6 / GW:  2001:db8:50::10/64 -> 2001:db8:50::1
#
# Usage (inside Ubuntu-Server VNC terminal):
#   sudo bash Ubuntu-Server.sh
#   # Optional: override auto-detected interface name
#   sudo NIC=eth0 bash Ubuntu-Server.sh
#
# Persistence:
#   Writes /etc/netplan/01-netcfg.yaml and enables systemd services (chrony,
#   rsyslog, dnsmasq, nginx). Shut down cleanly with:
#     sudo sync && sudo poweroff
#   Then save permanently (no SSH needed):
#     - Easiest: take a VMware Workstation Snapshot (Stop/Start keeps disk automatically), OR
#     - Wipe-proof in PNETLab GUI: Right-click Ubuntu-Server -> Commit -> Take Snapshot
# ==============================================================================

set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: Please run this script with sudo: sudo bash $0" >&2
    exit 1
fi

HOSTNAME_TARGET="Ubuntu-Server"
IPV4_CIDR="192.168.50.10/24"
IPV4_GW="192.168.50.1"
IPV6_CIDR="2001:db8:50::10/64"
IPV6_GW="2001:db8:50::1"

# Auto-detect the first Ethernet interface (typically ens3 on virtio-net-pci or eth0)
if [ -n "${NIC:-}" ]; then
    IFACE="$NIC"
else
    IFACE="$(ip -o link show | awk -F': ' '$2 ~ /^(en|eth)/ {print $2; exit}')"
fi

if [ -z "$IFACE" ]; then
    echo "ERROR: Could not detect an Ethernet interface. Set NIC=<iface> and retry." >&2
    ip -br link
    exit 1
fi

echo "=================================================================="
echo " Configuring ${HOSTNAME_TARGET} on interface: ${IFACE}"
echo "   IPv4: ${IPV4_CIDR} (GW: ${IPV4_GW})"
echo "   IPv6: ${IPV6_CIDR} (GW: ${IPV6_GW})"
echo "=================================================================="

# ------------------------------------------------------------------------------
# 1. Hostname & /etc/hosts
# ------------------------------------------------------------------------------
hostnamectl set-hostname "${HOSTNAME_TARGET}" 2>/dev/null || echo "${HOSTNAME_TARGET}" > /etc/hostname
if ! grep -q "${HOSTNAME_TARGET}" /etc/hosts; then
    printf "127.0.1.1 %s.coie.local %s\n" "${HOSTNAME_TARGET}" "${HOSTNAME_TARGET}" >> /etc/hosts
fi

# ------------------------------------------------------------------------------
# 2. Persistent Dual-Stack Netplan Configuration
# ------------------------------------------------------------------------------
mkdir -p /etc/netplan/backup
for f in /etc/netplan/*.yaml; do
    [ -e "$f" ] || continue
    [ "$f" = "/etc/netplan/01-netcfg.yaml" ] && continue
    mv -f "$f" /etc/netplan/backup/
done

cat > /etc/netplan/01-netcfg.yaml <<EOF
network:
  version: 2
  renderer: networkd
  ethernets:
    ${IFACE}:
      dhcp4: false
      dhcp6: false
      addresses:
        - ${IPV4_CIDR}
        - ${IPV6_CIDR}
      routes:
        - to: 0.0.0.0/0
          via: ${IPV4_GW}
        - to: ::/0
          via: ${IPV6_GW}
      nameservers:
        addresses: [8.8.8.8, 1.1.1.1]
EOF

chmod 600 /etc/netplan/01-netcfg.yaml
netplan apply
sleep 2

echo "[1/6] Network applied on ${IFACE}:"
ip -br addr show dev "${IFACE}"

# ------------------------------------------------------------------------------
# 3. Install Required DMZ Packages
# ------------------------------------------------------------------------------
echo "[2/6] Installing DMZ services (chrony, rsyslog, dnsmasq, nginx, openssl, curl)..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y chrony rsyslog dnsmasq nginx openssl curl dnsutils

# ------------------------------------------------------------------------------
# 4. NTP Server (chrony — UDP 123, IPv4 & IPv6, BM-05)
# ------------------------------------------------------------------------------
echo "[3/6] Configuring chrony NTP server..."
CHRONY_MARKER="# --- COIE_AM_NETWORK_benchmark DMZ NTP Server ---"
if ! grep -qF "${CHRONY_MARKER}" /etc/chrony/chrony.conf; then
    cat >> /etc/chrony/chrony.conf <<'EOF'

# --- COIE_AM_NETWORK_benchmark DMZ NTP Server ---
allow 10.0.0.0/8
allow 172.20.0.0/16
allow 192.168.50.0/24
allow 2001:db8::/32
# Serve authoritative local stratum even if lab runs offline during defense
local stratum 10
EOF
fi
systemctl enable --now chrony
systemctl restart chrony

# ------------------------------------------------------------------------------
# 5. Centralized Syslog Collector (rsyslog — UDP 514, BM-06)
# ------------------------------------------------------------------------------
echo "[4/6] Configuring rsyslog UDP/514 collector..."
mkdir -p /var/log/network
chown syslog:adm /var/log/network 2>/dev/null || chown root:adm /var/log/network
chmod 755 /var/log/network

# Avoid duplicate imudp declarations if already uncommented in /etc/rsyslog.conf
sed -i 's/^\s*module(load="imudp")/#module(load="imudp")/' /etc/rsyslog.conf
sed -i 's/^\s*input(type="imudp" port="514")/#input(type="imudp" port="514")/' /etc/rsyslog.conf

cat > /etc/rsyslog.d/10-cisco-remote.conf <<'EOF'
# COIE_AM_NETWORK_benchmark — Remote Cisco IOS Syslog Collector (UDP 514)
module(load="imudp")
input(type="imudp" port="514")

template(name="RemoteNetworkLogs" type="string" string="/var/log/network/%FROMHOST-IP%.log")
if ($fromhost-ip != "127.0.0.1" and $fromhost-ip != "::1") then {
    action(type="omfile" dynaFile="RemoteNetworkLogs")
    stop
}
EOF
systemctl enable --now rsyslog
systemctl restart rsyslog

# ------------------------------------------------------------------------------
# 6. DNS (+ Optional VLAN 10 DHCP Relay Pool) via dnsmasq (TCP/UDP 53)
# ------------------------------------------------------------------------------
echo "[5/6] Configuring dnsmasq DNS server for coie.local..."
if [ -f /etc/systemd/resolved.conf ]; then
    if grep -qE '^#?DNSStubListener=' /etc/systemd/resolved.conf; then
        sed -i 's/^#*DNSStubListener=.*/DNSStubListener=no/' /etc/systemd/resolved.conf
    else
        echo "DNSStubListener=no" >> /etc/systemd/resolved.conf
    fi
    systemctl restart systemd-resolved 2>/dev/null || true
fi

rm -f /etc/resolv.conf
cat > /etc/resolv.conf <<'EOF'
nameserver 127.0.0.1
nameserver 8.8.8.8
EOF

cat > /etc/dnsmasq.d/coie.conf <<'EOF'
# COIE_AM_NETWORK_benchmark — Authoritative DMZ DNS (coie.local) + Forwarder
listen-address=127.0.0.1,192.168.50.10,2001:db8:50::10
bind-dynamic
domain-needed
bogus-priv
no-resolv

# Upstream public resolvers
server=8.8.8.8
server=1.1.1.1

# Local enterprise domain
local=/coie.local/
domain=coie.local
expand-hosts

# Authoritative Dual-Stack Host Records
host-record=ubuntu-server.coie.local,www.coie.local,ntp.coie.local,syslog.coie.local,192.168.50.10,2001:db8:50::10
host-record=hq-r1.coie.local,10.255.255.1,2001:db8:10:ffff::1
host-record=hq-dsw1.coie.local,10.255.255.2,2001:db8:10:ffff::2
host-record=isp-r1.coie.local,10.255.255.3,2001:db8:ffff:ffff::3
host-record=br1-r1.coie.local,10.255.255.4,2001:db8:110:ffff::1
host-record=br2-r1.coie.local,10.255.255.5,2001:db8:120:ffff::1
host-record=hq-pc1.coie.local,10.10.10.1,2001:db8:10:10::1
host-record=hq-pc2.coie.local,10.10.10.2,2001:db8:10:10::2
host-record=br1-pc1.coie.local,10.110.1.1,2001:db8:110:1::1
host-record=br2-pc1.coie.local,10.120.1.1,2001:db8:120:1::1

# Optional DHCP Pool for HQ-DSW1 VLAN 10 Relay (ip helper-address 192.168.50.10)
dhcp-range=tag:vlan10,10.10.10.100,10.10.10.200,255.255.255.0,12h
dhcp-option=tag:vlan10,option:router,10.10.10.254
dhcp-option=tag:vlan10,option:dns-server,192.168.50.10,8.8.8.8
EOF

systemctl enable --now dnsmasq
systemctl restart dnsmasq

# ------------------------------------------------------------------------------
# 7. Dual-Stack HTTP & HTTPS Web Server (nginx — TCP 80 & 443, BM-09 / BM-21)
# ------------------------------------------------------------------------------
echo "[6/6] Configuring nginx HTTP (80) and HTTPS (443)..."
mkdir -p /etc/nginx/ssl
if [ ! -f /etc/nginx/ssl/coie.crt ] || [ ! -f /etc/nginx/ssl/coie.key ]; then
    openssl req -x509 -nodes -days 3650 -newkey rsa:2048 \
        -keyout /etc/nginx/ssl/coie.key \
        -out /etc/nginx/ssl/coie.crt \
        -subj "/C=IQ/O=COIE/CN=www.coie.local"
fi

cat > /var/www/html/index.html <<'EOF'
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>COIE DMZ Server</title>
</head>
<body>
  <h1>COIE_AM_NETWORK_benchmark — DMZ Ubuntu-Server</h1>
  <p>IPv4: 192.168.50.10/24 | IPv6: 2001:db8:50::10/64</p>
  <p>Active Services: HTTP (80), HTTPS (443), DNS (53), NTP (123), Syslog (514)</p>
</body>
</html>
EOF

cat > /etc/nginx/sites-available/default <<'EOF'
server {
    listen 80 default_server;
    listen [::]:80 default_server;
    listen 443 ssl default_server;
    listen [::]:443 ssl default_server;

    ssl_certificate     /etc/nginx/ssl/coie.crt;
    ssl_certificate_key /etc/nginx/ssl/coie.key;

    root /var/www/html;
    index index.html;
    server_name _;

    location / {
        try_files $uri $uri/ =404;
    }
}
EOF

nginx -t
systemctl enable --now nginx
systemctl restart nginx

# Ensure UFW does not silently block lab services
if command -v ufw >/dev/null 2>&1; then
    ufw disable >/dev/null 2>&1 || true
fi

# ------------------------------------------------------------------------------
# 8. Post-Configuration Verification Summary
# ------------------------------------------------------------------------------
echo ""
echo "=================================================================="
echo " Ubuntu-Server Verification Summary"
echo "=================================================================="
echo "--- Listening Ports (expect 53, 80, 123, 443, 514) ---"
ss -tulnp | grep -E ':(53|67|80|123|443|514)\b' || true
echo ""
echo "--- HTTP / HTTPS / DNS / NTP Checks ---"
curl -s -o /dev/null -w "HTTP  192.168.50.10:80   -> status %{http_code}\n" http://192.168.50.10 || true
curl -sk -o /dev/null -w "HTTPS 192.168.50.10:443  -> status %{http_code}\n" https://192.168.50.10 || true
curl -sgk -o /dev/null -w "HTTPS [2001:db8:50::10]  -> status %{http_code}\n" https://[2001:db8:50::10] || true
echo "DNS   www.coie.local     -> $(dig @192.168.50.10 www.coie.local +short | tr '\n' ' ')"
chronyc tracking | head -n 4 || true
echo ""
echo "DONE! Power off cleanly to save the virtual disk:"
echo "  sudo sync && sudo poweroff"
echo "Then take a VMware Snapshot (easiest) or Right-click Ubuntu-Server -> Commit in PNETLab GUI."
