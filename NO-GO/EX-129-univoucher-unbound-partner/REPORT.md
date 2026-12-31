# EX-129 — UniVoucher — Base (+ 6 sibling chains)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:26:05Z (Base block 74,767,949; recheck block 74,774,362)
**Dossier:** `extractables/conditional/EX-129-univoucher-unbound-partner.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`UniVoucher.redeemCard(cardId, to, signature, partner)` does not include `partner` in the signed
hash; any third party who observes a victim's valid signed redemption in a public mempool can
copy the signature, set `partner = attacker`, and take `floor(cardAmount/100)` (1%, minimum 1 wei)
before the victim. The deployed bytecode has the bug and a fresh fork at Base block 74,767,949
passes a 10 ETH synthetic PoC (`attackerPartnerGainWei=0.1 ETH`, victim 9.9 ETH). **But this is
not executable now:** the exploit requires a victim-signed pending `redeemCard` transaction; no
such signature exists on-chain, active live cards `1022823`–`1022827` hold 1 wei each, no contract
logs occurred in the last 10,000 Base blocks, and the attacker cannot manufacture the ECDSA
signature over `keccak("Redeem card:"+cardId+"to:"+to)`. Live contract TVL across all 7 chains is
**$196.00**, with Base at **$159.77**; 1% of the entire Base TVL is only **$1.598**, and even 1%
of all chains summed is **$1.96 < $5**. Gas is $0.00161 at pin; minimum capital from ETH treasury
is $0.077 (0.00005 ETH deBridge -> 0.0000209 Base ETH) or $0.0016 if Base ETH is already held.
Flashloans are unnecessary (capital dust; fork-tested Balancer 0-fee but no principal needed; gas
cannot be borrowed for tx fee). Expected net now = **$0**; theoretical maximum if a victim
existed and handed over an entire chain's TVL = **$1.60 net**. NO-GO: victim-dependent trigger,
no public Base mempool, and hard <$5 TVL cap. No broadcast/sign/transfer was done.

## 1. Dossier re-derivation against live state

- Contract address on all 7 chains: `0x51553818203e38ce0E78e4dA05C07ac779ec5b58`. Live Base
  `eth_getCode` at block 74,767,949: **14,448 bytes**, SHA-256
  `0x720d5a2f0e9b9a38684dbd8a7977ae32a3694e11ef9ebe58b36f30fd8a7e3ec8` (matches dossier and
  all 7 chains re-read at their live pins: Ethereum 26,702,463; BSC 141,276,544; Base
  74,759,453 then 74,767,949; Polygon 99,624,489; Arbitrum 536,381,842; Optimism 161,271,745;
  Avalanche 104,003,238). No proxy/factory; single immutable contract, deployer
  `0x0898B609C1AEFF4dd53F0548d42780Fb297534A1`; `owner()` live = same.
- Function selectors and live config: `feePercentage()=100` (1%), `nextCardNumber()` Base 2828,
  Ethereum 39, BSC 1013, Polygon 103, Arbitrum 3, Optimism 6, Avalanche 1; `chainPrefix()` =
  `"01"`..`"07"`, `versionPrefix()="1"`. Source `UniVoucher.sol` lines 290–338 confirms
  `messageHash = keccak256(abi.encodePacked("Redeem card:", cardId, "to:", to))` omits
  `partner`; `partnerAmount = partner != address(0) ? (tokenAmount/100 > 0 ? tokenAmount/100 : 1) : 0`.
  No pause, no role, no allowlist; `redeemCard` is `nonReentrant`.
- Fresh fork tests (deployed bytecode, Base block 74,767,949, `evidence/forge_live_fork.log`,
  `evidence/UniVoucherLiveFork.t.sol`): **5/5 passed**:
  - `test_partnerFrontrunStealsOnePercent_liveCode`: synthetic 10 ETH card (`cardId 1022828`),
    attacker copies signature with `partner=attacker`: `attackerPartnerGainWei=100000000000000000`
    (0.1 ETH), `victimToGainWei=9900000000000000000` (9.9 ETH), `redeemCardGas=151,433`.
  - `test_attackerCannotRedeemActiveCardWithoutSignature`: live active card `1022827` (1 wei)
    with dummy signature reverts `Invalid signature`; confirms no permissionless redeem.
  - `test_attackerCannotWithdrawFees`: owner-only path reverts.
  - `test_balancerFlashloanFeasible`: live Balancer Vault `0xBA122222…` flashloan 0.01 WETH
    received and repaid inside callback, fee **0**.
  - `test_liveState`: live card `1022827` active=true, amount=1 wei, redeemedBy/partner=0;
    `nextCardNumber=2828`; `owner=0x0898…`.
- Live TVL at pinned state (`raw_live_base_pin.json`, `raw_live_state_7chains.json`,
  `calculations.json`; prices DefiLlama ETH $1538, USDC $0.99982, USDT $0.99928, POL
  $0.056245, BNB $457.12):

| Chain | Pin block | Native / tokens held | Live USD | 1% cap |
|---|---:|---|---:|---:|
| Base | 74,767,949 | 0.000620220100 ETH; 158.5544 USDC; 0.286279 USDT | $159.7658 | $1.5977 |
| Polygon | 99,624,489 | 0.1000000000 POL; 0.85 USDC; 25.310748 USDT | $26.1485 | $0.2615 |
| Ethereum | 26,702,463 | 0.0028197899 ETH; 1.095768 USDC; 0.19 USDT | $5.6215 | $0.0562 |
| BSC | 141,276,544 | 0.005653 BNB; 0 USDC; 4.1862 USDT | $4.4455 | $0.0445 |
| Arbitrum | 536,381,842 | 0.00001 ETH; 0 USDC/USDT | $0.0154 | $0.00015 |
| Optimism | 161,271,745 | 10 wei ETH; 0 tokens | ~$0 | ~$0 |
| Avalanche | 104,003,238 | 0 ETH; 0 tokens | $0 | $0 |
| **Total** | | | **$195.9967** | **$1.9597** |

- Dossier differences / caveats:
  - Dossier live balances (Base 158.55 USDC+0.286 USDT; Polygon 25.31 USDT0+0.85 USDC;
    Ethereum 1.095 USDC+0.19 USDT+0.00282 ETH) are **confirmed** live. Dossier omitted live BSC
    4.186 USDT + 0.005653 BNB and Polygon 0.1 POL (~$4.5 total), so dossier "~$195" is slightly
    low vs live $195.997.
  - Dossier's headline example "a 10 ETH card at the fork yields 0.1 ETH" is a **synthetic
    fork deposit**, not live TVL: the live Base contract holds only 0.00062022 ETH. Live active
    sampled cards `1022823`–`1022827` hold **1 wei** each, yielding at most 1 wei partner fee
    (minimum fee rule), far below gas. Thus the dossier overstates realizable live value if
    read as current extraction; live cap is $1.598.
  - Dossier says "any public redemption transaction, signature visible in calldata/mempool";
    on **Base** there is no public mempool (centralized Coinbase sequencer), so Base front-run
    requires RPC leak/ordering visibility; on Ethereum/BSC/Polygon public mempools exist.
  - Dossier's 256-run fuzz of `amount/100` is consistent; our live fork re-test confirms the
    deployed bytecode behavior and gas.

## 2. Cross-chain funding and repatriation (ETH treasury)

Live quotes (`raw_bridge_routes.json`, `raw_debridge_tiny_eth_to_base.json`,
`raw_debridge_small_and_final_quotes.json`; deBridge DLN, timestamp ~2026-12-24 20:34 UTC):

- **ETH -> Base gas funding:** deBridge chain 1 -> 8453 native ETH:
  - 0.00002 ETH ($0.0308) rejected `ERROR_LOW_GIVE_AMOUNT` (below operational cost).
  - 0.00005 ETH ($0.07695) -> **0.000020903684 ETH** ($0.03217), delay ~2 s; enough to cover
    the $0.00161 tx gas (15x margin); fixed cost ~$0.045. This is the minimum live bridge
    size tested; minimum capital from ETH treasury ~**$0.077**.
  - 0.0003 ETH ($0.4617) -> 0.000265823021 ETH ($0.4091), delay 2 s.
  - 0.001 ETH ($1.5390) -> 0.000969530264 ETH ($1.4921), delay 2 s.
  - Fallback: canonical Base L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35`
    (code 2,513 bytes live on Ethereum at block 26,702,463) and OptimismPortal
    `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` (2,096 bytes); live
    `proofMaturityDelaySeconds()=86400`, `disputeGameFinalityDelaySeconds()=0`; canonical
    withdrawal is slow (1-day proof maturity plus standard dispute game delay; not suitable
    for small profit). CEX withdraw to Base fallback (fee/min tier UNVERIFIED).
