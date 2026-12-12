#!/usr/bin/env bash
# Build libgstcodecs (+ libgstcodecparsers) from gst-plugins-bad 1.28.10 into ~/.local/lib/gst-codecs-1.28.10,
# for the od-receiver wrapper. Only needed while Arch ships GStreamer < 1.28.10: 1.28.10's commit 2324e443
# ("h264decoder: Bump without reordering even if the DPB is full") stops nvh264dec holding each frame until
# the next one arrives, which Mac VideoToolbox streams trigger. Needs meson, ninja and the gstreamer headers.
set -euo pipefail
ver=1.28.10
sha=d1f977b31a955f2e4056bf76e4140aedb6514dd4ac6cf827677053b6778b37ae
dest=$HOME/.local/lib/gst-codecs-$ver
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
cd "$work"
curl -fsSLO "https://gstreamer.freedesktop.org/src/gst-plugins-bad/gst-plugins-bad-$ver.tar.xz"
echo "$sha  gst-plugins-bad-$ver.tar.xz" | sha256sum -c -
tar xf "gst-plugins-bad-$ver.tar.xz"; cd "gst-plugins-bad-$ver"
grep -q 'unless output order is decoding order' gst-libs/gst/codecs/gsth264picture.c
meson setup build -Dauto_features=disabled -Dexamples=disabled -Dtests=disabled -Dintrospection=disabled \
  -Dnls=disabled -Dgpl=disabled -Ddoc=disabled >/dev/null
IFS=. read -r _ minor micro <<< "$ver"
so=libgstcodecs-1.0.so.0.$((minor * 100 + micro)).0   # GStreamer's soname scheme: 1.28.10 -> .so.0.2810.0
ninja -C build "gst-libs/gst/codecs/$so" >/dev/null
mkdir -p "$dest"
find build/gst-libs/gst/codecs build/gst-libs/gst/codecparsers -maxdepth 1 -name 'lib*.so*' ! -type d -exec cp -P {} "$dest/" \;
ls "$dest"
