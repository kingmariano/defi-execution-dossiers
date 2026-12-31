# EX-103 — Kassandra DAO ProxyInvest residual sweep (+ Staking `stakeFor` note) — guarded broadcast package

**Verdict context: NO-GO (`no_go`)** — bug is live and fork-proven on Polygon/Arbitrum/Avalanche, but live all-in extractable value is only **~$1.57 gross / ~$1.27 net now across all three chains** (below $5). Package complete and guarded for audit/reproduction.

## What the path does

`ProxyInvest.exitPoolExactTokenInWithSwap` (selector `0x41a7d2bb`) accepts a caller-supplied `controller` without a factory/registry check, calls `IKassandraManagedPoolController(controller).pool()` and `IManagedPool(pool).getPoolId()`, pulls `amountBptIn` (can be 0) from `msg.sender`, calls Balancer Vault `exitPool` with caller-supplied `ExitRequest` (EXACT_BPT_IN_FOR_TOKENS_OUT, bptAmountIn=0), performs arbitrary `_swapProvider.call(datas[i])` (no-op selector `0xd2c4b598`), then sets `amountOut = tokenOut.balanceOf(address(this))` and transfers the **entire residual balance** of any caller-chosen `tokenOut` to `recipient`. Deploying a `FakePool` returning a real Balancer `poolId` and a `FakeController` returning that pool lets any caller sweep every residual ERC20 held by the proxy with zero BPT and zero capital (gas only).

Deployed targets (all implementations verified at fresh pins; EIP-1967 slots match dossier):

| chain | proxy | stored implementation | proxy code hash | residual value (live) |
|---|---|---|---|---:|
| Polygon (137) | `0x77F18A3963796Dd252EbEF15C9eadfE229c7c89a` | `0x193dab225ba8b8e1c3a29c31d3b50344250301ba` | `0x6bec2bf6...` | ~$1.209 (25 priced tokens; includes PAXG $0.429 + UNI $0.126 missed by dossier) |
| Arbitrum (42161) | `0x77F18A3963796Dd252EbEF15C9eadfE229c7c89a` | `0xca3f379d99c39594b6447e1761fd02ed4f9a94c9` | `0x4d9be648...` | ~$0.274 (26 priced tokens; net after gas negative) |
| Avalanche (43114) | `0xaE107b47f1565b8EF0c537E4322866d42095051a` | `0x71dc31b4601120cf089a74c260ba421f72c9bbc4` | `0x6bec2bf6...` | ~$0.373 (5 priced tokens) |

Chain id for Avalanche is **43114**. Residual token lists are from dossier evidence lists re-read by live `balanceOf` at pins (Polygon 25 priced of 91 nonzero incl spam; Arbitrum 26 priced of 42; Avalanche 5 nonzero). Pins: Polygon 99625016; Arbitrum 536384515; Avalanche 104003900.

Secondary finding (not the economic claim): `Staking` runtime hash `0xa7c033bf...` on all three chains still has the `stakeFor` reward-accounting bug; historical Avalanche exploit receipts are confirmed status=0x1, remaining KACY balances at pins are Polygon 263.714634489689554172 (QuickSwap sale value ~$0.0506), Arbitrum 1.46367824623303767 (no DEX pair), Avalanche 1 wei. Max secondary value ~$0.05, far below $5 and below fixed bridge minimums.

## Files

- `script/Ex103Sweep.s.sol` — Foundry script selecting config by `block.chainid` (137/42161/43114), reading `PRIVATE_KEY` from env only, `vm.startBroadcast`, deploying `FakePool`/`FakeController`, calling `exitPoolExactTokenInWithSwap` with `amountBptIn=0`, `minAmountOut=0`; preflight-only read path by default when key absent.
- `test/Ex103Fork.t.sol` — fork tests at fresh pins: Polygon WETH sweep (179,506 gas call, swept 25435779694573 wei), Avalanche WETH.e sweep (277,342 gas, swept 88718166414347 wei), Arbitrum GMX sweep (576,848 gas, swept 9170560559691350 wei), and negative control `minAmountOut=max` reverts.
- `run.sh` — guarded wrapper: chain-id check, residual balance preflight, dry-run default, confirmation env gate, native gas balance check, broadcast.
- `submit.sh` — broadcast-only wrapper requiring `CONFIRM_BROADCAST=YES_BROADCAST_EX103`.
- `unsigned_tx.json` — unsigned config/calldata template (no keys/nonces).
- `foundry.toml` + vendored `lib/forge-std/` (not part of verdict `files` list).

## Addresses / explorer links

