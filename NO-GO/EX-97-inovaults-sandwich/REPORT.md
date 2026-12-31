# EX-97 — InoVaults — Cronos (chainId 25)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:22:01Z / block 113836948 (`0xa938ce558d2b29e7756a4681309c687339d564c530cbe20c2964e7f158df702b`)
**Dossier:** `extractables/conditional/EX-97-inovaults-sandwich.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The deployed InoVaults market bug is real and live: `NftMarketStockUpgradeable` at
`0x681CbdC19d25705A03E71D431CC47693c69f0299` (impl `0x36EFd0…`, codehash `0x4bd9cbbb…3bac`) has
`marketFloorBps() == 0`, adapter `0x5FE01cae…21bd4`, `stockPaused == false`, and the active round-15
vault buys `CANDY` with `minOut = 1` when a front-run displaces the reference pair. However, the trigger
is an authenticated pending ticket prefix (`validated < lastSeq` plus `answeredUpTo >= through`) that
requires an off-chain `NftPlayAuthorization` signature and a `LOCK_SIGNER` checkpoint signature. At the
fresh pin **all 17 rounds have `validated == lastSeq`; pending count = 0** and neither signer is forgeable
or permissionlessly callable. **Expected net now = $0.00.** Conditional on a future 75-ticket pending prefix
(fork-simulated with cheatcode state, not live), max net is **$116.30** using a $500 budget + 450 USDC VVS
flashloan; minimum executable capital with flashloan is **$2.03**. Because a victim/keeper action is required
and cannot be forced, the verdict is **NO-GO / no_go**.

## 1. Dossier re-derivation against live state

Live reads are in `evidence/live_state_full_pin_113836948.json`, `evidence/liquidity_and_pools_pin_113836948.json`,
`evidence/gates_and_auth_pin_113836948.json`, and `evidence/fork_tests.log`.

| Item | Live value at block 113836948 | Status |
|---|---|---|
| Chain id | 25 (Cronos) | confirmed from `eth_chainId` |
| Market proxy / impl slot | `0x681C…0299` / `0x36EFd0ade5d76D86639D25667749623AF0C2866D` | EIP-1967 slot verified; impl codehash `0x4bd9cbbb0a6d843ad7ba9d77e28bbb6cc1d7c0912fede53d322cbb86c3be3bac` (code 15,018 bytes) |
| Game proxy / impl slot | `0x750D…7a51` / `0x1c6d6f18eb34ae3868b5730ed31475513ed8e953` | verified; `deactivated=false`, `paused=false` |
| Escrow proxy / impl slot | `0x4253…aFa` / `0x77b1c3a0a4736e0be626531eeb6e7cd87cecce30` | verified |
| Vault proxy / impl slot | `0x0F7A…77B4` / `0x8d64831e93915ed53d87ef859892284afbf942f9` | verified; impl codehash `0x4f7930…cfba` in source metadata |
| `marketFloorBps()` | `0` | bug live |
| `ADAPTER()` | `0x5FE01caeE2389c9D71ee0F7b26a938167cf21bd4` | live (old fallback `0x53776d…` still has code) |
| `stockPaused()` / `stockMaxUsdc` | `false` / `1,000,000,000` (1,000 USDC) | live |
| `stockOf(CANDY)` / `stockOf(XTC)` / `stockOf(INO)` | `386,075.8940309544` / `1,827,205.875828488` / `6,899,084.718406276` | token units (18 dec) |
| Game `vaultCount` / `seriesCount` | `17` / `6` | live |
| Round 15 escrow `(last, validated, cash, closed)` | `(25, 25, 0, false)` | **no pending prefix** |
| Round 14 escrow | `(11, 11, 0, false)` | no pending prefix |
| Rounds 16/17 escrow | `(0,0,0,false)` | Ready, no tickets |
| Rounds 1-13 | all `validated == lastSeq`; closed where cash=0; round 2 closed with 2.18 USDC refundable suffix | no extractable pending prefix |
| `markedValue(15)` / `markedValue(14)` | `34,733,369` / `36,277,663` raw USDC | `$34.733369` / `$36.277663` |
| `maxBatch(15)` | `5` codes per purchase | NftGameViews `maxBatch(uint64)` verified |
| `LOCK_SIGNER` | `0xa11dfa8592d7bb5c18f3eeb62e4695b269dbabc6`, `eth_getCode = 0x` (EOA) | signature gate |
| `PLAY_AUTH` authorizers A/B | `0xbe0c0a895005dfc40d035784a3b0d2d9e630060d` (both), code `0x` | signature gate |

**Bug path re-derived from deployed source/disassembly:** `NftGame.processValidated(round, through)` (any caller)
calls `NftTicketEscrow.releaseValidated`, which requires `through > escrow.rounds(round).validated` and
`through <= lastSeq` (and `through <= answeredUpTo` in game storage). `NftRoundVault.fundTickets` then
calls `NftVaultInvest.invest`, which calls `NftMarket.convert`; `NftMarketStockUpgradeable._execute()` computes
`_referenceInPlace(...)` and, if the reference V2 pair spot is displaced >2% from TWAP (front-run), returns 0
and falls into `_atMarket()` with `minimum = 1` because `marketFloorBps == 0`. The vault then swaps USDC into
the prize token at the manipulated price (`minOut=1`). The same `processValidated` path is present in the
current implementation; `playMany` requires a valid EIP-712 `NftPlayAuthorization` signature and
`submitCheckpoint` requires `LockMessages.checkpointDigest` signed by `LOCK_SIGNER` (`_verify` checks exact
`ecrecover` signer). Neither signature can be manufactured from public state.

**Dossier vs live difference table**

| Dossier claim | Live observation | Difference / resolution |
|---|---|---|
| `pocs/INDEX.csv` and assignment list chain **Avalanche**, pinned 105998125 | Dossier body and every contract/address are **Cronos chain id 25**; `eth_chainId=25`; Avalanche has no these proxies | INDEX/assignment chain label is wrong; live target verified Cronos |
| Current state at block 113616595: no pending prefix, `stockOf(XTC)=1,909,931.9233`, `stockOf(CANDY)=386,075.8940`, floor 0 | At block 113836948: no pending prefix, `stockOf(XTC)=1,827,205.8758`, `stockOf(CANDY)=386,075.8940`, floor 0 | Same decisive state; XTC stock moved by `-82,726.0475` tokens; no trigger |
| Recent PoC at block 112984658: 20 USDC front -> final `22.798779` (profit `2.798779`), control loss `0.547080`? | Independent fork re-run at same block/hash via archive RPC: final `22.630307` (profit `2.630307`); control final `19.733399` (loss `0.266601`); stock unchanged | Conclusion (bug/profit) confirmed; our measured profit is `0.168472` USDC lower and control loss differs; report uses our re-derived number |
| Conditional timing gate: requires pending authenticated prefix; no pending at 113616595 | Confirmed at 113836948: 0 pending prefixes across 17 rounds; signer EOAs verified | Confirmed; cannot manufacture trigger |

## 2. Cross-chain funding and repatriation (ETH treasury)

All figures are live at 2026-12-24 (ETH $1,530.71, CRO $0.03265642, USDC $0.999739 from CoinGecko).
Evidence: `evidence/symbiosis_forward_500_usdc.json`, `evidence/symbiosis_forward_2_usdc.json`,
`evidence/bridge_quotes_symbiosis.json`, `evidence/relay_cronos_chain_config.json`, `evidence/calculations.json`.

- **ETH/Ethereum -> Cronos:** Primary Relay route (chain 25 listed in `https://api.relay.link/chains`;
  native USDC `0x3D7F2C478aAfdB65542BCB44bCeeC05849999d2D` `supportsBridging=true`; `baseFees.deposit=0 bps`,
  `baseFees.withdrawal=1 bps`; native CRO `withdrawalFee=25 bps`, USDC.e withdrawal 50 bps / deposit 10 bps).
  Relay solver quote requires an API key and is **UNVERIFIED**; budget $0.50 solver spread.
  **Verified live fallback (Symbiosis API):** 500 USDC Ethereum -> `499.105312` USDC.e Cronos
  (`fee 0.25 USDC`, `priceImpact -0.07%`, `estimatedTime=24` API units, `0xA0b8…` -> `0xc212…`), then
  VVS V3 fee-100 pool `0xe3842941fea3ea1490696ab74640e263101da629` (USDC/USDC.e; 447,387 USDC and 542,455
  USDC.e balances) quote `499.105312 USDC.e -> 498.649972 USDC` (loss `$0.45534`). For 2 USDC: Symbiosis
  outputs `1.498621` USDC.e (`fee 0.25 USDC` fixed; price impact `-0.07%`). Gas token CRO: swap ~0.5
  native USDC via VVS V2 USDC/WCRO pair `0xB2C5…4cfDB` (472.617 USDC / 14,390.087 WCRO) -> ~15 CRO (~$0.49),
  enough for ~8M gas (3.03 CRO = $0.099 at 378.75 gwei); unwrap WCRO.
