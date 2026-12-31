#!/usr/bin/env bash
# Apply the SK-D840N PON build fragment to an existing OpenWrt .config.
#
# Order matters: apply -> make defconfig (recalculates deps, may re-enable
# packages pulled in by feeds/selects) -> apply again, so the explicit
# "is not set" entries (SK-D840N has no WiFi hardware) really end up in .config.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
FRAG="$ROOT/configs/skd840n-pon.config"
CFG="$ROOT/.config"
[ -f "$CFG" ] || { echo "no .config; run make defconfig first" >&2; exit 1; }

apply_frag() {
python3 - "$CFG" "$FRAG" <<"PY"
import sys, pathlib, re
cfg, frag = map(pathlib.Path, sys.argv[1:3])
lines = cfg.read_text().splitlines()
wanted = {}
for ln in frag.read_text().splitlines():
    ln = ln.strip()
    if not ln or ln.startswith("#") and " is not set" not in ln:
        continue
    if ln.startswith("# CONFIG_") and ln.endswith(" is not set"):
        name = ln[len("# "):-len(" is not set")]
        wanted[name] = False
    elif ln.startswith("CONFIG_") and "=" in ln:
        name, val = ln.split("=", 1)
        wanted[name] = val
out = []
seen = set()
for ln in lines:
    m = re.match(r"^(?:#\s+)?(CONFIG_[A-Za-z0-9_]+)(?:=| is not set)", ln)
    if m and m.group(1) in wanted:
        name, val = m.group(1), wanted[m.group(1)]
        seen.add(name)
        out.append(f"# {name} is not set" if val is False else f"{name}={val}")
    else:
        out.append(ln)
for name, val in wanted.items():
    if name not in seen:
        out.append(f"# {name} is not set" if val is False else f"{name}={val}")
cfg.write_text("\n".join(out) + "\n")
print(f"applied {len(wanted)} config symbols")
PY
}

apply_frag
make -C "$ROOT" defconfig
apply_frag

echo "--- final wifi/pon config check ---"
grep -E "CONFIG_PACKAGE_kmod-(mac80211|cfg80211)|CONFIG_PACKAGE_(iw|wireless-regdb|wpad-basic-mbedtls)|CONFIG_PACKAGE_(zte-pon-tools|kmod-zte-npu-pon)" "$CFG" || true
if grep -qE "^CONFIG_PACKAGE_(kmod-mac80211|kmod-cfg80211|iw|wireless-regdb)=y" "$CFG"; then
  echo "WARNING: wifi packages still enabled after fragment re-apply" >&2
fi
