#!/usr/bin/env bash
# uninstall-shim.sh - cabut shim dari OpenClaw dan matikan service-nya.
set -euo pipefail

SHIM_DIR="$HOME/.openclaw/shim"
UNIT="$HOME/.config/systemd/user/openclaw-refusal-shim.service"
CFG="$HOME/.openclaw/openclaw.json"
TS="$(date +%Y%m%d-%H%M%S)"

echo "== 1. matikan + cabut service"
systemctl --user disable --now openclaw-refusal-shim.service 2>/dev/null || true
rm -f "$UNIT"
systemctl --user daemon-reload
echo "   service dicabut"

echo "== 2. kembalikan config OpenClaw (primary -> model sebelumnya)"
cp -a "$CFG" "$CFG.bak-uninstall-$TS"
python3 - "$CFG" <<'PY'
import json, sys
cfg = sys.argv[1]
d = json.load(open(cfg))
ag = d.get("agents", {}).get("defaults", {})
m = ag.get("model") or {}
fbs = [x for x in (m.get("fallbacks") or []) if not str(x).startswith("nineshim/")]
primary = "9router/Combo-DeepSeek" if "9router" in d.get("models", {}).get("providers", {}) else (fbs[0] if fbs else m.get("primary"))
if primary in fbs:
    fbs.remove(primary)
ag["model"] = {"primary": primary, "fallbacks": fbs}
ag.get("models", {}).pop("nineshim/Combo-DeepSeek", None)
d.get("models", {}).get("providers", {}).pop("nineshim", None)
json.dump(d, open(cfg, "w"), indent=2)
print("   primary sekarang:", primary, "| fallbacks:", fbs)
PY

if command -v openclaw >/dev/null; then
  openclaw config validate && echo "   config valid"
  systemctl --user restart openclaw-gateway.service
  echo "   gateway direstart (tunggu ~35 detik sampai /health live)"
fi

echo "== 3. file shim"
echo "   file TIDAK dihapus (biar bisa dipasang lagi): $SHIM_DIR"
echo "   hapus manual kalau mau bersih:  rm -rf $SHIM_DIR"
echo
echo "Rollback selesai. Backup config: $CFG.bak-uninstall-$TS"