- **Cronos -> Ethereum:** Relay native USDC `0x3D7F…` `withdrawalFee=1 bps` (0.01% = $0.0107 on $107.39)
  + solver spread **UNVERIFIED** (budget $0.50), ETH treasury recipient + Ethereum destination gas.
  Symbiosis reverse USDC.e -> Ethereum USDC failed with `400 Amount is too high` at 100, 50, 10 USDC
  (open-ocean reverse capacity < $10; not usable for >$10 profits). Fallbacks: Relay native USDC (preferred),
  Kraken CRO/USD (CRO asset enabled, CROUSD tick 5, order min 130 CRO / $0.5; withdrawal network fee on Cronos
  **UNVERIFIED**), or split small Symbiosis (<$10) + CEX. Bridge failure modes: solver/relayer downtime,
  route cap, wrapped-token confusion (USDC.e vs native USDC), confirmation delay.
- **Net repatriated value:** using the budget-maximizing path: 500 Ethereum USDC -> 498.649972 native USDC;
  + 450 flashloan -> 948.649972 front; fork-interpolated gross `+119.694364`; repay `451.354063` (fee
  `1.354063`); Cronos gas `$0.098949`; end native USDC `616.8913`; Relay base 1 bp `$0.0617` + solver buffer
  `$0.50` + ETH funding gas `$0.0260` -> final `616.3036`; **net +$116.3036 vs $500**. For the minimum-capital
  flash-only path (2 USDC bridge: 1.498621 USDC.e -> ~1.49 native; + 450 flash): net ≈ `$107.2` after
  `$0.099` gas, `$0.011` Relay base, `$0.50` solver buffer, `$0.026` ETH gas (**conditional only**; not live).