- **Base -> ETH repatriation:** deBridge 8453 -> 1:
  - 0.0003 ETH ($0.4617) -> 0.000250211938 ETH ($0.3851), delay 12 s, fee ~$0.077.
  - 0.001 ETH ($1.5390) -> 0.000949652003 ETH ($1.4615), delay 12 s, fee ~$0.077.
  - 0.02 ETH ($30.78) -> 0.0199347335 ETH ($30.6801), delay 12 s.
  - For theoretical max $1.60 Base profit, bridging to ETH incurs ~$0.077 fixed (or more if
    USDC->ETH swap/gas), leaving ~$1.46 before funding; cannot reach $5.
- **Gas-token acquisition:** Base native ETH is the gas token; deBridge from Ethereum delivers
  native ETH directly (2 s). If already holding Base ETH, no bridge is needed. Fallbacks:
  canonical slow bridge for larger amounts, or CEX withdrawal to Base; bridge failure modes:
  solver/order expiry, RPC/sequencer congestion, wrapped-asset mismatch; fallback is CEX or
  retry with another solver. Net repatriated value after all bridge/swap costs at $1.60 gross
  is ~$1.46 (<$5).

## 3. Private mempool / front-running

Base is an EVM L2 with a centralized Coinbase sequencer and **no public pending-transaction
mempool** in normal operation; transactions go directly to the sequencer. Therefore this exploit
has no standalone on-chain trigger on Base: it is only executable when a victim's signed
`redeemCard` transaction is visible before inclusion (public mempool/RPC relay on Ethereum
mainnet/BSC/Polygon, or an RPC/relayer leak). Our 10,000-block Base log query returned zero
contract logs (`any_logs_last10000=[]`), confirming no recent redemption activity to front-run.

