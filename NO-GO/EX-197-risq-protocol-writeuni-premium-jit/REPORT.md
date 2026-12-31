# EX-197 — Risq Protocol — BSC

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:04:33Z / BSC block 141277452
**Dossier:** `extractables/conditional/EX-197-risq-protocol-writeuni-premium-jit.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Risq's `writeUNI` pool excludes `lockedPremium` from `totalBalance()`, so a new LP can `provide()`
at a stale NAV and, after anyone calls the permissionless `option.unlock(0)` on the long-expired
option 0, capture part of the 0.148590471161417012 UNI premium after the 14-day `lockupPeriod`.
The bug is still live at BSC block 141277452 (fresh state identical to the dossier pin 141133073),
but the entire extractable premium is only **$0.651 gross**, the pool locks capital for **14 days**,
and max local net after gas + 14-day opportunity cost is **$0.514** at x≈8.8 UNI. All-in from the
ETH treasury, after PancakeSwap V2 round-trip fees/impact and live LI.FI bridge quotes, the best
net is **$0.248** at x≈2.6 UNI. This is far below the $5 GO floor, so **NO-GO**; the package is
complete and reproducible.

## 1. Dossier re-derivation against live state

- Protocol: Risq Protocol, BSC chainId 56. Pool `writeUNI` `0x0a985cb13e44184405990c6eD0C717AaEcEd4666`
  (code size 9,287 bytes, verified source `RisqUNIPool`, solc 0.6.12), owner/options
  `0x602849036425F037eFE22C329b766A4af05c322e` (`RisqUNIOptions`), UNI token
  `0xBf5140A22578168FD562DCcF235E5D43A02ce9B1` (18 decimals).
- Fresh pin **141277452** (`0xf8f9c038d3ce26e86bedce0d02f41cc628ae7f80a0c0ce118d7b0fb1f85e0296`,
  timestamp 1798142673). Raw `eth_call` JSON is in `evidence/risq_live_state.json`.
  Live values: `totalSupply=1000e18`, `totalBalance=1e18`, `lockedAmount=1e18`,
  `lockedPremium=148590471161417012`, `availableBalance=0`, `lockupPeriod=1209600`,
  pool UNI balance = `1148590471161417012`. `options(0)` returns state `1` (Active), holder
  `0x2f3152b2DFd50EEB76A2e846FFcc30E01ba3F3A1`, strike `2648000000`, amount `1e18`,
  lockedAmount `1e18`, premium `148590471161417012`, expiration `1635607660`, type `1` (Put).
- Bug path (deployed source `evidence/risq_pool_source.sol` + `risq_option_source.sol`):
  `totalBalance() = token.balanceOf(this) - lockedPremium`; `provide()` mints
  `amount * totalSupply / totalBalance` before transferring UNI; `RisqUNIOptions.unlock(id)`
  is permissionless once `expiration < block.timestamp` and `state == Active`; it calls
  `pool.unlock(id)` (zeroes `lockedAmount`/`lockedPremium`). `withdraw()` requires
  `lastProvideTimestamp[msg.sender] + lockupPeriod <= block.timestamp`; `_beforeTokenTransfer`
  propagates the timestamp so transferring shares cannot bypass the lockup.
- Live state is unchanged from the dossier pin. Fork test at live block 141279052
  (`evidence/risq_live_fork_test.log`) confirms exact state and the x=1 exploit:
  profit `74295235580708506` wei UNI, immediate `withdraw` reverts, 14-day warp withdraw
  `1074295235580708506` wei UNI; measured gas 424,515 total (approve 56,721, provide 119,891,
  unlock 68,257, withdraw 95,646, 4×21,000 base). No upgrade/pause/admin guard blocks the path.

| Dossier claim (pin 141133073) | Live observation (pin 141277452) | Difference |
|---|---|---|
| totalSupply 1000e18; lockedPremium 148590471161417012; UNI balance 1148590471161417012 | identical at fresh pin | none |
| option 0 Active, expired 1635607660 | identical | none |
| x=1 profit 0.074295235580708506 UNI | fork test at 141279052: exact same 74295235580708506 wei | none |
| max at x≈98.07 UNI = 0.147090641924765411 UNI; net ~$0.628 after gas only | within $500 (x=114 UNI) profit 0.147298380107839472 UNI; gross $0.6452; local net after gas+14d opp $0.514 max at x≈8.8 | dossier sampled x≤100 fuzz and ignored DEX/bridge/opportunity costs |
| gas ~$0.0206 (909,700 gas) | measured logical gas 424,515 at 0.05 gwei = 0.00002123 BNB = $0.00970 | dossier included test overhead |
| "no flashloan possible" | confirmed impossible atomically; PCS V2/V3 UNI liquidity live, fee math tested on fork | clarified with exact lender/liquidity/fee math |
| other 28 BSC pools lockedPremium=0; Polygon/Avalanche 0 | fresh BSC 29 pools: only writeUNI nonzero; Avalanche fresh 4 pools 0; Polygon fresh 4 pools 0 | none |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → BSC**: live LI.FI route `LayerSwap`: 0.01 ETH → 0.0333861 BNB (fees $0.0456 +
  send gas $0.0319, ~24 s; `evidence/lifi_eth_bnb.json`); 0.345 ETH → 119.79688 UNI
  (fees $1.464 + gas $0.032, ~24 s; `evidence/lifi_eth_uni_max.json`). LayerSwap/LI.FI fee
  ≈0.277% + gas. For the x≈2.6 UNI optimum the all-in funded cost is **$11.49** (bridge,
  PCS V2 0.25% buy, impact). Gas token BNB comes from the same route or PCS swap.
  Fallback: CEX ETH→BSC withdrawal, deBridge/Stargate; fixed fees are larger.
- **BSC → ETH**: UNI→WBNB on PancakeSwap V2 pair
  `0x014608E87AF97a054C9a49f81E1473076D51d9a3` (0.25% fee; reserves at pin: 252.6031 WBNB /
  26,347.27 UNI, ~$115k depth) then WBNB→ETH bridge. Live LI.FI quote for 0.147 UNI:
  `0.000401736080514321 ETH` ($0.615) via KyberSwap+Across, fees $0.0302 + gas $0.015,
  ~8 s (`evidence/lifi_uni_eth.json`); for 0.074295 UNI: `0.0001634 ETH` ($0.250) via
  LayerSwap, fees $0.0753 + gas $0.0054, ~19 s (`evidence/lifi_uni_eth_small.json`).
  Fallback: CEX BSC-USDT/UNI withdrawal (KYC).
- **Net repatriated value**: all-in optimizer (`evidence/calculations.json`) gives max
  net **$0.248** at x=2.6 UNI after PCS V2 buy/sell fees+impact, ~0.30%+$0.032 bridge each way,
  BSC gas $0.0097, and 14-day 4% APY opportunity cost $0.0176. At x=114 UNI (≈$500) the
  round-trip PCS fee+impact alone exceeds the $0.645 gross profit (all-in net −$9.26). If
  capital is already on BSC and the 114 UNI principal is retained, the local cap is $0.514
  after gas/opportunity (x=8.8); still far below $5. Cross-chain fixed/fee costs are
  economically dominant.

## 3. Private mempool / front-running

BSC has no Flashbots Protect. Use **bloXroute BSC Private Tx** (protected
`eth_sendRawTransaction` to an env-authenticated endpoint; `PRIVATE_RPC_URL`) or **48Club
validator private submission**; never submit `provide` to the public mempool before
`unlock(0)` is ordered. A searcher who sees `provide` can call permissionless `unlock(0)`
first and close the stale-NAV window (profit becomes 0, principal recoverable after 14 days).
Mitigation: back-to-back private txs or an atomic helper doing `provide`+`unlock`
(deployment gas > profit), or simply abort if option 0 is unlocked. Copycat worst-case loss is
gas (~$0.01) plus 14-day opportunity cost on principal (no principal loss at post-unlock NAV).

## 4. Flashloan feasibility

Every hypothesis tested with live reads and an executable fork test
(`evidence/risq_live_fork_test.log`, `evidence/risq_live_state.json`):

1. **Atomic flashloan of required asset (UNI)**: PROVIDERS EXIST AND WERE QUERIED.
   - PancakeSwap V2 UNI/WBNB pair `0x014608E87AF97a054C9a49f81E1473076D51d9a3` holds
     **26,347.272607495801115340 UNI** at pin; flash-swap fee **0.25%** (`repay = amt*10000/9975+1`).
     For 1 UNI fee = 0.002506265664160402 UNI ($0.0110); for 100 UNI fee = 0.2506 UNI ($1.10)
     **exceeds the entire 0.14859 UNI premium**.
   - PancakeSwap V3 fee-500 pool `0xb02303818ad432dcc9a4860ae333238b29f6164f` holds
     1,334.71 UNI (flash fee 0.05%); fee-2500 pool `0x647d99772863e09f47435782cbb6c96ec4a75f12`
     holds 15,103.26 UNI (0.25%); fee-10000 pool holds 0.000527 UNI. For 100 UNI at 0.05%
     fee = 0.05 UNI, leaving <$0.43 — still less than $5.
   - Aave V3 BSC Pool `0x6807dc923806fE8Fd134338EABCA509979a7e0cB` (code size 1,933):
     `getReserveTokensAddresses(UNI)` reverts and `getConfiguration(UNI)` returns 0 —
     **UNI is not a listed Aave reserve**, no Aave flashloan.
   - Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8`: code exists, flash fee 0%,
     but **UNI balance = 0** at pin → no liquidity.
   - **Atomicity proof**: `withdraw` enforces `lastProvideTimestamp + 1,209,600 <= now`
     (`risq_pool_source.sol` L1289-1292). Fork test actually flash-borrows 1 UNI from the PCS
     V2 pair, calls `provide(1 UNI,1)` + `unlock(0)`, then attempts `withdraw` in the same
     callback: **withdraw reverts**, helper retains 1000e18 locked writeUNI shares, and must
     repay `1002506265664160402` UNI (0.002506266 UNI fee) from external prefund; helper UNI
     after = 0 while exploit proceeds remain locked. Therefore atomic flashloan is
     **impossible** regardless of provider liquidity.
