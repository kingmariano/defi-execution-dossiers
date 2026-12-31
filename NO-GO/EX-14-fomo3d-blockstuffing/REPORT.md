# EX-14 — Fomo3D — Ethereum mainnet

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:03:00Z (pinned block 26,682,522; fork tested same block)
**Dossier:** `extractables/conditional/EX-14-fomo3d-blockstuffing.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Fomo3D Long (`0xA62142888ABa8370742bE823c1782D17A0389Da1`) is live and the last-buyer/endRound bug is real: `withdraw()` calls `endRound()` when `now > round.end && !ended && plyr != 0`, paying 48% of pot to `plyr` + 25% gen share to key holders (sole key holder gets both plus its 43% buy gen = 73% of pot growth). But the dossier's opportunity is **gone**:

- At the dossier pin 26,676,533 round 173 was expired with `plyr=0`, pot **0.013565130104987805 ETH**. Live at block 26,682,522, round 173 has been **ended and won by pID 26045** (final pot 0.013591380104987805 ETH); round 174 rolled over **0.001359138010498782 ETH** (10% residual) and is again expired with `plyr=0` — **10× smaller**.
- Fork PoC at live block 26,682,522: `buyXaddr(0,1)` with 0.00008 ETH (1.066 keys) sets timer to 30s and becomes leader; after 31s `withdraw()` nets **0.000971682747664109 ETH**. At ETH **$1,479.43** and live basefee **0.080086986 gwei**, gross = **$1.44**, gas ≈ **$0.10**, **net ≈ $1.34**. This is below the **$5** NO-GO threshold.
- Guaranteeing the last-buyer position over 30s needs ~2 full mainnet slots (2 × 60M gas × 0.0801 gwei = **0.0096104 ETH ≈ $14.22**), which makes net **−$12.88**. Even with zero stuffing cost, the absolute upper bound is $1.44 < $5.

**Net USD now: $1.34 (best-case, no competitor, no stuffing). Max net: $1.34. Minimum capital: $0.22 (0.00008 ETH buy + gas); with 2-block stuffing $14.44.** Decisive blocker: profit < $5 and round-173 opportunity already taken. NO-GO.

## 1. Dossier re-derivation against live state

### Contract and code identity
- Long address `0xA62142888ABa8370742bE823c1782D17A0389Da1`; runtime **21,488 bytes**; code hash **`0xe588f83d8349f89ec605d5a725f2a693158a8c7eb82b3dec0478465a3b4aeaba`**, matching dossier (`0xe588f83d…`). No proxy, no upgrade, no pause; `activate()` / `setOtherFomo()` are team-only and already consumed (`activated_=true`). Source from verified v0.4.24 at `research/.../wave_5/work/fomo3d/src/0xA621…sol`.
- Relevant logic: `updateTimer` sets `end = now + 30s` when `now > end && plyr == 0` (line ~1384); `endRound` pays `win = 48% pot`, `gen = potSplit[team].gen` (team 1 = 25%), `com = 2%`, `_res` rollover to next round, increments `rID_`, sets next round `strt=now`, `end=now+rndInit_+rndGap_`, `pot=_res` (lines ~1291–1363); `withdraw()` runs `endRound` when expired with `plyr != 0`, then transfers winner/gen vault to `plyr_[pID].addr` (lines ~561–620). `fees_[1]=(43,0)`, `potSplit_[1]=(25,0)`.
- `isHuman()` still only checks `extcodesize(msg.sender)==0` (no `tx.origin`); airdrop PRNG weakness exists but is non-positive at live `airDropPot_ = 0.063591940584892434 ETH` (25/50/75% prizes 0.0159/0.0318/0.0477 ETH vs minimum 0.1/1/10 ETH buy). Not the live path.

### Live state read (pinned ETH block 26,682,522, hash `0xc91afdae…1823f2ea`, timestamp 1797901379; raw in `evidence/live_reads_raw.json`)
- `rID_() = 174`; `round_(174) = (plyr=0, team=0, end=1797864707, ended=false, strt=1797857507, keys=0, eth=0, pot=1359138010498782, mask=0, ico=0, icoGen=0, icoAvg=0)`. Block timestamp 1797901379 > end 1797864707 (expired ~10.3h earlier); `getTimeLeft()=0`; `getBuyPrice()=75000000000000`; `iWantXKeys(1e18)=75000000000000`; `activated_=true`.
- Long balance = `1,091,187,177,266,971,294,054 wei` = 1,091.187177 ETH (dossier 1,091.193370 ETH; difference due round-173 payout/withdrawals). `airDropPot_ = 63,591,940,584,892,434 wei` (0.06359194 ETH). Round 173 `round_(173) = (plyr=26045, team=3, end=1797857465, ended=true, strt=1797802607, keys=1e18, eth=75000000000000, pot=13591380104987805, mask=4109664031496341, …)`.
- Basefee = `80,086,986 wei` (0.080087 gwei); gasLimit = `59,999,943`; `eth_gasPrice` RPC = `75,434,686 wei`. Chainlink ETH/USD at this block = **$1,479.43141913** (round updated 1797901283); at earlier pin 26,682,326 it was $1,486.8244 with basefee 0.0519 gwei.
- Siblings live: Soon `0x4e8ecF79…` balance `83,653,011,815,120,457,959 wei`, rID 2288, `ended=true`, pot 81,104,349,082 wei; `buyXaddr` probe **reverted** (tx.origin check / ended). Fast `0xF9bA0955…` balance `495,295,476,414,870,437 wei`, rID 50, `ended=true`, plyr 26045, pot `3,641,842,501,851,556 wei`; a probe 0.0001 ETH buy succeeded and advanced rID to **51** (next-round ICO/start path, not immediate pot claim). Divies/Jekyll/PlayerBook unchanged roles.

### Dossier difference table

| Dossier claim (pin 26,676,533 / earlier) | Live at 26,682,522 | Difference / effect |
|---|---|---|
| Long rID 173, expired, `plyr=0`, pot **13,565,130,104,987,805 wei** (0.01356513 ETH) | rID **174**, expired, `plyr=0`, pot **1,359,138,010,498,782 wei** (0.001359138 ETH); round 173 ended/`plyr=26045`, final pot 13,591,380,104,987,805 wei | Opportunity taken and rolled over; live pot **10× smaller** (10% `_res`). Dossier net $14.87 at $1505 → live net **$1.34**. |
| Long balance 1,091,193,370,259,065,783,077 wei | 1,091,187,177,266,971,294,054 wei | −0.006193 ETH (round-173 winner/gen withdrawal activity); user-vault liabilities dominate, not extractable. |
| airDropPot 63,591,190,584,892,434 wei | 63,591,940,584,892,434 wei | +0.75e12 wei from buys; tier prizes still < minimum buy; non-positive. |
| Base fee ~0.058 gwei; ETH ~$1,505 | Basefee **0.080087 gwei**; ETH **$1,479.43** | Gas cost now ~$0.10; strengthens NO-GO but not decisive. |
| Fast rID 42, balance 0.591858 ETH, pot 0.003226 ETH | Fast rID 50, `ended=true`, balance 0.495295 ETH, pot 0.0036418 ETH (stale ended round); next buy moves to rID 51 | Ended; no immediate Fast pot to claim; probe confirms buy→rID 51 path only. |
| Soon rID 2288 ended, balance 83.653 ETH | Soon balance 83.653011815120457959 ETH; rID 2288 ended; buy reverts | Unchanged; tx.origin-protected; no path. |
| PoC gain 9,882,056,976,641,095 wei (0.00988205698 ETH; $14.87 at $1505) | PoC at live state gain **971,682,747,664,109 wei** (0.00097168275 ETH, $1.44 gross / $1.34 net) | Exact 10× pot reduction + ETH price/basefee changes. |
| Dossier says ~$9.6 net if 2-block stuffing, or ~$9.8 if private orderflow avoids stuffing | 2-block stuffing at current basefee = **$14.22**; net **−$12.88**; even zero-stuffing net **$1.34** | No viable regime at current pot; even zero-cost exclusion cannot exceed $1.44 <$5. |
| No new Fomo3D family value | Long/Soon/Fast checked live; Long 1,091.19 ETH is liabilities+airdrop+pot+1.5536 ETH non-sweepable surplus; Soon/Fast ended; lineage 36 creations/33 code hashes (dossier) | No >$5 unprivileged sibling pot found. |

### Is the bug still present / reachable?
Yes — live code unchanged and fork execution at block 26,682,522 succeeds (`evidence/fork_live_test.log`): round 174 expired `plyr=0`, buy 0.08e12 wei → leader pID 26058, `pot_after_buy = 1,393,538,010,498,783 wei`, `timeleft=30`; warp +31s/roll +3; `withdraw()` → **attacker_gain = 971,682,747,664,109 wei**. Negative controls: zero-value buy reverts; fuzz `test_negative_unregistered_withdraw_cannot_extract` **256/256 PASS** (unregistered EOA `withdraw()` cannot extract other players' vaults); Soon buy reverts; Fast buy only advances ended round 50 → 51.

## 2. Cross-chain funding and repatriation (ETH treasury)

Target and treasury are both **Ethereum mainnet**. No bridge or swap is required in either direction:
- **ETH → chain:** N/A (already on Ethereum). Gas token is native ETH; acquire on Ethereum DEX/CEX or self-funded wallet. Cost only L1 gas (~$0.10 at live basefee for the two calls).
- **Chain → ETH:** N/A; the ~0.00097 ETH proceeds are paid as native ETH to `plyr_[pID].addr` via `transfer` inside `withdraw()`. No token conversion, no bridge fee/time/minimum, no wrapped-asset/counterparty risk. Fallback: none needed; ETH is canonical.
- **Net repatriated value:** $1.44 gross − $0.10 gas = **$1.34** (no cross-chain costs). If block-stuffing used, subtract $14.22 → **−$12.88**.

## 3. Private mempool / front-running

- **Ethereum private route:** use **Flashbots Protect RPC** (`REDACTED`) or **MEV Blocker** (`https://rpc.mevblocker.io`) as `RPC_URL` for private raw-tx submission; or submit a private bundle via Flashbots Relay (`https://relay.flashbots.net`), Titan, or bloXroute builders with `eth_sendBundle` (exact builder endpoints env names, never store keyed URLs). Example:
  - `PHASE=BUY ./run.sh --dry-run` then with `RPC_URL="REDACTED"` and gates `./run.sh --broadcast`; or
  - `cast rpc eth_sendBundle '{"txs":["<signed_buy>","<signed_withdraw>"],"blockNumber":"<0x...>"}' --rpc-url "$FLASHBOTS_RELAY_RPC"`.
