# EX-143 broadcast package — ZLP v5 USDC MetaVault (Base 8453)

**Verdict in repository:** GO — `triggerable_conditional` (permissionless, capital ≤ $500 all-in, ~11h lock, expected all-in net ≈ $15.16; see `../REPORT.md`).

## What it does

The ZLP v5 USDC MetaVault `0xA6145ff995FCaf6112D053255Bf8B3F278750FEC` holds `50.994349575405786905 AERO` while its `totalValueUsdX18()` excludes the locked/uncounted AERO. A new depositor deposits USDC before the remaining AERO is compounded, receives shares priced on the understated NAV, waits for the permissionless `compoundAero()` unlock, calls `compoundAero()` (which converts pre-existing AERO to counted core value), waits the 6-hour linear profit vest, and calls `withdrawUsdc()` to receive principal plus ~$15.5 USDC.

At pinned Base block `74775352` (2026-12-24T20:50:46Z), a 498 USDC deposit gave:
- shares minted `277,569,613,670,569,377,346`
- `compoundAero()` after 4h: `aeroSpent 42,759,114,823,777,497,780` (42.759 AERO), `coreAdded 16,868,003` micro-USDC ($16.868003)
- `withdrawUsdc()` after 7h vest: `513,496,563` micro-USDC = $513.496563
- gross profit before gas/costs: **+$15.496563 USDC**
- all-in net after Base gas, ETH/USDC swaps, Across bridge fees and L1 gas: **~$15.16**

## Files

- `script/Exploit143.s.sol` — phased Foundry script. `PHASE=deposit|compound|withdraw`. Reads `PRIVATE_KEY`, `RPC_URL`, `CONFIRM_BROADCAST`, `PHASE`, `DEPOSIT_USDC` (default 498,000,000 = 498 USDC), `MIN_SHARES_OUT`, `MIN_AERO_OUT_WEI`, `MIN_USDC_OUT`, `FORK_BLOCK` from the environment. Uses `vm.startBroadcast(uint256)` only when `CONFIRM_BROADCAST=YES`.
- `foundry.toml` — solc 0.8.28, no external libraries.
- `run.sh` — default dry-run, no key required; `--broadcast` requires explicit `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY`.
- `submit.sh` — guarded single-phase broadcast wrapper.
- `unsigned_txs.json` — unsigned templates for approve, deposit, compound, withdraw.

## Exact commands

```bash
cd execution-campaign/reports/EX-143-zlp-locked-aero-capture/broadcast
export RPC_URL="<your Base mainnet RPC URL (chainId 8453)>"
# optional reproducible pin if using archive RPC:
# export FORK_BLOCK=74775352

# ---- Phase 1: deposit (do this before waiting; the AERO stream is anchored to this deposit) ----
export PHASE=deposit
export DEPOSIT_USDC=498000000        # 498 USDC; leave budget headroom
export MIN_SHARES_OUT=0              # optionally set to a minimum acceptable share count
./run.sh --dry-run
export CONFIRM_BROADCAST=YES
export PRIVATE_KEY="<your EOA private key from your secret manager>"
./submit.sh

# ---- Wait ~3.75-4h for the AERO unlock stream, then compound ----
unset CONFIRM_BROADCAST
export PHASE=compound
export MIN_AERO_OUT_WEI=40000000000000000000   # ~40 AERO guard; lower only if intentionally exiting earlier
# poll: dry-run should report compoundCallSuccess=1 and aeroSpent near 42.76 AERO
./run.sh --dry-run
export CONFIRM_BROADCAST=YES
./submit.sh

# ---- Wait >=6h for the linear profit vest, then withdraw ----
unset CONFIRM_BROADCAST
export PHASE=withdraw
export MIN_USDC_OUT=500000000        # conservative minimum; actual at pin ~513.5 USDC
./run.sh --dry-run
export CONFIRM_BROADCAST=YES
./submit.sh
```

Dry-run uses a fork and a temporary sender; it does not broadcast. In dry-run deposit mode the script funds the sender with USDC from a known Base USDC-holding address on the local fork only. In live mode it never impersonates anyone and reads the sender from `PRIVATE_KEY`.

## Expected dry-run / live output

- `PHASE=deposit` at pin 74775352: `totalValueUsdX18=42599935593681400000`, `totalSupply=24999999000000000000`, approval of 498,000,000 micro-USDC, then `depositUsdc(498000000, minShares, sender)` returns `277569613670569377346` shares. Emits `Result(shares)`.
- `PHASE=compound` at the same state (before waiting): `compoundAero()` is permissionless; after enough wait it returns `aeroSpent=42759114823777497780`, `coreSharesAdded=16868003`. If run too early it reverts `NothingToCompound(0)` or returns a lower amount; dry-run aborts unless `aeroSpent >= MIN_AERO_OUT_WEI`.
- `PHASE=withdraw` after vest: `withdrawUsdc(shares, minUsdcOut, sender)` returns `513496563` micro-USDC at the pin (7h vest); emits `Result(out)`.

## Preflight / abort conditions