2. **Acquisition-only flashloan**: borrowing UNI to provide still leaves UNI locked 14 days and
   cannot repay in the same tx; no reason to borrow when self-funded capital for x=1 is $4.39
   (under $500). Impossible atomically.
3. **LP/receipt/PT token flashloan**: writeUNI `totalSupply=1000e18` is an illiquid internal
   BEP20 with no DEX/lending market; `_beforeTokenTransfer` propagates the 14-day lock; burning
   borrowed shares to withdraw destroys the collateral and cannot repay the loan. Not feasible.
4. **Flashloan + collateralized loop**: no market accepts writeUNI as collateral; no loop.
5. **Non-atomic substitute**: self-funded UNI held 14 days is the only path; capital $4.39+
   (x=1), optimal all-in $11.49 (x=2.6); no bridge/loan product can finance $0.65 profit
   economically. `flashloan_feasible=false`, fee=0 (none used).

## 5. Minimum capital and loopability

- All-in x=1 UNI: fund 1 UNI via layer bridge/PCS ≈ $4.44 + BSC gas $0.0097 = **$4.45**
  (principal $4.39 + gas + bridge/swap costs). Fits $500 easily. Optimal all-in x=2.6 UNI
  requires **$11.49** funded, still under $500. Local BSC capital for x=8.8 optimum is ~$38.5.