- **Copycat/front-run analysis:** Fomo3D buys are permissionless EOA calls; any observer of a public mempool buy sees `buyXaddr(0,1)` and can copy it for 0.00008 ETH, become `plyr`, and add 30s (cost ~$0.12 + gas). A private bundle can land the buy in a chosen block, but cannot prevent buys in the next 2 slots (30s / 12s ≈ 2.5 slots); preventing them requires filling blocks (builder inclusion/bribes). The only way to guarantee is block stuffing for ~2–3 blocks: at current basefee, 2 blocks cost 0.00961 ETH ($14.22), far above the 0.00097 ETH gain. A searcher cannot "steal" the already-accumulated pot except by outbidding as last buyer; splitting/stuffing does not improve economics. At current pot, rational searchers should not contest, but even zero competition leaves $1.34 < $5.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / amount / fee | Result |
|---|---|---|
| Atomic flashloan of purchase stake | Any ETH flash lender (Aave V3, Balancer V2, Uniswap V3) — need 0.00008 ETH | **Unnecessary**: capital is dust ($0.12 buy); flash fee > benefit; no atomic extraction in one tx because timer requires ≥30s/2 blocks between buy and withdraw, so flash repayment in same tx is impossible. |
| Acquisition-only flashloan | Borrow 0.00008 ETH, buy, repay later | **Unnecessary/impossible atomically**: buy and withdraw must be in separate blocks (~30s); flash loan must be repaid in same tx; non-atomic borrow would cost > stake; own capital $0.22 is trivial. |
| LP/receipt/PT token flashloan | None used | N/A: attack uses native ETH only; no LP/receipt/PT token. |
| Collateralized loop | Borrow/loop to buy more keys | **Not applicable**: F3D keys are round-scoped game entries, not collateral; no lending market; buying more keys has negative marginal net (−0.2561 ETH per extra ETH: 43% gen + 0.73×43% of pot returned vs 100% paid) so optimal buy is the minimum 1-key amount. |
| Non-atomic funding | Own EOA; withdraw after expiry | **Feasible, capital dust**: all-in minimum $0.22 (buy 0.00008 ETH + gas ~0.000068 ETH). No flashloan needed. |