Private submission route for the attacker transaction: if/when a victim signature is observed,
submit the front-run atomically via a protected/private Base RPC or sequencer path
(`PRIVATE_RPC_URL` in `submit.sh`; Base sequencer endpoint / controlled RPC); do not expose a
public pending tx feed. On sibling Ethereum mainnet, exact private routes: **Flashbots Protect**
`REDACTED` (or **MEV Blocker** `https://rpc.mevblocker.io`), command
`forge script script/BroadcastFrontrun.s.sol:BroadcastFrontrun --rpc-url $PRIVATE_RPC_URL --broadcast -vvv`.
Copycat analysis: the front-run tx is a single atomic `redeemCard` call; a searcher seeing it
only wins if it has the same leaked victim signature and lands first. The attacker's worst-case
loss is gas ~$0.0016 (plus any bridge funding cost ~$0.077); there is no principal to lock.
For the victim, private submission/builder protection eliminates the attack completely. On
Base, if no pending tx is observable, nothing is exposed to copy.

## 4. Flashloan feasibility

| Hypothesis | Live provider / liquidity / interface at Base block 74,767,949 | Result |
|---|---|---|
| 1. Atomic flashloan of required asset | Required asset = native ETH only for gas (~$0.00161). Gas must be in signer balance before execution; a same-tx flashloan cannot pay tx gas. Nevertheless feasible EVM lenders were read live: **Balancer V2 Vault** `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds **21.3016 WETH + 52,095.99 USDC**, fee **0 bps** (collector `0xce88…`); **fork-tested** 0.01 WETH `flashLoan` repaid in callback, fee=0. **Aave V3 Pool** `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` premium **5 bps**, aWETH `0xd4a0e0b9…` holds **18,699.428 WETH**. **Uniswap V3 WETH/USDC 0.05%** pool `0xd0b53D92…` holds 2,465.11 WETH / 1,047,246.84 USDC. **Morpho Blue** `0xBBBB…FFCb` holds 92,410.97 WETH (code present; fee not fork-tested). No principal is needed; borrowing any amount adds fee/flash risk with zero benefit. | **Feasible providers exist, but flashloan unnecessary; gas cannot be flashloaned for tx fee. Capital is dust ($0.0016).** |
| 2. Acquisition-only flashloan | Attacker does not acquire card or token; copies existing victim signature and calls `redeemCard` directly. No purchase/principal. | **Not applicable / unnecessary.** |
| 3. LP / receipt / PT token flashloan | No LP, receipt, or PT token in the path; contract is a plain immutable singleton. | **Not applicable.** |
| 4. Flashloan + collateralized loop | No loop; each redemption pays 1% once and marks slot inactive. Collateralized borrowing adds premium/risk and cannot create another victim signature. | **Not applicable / uneconomic.** |
| 5. Cross-chain / non-atomic substitute | Trigger is a victim transaction in another account's flow; cannot be manufactured atomically. Best non-atomic funding: ETH->Base bridge 0.00005 ETH ($0.077) -> 0.0000209 ETH, or existing Base ETH $0.0016. | **Non-atomic victim-dependent; funding trivial; no atomic self-trigger.** |

Final determination: **unnecessary (capital is dust)**; `flashloan_feasible=false` for the
required asset (no borrowable principal; gas cannot be borrowed), even though live Balancer/Aave
lending liquidity exists and Balancer was fork-tested at zero fee. `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- On-chain minimum with existing Base ETH: gas per front-run tx. Measured `redeemCard` execution
  gas 151,433 + intrinsic 21,000 + calldata gas 1,524 (324 bytes: 56 zero, 268 non-zero) =
  **173,957 gas**. Live basefee 5,000,000 wei + priority 1,000,000 wei = 6,000,000 wei
  (0.006 gwei). L2 fee = 1.043742e12 wei = 0.000001043742 ETH = $0.001605; L1 data fee via
  Base GasPriceOracle `0x4200…000F` `getL1Fee(sample)` = 2,836,843,494 wei = 0.000000002837 ETH
  = $0.00000436. Total **$0.00161**. All-in from ETH treasury: **$0.07695** (0.00005 ETH
  deBridge, delivers $0.0322 Base ETH). Fits $500 easily (shortfall $0, 99.98% headroom).