- **Loopability: NO.** `lockedPremium` is one-shot; after `unlock(0)` it becomes 0 and all
  future provides are at fair NAV. Only one pool has nonzero premium; one loop maximum,
  `loops=0` (no repeat). Binding constraint is the fixed 0.14859 UNI premium and 14-day lock.

## 6. Maximum profit and siblings

- Optimizer (`evidence/calculations.json`): x=1 gross $0.3254, local net after gas $0.3157;
  x=8.8 local net after gas+14d opp **$0.5141** (local cap, principal retained on BSC);
  x=114 (≈$500) gross $0.6452 but local net after gas+opp is negative ($0.6355 − $0.7661 opp);
  all-in ETH-treasury optimum x=2.6 net **$0.2485** after costs+opp. Theoretical hard cap =
  0.148590471161417012 UNI = **$0.6509 gross**.
- Siblings (`evidence/risq_live_state.json`, `risq_siblings_polygon_avalanche.json`):

| Target | Chain | Address | TVL / lockedPremium | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Risq writeUNI pool | BSC | 0x0a985cb13e44184405990c6eD0C717AaEcEd4666 | 1.14859 UNI balance; lockedPremium 0.148590 UNI | max $0.651 gross / $0.514 local net | LIVE, fork-proven | risq_live_state.json; fork log |
| Other 28 BSC Risq pools | BSC | list in risq_live_state.json | lockedPremium = 0 each (fresh pin 141277452) | $0 | no premium to capture | risq_live_state.json |
| Risq Polygon pools (4) | Polygon | 0x5454…3422, 0x5D6e…Fd4E, 0x6249…5a6F, 0x7095…87C2 | lockedPremium = 0 at fresh block 99626408 | $0 | no premium | risq_siblings_polygon_avalanche.json |
| Risq Avalanche pools (4) | Avalanche | same 4 addresses | lockedPremium = 0 at fresh block 104004388 | $0 | no premium | risq_siblings_polygon_avalanche.json |
| Other Risq contracts (29 staking, options, vesting, bonding curve, RISQ token BUSD 300.88) | BSC | address family | no unprivileged path (dossier recon; locked BUSD stuck) | $0 | no sibling path | dossier recon; recon/state_full_bsc.json |

