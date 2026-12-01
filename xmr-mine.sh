#!/usr/bin/env bash
# CPU-mine XMR with XMRig on the X270. Usage: WALLET=4xxx... ./xmr-mine.sh
set -euo pipefail
: "${WALLET:?set WALLET to your XMR address}"
POOL="${POOL:-pool.supportxmr.com:443}"
CPU_PCT="${CPU_PCT:-75}"  # % of CPU threads XMRig may use
DIR="$HOME/xmrig"

if [ ! -x "$DIR/xmrig" ]; then
  # Build from source: the official GitHub repo, no prebuilt binary trust needed.
  sudo pacman -S --needed --noconfirm git cmake base-devel libuv openssl hwloc 2>/dev/null \
    || sudo apt-get install -y git build-essential cmake libuv1-dev libssl-dev libhwloc-dev
  git clone --depth 1 https://github.com/xmrig/xmrig.git "$DIR/src"
  cmake -S "$DIR/src" -B "$DIR/src/build" && make -C "$DIR/src/build" -j"$(nproc)"
  cp "$DIR/src/build/xmrig" "$DIR/xmrig"
fi

# Huge pages give ~20-30% more hashrate on RandomX.
sudo sysctl -w vm.nr_hugepages=1280 >/dev/null || true

exec nice -n 19 "$DIR/xmrig" -o "$POOL" --tls -u "$WALLET" -p x270 \
  --cpu-max-threads-hint="$CPU_PCT" --donate-level 1