- ProxyInvest Polygon/Arbitrum: https://polygonscan.com/address/0x77F18A3963796Dd252EbEF15C9eadfE229c7c89a and https://arbiscan.io/address/0x77F18A3963796Dd252EbEF15C9eadfE229c7c89a
- ProxyInvest Avalanche: https://snowtrace.io/address/0xaE107b47f1565b8EF0c537E4322866d42095051a
- Balancer V2 Vault (all chains): `0xBA12222222228d8Ba445958a75a0704d566BF2C8`
- Default tokenOut: Polygon WETH `0x7ceB23fD6bC0adD59E62ac25578270cFf1b9f619`; Arbitrum GMX `0xfc5A1A6EB076a2C7aD06eD22C90d7E710E35ad0a`; Avalanche WETH.e `0x49D5c2BdFfac6CE2BFdB6640F4F80f226bc10bAB`
- Balancer pool ids used only to source `request.assets`: see `unsigned_tx.json`.

## Environment variables (names only)

`RPC_URL` (required; chain id 137/42161/43114), `PRIVATE_KEY` (required only for `--broadcast`; optional for dry-run simulation; never stored), `EX103_TOKEN_OUT` (optional; defaults per chain), `CONFIRM_BROADCAST=YES_BROADCAST_EX103`, `POLYGON_RPC`/`ARBITRUM_RPC`/`AVALANCHE_RPC` (optional for `--fork-sim`), `ARBITRUM_RPC_PIN` (optional fork pin override; set 0 to fork latest on RPCs without archive). No keys or key-bearing URLs in any file.

## Exact commands

Run from this `broadcast/` directory:

```bash
# 1) READ-ONLY PREFLIGHT + DRY-RUN (default, no key needed)
export RPC_URL="https://polygon.drpc.org"    # or Arbitrum/Avalanche RPC; chain-id auto-detected
./run.sh --dry-run

# 2) OPTIONAL local fork tests (no signing/broadcast)
./run.sh --fork-sim

# 3) DRY-RUN forge simulation from sender (no --broadcast sent)
export PRIVATE_KEY="0x..."   # export locally only
./run.sh --dry-run

# 4) BROADCAST (explicit confirmation required)
export RPC_URL="https://polygon.drpc.org"   # use own/private RPC; see below
export PRIVATE_KEY="0x..."                  # exported locally; never written to disk
export CONFIRM_BROADCAST="YES_BROADCAST_EX103"
export EX103_TOKEN_OUT="0x7ceB23fD6bC0adD59E62ac25578270cFf1b9f619"
./run.sh --broadcast
# or: ./submit.sh
```

### Private mempool / ordering route

None of these L2s has a canonical trustless private-mempool relay comparable to Ethereum Flashbots Protect. Polygon PoS transactions are ordered by Bor validators via public RPCs (MEV/front-run possible; third-party protected RPCs such as bloXroute/QuickNode require accounts/keys and are UNVERIFIED here); Avalanche C-Chain uses public validators/direct RPC with no private mempool; Arbitrum uses a centralized FIFO sequencer with no public gossip mempool. Mitigations for all three: (1) submit directly through your own/private RPC or a chain-native private endpoint if available; (2) the sweep call is atomic in one transaction (FakePool/FakeController can be deployed beforehand), so a copycat cannot interleave inside the sweep; (3) because the residual is already publicly visible on-chain, any bot can sweep it in the next block — execute quickly and sweep highest-value token first; (4) set `EX103_TOKEN_OUT` to highest-value token per chain first (Polygon PAXG/WETH/WBTC; Avalanche WBTC.e/WETH.e; Arbitrum GMX). No private relay is claimed.

## Preflight / expected output / abort conditions

- `cast chain-id` must be 137/42161/43114; proxy residual `balanceOf` for chosen `EX103_TOKEN_OUT` must be >0 (abort if 0).
- Sender needs only native gas (no principal): Polygon ~350k deploy + ~220k per token at ~250 gwei (≈0.06 POL ≈ $0.0036 per token); Avalanche ~360k + ~320k/token at 20 gwei; Arbitrum ~410k + ~620k/token at ~0.026 gwei (Arbitrum is uneconomic after gas — recommend not running).
- Script expected output: `residual balance` >0; broadcast logs deployed FakePool/FakeController and `amountOut swept to sender` equal to residual. Abort on unsupported chain id, zero balance, zero gas, or confirmation env missing.
- Rollback/exit: the attack tx is atomic (deploy + sweep; if it reverts nothing moves). Once swept, tokens sit at sender; swap to WETH/USDC via DEX and bridge (see report) or stop. If the residual was already swept/zero, abort; no funds at risk beyond gas.

## Evidence

- `../evidence/live_state.json`, `valuation_live.json`, `exit_liquidity.json`, `calculations.json`
- `../evidence/fork_test_polygon_avalanche.log`, `fork_test_arbitrum.log`
- `../evidence/flashloan_lender_reads.json`, `bridge_quotes.json`, `balancer_pool_reads.json`, `historical_exploit_receipts.json`
