# tails-vpn

Puts the Tails libvirt VM on its own network, `tails-vpn` (`virbr-tails`, `10.66.0.0/24`), whose only way out is a ProtonVPN WireGuard tunnel (`wg-tails`). Tor inside Tails then runs over the VPN, so your ISP sees a VPN connection rather than Tor.

- The host's own traffic does not use the tunnel (`Table = off`), and the host's DNS settings are not changed.
- Everything that enters from the bridge is routed with table 66, which has the tunnel's default route above an `unreachable` default. If the tunnel is down, Tails has no network; it never falls back to the LAN.
- UFW lets the guest ask the host for DHCP and nothing else, and forwards it only into `wg-tails`. libvirt adds no rules of its own (`forward mode='open'`) and serves no DNS. DHCP hands out ProtonVPN's resolver `10.2.0.1`, which only answers inside the tunnel.

No secrets are kept here. The WireGuard private key comes from your Proton account and only ever exists in `/etc/wireguard/wg-tails.conf` (mode 600).

## Files

| File | Installs to | Setup | Status |
| --- | --- | --- | --- |
| `setup.sh` | everything below, plus UFW rules and the VM's NIC | `sudo ./setup.sh <protonvpn.conf>` (env `VM`, default `tails`) | Default |
| `tails-vpn-killswitch.service` | `/etc/systemd/system/` | enabled by `setup.sh` | Default |
| `tails-vpn.xml` | `virsh net-define` | done by `setup.sh` | Default |
| (your Proton config) | `/etc/wireguard/wg-tails.conf`, run by `wg-quick@wg-tails` | rewritten by `setup.sh`: `DNS` dropped; `Table = off` and the route/NAT hooks added | Default |

## Setup

1. `sudo pacman -S wireguard-tools`
2. In your Proton account go to Downloads, then WireGuard configuration. Choose platform Linux, pick a server and download the `.conf` file.
3. `sudo ./setup.sh ~/Downloads/<file>.conf`, then delete the downloaded file.
4. Shut Tails down fully and start it again. It boots on `tails-vpn`. In virt-manager the NIC now shows "Virtual network 'tails-vpn'".

To switch servers, run `setup.sh` again with another config.

## Check

- `sudo wg show wg-tails` shows a recent "latest handshake" once Tails is online.
- `ip route show table 66` lists `default dev wg-tails` and `unreachable default ... metric 4000`.
- In Tails, the Tor connection succeeds. On the host, `sudo tcpdump -ni eth0 net 10.66.0.0/24` prints nothing, and `sudo tcpdump -ni eth0 udp port 51820` shows only encrypted tunnel packets.
- Kill switch: `sudo systemctl stop wg-quick@wg-tails` should leave Tails with no network at all. `sudo systemctl start wg-quick@wg-tails` brings it back.

## Remote screen over Tailscale

The VM has a second display, VNC on `127.0.0.1:5910` with an 8-character password, next to virt-manager's SPICE. `tailscale serve` publishes it to the tailnet only; nothing is opened on the LAN or in UFW.

```sh
PW=$(python3 -c "import secrets,string as s;print(''.join(secrets.choice(s.ascii_letters+s.digits) for _ in range(8)))")
virt-xml -c qemu:///system tails --add-device --graphics vnc,port=5910,listen=127.0.0.1,password="$PW"; echo "$PW"
tailscale serve --bg --tcp 5900 tcp://127.0.0.1:5910
```

Power the VM off and on again, then connect a VNC viewer to `vnc://<HOST>.<TAILNET>.ts.net` (port 5900). On macOS, use Finder: Go, then Connect to Server, or the Screen Sharing app. Read the password back with `virsh -c qemu:///system dumpxml --security-info tails | grep vnc`. To stop publishing it: `tailscale serve --tcp=5900 off`.

## Undo

```sh
sudo systemctl disable --now wg-quick@wg-tails tails-vpn-killswitch
sudo rm /etc/wireguard/wg-tails.conf /etc/systemd/system/tails-vpn-killswitch.service
sudo ip rule del priority 100; sudo ip -6 rule del priority 100
sudo ufw status numbered   # delete the three 'tails-vpn:' rules with sudo ufw delete <n>
virt-xml -c qemu:///system tails --edit --network network=default
virsh -c qemu:///system net-destroy tails-vpn; virsh -c qemu:///system net-undefine tails-vpn
```