- **Minimum funding:** $2.03 all-in (2 USDC bridge + $0.026 Ethereum gas) suffices to obtain Cronos gas and
  combine with a 450 USDC flashloan; **no** capital shortfall vs the $500 wallet budget. The current live
  trigger is absent, so actual spend now should be **$0**.

## 3. Private mempool / front-running

Cronos EVM (chain id 25) has **no verified public private mempool/relay**. Flashbots Protect, MEV Blocker,
Merkle and Titan are Ethereum-only; bloXroute/Relay do not document a Cronos private tx endpoint. The package
submits directly to `RPC_URL` (prefer own/trusted Cronos validator or a private validator RPC if the operator
has one); there is no public explorer submit. Mitigation: the entire sequence (front-run swap, `processValidated`,
back-run swap) is in **one atomic transaction** via `InoAttack.attack`. A copycat who sees the pending tx in
the public mempool can copy the calldata and land first; our tx then reverts (`processValidated` already
processed/through, or swap state changed) and loses only gas (~$0.10), while the copycat captures the profit.
Because the condition is absent at the pin and profits require a rare pending prefix, residual MEV risk is
`M/H` on upside, `L` on principal (atomic revert). Any copycat can observe `validated<lastSeq` in public state
after a checkpoint; keep monitoring/off-chain to yourself until broadcast; no public private relay exists.

## 4. Flashloan feasibility

All arithmetic and fork proofs are in `evidence/calculations.json` and `evidence/fork_tests.log`.

