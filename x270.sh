#!/usr/bin/env bash
# CPU-mine XMR with xmrig-mo (MoneroOcean fork) on ThinkPads (x270.sh, l14.sh; worker name = script name). Usage: ./x270.sh [--tmux]
# Asks for settings on first run (saved to .env). --tmux runs the miner in a detached tmux session "xmr".
set -euo pipefail
ENV="$(dirname "$0")/.env"
[ -f "$ENV" ] && source "$ENV"

if [ -z "${WALLET:-}" ]; then
  read -rp "XMR wallet address: " WALLET
  [ -n "$WALLET" ] || { echo "wallet required" >&2; exit 1; }
  read -rp "Pool [gulf.moneroocean.stream:20128]: " POOL
  read -rp "CPU % to use [75]: " CPU_PCT
  POOL="${POOL:-gulf.moneroocean.stream:20128}"; CPU_PCT="${CPU_PCT:-75}"
  printf 'WALLET=%q\nPOOL=%q\nCPU_PCT=%q\n' "$WALLET" "$POOL" "$CPU_PCT" > "$ENV"
  echo "Saved to $ENV (edit or delete it to change settings)"
fi
POOL="${POOL:-gulf.moneroocean.stream:20128}"
CPU_PCT="${CPU_PCT:-75}"  # % of CPU threads XMRig may use
DIR="$HOME/xmrig-mo"

if [ ! -x "$DIR/xmrig" ]; then
  # Build from source: MoneroOcean's xmrig fork (auto-switches to the most profitable algo), no prebuilt binary trust needed.
  sudo pacman -S --needed --noconfirm git cmake base-devel libuv openssl hwloc 2>/dev/null \
    || sudo apt-get install -y git build-essential cmake libuv1-dev libssl-dev libhwloc-dev
  git clone --depth 1 https://github.com/MoneroOcean/xmrig.git "$DIR/src"
  cmake -S "$DIR/src" -B "$DIR/src/build" && make -C "$DIR/src/build" -j"$(nproc)"
  cp "$DIR/src/build/xmrig" "$DIR/xmrig"
fi

# Huge pages give ~20-30% more hashrate on RandomX; 3x1GB pages hold the 2GB dataset with fewer TLB misses.
sudo sysctl -w vm.nr_hugepages=1280 >/dev/null || true
G1=/sys/kernel/mm/hugepages/hugepages-1048576kB/nr_hugepages
echo 3 | sudo tee "$G1" >/dev/null 2>&1 || true
# Only ask XMRig for 1GB pages if the kernel actually reserved them (fragmented RAM often can't).
EXTRA=(); [ "$(cat "$G1" 2>/dev/null || echo 0)" -ge 3 ] && EXTRA=(--randomx-1gb-pages)
# MSR tweak (~10-15% on Intel) needs the msr module and root, so the miner runs under sudo.
sudo modprobe msr 2>/dev/null || true

CMD=(sudo nice -n 19 "$DIR/xmrig" -o "$POOL" --tls -u "$WALLET" -p "$(basename "$0" .sh)" --cpu-max-threads-hint="$CPU_PCT"
     "${EXTRA[@]}" --donate-level 1)
if [ "${1:-}" = "--tmux" ]; then
  command -v tmux >/dev/null || { echo "tmux not installed (sudo pacman -S tmux / sudo apt install tmux)" >&2; exit 1; }
  # Root tmux server: a sudo password prompt inside a detached session would hang unseen.
  sudo tmux new-session -d -s xmr "$(printf '%q ' "${CMD[@]:1}")"
  echo "Mining in tmux session 'xmr'. View: sudo tmux attach -t xmr  (detach: Ctrl+b d)  Stop: sudo tmux kill-session -t xmr"
  exit
fi
exec "${CMD[@]}"
