# EX-249 Arable Protocol — Avalanche C-Chain (43114) — guarded broadcast package (GO maturity_gated)

**Verdict: GO (`maturity_gated`, confidence MEDIUM).** Permissionless `ArableVesting.release()` +
`RootDistributor.releaseToMember(Farming)` + Farming instantaneous LP reward accounting is live at
fresh Avalanche block **104,428,387** (`2026-12-30T05:40:48Z`, hash `0x8280712d...d7abef`).
The 14-day LP lock (TokenLocker `lockupDuration=1,209,600s` on pool0 and pool2) is the only gate.
Recommended combined pool0 (WAVAX-ACRE, alloc 165) + pool2 (USDT.e-ACRE, alloc 180) capture:
**448 USDC plan -> expected net ~$8.68 after bridge/DEX/gas/14-day 5% opportunity cost** (range
$8.68-$9.83 across quote snapshots); fork-verified profit **+2.15978 WAVAX** on 80.5078 WAVAX with
helper, and single-pool fork +1.52353 WAVAX on 88 WAVAX. Min capital **~$448.02** (fits $500).
Maturity: **T0 + 14 days = 2027-01-13T05:40:48Z** at pin (if executed later, add elapsed time).

## Addresses (Avalanche C-Chain, chain id 43114)
- ACRE `0x00EE200Df31b869a321B10400Da10b561F3ee60d` (owner renounced `0x0`; blacklist immutable false)
- WAVAX `0xB31f66AA3C1e785363F0875A1B74E27b85FD66c7`
- USDT.e `0xc7198437980c041c805A1EDcbA50c1Ce5db95118`
- Pool0 Pangolin ACRE/WAVAX `0x64694FC8dFCA286bF1A15b0903FAC98217dC3AD7` (45,068,657.478 ACRE / 8.414047 WAVAX)
- Pool2 Pangolin ACRE/USDT.e `0xB448A6772648DA6d16Ab0167484242e07AbF644E` (22,447,459.296 ACRE / 24.676129 USDT.e)
- TraderJoe WAVAX/USDT.e `0xeD8CBD9F0cE3C6986b22002F03c6475CEb7a6256` (deep swap route used by helper)
- ArableVesting `0xad1cDD8Fd63d21B39967222c9169735A7f5656CB` (paused false; releasable 201,487,916.455 ACRE)
- RootDistributor `0x842C14962E09FeA54eC9E320a8beE90aD8B32316` (Farming allocation 42/97)
- Farming v2 `0x598EBAC38cF211749b1277c9a34d217226A476Af` (paused false; totalAlloc 1093; distributable 0 before attack)
- TokenLocker `0x078310e7d6ada2A2dd7EEBee4fB04F4D199a65Fe` (lockSize 2075; no admin early release)
- StakingRoot `0xfBBd365BCb6eC0485036F3223717927d99EEDFAf` (ACRE 362,931.759 allocated to DStaking2 — separate one-shot vector)
- DStaking2 `0x2B49D8320a98f0e44415455e462701c6ed79CBeC` (5s lock, 10% commission)
- Explorer: https://snowtrace.io/address/0x598EBAC38cF211749b1277c9a34d217226A476Af

## Files
- `src/ArableJit.sol` — self-contained helper: pulls WAVAX, buys ACRE on pool0, swaps part to USDT.e
  on TraderJoe, mints LP0 + LP2, stakes both, calls `ArableVesting.release()` +
  `RootDistributor.releaseToMember(Farming)` + `claim(0)` + `claim(2)`, enforces `minReward`, sells
  all ACRE into pool0, requests 14-day withdrawals. `exit()` after unlock releases both locks, burns
  LP0+LP2, sells ACRE, swaps USDT.e back to WAVAX, sends all WAVAX to owner.
- `script/ArableJitScript.s.sol` — modes `PREFLIGHT` (default, read-only, no key), `ATTACK`, `EXIT`.
- `run.sh` — cast preflight checks paused flags / Farming distributable / vesting ACRE; dry-run
  default; broadcast requires explicit confirm and `PRIVATE_KEY`.
- `submit.sh` — refuses unless `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX249_GO_MATURITY_GATED`,
  `PRIVATE_KEY`, `RPC_URL` (and `ARABLE_JIT` for EXIT) are set.
- `tx_unsigned.json` — unsigned planning template (ATTACK/EXIT/REPATRIATE); no secrets.
- `foundry.toml` — solc 0.8.20, via_ir, no vendored libs.

