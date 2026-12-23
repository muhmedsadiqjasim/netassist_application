#!/bin/sh
# ==============================================================================
# COIE_AM_NETWORK_benchmark — Persistent Setup Script: BR1-PC1 (Node ID: 5)
# ==============================================================================
# OS / Image: TinyCore Linux (linux-tinycore-6.4) | QEMU + VNC
# Connection: e0 (eth0) -> BR1-R1 e0/1 (Branch 1 Staff LAN)
# IPv4 / GW:  10.110.1.1/24        -> 10.110.1.254
# IPv6 / GW:  2001:db8:110:1::1/64 -> 2001:db8:110:1::254
#
# Usage (inside BR1-PC1 VNC terminal):
#   sudo sh BR1-PC1.sh
#
# Persistence:
#   Writes /opt/bootlocal.sh, applies it immediately, and runs TinyCore's
#   `filetool.sh -b` to persist /opt to the virtual hard disk (mydata.tgz).
#   Shut down cleanly with: sudo sync && sudo poweroff
# ==============================================================================

set -e

cat <<'EOF' | sudo tee /opt/bootlocal.sh >/dev/null
#!/bin/sh
# Persistent startup configuration for BR1-PC1 (Node ID: 5)
hostname BR1-PC1

# Stop background DHCP client so it does not overwrite static IPv4 settings
pkill udhcpc 2>/dev/null || true
sleep 1
pkill udhcpc 2>/dev/null || true

# Static IPv4
ifconfig eth0 10.110.1.1 netmask 255.255.255.0 up
route del default 2>/dev/null || true
route add default gw 10.110.1.254

# Static IPv6
modprobe ipv6 2>/dev/null || true
ip -6 addr replace 2001:db8:110:1::1/64 dev eth0 2>/dev/null || ip -6 addr add 2001:db8:110:1::1/64 dev eth0 2>/dev/null || true
ip -6 route replace default via 2001:db8:110:1::254 2>/dev/null || ip -6 route add default via 2001:db8:110:1::254 2>/dev/null || true

# DNS & NTP (DMZ Ubuntu-Server via IPsec Tunnel10 + public fallback)
cat <<'DNS' > /etc/resolv.conf
nameserver 192.168.50.10
nameserver 8.8.8.8
DNS
command -v ntpclient >/dev/null 2>&1 && (ntpclient -s -h 192.168.50.10 >/dev/null 2>&1 &)
EOF

sudo chmod +x /opt/bootlocal.sh
sudo sh /opt/bootlocal.sh

# Ensure /opt is included in TinyCore backup list and commit backup to QCOW2 disk
grep -qx 'opt' /opt/.filetool.lst 2>/dev/null || echo 'opt' | sudo tee -a /opt/.filetool.lst >/dev/null
filetool.sh -b

echo ""
echo "=== BR1-PC1 Configured & Saved (filetool.sh -b) ==="
ifconfig eth0
ip -6 addr show dev eth0 2>/dev/null || true
ping -c 2 10.110.1.254 || true
ping -c 2 192.168.50.10 || true
echo "Power off cleanly (sudo sync && sudo poweroff), then take a VMware Snapshot or Right-click -> Commit in PNETLab GUI."
