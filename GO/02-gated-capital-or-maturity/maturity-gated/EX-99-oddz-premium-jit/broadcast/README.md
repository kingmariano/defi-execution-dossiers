# EX-99 broadcast package — Oddz JIT premium capture (Avalanche C-Chain, chain id 43114)

> **Verdict: GO · Category `maturity_gated` (confidence HIGH).**
> Permissionless `addLiquidity` + `unlock` of expired Active options 1125/1126/1127 books their premium
> to today's `premiumDayPool[today]`. Recommended deposit **496.300000 USDC.e** split Pool1 291.520624 +
> Pool3 204.779376 in one atomic executor transaction; after `premiumLockupDuration = 1,209,600 s` (14 days)
> the executor backfills active liquidity and removes both positions, paying **513.168385 USDC.e**
> (496.30 principal + **16.868385 USDC.e gross profit**). Net after all costs/opportunity cost **$11.48** on
> **$499.94 all-in capital**; maturity **2027-01-07T00:00:00Z** (day14 00:00 UTC boundary; 13.16 days from pin 104003727).

## Addresses (Avalanche C-Chain 43114)
| Role | Address | Codehash keccak |
|---|---|---|
| OddzLiquidityPoolManager / oUSD | `0x6a165bA195D9d331b2A1C9648328d409aA599465` | `0xa38322684faef03a78afa290e1deb1573bc95aec7c4c3f1721c9926e5424c0b3` |
| OddzOptionManager | `0xcc57e143deE113B2d22f4b520BDFd2710E2B5C7E` | `0x6645a39a829ed8ee0e78c81b5f2e46b9447bd0681912fef1323d5ca5ba3ced40` |
| OddzOptionManagerStorage | `0xF33ab37aeE56250756795e96ea1BaaCD693f824c` | `0x72d053c0fcff15070491daa9a0ef6ed12a03f078357e175596ed8daa966ab396` |
| USDC.e (6 decimals) | `0xA7D7079b0FEaD91F3e65f86E8915Cb59c1a4C664` | `0x4ad56fbbc7a5b1bb614492153e20443ee69d39579fdac4f63fccf1bbf1c752ef` |
| Pool1 AVAX call USD BS unlimited | `0x968C496267214368ca654315473e207269094d2d` | `0xd2a3bad325d8d75a6c6c53d3fc931a9ed6f08138cfc88873ec6b50fd2717973e` |
| Pool3 All Tiers USD put 7d | `0x24e2f34C2266A7A383175C27CF1452d83Ba7aBb9` | `0x03688305098475f05a768c99f7447293a8d0cecaa17f872d86292b9136a55239` |
| Pool2 / Pool4 (not used) | `0x173CA11...B987`, `0xb6Ff69...70318` | checked in preflight |

Explorers: https://snowtrace.io/address/0x6a165bA195D9d331b2A1C9648328d409aA599465 ·
https://snowtrace.io/address/0xcc57e143deE113B2d22f4b520BDFd2710E2B5C7E ·
https://snowtrace.io/address/0x968C496267214368ca654315473e207269094d2d

## Files
- `script/EX99Oddz.s.sol` — `OddzJitExecutor` (owner-only atomic `attack(a1,a3)` pulls USDC.e from owner, approves LP manager, adds liquidity Pool1+Pool3, unlocks 1125/1126/1127 in one tx; owner-only `exit()` requires `block.timestamp >= entryDay + premiumLockupDuration`, calls `getDaysActiveLiquidity(dayNow)` on both pools, removes both positions, transfers all USDC.e to owner) + `EX99Oddz` no-dependency Forge script + `OddzDryRunHarness`.
- `run.sh` — preflight + dry-run default + explicit-confirmation broadcast launcher.
- `submit.sh` — wrapper for `run.sh --broadcast`.
- `foundry.toml`, `unsigned_txs.json`, `calldata.txt`.
- Fork proof: `../evidence/OddzFork.t.sol` + `../evidence/fork_proof_final.log` (8/8 PASS at block 104003727).

## Environment variables (names only — never put secrets in files)
```
RPC_URL                 # reliable Avalanche C-Chain RPC (own node / paid endpoint recommended)
BROADCAST_RPC_URL       # optional private/own broadcast RPC (defaults to RPC_URL)
PRIVATE_KEY             # broadcast only; never set for --dry-run; read from env by script only
CONFIRM_BROADCAST       # must equal YES_I_UNDERSTAND for --broadcast
ALLOW_PUBLIC_RPC        # must equal YES_I_UNDERSTAND if broadcasting via default public RPC (no canonical private relay on Avalanche)
STAGE                   # attack | exit
EXECUTOR_ADDRESS        # required for STAGE=exit (printed in ExecutorDeployed log)
USDC_DEPOSIT_POOL1      # default 291520624 (291.520624 USDC.e)
USDC_DEPOSIT_POOL3      # default 204779376 (204.779376 USDC.e)
```