**Verdict:** flashloan **unnecessary** (capital dust); atomic flashloan **impossible** due 30s/two-block separation.

## 5. Minimum capital and loopability

- **All-in minimum:** buy stake `iWantXKeys(1e18) = 75,000,000,000,000 wei`; package uses **80,000,000,000,000 wei = 0.00008 ETH** (1.066 keys, payout `gain = 0.73 × pot − 0.2561 × B` (where 0.73×0.43B gen + 0.43B own gen + 0.73×pot price); exact fork gain 0.00097168 ETH) + gas `848,426 × 80,086,986 wei = 67,947,881,184,036 wei` (**0.000067948 ETH ≈ $0.1005**) = **0.000147948 ETH ≈ $0.2189 (~$0.22)**. Fits **$500** easily (remaining $499.78). If guaranteeing with 2-block stuffing: +0.0096104 ETH = **$14.44** total, still within $500.
- **Loopability:** **not loopable (loops = 0)**. Each Fomo3D round is one-shot; after `withdraw()` endRound sets next round pot to `_res` = ~10% of pot = ~**0.000136 ETH** (minus nothing; pot current 0.001359 → res ~0.000136), far below gas/breakeven; marginal buying beyond minimum has negative return (−0.2561 per ETH). Binding constraint is **pot size / fixed one-shot opportunity**. Cumulative profit if repeated across future rounds depends on other players growing pot; currently impossible to self-seed profitably (simulate: buy B grows pot only 0.43B and pays back 0.7439B total, losing 0.2561B).
- **Decay/stop condition:** after this round's withdraw, stop; no repetition until an external player grows pot above the threshold in §10.