- Loopability: **not loopable** (`loopable=false`, `loops=0`). Each successful call marks the
  card inactive and pays a one-time 1% partner fee; no repeating claim or compounding. The
  binding constraint is victim transaction supply/signature exposure, not capital. Profit per
  event = `floor(cardAmount/100)` (or 1 wei minimum) - gas; cumulative over a hypothetical
  victim tx max = 1% of per-chain TVL ($1.598 Base, $0.262 Polygon, etc.) and stops when the
  victim's tx reverts (slot inactive) or victim submits privately. With live sample dust cards
  (1 wei each), profit = 1 wei (~$0.00000006) minus $0.00161 gas = loss.

## 6. Maximum profit and siblings

- Optimized size against live contract holdings:
  - Base max partner fee if a single victim card somehow represented 100% of Base TVL:
    `0.01 * $159.7658 = $1.5977`, minus gas $0.00161 = **$1.5961**; minus Base->ETH bridge
    fixed fee ~$0.077 leaves ~$1.52.
  - Sum across all 7 chains if all were simultaneously front-run at full TVL:
    `$1.9597 - gas (multiple chains, ~$0.005+) - bridge fees` = ~$1.8 at best, still **<$5**.
  - Real live active sample cards `1022823..1022827` are 1 wei each, so real extractable
    value today = **$0** (1 wei fee < gas).