## Exact commands
```bash
cd execution-campaign/reports/EX-249-arable-protocol-jit-reward-sniping/broadcast
export RPC_URL="https://avalanche-c-chain.publicnode.com"   # env name only
bash run.sh                                                 # dry-run preflight; no key read, no tx

# Funding (from Ethereum treasury, before ATTACK):
# 1) Ethereum: approve Across SpokePool 0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5 for 448 USDC,
#    deposit USDC -> Avalanche SpokePool 0xFE9D541c92E4e90437C7152A00244886dE37a658
#    (live quote: fee 66,164 units = $0.066164, output 447.933836 USDC, ~3s).
# 2) Avalanche: swap 447.133836 USDC -> WAVAX via Paraswap/Velora
#    (quote 80.50782374844203 WAVAX); swap 0.8 USDC -> WAVAX and unwrap to AVAX for gas.
# 3) Broadcast ATTACK (deploys helper, approves helper, calls attack with defaults):
# export PRIVATE_KEY="<from your own env>"
# CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX249_GO_MATURITY_GATED EX249_MODE=ATTACK bash submit.sh
# 4) After 14 days (unlockTime = attack block timestamp + 1,209,600s):
# CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX249_GO_MATURITY_GATED PRIVATE_KEY=<env> \
#   EX249_MODE=EXIT ARABLE_JIT=<helper address from ATTACK log> bash submit.sh
# 5) Swap returned WAVAX -> USDC via Paraswap; bridge USDC Avalanche->Ethereum via Across
#    (Avalanche SpokePool 0xFE9D... -> Ethereum SpokePool 0x5c7B...; live exit quote ~$1.28 fee,
#    7s, min not binding).
```
Env names only: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `EX249_MODE`, `ARABLE_JIT`,
`EX249_WAVAX_WEI`, `EX249_BUY_X_WEI`, `EX249_SWAP_U_WEI`, `EX249_MIN_RELEASE`, `EX249_MIN_REWARD`.
Defaults: WAVAX 80.50782374844203; buyX 30.69485211907002; swapU 4.774811146743015 WAVAX;
minRelease 200,000,000 ACRE; minReward 15,000,000 ACRE.

## Expected dry-run output
Preflight prints chainid=43114, vesting.paused=0, vesting.releasable_estimate ~current >200M ACRE,
root.releasableFarming=0, farming.distributable=0, farming.paused=0, farming.totalAllocPoint=1093,
ACRE.vestingBalance, plan wavax/buyX/swapU, and the dry-run note. No key read, no tx.
Fork proof: `../evidence/fork_arable_fresh.log` (tests PASS: live state, negative controls,
single-pool 88 WAVAX, combined pools, DStaking2, and the actual broadcast helper at
`evidence/fork_ArableFresh.t.sol`).

## Abort conditions
- chain id != 43114; vesting or farming paused; `RootDistributor.getReleasableAmount(Farming)` or
  `Farming.getTotalDistributableRewards() != 0` (someone already released/distributed); releasable
  backlog < `minRelease`; pool lockupDuration != 1,209,600s; claimed reward < `minReward` (helper
  reverts whole atomic tx, losing only gas); wrong `CONFIRM_BROADCAST`; missing key/RPC/helper;
  insufficient WAVAX balance/allowance. Preflight runs before broadcast.
- If a front-runner calls release()+releaseToMember before ATTACK, Farming distributable becomes
  non-zero and the helper reverts; if a front-runner only calls release() (leaving Root pending),
  helper's `release()` is a 0-transfer no-op and `releaseToMember(Farming)` proceeds normally.

## Private mempool / ordering
Avalanche C-Chain has **no canonical Flashbots Protect / MEV Blocker**; it uses validator gossip.
Mitigation: submit via a trusted private RPC, own node, or direct validator/relay endpoint if
available (bloXroute Protect Avalanche availability UNVERIFIED), single atomic helper tx, minReward
guard. Copycat risk is real (permissionless pool release): a searcher seeing deposit+release can
copy/front-run; with the atomic helper, any dilution makes `reward < minReward` and the entire tx
reverts, costing only gas (~$0.25). Do not send the bare `release()` separately; it would hand the
window to others. The 14-day lock prevents flashloan/atomic copycats from repaying loans.

## Rollback / exit plan
- ATTACK is atomic across both LP mints, stakes, release, releaseToMember, both claims, reward sale
  and both withdrawal locks: any guard failure reverts everything; only gas is lost.
- Once ATTACK succeeds, LP0+LP2 are in TokenLocker locks owned by the helper until `unlockTime`;
  there is no early unlock (TokenLocker enforces `block.timestamp >= unlockTime`; no admin bypass).
  At/after maturity call `exit()` (owner only); `releaseLock` then burn both LPs, sell ACRE into
  pool0, swap USDT.e back to WAVAX via TraderJoe, send all WAVAX to owner. If exit reverts (e.g.
  pool state extreme), locks remain and exit can be retried; ACRE/WAVAX/USDT.e are not recoverable
  via `recoverToken` until exit; other stray tokens can be recovered after exit.
- Worst case: tx revert = gas (~$0.25). If ACRE price -> 0 during 14-day lock at constant AVAX,
  surviving value is liquid reward sale + pool0 WAVAX leg + returned USDT ≈ $371 vs ~$447 principal
  -> loss ~$76 + gas/bridge; if AVAX also drops, larger mark-to-market loss on locked principal.