## 6. Maximum profit and siblings

**Optimized live size:** minimum 1-key buy 0.00008 ETH is optimal (any larger buy loses 25.61 cents per extra USD). At live pot 0.001359138010498782 ETH:
- `pot2 = pot + 0.43×0.00008 = 1,393,538,010,498,783 wei`
- `payout = 0.48×pot2 + 0.25×pot2 + 0.43×0.00008 = 1,051,682,747,664,111 wei`
- `net = payout − 0.00008 ETH = 971,682,747,664,109 wei = 0.000971682747664109 ETH` (fork-measured exactly)
- USD: `0.000971682747664109 × $1,479.43141913 = $1.4375` gross; gas `848,426 × 80,086,986 = 67,947,881,184,036 wei = 0.000067948 ETH = $0.1005`; **net $1.3370 ≈ $1.34**. (At earlier block 26,682,326 prices $1486.82/basefee 0.0519 gwei net was $1.38; both <$5.)
- Max extractable at current state is capped by pot, not TVL: Long contract balance 1,091.187 ETH = user vault liabilities 1,089.563 ETH (dossier census of 26,051 pIDs) + airDropPot 0.063592 ETH + pot 0.001359 ETH + non-sweepable surplus ~1.5536 ETH (from historical `potSwap` accounting; no unpause/sweep function). Only the pot is reachable via the bug; no path to vaults/surplus found (fuzz 256 runs negative control PASS).

**Sibling / target table**