- Sibling table (live code-hash/TVL verified at pins above):

| Target | Chain / address | TVL / liquidity | Estimated extractable now | Status |
|---|---|---|---:|---|
| EX-129 UniVoucher (this) | Base `0x5155…5b58` | $159.77 | $0 now (no pending victim; max $1.60) | bug live, fork-proven; victim-gated |
| UniVoucher singleton #2 | Ethereum `0x5155…5b58` | $5.62 | $0 (max $0.056) | same code (codehash match), no pending |
| UniVoucher singleton #3 | BSC `0x5155…5b58` | $4.45 | $0 (max $0.045) | same code, no pending |
| UniVoucher singleton #4 | Polygon `0x5155…5b58` | $26.15 | $0 (max $0.262) | same code, no pending |
| UniVoucher singleton #5 | Arbitrum `0x5155…5b58` | $0.015 | $0 (max $0.00015) | same code, no pending |
| UniVoucher singleton #6 | Optimism `0x5155…5b58` | ~$0 | $0 | same code, no pending |
| UniVoucher singleton #7 | Avalanche `0x5155…5b58` | $0 | $0 | same code, no pending |
| Other entry points / factories | — | — | 0 | no proxy/factory/children; owner/creator cancel paths privileged or victim-only; fee-on-transfer insolvency not attacker profitable |
| Duplicate check | pocs/INDEX.csv (223 dossiers), EX-01…EX-83 reports, address registries | — | no overlap | only EX-129 covers `0x5155…`; no other dossier/ report uses this contract or bug |

- Cap: total max per chain is 1% of that chain's live contract balance; total across all chains
  <$2 and cannot reach $5 without TVL growing >3x on a chain (and even then requires a victim
  tx exposing signature). No sibling cross-chain path bypasses the victim requirement.

## 7. Timing, locks and maturity

- Gate: a user/victim must sign `("Redeem card:", cardId, "to:", to)` with their card private
  key and reveal that signature in a public pending transaction/relayer. We cannot manufacture
  it: the signer must equal `cardToSlot[cardId]` (a 256-bit ECDSA key); `to` is signed, so only
  `partner` is substitutable. There is no owner/keeper/oracle/epoch function that creates a
  redeemable card for the attacker, and owner `withdrawFees`/abandoned-card cancellation are
  owner-only/5-year conditions (not attacker).
- Next occurrence: **unknown and unscheduled**; no on-chain state or public Base mempool holds
  a pending redemption at pin (10,000-block log range empty; active cards 1 wei). There is no
  permissionless way to force a victim signature or deposit someone else's card legally.
- Locks >24h: none; the front-run would be atomic same-block if a victim tx exists. Therefore
  `maturity_days=0`, `maturity_date="N/A (victim-signature-gated, no scheduled gate)"`. No
  dated execution calendar is possible; only conditional same-block execution upon observing a
  victim tx. No way to shorten/bypass; each chain singleton immutable.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| No victim pending redemption / victim uses private tx | H | H | Cannot trigger; monitor public mempools/RPC leaks only; do not execute speculatively | **Blocking: NO-GO** |
