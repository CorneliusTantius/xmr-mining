#!/usr/bin/env bash
# CPU-mine XMR with XMRig on the X270. Usage: ./xmr-mine.sh [--tmux]
# Asks for settings on first run (saved to .env). --tmux runs the miner in a detached tmux session "xmr".
set -euo pipefail
ENV="$(dirname "$0")/.env"
[ -f "$ENV" ] && source "$ENV"

if [ -z "${WALLET:-}" ]; then
  read -rp "XMR wallet address: " WALLET
  [ -n "$WALLET" ] || { echo "wallet required" >&2; exit 1; }
  read -rp "Pool [pool.supportxmr.com:443]: " POOL
  read -rp "CPU % to use [75]: " CPU_PCT
  POOL="${POOL:-pool.supportxmr.com:443}"; CPU_PCT="${CPU_PCT:-75}"
  printf 'WALLET=%q\nPOOL=%q\nCPU_PCT=%q\n' "$WALLET" "$POOL" "$CPU_PCT" > "$ENV"
  echo "Saved to $ENV (edit or delete it to change settings)"
fi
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

CMD=(nice -n 19 "$DIR/xmrig" -o "$POOL" --tls -u "$WALLET" -p x270 --cpu-max-threads-hint="$CPU_PCT" --donate-level 1)
if [ "${1:-}" = "--tmux" ]; then
  command -v tmux >/dev/null || { echo "tmux not installed (sudo pacman -S tmux / sudo apt install tmux)" >&2; exit 1; }
  # Prompts, build and sudo run above in this terminal; only the miner goes into tmux.
  tmux new-session -d -s xmr "$(printf '%q ' "${CMD[@]}")"
  echo "Mining in tmux session 'xmr'. View: tmux attach -t xmr  (detach: Ctrl+b d)  Stop: tmux kill-session -t xmr"
  exit
fi
exec "${CMD[@]}"
