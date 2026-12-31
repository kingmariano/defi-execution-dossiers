# EX-171 LunaFi — uninitialized `LFiFarms` requester drain (Polygon PoS, chain id 137)

**Verdict: NO-GO · Category: `no_go` · Expected net now: ~$4.26 · Gross ceiling: ~$4.35 · Min capital: ~$0.56**

This is a complete, guarded, audit-reproducible broadcast package for a **NO-GO** finding (net < the $5 GO floor; gross exit ceiling is only $4.35 at fresh pin). Do **not** broadcast unless you explicitly accept the NO-GO verdict.

## What the package does

`LFiFarms` at `0xb28f803A8772E6584A65Ab6dfC535aE6fEf8a0b2` was deployed uninitialized and is still a registered requester on `FundDistributor` `0xE6B19e6F421c8a30315C664eE2669470faA43BA4` (`requesters[LFiFarms] == true`). `FundDistributor` holds `788,835.094669492672832545` old LFI (`0xCa7BF3C514d412AC12D10Eff302301A81153F557`).

The two-phase exploit:

1. **Phase 1 (single contract-creation tx):** deploy `LunaFiExploiter`; its constructor calls `LFiFarms.initialize(attackerHelper, oldLFI, FundDistributor)`, creates farm 0 with an attacker-controlled `EvilToken`, sets `rewardPerSecond = FundDistributor oldLFI balance`, and deposits 1 wei of `EvilToken`. `EvilToken.balanceOf(LFiFarms)` returns elapsed seconds so `updateFarm`'s `lpSupply` denominator normalizes to the elapsed time, making 1 wei of stake accrue the entire `rewardPerSecond`.
2. **Phase 2 (later block / ≥1 second later):** `executeHarvestAndSell(minWethOut)` calls `LFiFarms.harvest(0, helper)`, receiving all `788,835.094669492672832545` old LFI from `FundDistributor`, then swaps them on the only material exit pool QuickSwap V2 WETH/oldLFI pair `0x72CF5ee9ee918a529b25BBcB0372594008178535` for exactly `2,812,006,598,433,472 wei` WETH (`0.002812006598433472` WETH), forwarding WETH to the helper owner.

A same-tx/same-block harvest yields 0 (`updateFarm` only accrues when `block.timestamp > lastRewardTime`); fork test `test_same_block_harvest_accrues_zero` proves it. A flashloan cannot span the two transactions, and no principal is needed (only POL gas + a small bridge). At fresh pin 99629263: gross WETH = $4.3517; all-in net after Polygon gas, WETH→POL gas swap, Across forward/return fees, and Ethereum L1 funding gas = **$4.2588** (conservative, ignoring leftover POL ~$0.0084). Both gross and net are below $5. The only exit pool holds just `0.0104298 WETH`; there is no alternative exit of size.

## Files

| File | Purpose |
|---|---|
| `src/LunaFiExploiter.sol` | Two-phase helper + `EvilToken`; owner-only `executeHarvestAndSell`, fixed `setupTimestamp` delay check (`block.timestamp > setupTimestamp`), min WETH slippage guard. |
| `script/DeployExploiter.s.sol` | Phase 1 Foundry script with preflight checks; simulation locally funds sender; broadcast reads `PRIVATE_KEY` from env. |
| `script/HarvestAndSell.s.sol` | Phase 2 Foundry script; preflight on `EXPLOITER`, live reserves and min WETH out; simulation funds owner locally; broadcast requires `PRIVATE_KEY` (owner). |
| `run.sh` | Default dry-run; `--broadcast` requires explicit confirmations; `phase1`/`phase2`/`all`. |
| `submit.sh` | Guarded broadcast wrapper; requires `CONFIRM_BROADCAST=YES`, `ALLOW_NOGO_BROADCAST=YES`, `PRIVATE_KEY`, and `EXPLOITER` for phase2. |
| `unsigned_tx_template.json` | Unsigned phase 1 creation bytecode + phase 2 calldata (selector `0x33b1ca64`), fill nonce/fees from live RPC. |
| `foundry.toml` | Foundry config (solc 0.8.20, vendored `lib/forge-std`). |

## Addresses (Polygon PoS, 137)