| Attacker cannot forge signature / card inactive | H | H | Signature unique to `slotId`; check `getCardData.active`; simulation reverts `Invalid signature` | Path blocked |
| MEV copycat sees attacker front-run or races same signature | M | M | Atomic single tx; private/protected RPC; worst case loss gas ~$0.0016 | Small gas loss |
| Base has no public mempool / sequencer visibility | H | H | Exploit only on chains/exposures with public mempool or leaked relay; Base victim private tx kills path | No trigger on Base |
| Smart contract bug/upgrade/pause/guard | L | L | No proxy, codehash verified all 7 chains; recheck before any call | Immutable singleton |
| Market/token behavior (USDC/USDT/ETH) | L | L | Standard tokens live; fee-on-transfer tokens not profitable; no acquisition | None |
| Bridge failure/cost exceeds profit | H | M | Do not bridge for <$2 gross; fixed fee $0.077 already ~5%; fallback CEX/canonical slow bridge | Economically negative at small size |
| Execution/RPC/gas spike | M | L | Preflight chain id/fee/card active; bounded gas; private RPC | Gas loss small |
| Counterparty/owner admin (withdraw fees, 5y cancel) | L | L | Owner cannot take active user card funds before 5-year abandoned condition; not our path | Not exploitable |
| Regulatory/legal (payments gift cards, front-running) | L | M | Jurisdiction review; no execution recommended; NO-GO | Legal review |

Worst-case loss if attempted with a fabricated/no-victim tx: one reverted tx gas **~$0.0016**
(plus bridge fixed fee ~$0.077 if funding from ETH, total ≤$0.08); no principal, no lock, no
approval, no token purchase. If bridge fails, loss limited to bridge input ≤0.00005 ETH (~$0.077).

## 9. Execution package

Files under `broadcast/`:
- `script/BroadcastFrontrun.s.sol` — Foundry script; chain-id 8453 check, `feePercentage==100`,
  requires victim env; dry-run branch uses `vm.prank` simulation only; broadcast branch requires
  `CONFIRM_BROADCAST=YES` + `PRIVATE_KEY` from env and uses `vm.startBroadcast`.
- `run.sh` — default dry-run (`forge script` without `--broadcast`); checks RPC chain id 8453;
  prints NO-GO and exits 0 if victim env absent; `--broadcast` requires confirmation/key.
- `submit.sh` — explicit broadcast wrapper requiring `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`,
  and victim calldata env; uses `PRIVATE_RPC_URL` if set else `BASE_RPC_URL`/`RPC_URL`.
- `build_unsigned_tx.py` — builds unsigned Base tx JSON from observed victim env using `cast
  calldata`, nonce/gasprice RPC, never touches keys.
- `unsigned_tx_template.json` — valid unsigned tx structure for live 1-wei dust card `1022827`
  with dummy signature; reverts `Invalid signature`; **template only**, not broadcastable.
- `foundry.toml`, `remappings.txt`, `lib/forge-std/` (vendored, unlisted in verdict files).

Exact commands (env names only; no keys in files):

```bash
cd execution-campaign/reports/EX-129-univoucher-unbound-partner/broadcast
export BASE_RPC_URL="https://mainnet.base.org"
./run.sh --dry-run                      # current expected: NO-GO preflight, exit 0
# when a real victim pending tx is observed:
export VICTIM_CARD_ID="<cardId>" VICTIM_TO="<to>" VICTIM_SIG="0x<65-byte sig>"
export ATTACKER_ADDRESS="<your address>"
python3 build_unsigned_tx.py > unsigned_tx.json
export PRIVATE_KEY="0x<your key>"
./run.sh --dry-run                      # fork simulation only
export CONFIRM_BROADCAST=YES PRIVATE_RPC_URL="<protected Base RPC>"
./submit.sh                             # broadcast ONLY after all gates pass
```

Preflight checks: RPC chain id 8453; `feePercentage()==100`; `getCardData(cardId).active` true
and `redeemedBy==partner==0`; signature length 65; simulation success. Abort on missing victim
env, inactive card, chain mismatch, missing confirmation/key, or any revert. Expected current
dry-run output is saved in `broadcast` smoke output: prints `NO-GO preflight: no victim-signed
pending redeemCard calldata env ...` and exits 0. Private-mempool submission: Base sequencer
direct/private RPC; Ethereum sibling Flashbots Protect/MEV Blocker as above. Rollback/exit: the
`redeemCard` call is atomic — profit (native ETH or ERC-20) is sent to `partner=attacker` inside
the same tx; no second transaction, approval, or position to unwind. If front-run loses, only
gas is lost. If profit lands in ERC-20, swap via Base DEX to ETH and exit via deBridge Base->ETH
(12 s, ~$0.077 fixed) or CEX.

