#!/usr/bin/env bash
# Add one more Deskflow client (e.g. a Mac) to an existing setup without touching the host's identity.
# Run on the host: makes ./<name>/deskflow.pem and ./<name>/trusted-servers (pinning the host's certificate)
# and appends the new client's fingerprint to the host's trusted-clients. Copy ./<name>/* to the client's
# Deskflow tls/ folder (macOS: ~/Library/Deskflow/tls/), then delete the local copy of the key.
set -euo pipefail
name=${1:?usage: add-client-cert.sh <client-name>}
tls=${DESKFLOW_TLS:-${XDG_CONFIG_HOME:-$HOME/.config}/Deskflow/tls}
[ -s "$tls/deskflow.pem" ] || { echo "no host certificate at $tls/deskflow.pem (run make-certs.sh first)" >&2; exit 1; }
umask 077
cnf=$(mktemp); trap 'rm -f "$cnf"' EXIT
printf '[req]\ndistinguished_name=dn\nprompt=no\n[dn]\nCN=Deskflow\n' > "$cnf"   # CachyOS has no /etc/ssl/openssl.cnf
mkdir -p "$name"
openssl req -config "$cnf" -x509 -newkey rsa:2048 -noenc -keyout "$name/key" -out "$name/crt" -days 3650 2>/dev/null
cat "$name/key" "$name/crt" > "$name/deskflow.pem"; rm -f "$name/key" "$name/crt"
fp() { openssl x509 -in "$1" -outform DER | sha256sum | cut -d' ' -f1; }
echo "v2:sha256:$(fp "$tls/deskflow.pem")" > "$name/trusted-servers"
line="v2:sha256:$(fp "$name/deskflow.pem")"
grep -qxF "$line" "$tls/trusted-clients" 2>/dev/null || echo "$line" >> "$tls/trusted-clients"
echo "made $name/deskflow.pem and $name/trusted-servers; $tls/trusted-clients now has $(wc -l < "$tls/trusted-clients") client(s)"