1. **Atomic flashloan of required asset (USDC):** verified feasible via **VVS V2 USDC/WCRO pair
   `0xB2C5CA2ca47cc26575aC89EDc15CA4Af5744cfDB`** (`token0=USDC`, reserve `472,616,999` raw = `472.616999 USDC`
   at pin; reserve WCRO 14,390.087; VVS `VVSPair` source verified: `swap` calls `vvsCall`, fee `3/1000 = 0.30%`).
   Exact path: `pair.swap(450e6, 0, attacker, data)` -> `vvsCall` performs front swap, `processValidated`,
   back swap, transfers `450 * 1000/997 + 1 = 451.354063 USDC` back; fee `$1.354063`. Fork proof at historical
   block 112984658: borrow 20 USDC -> repay `20.060181`, net `+2.570126 USDC` after fee (matches own-capital
   `+2.630307 - 0.060181`). Fork proof at pin 113836948 with synthetic 75-ticket pending state: borrow 450 ->
   net `+107.390950` after fee (matches `108.745013 - 1.354063`). Provider alternatives checked: V3
   USDC/WCRO fee-500 pool `0xdfb44…` holds 4,814.78 USDC / 2.77M WCRO but the route swaps through the same
   pool and Uniswap V3 `flash` locks it (`LOK`) -> cannot flashborrow and swap the same pool; V3
   USDC/USDC.e fee-100 pool `0xe384…` has 447,387 USDC but is native-USDC/USDC.e, not the route's WCRO leg,
   and requires USDC.e acquisition; V2 USDC/USDC.e has no pair; V2 USDC/USDT pair `0xc27a…` has only
   `2683` raw USDC (dust). No verified Aave V3/Balancer V2/Morpho/Euler deployment was found on Cronos in
   the checked live route/listed protocols; they are not relied on. **Feasible.**
2. **Acquisition-only flashloan:** the same 450 USDC VVS flash swap is acquisition-only (no upfront USDC);
   borrowed USDC buys CANDY in the front leg, victim vault buys CANDY, back leg sells CANDY for USDC and
   repays principal+fee in the same tx; fork-proven above. Gross `108.745013` at 450 front after fee `1.354063`.
3. **LP/receipt/PT token flashloan:** not applicable — CANDY/XTC/INO are plain ERC-20s, the route uses
   VVS V2/V3 pool tokens only as swap assets; there is no receipt/PT token required, and the VVS pair LP
   token is not an input to `processValidated`. No flash-mint function exists on these tokens.
4. **Flashloan + collateralized loop:** no loop/collateral venue needed or used; the trade is one-shot per
   pending prefix and looped ticket purchases require `NftPlayAuthorization` signatures, so not loopable.
5. **Cross-chain / non-atomic substitute:** atomic flashloan works only inside the same tx as
   `processValidated`; if the trigger were a natural pending prefix observed in state (not forced), funding can
   be pre-positioned via the Symbiosis/Relay bridge and attack submitted atomically—no cross-chain flashloan
   substitute is needed because the VVS pair supplies same-chain USDC. Since the trigger itself cannot be
   manufactured (LOCK_SIGNER/PLAY_AUTH signatures), there is no non-atomic way to force a pending prefix.
6. **Final determination:** **feasible** (conditional on an unforceable gate), fee `$1.354063` for 450 USDC;
   capital is not dust for the max path, but the flash-only path needs only ~$2.03 for gas/bridge. In
   `verdict.json`: `flashloan_feasible=true`, provider VVS pair, `flashloan_fee_usd=1.354063`.

## 5. Minimum capital and loopability

- **All-in minimum capital (flashloan path):** `$2.03` (2 USDC bridge via Symbiosis -> 1.498621 USDC.e ->
  ~1.49 native USDC, swap ~0.5 USDC to ~15 CRO for gas; $0.026 Ethereum funding gas; flashloan principal
  requires no collateral; flash fee paid from back-run proceeds). **Fits $500 budget** (shortfall $0).
- **All-in max-profit capital (conditional):** `$500` wallet budget gets `498.649972` native USDC after
  bridge+V3 conversion; adding 450 flashloan gives `948.649972` front; gross `+119.694364`, flash fee
  `1.354063`, gas/fees as §2 -> net `+$116.3036` vs $500. If using only own capital (no flash), 480 USDC
  front needs ~$483.5 all-in and yields `+$109.973215` gross; flash+own mix dominates.
- **Fits $500?** Yes for both minimum (`$2.03`) and maximum (`$500` budget); no shortfall at pin.
- **Loopability:** **not loopable** (`loopable=false`, `loops=0`). Each extraction consumes the current pending
  authenticated prefix; a new prefix requires new authorized ticket purchases and a new `LOCK_SIGNER`
  checkpoint. At pin there are zero pending prefixes. Per-prefix conditional profit (fork simulation, actual
  `processValidated` path): 1 ticket `+0.466053` at 20 front; 5 tickets `+3.130451` at 20 / `+3.735638` at 40;
  20 tickets `+7.697098` at 20 / `+15.789427` at 80; 75 tickets `+24.095200` at 20 / `+109.973215` at 480 /
  `+119.711922` at 950. Stop condition: `codesLeft` reaches 0 or no pending prefix; decay when ticket batch
  size falls; once `marketFloorBps != 0` or stock is used the path stops.

