# EX-115 OpenWorld Farm — guarded broadcast package (NO-GO)

**Verdict: NO-GO (`no_go`)**. The missing-`onlyOwner` whitelist bug on all 16 Arbitrum workers is live and fork-proven at fresh pin 536,380,000, and needs only gas (~$0.52 minimum upfront). But current optimized expected net is **$3.588708**, below the $5 GO floor (gross $3.897634 all workers; optimized gross $3.834653 − $0.205945 L2 gas − ~$0.04 exit/bridge). Rebalances are net negative; second calls pay 0. This package is complete/guarded so the path is reproducible; **do not broadcast while NO-GO**.

## Addresses (Arbitrum One, chain id 42161)

Optimized reinvest-only workers (indices): 0 `0x7f9c4dE69F41653466c155B0E5E730CB8D5c351d`; 1 `0x7b4Eb4C51b7EEc8dEAFB26B76339e8Ea6a475D7C`; 2 `0xd9d2A9434b3662dDba99358032D11ddfB6d77900`; 3 `0x4eD4648BE9e163e81c43631549E2c6AbaF7076c4`; 4 `0xcE4AaFFe10d92c94778a05eC76d48711cF8Be675`; 5 `0xF1Ac8507bFD7992f2Ac2A72550BBB15B30E34FCB`; 11 `0x75F8c2c7E47DC23439BAe98941D855796cD1f9DB`; 12 `0x629bFc81d8f5f56cB068ed707cde27f91aE30Be8`. All 16 workers and their implementation cluster `0x6a407b…` etc are in `../evidence/fresh_state_raw.json`.

Explorer: `https://arbiscan.io/address/<address>`.

## Env vars (names only; keys only from environment, never in files/logs)

| Env | Purpose |
|---|---|
| `PRIVATE_KEY` | Signing key only from env (`vm.envUint("PRIVATE_KEY")`); dummy key allowed for dry-run; never commit/echo |
| `RPC_URL` | Arbitrum One RPC for dry-run (chain id must be 42161) |
| `PRIVATE_RPC_URL` | Direct Arbitrum sequencer/private RPC for broadcast (no verified private relay for 42161) |
| `WORKER_SET` | `optimized` (default 8 workers reinvest-only) or `all` (16 workers) |
| `INCLUDE_REBALANCE` | `0` default; `1` adds `rebalance(t±100)` (net negative at current state) |
| `CONFIRM_BROADCAST` | Must be exactly `YES` for `submit.sh --broadcast` |

## Exact commands

```bash
cd execution-campaign/reports/EX-115-openworld-farm-whitelist-bounty/broadcast
export RPC_URL=https://arb1.arbitrum.io/rpc   # env only; no key-bearing URL in files
export WORKER_SET=optimized
export INCLUDE_REBALANCE=0
# export PRIVATE_KEY=... only in your shell; dummy key is fine for dry-run

# 1) default guarded dry-run / simulation (sends nothing):
./run.sh --dry-run

# 2) optional full 16-worker reinvest-only dry-run:
# WORKER_SET=all ./run.sh --dry-run

# 3) broadcast only after explicit confirmation and after re-checking economics >= $5 net:
# CONFIRM_BROADCAST=YES PRIVATE_RPC_URL=<direct Arbitrum sequencer RPC> ./submit.sh --broadcast
```

Direct Forge equivalent (dry-run, no `--broadcast`):
```bash
forge script OpenWorldReinvest.s.sol:OpenWorldReinvest --rpc-url "$RPC_URL" -vvvv
```

## Expected dry-run output (evidence: `../evidence/broadcast_dryrun.log`)

- Chain 42161; 8 workers; 16 unsigned/simulated txs: `setReinvestorOk([caller], true)` (gas ~69k) then `reinvest()` (gas ~700–900k); `SIMULATION COMPLETE`; **no transaction broadcast**.
- Each reinvest pays caller bounty in worker base/farming tokens (WETH/USDC/USD₮0/ARB/WBTC/DAI) directly to `msg.sender`; no deposit/approval of principal needed.
- `INCLUDE_REBALANCE=1` adds `setRebalanceeOk` + `rebalance(tick-100,tick+100,0)`; currently gas > bounty for every worker.

## Preflight checks and abort conditions

1. `block.chainid == 42161`; wrong chain aborts.
2. Caller must not equal any worker's `owner()` or `operator()`; all workers must be unpaused; abort on privileged sender/paused/upgraded worker.
3. `WORKER_SET=optimized` uses indices 0,1,2,3,4,5,11,12; `all` loops all 16 (some revert by design; script does not swallow per-worker reverts, so `all` should be run only if tolerating revert; default optimized succeeds).
4. Dry-run first; check expected net >= $5 after gas/bridge; abort if below threshold or if any worker implementation slot/code changed from evidence pin.
5. Only call `submit.sh --broadcast` with `CONFIRM_BROADCAST=YES`; never expose `PRIVATE_KEY` in command lines/logs.

## Private mempool / ordering

No verified Flashbots Protect / MEV Blocker / private relay for Arbitrum One (Nitro sequencer ordering). Send directly to sequencer RPC (`PRIVATE_RPC_URL` env); pre-sign/send promptly or batch 8 workers in one executor tx to minimize copycat window. Zero principal means worst case is lost gas (~$0.21 optimized / ~$0.85–$0.93 all-worker).

## Rollback / exit plan

- Calls are independent; if one worker reverts, skip it; no deposits/locks to unwind.
- Swap received WETH/USDC/USD₮0 stables to WETH/ETH on Arbitrum Uniswap v3 deep pools (~0.01–0.05% fee); unwrap WETH; bridge ETH to Ethereum via Across (live quote ~$0.022 for 0.003 ETH, ~6 s) or Relay/LI.FI. Fallback canonical bridge 7-day not economic; holding on Arbitrum is option but treasury is Ethereum.
- Worst case: spend gas only (~$0.21 optimized); no principal at risk.
