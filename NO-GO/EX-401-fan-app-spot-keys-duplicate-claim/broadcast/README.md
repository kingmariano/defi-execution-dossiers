# Broadcast package — EX-401 — Fan App Spot (HyperEVM 999)

**Verdict:** NO-GO (duplicate of EX-400/EX-51; standalone underlying maturity path is $5.11 at day62) — `no_go`
**Target:** shared fan.fun `Keys` contract `0x1Ce2521E11D1FF489BE872a4091fE423F4E4eA44` (verified runtime 22,858 B, keccak `0xfc5cbb91f4ea6230f6701e67725990200adb54657c708ce5241a8b488c6d9a54`; owner/feeDestination `0x25b652a90eE7DB85a021b25Cb4F663D7bC1Cdd0e`; fee params 200/1000/1000; immutable no proxy).
**Maturity:** pin block 55255118 (2026-12-30T04:56:19Z) + 62 days = **2027-03-02T04:56:19Z**; recommended execution with buffer **2027-03-05T04:56:19Z** (expected after-bridge net ≈ $5.57 vs $5.11 at day62).
**Maturity-gated plan:** 25 creator claims, 116-118 duplicate entries each (list length <=120 to stay under the 3,000,000 HyperEVM block gas limit with atomic buy+claim), plus 3 near-fully-decayed creators at N=1.

## Files
- `src/FanAppMaturityExecutor.sol` — atomic buy-1-key + duplicate-entry claim executor; forwards proceeds to caller; chain/timestamp/copy guards.
- `script/FanAppMaturityExploit.s.sol` — Foundry script with hardcoded 25-creator maturity plan; reads `PRIVATE_KEY` from env; maturity timestamp guard (override `ALLOW_EARLY=1` only for dry diagnostics); `vm.startBroadcast(pk)` only invoked when forge runs with `--broadcast`.
- `preflight.py` — read-only live-state preflight; recomputes decayed keys, subscriber fee share, gas, and expected after-bridge USD from current state; aborts on chain/codehash/owner/fee mismatch, premature maturity, state reset, or net < `MIN_NET_USD` (default 5.0).
- `test/FanAppMaturityFork.t.sol` — fork tests at pin 55255118 (pin state, day62 atomic gas under 3M, day62 dc6b N=1).
- `run.sh` — default `--dry-run` runs preflight + fork tests (no keys, no broadcast). `--broadcast` requires `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES` and `CONFIRM_NO_GO_OVERRIDE=YES` and interactive confirmation.
- `submit.sh` — private/trusted RPC submission wrapper (HyperEVM has no private mempool); requires `PRIVATE_KEY`, `RPC_URL`, `PRIVATE_RPC_URL` optional, `CONFIRM_BROADCAST=YES` and `CONFIRM_NO_GO_OVERRIDE=YES`.
- `unsigned_tx.json` — unsigned transaction/calldata template (placeholder sender/executor; no keys/signatures).
- `foundry.toml` — solc 0.8.28, cancun, viaIR, no vendored libs.

## Exact commands (copy-paste; env names only, never put keys in files)
```bash
cd execution-campaign/reports/EX-401/broadcast

# 1) Read-only dry run (preflight + fork tests at pin block 55255118; uses archive RPC)
export RPC_URL="https://hyperliquid-rpc.publicnode.com"
./run.sh --dry-run

# 2) Sign/broadcast locally at/after maturity — key from env only, never commit
export PRIVATE_KEY="<your funded HyperEVM EOA private key>"
export RPC_URL="<HyperEVM RPC chain id 999>"
export PRIVATE_RPC_URL="<your own/trusted HyperEVM RPC, optional; defaults to RPC_URL>"
export CONFIRM_BROADCAST=YES
export CONFIRM_NO_GO_OVERRIDE=YES   # EX-401 is NO-GO duplicate of EX-400/EX-51; override only if you accept duplicate-path accounting
./run.sh --broadcast        # runs preflight + forge script --broadcast -vvvv
# or private/trusted submission wrapper:
./submit.sh
```

## Preflight / expected output / abort conditions
- `preflight.py`: chain id 999, Keys size 22,858 B and codehash `0xfc5c...a54`, owner `0x25b6...dd0e`, fees 200/1000/1000, period 86400; block.timestamp >= 1798606579+62 days (unless `ALLOW_EARLY=1`); every planned creator `unlockedBuys==true`, decayed>0, estimated tx gas <=2,980,000, total expected after-bridge USD >= `MIN_NET_USD` (default $5.00). Expected at day62: 25 creators, on-chain net ≈0.08239 HYPE ($5.39), after-bridge ≈$5.11, upfront keys+gas ≈$5.94.
- Fork tests at pin 55255118: 4 tests must PASS (pin code/owner/fees/supplies; day62 atomic gas under 3M; day62 dc6b N=1 net >0.009 HYPE; honest sanity). Uses `FOUNDRY_OUT`/`FOUNDRY_CACHE_PATH` in `/tmp` so no build artifacts are written into the package.
- Abort if: wrong chain, codehash/owner/fee/period change, maturity not reached, any planned creator already claimed/reset (no pending decay), supply < decayed, gas estimate >2.98M, expected total after-bridge net <$5, key missing/invalid, or preflight shows state drift from plan. Abort also if `CONFIRM_BROADCAST != YES` or (for EX-401) `CONFIRM_NO_GO_OVERRIDE != YES`.
- Explorer: `https://hyperevmscan.io/address/0x1Ce2521E11D1FF489BE872a4091fE423F4E4eA44`.

## Private mempool / ordering
- **HyperEVM has no public P2P mempool and no Flashbots Protect / MEV Blocker / bloXroute-equivalent private relay.** Transactions are forwarded to Hyperliquid validators/sequencer in plaintext. Use your own/trusted dedicated RPC (`PRIVATE_RPC_URL`) and the atomic executor (`executeCreator` buys and claims in one tx) so no one can interleave a claim between your key purchase and claim. A copycat can still replace/front-run a whole tx before inclusion; submit each creator tx promptly, and do not use public orderflow. 25 txs × ~2.9M gas each; each needs its own block under the 3M block gas limit.

## Rollback / exit / repatriation
- If an `executeCreator` tx reverts, only gas (~0.0003 HYPE ≈$0.02) is lost; no key/fee state changes. If it succeeds, proceeds are forwarded to `msg.sender`; the bought key remains with the executor and decays after 1 day (not sellable same-day due mid-period guard).
- After collecting HYPE, exit via Relay native HYPE/WHYPE (chain 999 -> 1): quote 0.1 HYPE -> 0.0041284 ETH (~$6.4), 0.237 HYPE -> 0.0098354 ETH (~$15.2), ~5 s, ~1.1% fee; fallback unwrap WHYPE -> swap HYPE/USDC on HyperSwap V3 pool `0xe712D505572b3F84C1B4deB99E1BeAb9dd0E23c9` (0.3%) -> CoreDepositWallet `0x6B9E773128f453f5c2C60935Ee2DE2CBc5390A24` -> CCTP/legacy Bridge2 (`0x2Df1c51E09aECF9cacB7bc98cB1742757f163dF7`, min 5 USDC) to Arbitrum; or CEX. If exit fails, hold native HYPE on HyperEVM (no principal loss).
- Funding from ETH treasury: Relay chain 1 -> 999 native ETH -> WHYPE; tested 0.0065 ETH ($10.06) -> 0.153853773195795351 WHYPE (~$10.07), ~2 s; unwrap to native HYPE for gas/keys; fallback Arbitrum USDC Bridge2/CoreDepositWallet + HyperSwap.