## 6. Maximum profit and siblings

Live state caps and fork-tested conditional profit at pin 113836948:

| Round / series | Chain / address | Prize / stock | Escrow state (last/validated) | Live extractable now | Conditional max (if pending) |
|---|---|---|---|---|---|
| Round 15 / series 6 (Active) | Cronos — market `0x681C…0299`, vault `0x0F7A…77B4` | CANDY; stock `386,075.894`; CANDY/WCRO V2 pool `5,190,712.381 CANDY / 6,650.354 WCRO` (~$432) | `25/25`, cash 0, closed false | **$0** | 75-ticket prefix: gross `+119.694`, net **$116.30**; 480 USDC front `+109.973` |
| Round 14 / series 1 (Active) | same market/vault | INO `0x025f…8207`; stock `6,899,084.718` | `11/11`, cash 0 | **$0** | same layout; no pending prefix; untested exact size (UNVERIFIED) |
| Round 16/17 (Ready) | same | CANDY | `0/0`, cash 0 | **$0** | not active until sealed; no tickets |
| Rounds 1-13 | same | historical / settled | all `validated==lastSeq`; closed where empty | **$0** | none |
| Oasis Sapphire `VaultLock` + USD rewards family | `0x4caB…`, `0x7ba8…`, `0xab40…`, `0xeC3a…`, `0x89e1…` | ~$838 reserves, liabilities ~$10.8 | audited in dossier | **$0** | no unprivileged extraction found; claim signatures/roles block |

**What caps total:** exit depth is thin: V2 CANDY/WCRO reserves `$432` total (6,650 WCRO = ~$217) plus V3
USDC/WCRO active liquidity `$4,814.78` USDC side; reverse quote at 800 USDC front is only ~`62.97 USDC` if
no victim (control loss ~1.3%), and with the maximum 75-ticket victim batch profit rises but is capped by
victim ticket capital (75 × 3.5 = 262.5 USDC; vault current 80% = 210 USDC invested) and the VVS pair flash
reserve 472.617 USDC (max borrow 450), plus wallet budget. Fork-tested large fronts: 480 -> `109.973215`,
500 -> `110.720007`, 600 -> `113.779290`, 800 -> `117.761104`, 950 -> `119.711922`; beyond ~950 requires
more own capital than the $500 budget and flash liquidity is exhausted. **Sibling/duplicate check:** DefiLlama
`/protocol/inovaults` shows only `Cronos` (TVL `$800.62`); dossier lineage scanned deployer nonce 0..5484
(108 contracts on Cronos + one Oasis Sapphire `VaultLock` at nonce 36) and found no other chain; `pocs/INDEX.csv`
has no other InoVaults target (the chain label “Avalanche” there is wrong; no duplicate EX). No overlap with
EX-83 etc.; `extractables/.../EX-114` mention is unrelated (Astro).

## 7. Timing, locks and maturity

- **Exact gate:** `NftGame.processValidated(round, through)` succeeds only when `TICKET_ESCROW.rounds(round)`
  has `validated < through <= lastSeq`, `through <= GameLayout.vaults[round].answeredUpTo`, and round status
  is Active/Opened; `submitCheckpoint` only accepts a valid `LockMessages.checkpointDigest` signature from
  `LOCK_SIGNER` (`0xa11dfa…abc6`, EOA) and `playMany` only accepts EIP-712 `PlayAuthorization` signatures from
  authorizer `0xbe0c0a…060d` (EOA). At pin every round has `validated == lastSeq` (0 pending). **No fixed
  timestamp/epoch/report date exists and the gate cannot be manufactured permissionlessly**; it requires an
  external ticket purchase + lock checkpoint signature (victim/privileged action).
- **Locks >24 h / maturity:** none; no maturity date (`maturity_days=0`, `maturity_date=""`). The only wait is
  monitoring for natural pending prefixes; historical examples were short-lived (block 105,998,125 pending
  -> tx 105,998,126; recent 112,984,658 pending -> tx 112,984,700). Do not classify as maturity_gated because
  no deterministic maturity is known and victim action cannot be forced.