| Target | Chain | Address | Balance / pot at 26,682,522 | Est. extractable net now | Status / evidence |
|---|---|---|---:|---:|---|
| FoMo3D Long (primary) | Ethereum | `0xA62142888ABa8370742bE823c1782D17A0389Da1` | balance 1,091.187177 ETH; pot174 **0.001359138 ETH** | **+$1.34** (best case; -$12.88 with 2-block stuffing) | EXPIRED, `plyr=0`; fork PASS; `< $5` NO-GO |
| FoMo3D Long round 173 (stale storage) | Ethereum | same | `round_(173).pot = 0.01359138 ETH` but `ended=true`, `plyr=26045`, final paid | $0 (already distributed; winner pID 26045) | Opportunity consumed after dossier |
| FoMo3D Soon | Ethereum | `0x4e8ecF79AdE5e2C49B9e30D795517A81e0Bf00B8` | balance 83.653012 ETH; pot 8.11e10 wei; `ended=true` | $0 | Buy probe reverts; tx.origin/isHuman + ended |
| FoMo3D Fast v2 | Ethereum | `0xF9bA0955b0509AC6138908cCc50d5Bd296E48D7D` | balance 0.495295 ETH; pot 0.0036418 ETH; rID 50 `ended=true` | $0 immediate | Probe buy increments rID→51 into ICO/next round; old pot not claimable |
| Divies x2 (P3D push) | Ethereum | `0xc7029Ed9…AF48`, `0xC0c00114…9Ad0` | 0.1365 + 0.9389 ETH | $0 unprivileged | Requires 100 P3D (~$0.37) for ≤$0.0313 referral; negative |
| JekyllIsland | Ethereum | `0x4C7B8591…20F5` | 0.4798 ETH | $0 | Member/authority-gated |
| PlayerBook | Ethereum | `0xD60d353610D9a5Ca478769D371b53CEfAA7B6E4c` | 0 ETH | $0 | Registry |
| PoWH3D P3D | Ethereum | `0xb3775fB8…efBe` | 1,988.96 ETH | separate protocol, not Fomo3D bug | Not this finding |
| Deployer/team creations (lineage) | Ethereum | 0xF39e… (26), 0x18E9… (6), 0x8B4D… (1), 0x7ac7… (3) | 36 creations / 33 code hashes (dossier census) | $0 additional | No hidden value-holding Fomo3D family found |

**Caps:** pot size ($2.01 total value, $1.44 extractable gross), 30s competition window, 10% rollover decay on next round, gas/basefee. Duplicate check: `grep -r` in `extractables/` shows only EX-14 references Fomo3D/FoMo3D/`0xA62142888` (and README index); EX-13 is P2PB2B/PACT, unrelated; `pocs/INDEX.csv` row 15 only. No duplicate overlay.

## 7. Timing, locks and maturity

- **Gate:** expired round with `plyr=0` (already true for round 174; `end=1797864707 < now=1797901379`). Permissionless trigger: any EOA calls `buyXaddr{value≥min}(aff, team=1)`, becomes `plyr`, sets `end = now + 30s` (because old `plyr==0`). Then must be last buyer until `now > end` (30s ≈ 2.5 mainnet slots); `withdraw()` after expiry calls `endRound`.
- **No wait to start:** execute now (no maturity >24h); lock is only **30 seconds / 2–3 blocks** between buy and withdraw. `maturity_days = 0`, no dated future gate. Dated calendar: **T0 2026-12-22T01:03Z** → buy1 in next block (T0+~12s) → 30s timer ends ~T0+42s (2–3 slots) → withdraw in block T0+~48–72s → native ETH to attacker same tx. No bridge.
- **Block-stuffing calendar:** if used, need fill ~2 blocks (60M gas each) starting after buy; at current basefee 0.080087 gwei cost 0.0031148 ETH/block ($4.63) + tips, total ≥$9.26–14.22; not economic vs $1.44.
- **Ways to shorten/locks:** none needed; timer minimum 30s per whole key cannot be shortened; buying more keys extends not shortens; no secondary market for keys/positions.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: revert/upgrade/pause/reentrancy/hidden guard | L (verified source, no proxy/pause, fork PASS; no reentrancy in withdraw; SafeMath) | M (if unexpected revert, lose gas ~$0.10) | Dry-run `withdraw()` after timer; exact `buyXaddr`; abort on revert | L |
| Market: price/slippage/liquidity | L for ETH native; pot value fixed in ETH; ETH/USD volatility affects USD but not ETH gain | L-M (ETH price moves ~1% = $0.01) | Native ETH no slippage; no token | L |
| Execution: gas/RPC/nonce/ordering/competing tx | H (basefee can spike; competitor buys; RPC failure; nonce) | M (lose stake 0.00008 ETH + gas ~$0.22; or miss window) | Private RPC, preflight, basefee cap, retry; use exact nonce; abort if competitor | M |
| MEV/front-running/copycats/sandwich | H (public mempool reveals buy; any EOA can buy 1 key for 0.00008 ETH and take leadership) | H relative to $1.44 expected (guarantee requires block stuffing > gain) | Flashbots Protect/MEV Blocker private tx; private bundle; cannot stop later slots without stuffing; no profitable guarantee | H |
| Bridge: contract/delay/wrapped asset/counterparty | N/A (no bridge, native ETH) | L | None needed | L |
| Regulatory/legal: jurisdiction/sanctions/KYC/securities | L (no KYC in contract; old public game; no off-chain counterparty; but gambling laws vary by jurisdiction) | L-M (legal/regulatory risk of playing a prize game; ETH proceeds clean) | Review local gambling/promotion law; small size; no CEX | L-M |
| Counterparty: admin keys/upgradeability/keeper | L (no admin path on Long; team functions consumed; contract immutable) | L | Verify activated/owner state; no off-chain signer | L |
| Token/asset behavior | L (native ETH; `transfer` 2300 gas to `plyr_[pID].addr`; EOA okay; contract attacker must receive ETH) | L-M (if using contract wallet that rejects ETH, withdraw fails) | Use plain EOA or receiver with simple receive; our script uses EOA sender | L |
| Competition/state change | H (any buyer in 30s resets leader; pot could be taken by existing sniper) | H (lose $0.22; cannot guarantee $1.44) | Re-read `plyr`/`end` immediately before/after; abort on change; do not chase | H |