- Wrong chain / contract: Base chainId must be `8453`; V5 code must be present (`code.length > 0`, code hash `0x8b9fcc93020d6c158cb2b9ae828819f2d0a330ed25d9158538077f9005dc0e04`).
- `isLocked()` must be false; `totalSupply() > 0`.
- Deposit: `USDC.balanceOf(sender) >= DEPOSIT_USDC`; `USDC.allowance(sender,V5) >= DEPOSIT_USDC` after approve; `DEPOSIT_USDC <= 500,000,000` enforced in script; dry-run `shares > 0`; actual shares should be near `277.57e18` for 498 USDC at this snapshot — if materially lower, abort (NAV changed).
- Compound: abort if `compoundAero()` reverts or `aeroSpent < MIN_AERO_OUT_WEI`; wait longer if unlock incomplete. If the vault's AERO balance is already gone/`cumulativeAeroCompounded` jumped (someone pre-compounded the AERO), the deposit-side capture is already gone; do not broadcast compound if there is nothing left to harvest. In that case withdraw principal after deposit/vest rather than chasing the trade.
- Withdraw: abort if sender shares == 0, `withdrawUsdc` reverts, or output < `MIN_USDC_OUT`.
- Gas/base-fee spiking: Base gas at pin was ~0.005-0.006 gwei; if base fee spikes >1 gwei, gas could exceed ~$5 but still < gross $15; if it spikes >~10 gwei, reassess (worst-case gas 7.5M × 10 gwei = 0.000075 ETH ≈ $0.12, still small).
- Do not deposit if you cannot complete the compound+withdraw phases within the same day; a 4h+6h lock is safe here but if you abandon after deposit you still hold redeemable shares (principal is mostly recoverable; immediate round-trip before vest loses ~5%).
- Time window: the script anchors the unlock stream at the deposit transaction. Do not let a different address deposit-and-compound the same vault before you; monitor `cumulativeAeroCompounded()` and `AERO.balanceOf(V5)` before deposit. After your deposit lands, another permissionless compound benefits all shares pro-rata (including yours), not only the caller.

## Explorer / addresses

- BaseScan: `https://basescan.org/address/0xA6145ff995FCaf6112D053255Bf8B3F278750FEC`
- USDC (Base): `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913`
- AERO (Base): `0x3f5bF3EdAc59d650D8fDf9657a71F2f904A3a4Ee`
- Chainlink feeds: ETH/USD `0x71041dddad3595F9CEd3DcCFBe3D1F4b0a16Bb70`, AERO/USD `0x4EC5970fC728C5f65ba413992CD5fF6FD70fcfF0`, USDC/USD `0x7e860098F58bBFC8648a4311b374B1D669a2bc6B`
- Uniswap V3 fees used for ETH→USDC: 0.01% pool `0xb4CB800910B228ED3d0834cF79D697127BBB00e5` (fallback 0.05% pool `0xd0b53D9277642d899DF5C87A3966A349A798F224`).

## Cross-chain funding and repatriation (ETH treasury)

- **ETH → Base:** Across SpokePool on Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Base SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`; live quote for ~0.32 ETH: total relay fee ≈ 0.0000296 ETH (~$0.046), fill ~2 seconds. Swap on Base WETH/USDC 0.01% pool after arrival; exact input for 498 USDC ≈ 0.32228 ETH. Fallback: canonical Base L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` depositETH (~1-5 min, higher L1 gas) or CEX.
- **Base → ETH:** Across USDC Base→Ethereum (USDC `0x8335...` → USDC `0xA0b8...`): live quote for 510.4 USDC: fee 73,545 micro-USDC (~$0.0735), fill ~7 seconds. On Ethereum swap USDC→WETH via Uniswap V3 0.01% fee (~$0.051) and unwrap; L1 gas ~$0.026. Fallback: official Base L2StandardBridge `0x4200000000000000000000000000000000000010` (7-day challenge period), another intent bridge, or CEX withdrawal to ETH.
- **All-in costs** (Base gas ~$0.069, funding swap ~$0.050, Across in ~$0.046, L1 funding gas ~$0.024, Across out ~$0.074, exit swap ~$0.051, L1 exit gas ~$0.026) ≈ **$0.34**, reducing $15.4966 gross to **~$15.16 net**. Minimum all-in capital ~$498.19 (498 USDC + ~$0.19 funding/gas) ≤ $500 budget.

## Private mempool / ordering

- Base is an OP Stack L2 with a single sequencer; there is no public mempool and no Flashbots Protect/MEV Blocker relay for Base. Submit directly to the Base RPC/sequencer.
- The three phases are separated by hours, so no single bundle can capture all phases atomically. A copycat seeing `depositUsdc` could also deposit shares before `compoundAero()`, diluting the captured AERO pro-rata; this is the main MEV/copycat risk. Mitigation: (1) monitor `cumulativeAeroCompounded` and `AERO.balanceOf(V5)` and execute deposit before any other deposit/compound lands; (2) use a direct sequencer RPC and confirmations; (3) once deposited, another actor calling `compoundAero()` only adds value to all shares (including yours) subject to the 6h vest; (4) do not externalize your intent/calldata before the deposit tx is included.
- No private bundle submission service exists for Base; record residual ordering/dilution risk.

## Rollback / exit plan

- If `depositUsdc` fails/reverts: no position, only gas spent.
- If deposit succeeds but `compoundAero` fails: you hold ZLP shares. You can retry `compoundAero()` later (permissionless), or call `withdrawUsdc(shares, minUsdcOut, sender)` after any pending profit vest; principal is not locked, though immediate same-block round-trip incurs ~5% loss, and after the AERO capture is gone the position is normal vault exposure.
- If `compoundAero` succeeds but `withdrawUsdc` fails: wait until the full 6h `UNLOCK_DURATION` (21,600s) after compound, then retry `withdrawUsdc`; shares remain in the sender's wallet. Do not transfer shares to a different receiver unless necessary (same-block taint rules apply only to same-block deposits).
- Worst-case loss: gas (~$0.07) + bridge round-trip (~$0.27) + if you abandon after deposit and immediately exit before profit unlock, ~5% same-block round-trip (≈$24.9 on $498) — so do not deposit unless able to hold through the ~10-11h unlock+vest; AERO price could also fall (value captured is ~16.87 USDC at pin; even a 50% AERO drop still leaves net positive vs ~$0.34 costs).