- **How to be first:** no public private mempool; configure own Cronos node/validator RPC, monitor
  `TICKET_ESCROW.rounds(round)` and `submitCheckpoint`/`processValidated` events, then submit the single
  atomic `InoAttack.attack` tx in the block after checkpoint before a keeper processes; or sandwich a pending
  `processValidated` tx with a high-tip atomic bundle if mempool visible. If no pending prefix, do nothing.
- **Execution calendar (conditional):** T0 = monitor (now no event) -> T1 = authorized ticket purchases /
  `submitCheckpoint` lands (external) -> T2 = pending prefix exists, call `InoAttack.attack(round, through,
  frontIn, tokenOut)` atomically -> T3 = same tx back-run + repay flashloan -> T4 = repatriate USDC via
  Relay/Symbiosis (minutes) or hold USDC. If no T1/T2 occurs, no execution.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Gate absent: no pending authenticated prefix; requires LOCK_SIGNER + PLAY_AUTH EOA signatures | H | H | Monitor only; do not broadcast at pin; abort preflight when validated==lastSeq | Cannot manufacture; NO-GO blocker |
| Smart contract upgraded / paused / floor changed / adapter changed | L | M | Preflight checks codehash, impl slot, floor 0, adapter `0x5FE0…`, `deactivated=false`; abort on mismatch | Upgradeable proxy / SAFE can change at any time |
| Atomic exploit reverts (processValidated through>answeredUpTo, no profit, route failure) | M | L | Single atomic tx; run fork simulation first; NoProfit and BadState guards; only gas lost (~$0.10) | RPC/ordering failure costs gas |
| Market / thin liquidity / exit slippage / price moves | H | H | Fork-simulated sizes against live reserves; cap front at 450 flash/≤$500; back-run is atomic; reverse quote checked | CANDY/WCRO pool only ~$432; large front or victim size shifts can flip profit to control loss (-$0.26 on 20 control) |
| MEV / copycat / front-running (no private mempool on Cronos) | M | H | One atomic tx; own/validator private RPC if available; low-profile; if copycat lands first our tx reverts (loss = gas) | Public mempool copy can steal upside; no public private relay |
| Bridge / funding route failure or cap (Relay quote unverified; Symbiosis reverse cap <$10) | M | M | Use small $2 funding for flash path; Relay native USDC base fee 0/1 bps; fallback Kraken CRO/USD or split; test small amount | Solver spread/time unknown; stuck funds possible up to $500 if own-capital path |
| Regulatory / legal / sanctions / exchange KYC | M | M | Self-custody DEX/bridge; no KYC on Cronos bridge; small size; not legal advice | Jurisdiction may restrict tokens/venues |
| Counterparty/admin: upgradeable proxies, SAFE `0x64e7…`, off-chain LOCK_SIGNER / authorizer | M | H | Verify hashes/roles at pin; abort if changed; no reliance on admin | Admin can pause/deactivate/replace adapter; signer can be compromised |
| Token behavior / non-standard ERC20 (fee-on-transfer, blocklist) | L | M | USDC/CANDY/XTC verified standard balances; preflight checks actual balance deltas; atomic revert | USDC issuer freeze/blacklist could block |
| Worst-case loss (own-capital path bridge + trade fails / assets stuck) | M | H | Flash-only path limits principal at risk to ~$2.03 funding + gas; use $500 only if willing to lose it; stop if preflight fails | Max $500 principal + fees at risk; flash path max loss ~$2.03 + gas |

Worst-case loss: if using the max own-capital path, up to **$500** could be stuck on Cronos/bridge or lost to
market/contract failure; using the flash-only path, on-chain loss is gas (~$0.10) + bridge/funding (~$2.03) if
the transaction reverts or cannot execute, and the $2 funding remainder can be swapped/left. No leverage/lock.

## 9. Execution package

`broadcast/` is self-contained (Foundry 1.10+, no forge-std dependency):

- `src/InoAttack.sol` — `attack(uint64 round, uint64 through, uint256 frontIn, address tokenOut)`;
  validates floor 0, adapter, game not deactivated, open pending prefix, chunk ≤100; transfers USDC from caller,
  front-swaps via adapter, calls `processValidated`, back-swaps, requires profit, refunds all USDC to caller;
  atomic revert on any failure.
- `script/Preflight.s.sol` — read-only fork preflight; on live pin exits with
  `ABORT: no pending authenticated prefix (validated==lastSeq or zero) - NO-GO at pin` (recorded in
  `evidence/broadcast_preflight_abort.log`).