- `LFiFarms` (uninitialized): `0xb28f803A8772E6584A65Ab6dfC535aE6fEf8a0b2`
- `FundDistributor` (holds reward): `0xE6B19e6F421c8a30315C664eE2669470faA43BA4`
- Old LFI reward token (UChildERC20Proxy): `0xCa7BF3C514d412AC12D10Eff302301A81153F557` (18 decimals)
- New LFI (not the reward token): `0x77D97db5615dFE8a2D16b38EAa3f8f34524a0a74`
- QuickSwap V2 WETH/oldLFI pair: `0x72CF5ee9ee918a529b25BBcB0372594008178535` (token0 WETH `0x7ceB23fD6bC0adD59E62ac25578270cFf1b9f619`, token1 oldLFI; reserves WETH `10429789757866754`, oldLFI `2130559430045993212192945`)
- WETH/WPOL pair for gas swap: `0xadbf1854e5883eb8aa7baf50705338739e558e5b`; WPOL: `0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270`
- Explorer links: `https://polygonscan.com/address/0xb28f803A8772E6584A65Ab6dfC535aE6fEf8a0b2`, `https://polygonscan.com/address/0xE6B19e6F421c8a30315C664eE2669470faA43BA4`, `https://polygonscan.com/address/0x72CF5ee9ee918a529b25BBcB0372594008178535`

## Environment variables (names only; never put key values in files)

- `RPC_URL` — Polygon PoS RPC endpoint (required; use private/own node if available).
- `PRIVATE_KEY` — only for `--broadcast`; sender must be helper owner (for phase2) and hold POL gas.
- `EXPLOITER` — deployed `LunaFiExploiter` address required for phase2 (from phase1 output).
- `MIN_WETH_OUT` — optional phase2 slippage guard (script default `2800000000000000`; live quote `2812006598433472`).
- `GAS_PRICE_WEI` — optional broadcast gas price; `run.sh` defaults to `300000000000` (300 gwei) per tx for predictable gas cost.
- `CONFIRM_BROADCAST=YES`, `ALLOW_NOGO_BROADCAST=YES` — both required for broadcast (NO-GO package).
- `SENDER` — optional dry-run impersonation address (dry-run unsets `PRIVATE_KEY`).

## Funding / gas acquisition (Polygon)

- Fund ~`0.00035 ETH` from Ethereum via Across V3 SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Polygon SpokePool `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096`; fresh quote output `0.000347228845174265 WETH` (fee `2,771,154,825,735 wei`, ~2 s, minDeposit `0.000322557753965847 ETH`).
- Swap `0.00003 WETH` → WPOL on QuickSwap WETH/WPOL pair (output ~`0.819369 POL`), then call `WPOL.withdraw(uint256)` to obtain native POL for gas. At the pinned `eth_gasPrice` of 280 gwei and ~2.396M total gas (phase1 forge estimate 2,045,842 + phase2 ~350k), expected gas is `0.670836 POL` (~$0.038); `run.sh` broadcasts at `GAS_PRICE_WEI=300000000000` (300 gwei) by default, costing ~`0.718753 POL` (~$0.0407) and leaving ~`0.1006 POL` buffer/dust. The conservative net calculation charges the full `0.00003 WETH` swap (~$0.0464) and values leftover POL at $0.
- Repatriate remaining WETH (~`0.003129235443607737`) via Across Polygon SpokePool `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096` → Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`; fresh quote output `0.003115805899176128 ETH` (fee `13,429,544,431,609 wei`, ~6 s). Fallback: Relay bridge, swap to POL/USDC + canonical PoS bridge, CEX withdrawal, or keep WETH on Polygon. Use `MIN_WETH_OUT` guard in phase2.

## Commands

### 1. Dry-run phase 1 (default; safe; no signing)

```bash
cd broadcast
RPC_URL="<polygon-rpc-endpoint>" ./run.sh --dry-run phase1
```

Expected output (fresh pin state; no broadcast):

```
chainid 137
sender 0x000000000000000000000000000000000000c0DE
sender POL balance (wei) 0
LFiFarms farmLength 0
FundDistributor old LFI balance 788835094669492672832545
requesters[LFiFarms] true
gas price wei 280000000000
NOTE: phase 2 must run in a later block (>=1 second; use next block)
LunaFiExploiter deployed at 0x... (simulation address)
```

Forge's dry-run estimate at fresh pin: `gasLimit ~2,045,842`, max fee estimate `530 gwei` (base 250 gwei + priority 30 gwei; live `eth_gasPrice` was 280 gwei). The dry-run locally funds `0xc0DE` via `vm.deal` only for simulation.

### 2. Dry-run phase 2 (only after an EXPLOITER exists, e.g. on a local fork)

```bash
EXPLOITER=0x<deployed-helper> RPC_URL="<polygon-rpc-endpoint>" \
  ./run.sh --dry-run phase2