- Duplicate/overlap check: `pocs/INDEX.csv`, `extractables/`, and prior `EX-01…EX-83`
  reports contain no other Risq writeUNI stale-premium entry; only this dossier matches.
- Cap: total locked premium across all chains = 0.14859 UNI (~$0.65); exit liquidity
  (PCS V2/V3) is ample (>26k UNI) but fixed bridge/opportunity costs dominate.

## 7. Timing, locks and maturity

- No oracle/epoch wait: option 0 expired 1635607660 (2021-10-30) and is Active; `unlock(0)` is
  permissionless now. Any third party can unlock before `provide`, making profit zero; order
  `provide` before `unlock` in private/atomic sequence.
- Lock: `lockupPeriod = 1,209,600 s` (**14 days**). If `provide` occurs at pinned timestamp
  2026-12-24T20:04:33Z, earliest `withdraw` is **2027-01-07T20:04:33Z** (maturity_days=14).
  No bypass: `_beforeTokenTransfer` copies `lastProvideTimestamp` on transfer; no secondary
  market/early-exit exists. Carry cost at 4% APY on $4.39 (x=1) ≈ $0.0067; on $500 ≈ $0.77,
  which exceeds max profit at that size.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: option already unlocked / pool state changed / lockupPeriod changed | M | H | Preflight checks option state==1, lockedPremium==148590471161417012, lockupPeriod==1209600; re-run before broadcast | Profit zero if already unlocked; principal safe after 14d |
| Smart contract: writeUNI transfer/lock accounting or rounding blocks withdraw | L | M | Fork-proven withdraw path; test at fresh block 141279052 | Dust rounding only |
| Market: UNI price falls during 14-day lock; 4% APY opportunity cost | H | M | Small x=1 keeps carry low; still max <$5 | Real net lower or negative at large x |
| Execution: public mempool searcher calls unlock(0) before provide | M | H | Private bloXroute/48Club ordering or atomic provide+unlock; abort if state!=1 | Profit becomes 0, lose gas |
| MEV/copycat: someone submits provide/unlock first | M | M | Single private sequence; small size; no public mempool | Zero profit / gas loss |
| Bridge: LI.FI/LayerSwap/Across failure, minimum or fee change | M | H | Live quotes; fallback CEX; all-in cost already kills GO | Cannot repatriate profit economically (<$0.25 net) |
| Regulatory/legal: CEX KYC/sanctions, token/DeFi restrictions | M | L | Use on-chain route; compliant jurisdiction; no CEX needed at this size | Operational friction |
| Counterparty/admin: owner can set lockupPeriod/upgrade or unlock option | L | H | On-chain state immutable in short window; owner is deployer EOA; monitor | Admin could close stale NAV |
| Token behavior: UNI BEP20 blacklist/pause or PCS liquidity migration | L | M | Standard Binance-Peg UNI; deep PCS pairs; verify codehash | Standard token risk |
| Worst-case loss | — | M | Worst case = gas (~$0.01) + 14-day opportunity (~$0.007 at x=1) + possible price drift on principal $4.39; if using private path no principal loss beyond UNI price move | ≤ ~$0.02 + UNI exposure |