- `script/Deploy.s.sol`, `script/Execute.s.sol` — deploy/call wrappers; `PRIVATE_KEY` is read inside the script
  only when `CONFIRM_BROADCAST=YES`; no key in files/commands; no private URL in files.
- `unsigned_tx.json` — unsigned `chainId 25` tx template (data = `attack(15,26,20000000,CANDY)` example,
  `gasPrice 0x582f425b80`, never sign without filling `from/to/nonce` and fresh preflight).
- `run.sh` — default `preflight` (dry-run, no signing); `deploy`/`execute` require `CONFIRM_BROADCAST=YES`
  and env vars; `submit.sh` guarded wrapper. Expected live dry-run aborts at no pending prefix; historical
  fork proof and synthetic-live fork proof are in `evidence/fork_tests.log`.
- **Private-mempool submission:** none public on Cronos; direct `RPC_URL` / own validator; atomic tx.
- **Rollback/exit plan:** failed tx reverts atomically to caller (no USDC or tokens left in `InoAttack`);
  deployment leaves empty contract; if deployed and no prefix, do not call `attack`; any residual mis-sent
  tokens are not expected. Repatriate profit via Relay native USDC (or hold).

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive blocker: at fresh pin 113836948 all 17 escrow rounds have
`validated == lastSeq` (round 15 `(25,25,0,false)`, round 14 `(11,11,0,false)`), so `processValidated`
cannot release any validated prefix; the only way to create one is an external authorized ticket purchase
plus a `LOCK_SIGNER`-signed `submitCheckpoint`, both EOA signatures we cannot manufacture. Hence expected
realizable profit now is **$0.00** despite the live minOut=1/floor=0 bug. The dossier's “EXTRACTABLE” is
conditional on a natural pending prefix; under campaign Gate §6 a victim/privileged action that cannot be
forced is NO-GO. What would flip it: a live state where `TICKET_ESCROW.rounds(round).validated < lastSeq`,
`answeredUpTo >= through`, `marketFloorBps == 0`, adapter `0x5FE0…`, and a positive exit quote; then
`triggerable_conditional`/`executable_within_budget` could be reconsidered with the $2.03 flash path
(or up to $116.30 conditional max at $500 budget). Residual caveats: Relay solver quote unverified
(`UNVERIFIED` exact spread), Symbiosis reverse cap <$10, our historical re-run differs from dossier by
$0.168472 at block 112984658, and synthetic 75-ticket max uses cheatcode-injected pending tickets to measure
conditional economics only.

## 11. Evidence index

- `evidence/live_state_full_pin_113836948.json` — raw `eth_call`/`eth_getCode`/`eth_getStorageAt` state for all
  proxies/impls, market config, game/vault/escrow rounds 1-17, series 1-6, token balances, code hashes.
- `evidence/liquidity_and_pools_pin_113836948.json` — raw token/pair/V3 pool reserves, slot0/liquidity,
  balances, VVS flash-pair USDC reserve and V3 quoter quotes.
- `evidence/gates_and_auth_pin_113836948.json` — `LOCK_SIGNER`/authorizer EOAs (`eth_getCode 0x`), domain
  separator, marked values, maxBatch, round data, gate notes.
- `evidence/fork_tests.log`, `evidence/ForkEx97.t.sol` — independent fork proofs: historical block 112984658
  profit/control, live no-pending scan, actual `processValidated` synthetic pending sweep (1/5/20/75 tickets),
  flashloan historical and synthetic max (450 USDC), large-front sweep; all read-only.
- `evidence/calculations.json` — all arithmetic, costs, conditional max, dossier differences.
- `evidence/bridge_quotes_symbiosis.json`, `evidence/symbiosis_forward_2_usdc.json`,
  `evidence/symbiosis_forward_500_usdc.json`, `evidence/relay_cronos_chain_config.json` — live quote/config raw.
- `evidence/broadcast_preflight_abort.log` — dry-run preflight abort at pin (no signing/broadcast).
- `broadcast/` files listed in `verdict.json.files`; all authored. **UNVERIFIED:** Relay solver quote/fee spread
  (API key required; base fee config verified), Kraken CRO withdrawal network fee, Symbiosis `estimatedTime`
  unit convention (`24` as returned), exact conditional profit beyond 950 front (budget/exit cap).