```

Preflight checks helper code/owner, `expectedAmount == 788835094669492672832545`, live FundDistributor balance, live reserves quote, and default `MIN_WETH_OUT=2800000000000000` (quote `2812006598433472`). Full end-to-end fork proof is in `../evidence/EX171Fork.t.sol` / `../evidence/fork_evidence.log`.

### 3. Guard abort check

```bash
RPC_URL="<polygon-rpc-endpoint>" ./run.sh --broadcast phase1
# ABORT: VERDICT IS NO-GO ... ; ABORT: set CONFIRM_BROADCAST=YES and ALLOW_NOGO_BROADCAST=YES
```

### 4. Guarded broadcast (NO-GO; only with explicit acceptance)

```bash
cd broadcast
export CONFIRM_BROADCAST=YES
export ALLOW_NOGO_BROADCAST=YES
# keep PRIVATE_KEY in the environment only; ensure sender has >=0.6 POL for phase1 and >=0.15 POL for phase2
RPC_URL="<private-polygon-rpc>" PRIVATE_KEY="<from-env-only>" ./submit.sh phase1
# wait at least one block / >=1 second, set EXPLOITER from phase1 output, then:
EXPLOITER=0x<deployed-helper> RPC_URL="<private-polygon-rpc>" PRIVATE_KEY="<from-env-only>" ./submit.sh phase2
```

Phase1 deployer must have ≥0.6 POL for gas; phase2 owner must have ≥0.15 POL. `EXPLOITER` is required for phase2; phase2 broadcast requires `msg.sender == helper.owner()`.

Expected on-chain outcome: helper deployed, LFiFarms farmLength=1 and helper holds admin/manager roles; phase2 harvest drains `788835094669492672832545` old LFI from FundDistributor and sends `2812006598433472 wei` WETH to owner; FundDistributor old LFI balance becomes 0; helper `executed()` becomes true.

## Preflight / abort conditions

- `block.chainid == 137`.
- Phase1 aborts if `LFiFarms.farmLength() != 0`, `reward() != 0`, `fund() != 0`, `requesters[LFiFarms] == false`, or `FundDistributor` old LFI balance != `788835094669492672832545`. If anyone else initializes `LFiFarms` first (front-run), constructor/reverts; you lose gas only.
- Phase2 aborts if `EXPLOITER` has no code, `executed() == true`, `expectedAmount != 788835094669492672832545`, FundDistributor old LFI balance changed, `minWethOut` not met, `msg.sender != owner()`, or `block.timestamp <= setupTimestamp` (same block/second).
- Phase2 contract asserts drained amount equals expected and sells via the pair reserve formula; any mismatch reverts atomically.

## Private mempool / ordering route

Polygon PoS has a **public mempool**; there is no verified native Flashbots/MEV-Blocker-style private relay on Polygon. Options:

- Use your own/private Bor RPC or bloXroute Protect if subscribed, pointing `RPC_URL` (or `PRIVATE_RPC_URL`) at that endpoint; for raw-tx submission after local signing:
  ```bash
  cast publish --rpc-url "$PRIVATE_RPC_URL" "$SIGNED_TX"
  ```
- Otherwise submit to a low-latency Polygon RPC immediately. Phase1 bundles `initialize + createFarm + setRewardPerSecond + deposit` in one constructor tx, so a copycat cannot partially interleave it; however a copycat can call `LFiFarms.initialize(attacker, token, fund)` directly or copy the deployment if it sees the tx. Since the uninitialized state is public, there is front-running risk; mitigation is private/own-node submission, quick phase1→phase2 (next block), and accepting that only gas/funding is at risk if front-run. Absolute value (~$4.26) is small, limiting searcher competition.

## Rollback / exit plan

- If phase1 reverts (e.g. front-run initialize), no state changes; loss is gas only (~`0.5–0.6 POL`, ~$0.03) plus bridge fees/funding.
- If phase1 lands, the helper owns the farm; phase2 retries are owner-only and safe if `executeHarvestAndSell` reverts (state unchanged, `executed` remains false) so you can retry with a fresh `MIN_WETH_OUT` quote in a later block as long as FundDistributor still holds the old LFI.
- After phase2, WETH is in the owner's wallet; repatriate via Across Polygon→Ethereum (quote above) or hold WETH on Polygon. No user token approvals are required outside the helper's own 1-wei EvilToken approve; the only approvals/mutations are inside the helper's constructor/execute.

## Evidence

See `../REPORT.md` and `../evidence/` (live state pin 99629263, fork test, flashloan evidence, sibling/exit search, bridge quotes, calculations, dossier reconciliation).