**Worst-case loss:** best-case no-stuffing: buy 0.00008 ETH + gas (~$0.22 total) if a competitor steals leadership or withdraw reverts; if attempting guaranteed 2-block stuffing: **~$14.44** (0.00976 ETH) with zero return; gas-only failed tx ~$0.05–0.10. No bridge/token loss. Upside max $1.34 does not justify risk/loss or gas volatility.

## 9. Execution package

Files: `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/Exploit.s.sol`, `broadcast/unsigned_tx.json`.

- **Exact commands:** `cd .../broadcast; export RPC_URL=...; export PRIVATE_KEY=...; PHASE=BUY ./run.sh --dry-run`; live (NOT recommended): `CONFIRM_EXECUTE=yes ACK_BELOW_5USD=yes PHASE=BUY ./run.sh --broadcast`, wait ≥31s/2–3 blocks with no competing buy, then `CONFIRM_EXECUTE=yes ACK_BELOW_5USD=yes PHASE=WITHDRAW ./run.sh --broadcast`. `submit.sh` provides equivalent guarded `cast estimate`/`cast send`/`cast publish` path.
- **Env names:** `RPC_URL`, `PRIVATE_KEY`, `PHASE`, `CONFIRM_EXECUTE`, `ACK_BELOW_5USD`; optional `SIGNED_TX`. No keys in files; no keyed URLs.
- **Preflight / expected output:** `run.sh` checks chain id 1, prints Long rID/round tuple, 1-key cost `75000000000000`; script emits `Preflight(chainId=1, rID=174, plyr=0, end=1797864707, pot=1359138010498782, cost=75000000000000, estGain≈971682747664109, estNetUsdCents≈134, phase)` and `GuardWarning("NO-GO: expected net < $5 ...")`; in broadcast mode reverts unless `ACK_BELOW_5USD=yes`. A `WITHDRAW` simulation before expiry reverts. See `evidence/fork_live_test.log`.
- **Abort conditions:** chain id != 1; missing env/gates; round ended or not expired; `plyr != 0`; cost > 0.00008 ETH or 0; expected net <$5 without override; any dry-run revert; competitor buy changes `plyr`/`end`; pot state differs from pinned 0.001359138 ETH.
- **Simulation/fork evidence:** `evidence/fork_live_test.log` (5 tests PASS at block 26,682,522: live PoC gain 971,682,747,664,109 wei; 256-run fuzz negative control; zero-value buy revert; sibling probes), `evidence/Fomo3DLive.t.sol`, `evidence/live_reads_raw.json`, `evidence/calculations.json`.
- **Private-mempool submission command:** set `RPC_URL="REDACTED"` (or MEV Blocker) and use `PHASE=BUY ./run.sh --broadcast` / `cast send ... --private-key "$PRIVATE_KEY" --rpc-url "$RPC_URL"`; for bundle, `cast rpc eth_sendBundle '<json>' --rpc-url "$FLASHBOTS_RELAY_RPC"` with pre-signed txs. Never submit to public mempool if attempting (still NO-GO).
- **Rollback/exit plan:** if `BUY` lands and no competitor buys, wait ≥31s then `WITHDRAW`; if `WITHDRAW` reverts because timer extended by another buyer, re-read `plyr`; if still leader wait for new expiry; otherwise abandon (loss ≤0.00008 ETH + gas ≈$0.22). If `BUY` fails/reverts, no position; retry not recommended. If `WITHDRAW` lands, ETH is final and native; no bridge/rollback. Do not mechanically chase a new buy after losing leadership — marginal loss 25.61% per extra ETH plus 30s reset.

