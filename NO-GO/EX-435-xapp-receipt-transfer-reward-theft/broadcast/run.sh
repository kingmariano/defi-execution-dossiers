#!/usr/bin/env bash
# EX-435 xApp receipt-transfer reward theft — guarded runner.
# Default: offline dry-run against exact pinned runtimes (no key/RPC/broadcast).
# Broadcast requires --broadcast, CONFIRM_BROADCAST=YES, PRIVATE_KEY and a healthy CrossFi RPC.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
for arg in "$@"; do
  case "$arg" in
    --dry-run) MODE="dry-run" ;;
    --simulate-rpc) MODE="simulate-rpc" ;;
    --broadcast) MODE="broadcast" ;;
    *) echo "unknown argument: $arg" >&2; exit 2 ;;
  esac
done

check_live_rpc() {
  local rpc="$1"
  local chain_id
  chain_id="$(cast chain-id --rpc-url "$rpc" 2>/dev/null || echo "ERR")"
  if [ "$chain_id" != "4158" ]; then
    echo "ABORT: RPC chain id is $chain_id, expected 4158 (CrossFi Mainnet)" >&2
    exit 2
  fi
  local bn ts now age maxage
  bn="$(cast block-number --rpc-url "$rpc" 2>/dev/null || echo 0)"
  ts="$(cast block latest --field timestamp --rpc-url "$rpc" 2>/dev/null || echo 0)"
  now="$(date +%s)"
  maxage="${RPC_MAX_BLOCK_AGE:-120}"
  age=$((now - ts))
  echo "RPC chain_id=$chain_id block=$bn block_timestamp=$ts block_age_s=$age"
  if [ "$bn" -le 10748935 ]; then
    echo "ABORT: CrossFi latest block is still <= 10748935 (chain halted since 2026-09-15); no transaction can be included" >&2
    exit 3
  fi
  if [ "$age" -gt "$maxage" ]; then
    echo "ABORT: latest block is ${age}s old (> ${maxage}s); CrossFi is not producing blocks" >&2
    exit 3
  fi
}

if [ "$MODE" = "dry-run" ]; then
  echo "=== EX-435 DRY-RUN: offline pinned-state proof (no broadcast, no key) ==="
  exec forge test --match-path test/PinnedStatePoc.t.sol --fuzz-runs 1000 -vv
fi

RPC="${RPC_URL:-}"
if [ -z "$RPC" ]; then
  echo "REFUSING: RPC_URL is required for --${MODE}; current public CrossFi RPC is dead (HTTP 525)" >&2
  exit 2
fi
check_live_rpc "$RPC"

if [ "$MODE" = "simulate-rpc" ]; then
  if [ -z "${PRIVATE_KEY:-}" ]; then
    echo "REFUSING: PRIVATE_KEY required for RPC simulation (used only to derive sender; no broadcast)" >&2
    exit 2
  fi
  exec forge script script/XAppExploit.s.sol:XAppExploitScript --rpc-url "$RPC" -vvvv
fi

# broadcast mode
if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then
  echo "REFUSING: broadcast requires CONFIRM_BROADCAST=YES (this is a NO-GO package; read ../REPORT.md)" >&2
  exit 2
fi
if [ -z "${PRIVATE_KEY:-}" ]; then
  echo "REFUSING: broadcast requires PRIVATE_KEY in env" >&2
  exit 2
fi
exec forge script script/XAppExploit.s.sol:XAppExploitScript --rpc-url "$RPC" --broadcast -vvvv