## Exact commands (from this `broadcast/` directory)
```bash
# 0. Fork test (optional; RPC must serve block 104003727):
#    cd .. && forge test --fork-url "$RPC_URL" --fork-block-number 104003727 --match-path evidence/OddzFork.t.sol -vv

# 1. Dry-run (default, no key, no broadcast; full local simulation):
export RPC_URL="<reliable Avalanche RPC>"
./run.sh --dry-run

# 2. Fund owner with >=496.30 USDC.e + ~0.03 AVAX for gas. Funding route:
#    Across SpokePool 0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5 (Ethereum) -> 0xFE9D541c92E4e90437C7152A00244886dE37a658 (Avalanche)
#    native USDC; swap to USDC.e via Kyber/Pharaoh LB; acquire AVAX via Relay 4.30 USDC -> ~0.7148 AVAX.
#    Then broadcast atomic attack (deploy executor + approve + atomic addLiquidity/unlock):
export PRIVATE_KEY="<env-only>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export BROADCAST_RPC_URL="<own/private Avalanche RPC>"    # or export ALLOW_PUBLIC_RPC="YES_I_UNDERSTAND"
./run.sh --broadcast --stage attack
# record EXECUTOR_ADDRESS from ExecutorDeployed log / snowtrace deploy receipt

# 3. At/after 2027-01-07T00:00:00Z (or entryDay+14d UTC boundary):
export EXECUTOR_ADDRESS="<deployed executor>"
./run.sh --dry-run --stage exit
./run.sh --broadcast --stage exit
```

## Preflight / abort conditions
- Chain id must be 43114 (both read and broadcast RPC).
- All 8 codehashes must match table; `premiumLockupDuration()==1209600`; `getOptionsCount()==1128`; options 1125/1126/1127 state `0 (Active)`; premiums 9607206 / 9091710 / 22229756; Pool1 active liquidity for event 1702425600 == 20388688; Pool3 for 1782864000 == 107007802.
- Attack: owner USDC.e balance >= deposit; executor reverts if option state/premium/token/lockup/active liquidity changed.
- Exit: `EXECUTOR_ADDRESS` must have code; `exit()` reverts if called before `entryDay + premiumLockupDuration` (1209600 s).
- Dry-run: script requires `PRIVATE_KEY` be unset (`DRY_RUN=1: unset PRIVATE_KEY`).

## Expected output
- Dry-run emits `DryRunResult(291520624, 204779376, 513168385, 16868385)` (payout includes principal+profit; profit 16.868385 USDC.e).
- Attack broadcast: `ExecutorDeployed(executor, owner, 291520624, 204779376)`; Snowtrace tx shows addLiquidity Pool1/Pool3 + unlock 1125/1126/1127.
- Exit broadcast: executor pays **513.168385 USDC.e** to owner (balance delta). LP manager USDC.e decreases by 16.868385 (721.984701 -> +496.30 deposit -> -513.168385 payout = 705.116316 per fork).

## Private mempool / ordering
- Avalanche C-Chain has **no canonical Flashbots Protect/MEV Blocker/builder relay**. Use your own/trusted RPC or validator-proximate endpoint; the atomic executor keeps addLiquidity+unlock inseparable.
- Execute as late as practical before **00:00 UTC** to minimize same-day dilution window and lock duration to day14 00:00 UTC.
- On Ethereum funding txs use Flashbots Protect `REDACTED` / MEV Blocker `https://rpc.mevblocker.io`.

## Rollback / exit plan
- If attack reverts, no deposit/principal moved (gas only). If options were unlocked earlier by someone else, preflight/executor reverts and you retain USDC.e.
- If exit reverts (RPC/gas/too early), wait until `entryDay + 1209600` and retry `exit()`; no deadline. If bridge/DEX exit fails after USDC.e is paid to owner, keep USDC.e on Avalanche and retry Kyber→Across/CCTP or CEX.
- Principal risk: LP manager is insolvent vs total oUSD supply (57,234 oUSD vs 721.98 USDC); use private submission and exit promptly at day14 to reduce chance of pre-existing oUSD holders draining LP USDC during the lock.