## 10. Verdict and reasoning

**NO-GO.** Decisive verified numbers at live block 26,682,522:
1. Round 173's 0.013565 ETH expired-empty opportunity was **already taken** (won by pID 26045); live round 174 pot = **0.001359138 ETH**, 10× smaller.
2. Best-case fork extraction at live state = **0.0009716827 ETH = $1.44 gross, $1.34 net after gas** — below the **$5** minimum (shortfall **$3.66**). Even zero-cost exclusion cannot exceed $1.44.
3. Guaranteed last-buyer requires ~30s/2–3 blocks of exclusion; 2 blocks at live basefee cost **0.0096104 ETH = $14.22**, net **−$12.88**. No loop (next round pot ~10% rollover ~0.000136 ETH; marginal buy loses 25.61% of extra ETH).

**What would change the verdict:** Long round pot grows to ≥ **~0.00475 ETH** (≈$7.03) for a best-case no-stuffing $5 net (and no competitor), or ≥ **~0.0179 ETH** (≈$26.5) to clear $5 net after 2-block stuffing at current basefee/gas; or a private orderflow arrangement with zero/near-zero exclusion cost becomes available while pot ≥~0.00475 ETH; or another Fomo3D-family contract with an open expired round and >$5 pot appears (none currently: Soon/Fast ended, airdrop negative, vaults/surplus inaccessible). Re-read `round_(rID_)` on every block before any action; do not broadcast at current state.

**Residual caveats:** gas estimate from Foundry test harness includes both calls and may differ ~10–20% on live (does not change verdict); competitor behavior is probabilistic/UNVERIFIED but upper-bound $1.44 is deterministic; Fast probe changes state only in fork (no live tx sent); old archive pins not re-run (public RPC archive token).

## 11. Evidence index

- `evidence/live_reads_raw.json` — raw JSON-RPC block header (block 26,682,522, hash `0xc91afdae…1823f2ea`, basefee 80,086,986, gasLimit 59,999,943), code hash/size, all Long/Soon/Fast calls with raw results and decoded values, Chainlink ETH/USD.
- `evidence/calculations.json` — exact pot, gain, gas, net, stuffing cost, min capital, sibling numbers, historical comparison.
- `evidence/fork_live_test.log` — Foundry fork test at block 26,682,522: `test_live_long_round174_poc` PASS (gain 971,682,747,664,109 wei; gas 848,426), `test_negative_unregistered_withdraw_cannot_extract` 256 runs PASS, zero-value buy negative control PASS, sibling probes (Fast→rID 51, Soon revert), Fast/Soon state logs.
- `evidence/Fomo3DLive.t.sol` — exact harness source (self-contained, no forge-std dependency).
- `evidence/bridge_exit_checks.json` — native ETH no-bridge confirmation.
- `evidence/unverified.json` — UNVERIFIED items: competitor arrival probability/builder inclusion behavior (cannot predict; upper bound decisive), exact live tx gas ±10–20% (headroom to $5 >$3.60), future round state (must re-read each block).
- Dossier artifacts read-only: `research/.../wave_5/work/fomo3d/fuzz/test/Fomo3D.t.sol`, `.../evidence/forge_run.txt`, source `.../src/0xA621...sol`; original PoC pin 26,676,533 not re-forked due archive RPC token requirement (current live fork at 26,682,522 passed).