## 10. Verdict and reasoning

**NO-GO / `no_go`.** Decisive verified blockers:
1. **Victim signature required, no trigger:** `redeemCard` requires `recover(signature)==
   cardToSlot[cardId]`; live state has no pending victim tx/signature (Base 10,000-block logs
   empty; active sampled cards `1022823`–`1022827` hold 1 wei each; Base has no public mempool).
   There is no permissionless function to create or force a victim signature; this is a
   victim-dependent front-running bug, not a state-triggerable exploit.
2. **Hard economic cap below GO floor:** even granting a hypothetical victim whose card is the
   entire contract TVL on a chain, 1% of live Base TVL $159.77 = **$1.598**; all 7 chains summed
   1% = **$1.96**; live sample cards yield 1 wei ($0.00000006) < gas $0.0016. Profits also must
   pay bridge fixed fees (~$0.077) if repatriating; never reaches the $5 GO threshold.
   Live TVL would have to exceed ~$500 on a single chain per simultaneous victim just to clear
   $5 gross, and even then a public victim signature would be required.
3. Code/bug is real (fork-proven at fresh block), not a false positive; the verdict is
   victim-dependency + cap, not "bug fixed".

What would flip the verdict: a live observed pending victim-signed `redeemCard` with card amount
≥ ~$505 (for $5 gross 1%) AND a chain whose TVL supports it / victim transaction exposed in a
public mempool, plus a viable private route and bridge net >$5. At current live state none of
these exists; contract TVL on every chain is far below $500 and no pending redemption exists.
Even a future single victim on Base cannot reach $5 without ~$500 card/TVL on Base. Residual
caveat: pending victim transactions in private relay queues are not enumerable (UNVERIFIED
off-chain set), but no on-chain state trigger exists; Base has no public mempool.

## 11. Evidence index

- `evidence/raw_live_base_pin.json` — raw Base RPC at pinned block 74,767,949: block hash/time,
  contract code, fee/nextCardNumber/owner, positions/TVL keys, gas oracle `getL1Fee(sample)`,
  Aave reserve/premium, Balancer vault balances/fee, Uniswap pool, Morpho balance, 10,000-block
  contract log query (empty).
- `evidence/raw_live_state_7chains.json` — raw code hashes/sizes, chainPrefix, nextCardNumber,
  native/token balances at live pins for Ethereum, BSC, Polygon, Arbitrum, Optimism, Avalanche
  (and Base earlier pin).
- `evidence/raw_bridge_routes.json`, `raw_debridge_tiny_eth_to_base.json` — live deBridge quotes
  ETH<->Base (0.00005/0.001/0.01/0.02 ETH), canonical bridge contract code on Ethereum.
- `evidence/raw_pol_price.json` — live POL price for Polygon TVL.
- `evidence/forge_live_fork.log` and `evidence/UniVoucherLiveFork.t.sol` — fork test
  command/output at block 74,767,949 (5/5 pass)
  and test source.
- `evidence/calculations.json` — TVL, 1% caps, gas intrinsic/L1/USD, flashloan provider live
  values, fork gas 151,433, bridge fee arithmetic, min capital, max profit.
- `evidence/final_recheck.json` — block 74,774,362 recheck: code hash length/size unchanged,
  contract ETH balance 0.000620220100035201 unchanged.
- **UNVERIFIED:** private off-chain relayer/pending transaction queue contents (no public Base
  mempool endpoint to enumerate); CEX withdrawal fee/min tiers (fallback); exact Flashbots/
  MEV Blocker Base support (we only rely on Base sequencer/private RPC; Ethereum mainnet routes
  are named). All live read values are saved raw; no broadcast/sign/transfer was performed and
  no secrets/keys are in files.