## 9. Execution package

Files in `broadcast/`: `README.md`, `run.sh`, `submit.sh`, `foundry.toml`, `remappings.txt`,
`src/RisqJitBroadcast.s.sol`, `unsigned_txs.json` (plus vendored `lib/forge-std`, unlisted).
`src/RisqJitBroadcast.s.sol` reads `PRIVATE_KEY`/`RPC_URL` from env, enforces chainId 56,
validates pool/option state, supports `ACTION=enter` (`approve`, `provide(x,1)`, `unlock(0)`)
and `ACTION=exit` (`withdraw` after lockup). Default mode is dry-run (`./run.sh --dry-run`);
broadcast requires `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, `RPC_URL` via `./submit.sh --broadcast`.
Exact commands and expected dry-run output are in `broadcast/README.md`; dry-run log in
`evidence/risq_broadcast_dryrun.log`:
`provided UNI wei 1e18 / minted shares 1000e18 / unlocked premium 148590471161417012`.
Private-mempool submission: set `PRIVATE_RPC_URL` to bloXroute BSC protected endpoint or use
48Club private route; `run.sh` uses it when set. Rollback: if `provide` lands but `unlock`
fails, call `unlock(0)` or withdraw principal after 14 days; if someone unlocks first, abort
and do not provide.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** The stale-NAV bug is real and live (fork-proven), but the total extractable
value is capped by one 0.148590471161417012 UNI locked premium = **$0.6509 gross**. Best local
BSC net after gas + 14-day opportunity cost is **$0.514** (x=8.8); best all-in from the ETH
treasury after bridge/PCS round-trip fees+impact and opportunity is **$0.249** (x=2.6);
atomic flashloan is impossible (fork-proven lockup), and the path requires a 14-day capital
lock. This is far below the $5 minimum and fails economics/repatriation tests. What would
change the verdict: a much larger lockedPremium sibling (none live across BSC/Polygon/Avalanche),
a removal of the 14-day lock or an external protocol paying for writeUNI before maturity, or
gas/opportunity effectively zero with no bridge need (still capped at $0.65 < $5).

## 11. Evidence index

- `evidence/risq_live_state.json` — raw pinned block 141277452 reads, code sizes/hashes, state,
  provider balances/liquidity, BSC sibling lockedPremium scan.
- `evidence/risq_pool_source.sol`, `evidence/risq_option_source.sol` — verified BSCScan source
  (`RisqUNIPool`, `RisqUNIOptions`).
- `evidence/risq_live_fork_test.sol`, `evidence/risq_live_fork_test.log` — fork test at live
  block 141279052: state assertions, exploit x=1, optimizer, PCS V2 flashloan lock proof.
- `evidence/risq_siblings_polygon_avalanche.json` — fresh Polygon block 99626408 and Avalanche
  block 104004388 reads (all lockedPremium=0).
- `evidence/calculations.json` — exact arithmetic, gas, all-in optimizer, opportunity cost.
- `evidence/lifi_eth_bnb.json`, `lifi_eth_uni_max.json`, `lifi_uni_eth.json`,
  `lifi_uni_eth_small.json` — live LI.FI bridge/exit quotes.
- `evidence/risq_broadcast_dryrun.log` — dry-run execution output.
- UNVERIFIED: none material; Polygon/Avalanche RPCs read at fresh blocks; BSC public RPC is
  non-archive so historical block 141133073 state was taken from dossier + fresh 141277452 and
  fork at 141279052 showed identical values. CEX tier fees not quoted (fallback only).
