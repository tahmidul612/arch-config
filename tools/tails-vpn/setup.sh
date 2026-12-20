#!/usr/bin/env bash
# Put a libvirt VM (default: tails) on its own network whose only way out is a
# ProtonVPN WireGuard tunnel. The host's own traffic does not use the tunnel, and
# the guest can reach neither the LAN nor the host's services.
#
#   sudo ./setup.sh /path/to/protonvpn-wireguard.conf
#
# Env: VM (default tails). Safe to run again, e.g. with a config for another server.
set -euo pipefail

VM=${VM:-tails}
NET=tails-vpn
BRIDGE=virbr-tails
WG=wg-tails
SUBNET=10.66.0.0/24
HERE=$(cd "$(dirname "$0")" && pwd)
VIRSH=(virsh -c qemu:///system)

die() { echo "error: $*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || die "run with sudo"
[[ $# -eq 1 && -f $1 ]] || die "usage: sudo $0 <protonvpn-wireguard.conf>"
command -v wg-quick >/dev/null || die "wireguard-tools is missing: sudo pacman -S wireguard-tools"
for key in '^\[Interface\]' '^PrivateKey' '^Endpoint'; do
  grep -q "$key" "$1" || die "$1 does not look like a WireGuard config (no ${key#^} line)"
done

# 1. Kill switch first, so the network never exists without it.
install -Dm644 "$HERE/tails-vpn-killswitch.service" /etc/systemd/system/tails-vpn-killswitch.service
systemctl daemon-reload
systemctl enable tails-vpn-killswitch.service
systemctl restart tails-vpn-killswitch.service

# 2. The tunnel. Table = off keeps wg-quick from routing the host through it; DNS lines
#    are dropped so the host's resolver is left alone. The hooks give the guest network
#    its route and NAT only while the tunnel is up.
HOOKS=$(cat <<EOF
Table = off
PostUp = ip route replace default dev %i table 66
PostUp = iptables -t nat -A POSTROUTING -s $SUBNET -o %i -j MASQUERADE
PostUp = iptables -t mangle -A FORWARD -o %i -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --clamp-mss-to-pmtu
PreDown = iptables -t nat -D POSTROUTING -s $SUBNET -o %i -j MASQUERADE
PreDown = iptables -t mangle -D FORWARD -o %i -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --clamp-mss-to-pmtu
EOF
)
install -dm700 /etc/wireguard
umask 077
HOOKS=$HOOKS awk '
  /^[[:space:]]*(DNS|Table|PreUp|PostUp|PreDown|PostDown)[[:space:]]*=/ { next }
  { print }
  /^\[Interface\]/ { print ENVIRON["HOOKS"] }
' "$1" > "/etc/wireguard/$WG.conf"
umask 022
systemctl enable "wg-quick@$WG.service"
systemctl restart "wg-quick@$WG.service"

# 3. Firewall (UFW). The guest may ask the host for DHCP and nothing else, and may be
#    forwarded only into the tunnel. Inserted at the top so existing "allow <port>"
#    rules (which match every interface) cannot let the guest reach host services.
grep -q '^Status: active' <<<"$(ufw status)" || echo "warning: ufw is not active; the routing kill switch still applies" >&2
if grep -q '^\[' <<<"$(ufw status numbered)"; then
  ufw insert 1 deny in on "$BRIDGE" comment 'tails-vpn: guest cannot reach the host'
  ufw insert 1 allow in on "$BRIDGE" to any port 67 proto udp comment 'tails-vpn: DHCP'
else
  ufw allow in on "$BRIDGE" to any port 67 proto udp comment 'tails-vpn: DHCP'
  ufw deny in on "$BRIDGE" comment 'tails-vpn: guest cannot reach the host'
fi
ufw route allow in on "$BRIDGE" out on "$WG" comment 'tails-vpn: out through ProtonVPN only'

# 4. The libvirt network.
if ! "${VIRSH[@]}" net-info "$NET" >/dev/null 2>&1; then
  "${VIRSH[@]}" net-define "$HERE/tails-vpn.xml"
fi
"${VIRSH[@]}" net-autostart "$NET"
grep -q '^Active:.*yes' <<<"$("${VIRSH[@]}" net-info "$NET")" || "${VIRSH[@]}" net-start "$NET"

# 5. Move the VM's network card onto it (takes effect at the VM's next boot).
if grep -q "<source network='$NET'" <<<"$("${VIRSH[@]}" dumpxml --inactive "$VM")"; then
  echo "$VM already uses $NET"
else
  virt-xml -c qemu:///system "$VM" --edit --network network="$NET"
fi

cat <<EOF

Done. Check:
  sudo wg show $WG                      # a recent "latest handshake"
  ip rule | grep 'iif $BRIDGE'          # 100: ... lookup 66
  ip route show table 66                # default dev $WG + unreachable default
Then shut $VM down fully and start it again; it now boots on $NET.
EOF
