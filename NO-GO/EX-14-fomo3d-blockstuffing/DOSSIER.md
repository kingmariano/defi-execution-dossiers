# Fomo3D — last-buyer timer / block-stuffing pot extraction (FARM-13)

**Campaign:** remaining-defi-categories · **Wave 5 / Agent 3** · **Target:** Fomo3D (queue rank 205)
**Chain:** Ethereum mainnet · **Verdict:** EXTRACTABLE · **Confidence:** MEDIUM
**Pinned block:** 26,676,533 (Ethereum mainnet) · **Primary contract:** `0xA62142888ABa8370742bE823c1782D17A0389Da1` (FoMo3D Long Official, F3D)
**Dossier path:** `extractables/fomo3d-blockstuffing.md` (parent assigns EX ID)

## 1. Protocol / addresses
Fomo3D is a 2018 Team JUST last-buyer-wins key game. DefiLlama's Fomo3D TVL adapter sums native ETH held by two contracts:

| Contract | Role | Balance at audit | Code |
|---|---|---:|---|
| `0xA62142888ABa8370742bE823c1782D17A0389Da1` | FoMo3D Long Official (active, rID=173) | 1,091.193370259065783077 ETH | verified v0.4.24, 21,488 bytes, runtime hash `0xe588f83d…` |
| `0x4e8ecF79AdE5e2C49B9e30D795517A81e0Bf00B8` | FoMo3D Soon(tm) Edition (active, rID=2288 ended) | 83.653011815120457959 ETH | verified v0.4.24, 23,383 bytes |
| `0xF9bA0955b0509AC6138908cCc50d5Bd296E48D7D` | FoMo3D Fast Official v2 (family game 3, slot0 otherF3D=Long) | 0.591858165124714916 ETH | unverified 23,234 bytes; selectors == Soon + setOtherFomo |
| `0xc7029Ed9EBa97A096e72607f4340c34049C7AF48`, `0xC0c001140319C5f114F8467295b1F22F86929Ad0` | Divies P3D dividend pushers (family fees) | 0.136508 + 0.938882 ETH | verified source |
| `0x4C7B8591C50F4AD308d07D6294F2945e074420F5` | JekyllIsland community bank | 0.479803138044202596 ETH | unverified/decompiled, member-gated |
| `0xD60d353610D9a5Ca478769D371b53CEfAA7B6E4c` | PlayerBook pID/name registry | 0 ETH | verified source |

Lineage: 36 contracts created by deployer `0xF39e044e1AB204460e06E87c6dca2c6319fC69E3` (26) and team EOAs `0x18E9…` (6), `0x8b4D…` (1 = PoWH3D P3D token, separate protocol queue rank 181), `0x7ac7…` (3); 33 runtime code hashes. No unaccounted Fomo3D value-holding family.

## 2. Bug / mechanism (FARM-13)
FoMo3D Long's winner is `round_[rID].plyr` — the last player to buy ≥ 1 whole key before `round_[rID].end`. `updateTimer()` adds `30 seconds` per whole key (`rndInc_`), max 24h (`rndMax_`). When the timer expires and `plyr != 0`, anyone's `buy*` or `withdraw()` executes `endRound()` and pays **48% of the pot to `plyr`** into `plyr_[winPID].win`, plus `potSplit_[team].gen` (25% for team 1) distributed to round key holders via `round_.mask`; the sole/remaining key holder can immediately `withdraw()`.

The last-buyer race is exploitable with **block stuffing / private orderflow** (the documented 2018 Fomo3D first-round exploit captured 10,469.64 ETH by stuffing 11 blocks; see `vuln/INCIDENTS.md` and `vuln/sections/farm-leverage.md` FARM-13). Any player able to exclude competing key purchases in the final 30-second window wins the pot for the cost of ~1 key. This is an unprivileged external-actor path (no admin role; `activate`/`setOtherFomo` are already consumed and team-only).

Additionally, Long's `isHuman()` only checks `extcodesize(msg.sender)==0` (no `tx.origin` check), enabling contract-construction calls to bypass `isHuman`; this supports the weak-PRNG airdrop path (`airdrop()` seed over block fields + `msg.sender`). At current `airDropPot_` (Long 0.063591 ETH) the airdrop tiers are **not net-positive** (0.1 ETH minimum buy wins 25% = 0.0159 ETH; 1 ETH wins 0.0318 ETH; 10 ETH wins 0.0477 ETH), so the live positive path is the pot/timer path, not the airdrop.

## 3. State at pinned block 26,676,533
- Long `rID_() = 173`, `activated_() = true`; `round_(173)` = `plyr=0, team=0, end=1797809807, ended=false, strt=1797802607, keys=0, eth=0, pot=13565130104987805 wei (0.013565130104987805 ETH), mask=0`.
- Block timestamp 1797829271 > end: the round is expired with `plyr == 0`. First buyer therefore enters `core()` directly and `updateTimer` sees old `plyr == 0` (timer set to `_keys/1e18*30s + now`, i.e. 30s for 1 key) and becomes leader.
- Contract balance 1,091.193370259065783077 ETH. Census of all 26,051 PlayerBook pIDs via Multicall3 `getPlayerVaults(1..26051)`:
  - user liabilities = 1,089.562631572827248831 ETH (14,919 nonzero players; top pID 4990 gen 38.810164 ETH),
  - `airDropPot_` = 0.063591190584892434 ETH,
  - round 173 pot = 0.013565130104987805 ETH,
  - **unaccounted surplus = 1.553582365548654007 ETH** (from Long.potSwap credits overwritten by `round_[new].pot = _res` in endRound; no sweep function — not extractable).
  Liabilities + airdrop + pot reconcile to balance minus the surplus; no unprivileged path to other players' `win/gen/aff` vaults was found (see matrix row 2/4).
- Soon: balance 83.653011815120457959 = liabilities 83.444295113269574973 + airDropPot 0.208716681564820286 + next-round pot 0.000000020286087273 (−24,573 wei dust).
- Fast: balance 0.591858165124714916 = liabilities 0.468959453442861133 + airDropPot 0.118657431050157935 + round 43 pot 0.003226280334847906 + 0.001015000296847942 surplus.

## 4. Exploit path (verified fork PoC)
1. Detect an expired/soon-to-expire Long round (current round 173 is expired, `plyr=0`, pot 0.0135651301 ETH).
2. Buy the minimum ≥1-key amount (`iWantXKeys(1e18) = 75,000,000,000,000 wei ≈ 0.00008 ETH` with buffer) via `buyXaddr(0, 1)` (team 1: `fees_=(43,0)`, `potSplit_=(25,0)` — team 1 maximizes gen returned to a sole key holder: 48% winner + 25% pot gen = 73% of the pre-existing pot).
3. For 30s (2-3 mainnet slots) be the last key buyer: use block stuffing/private bundle/builder orderflow to exclude competing buys; any competitor buy extends `round.end` by 30s/key and becomes `plyr`.
4. After expiry, call `withdraw()`; it runs `round_.ended=true; endRound(); withdrawEarnings(pID)` and transfers attacker's win + gen vault to `plyr_[pID].addr` (the attacker EOA) in the same transaction.

PoC: `waves/wave_5/work/fomo3d/fuzz/test/Fomo3D.t.sol::test_long_blockStuffing_lastBuyer_poc` (Foundry fork at block 26,676,533, DRPC archive).
Result: **PASS**, attacker balance delta = `9,882,056,976,641,095 wei = 0.009882056976641095 ETH` (before gas). Measured values reconcile to fee math:
- buy 0.00008 ETH (1.066 keys), team 1: gen 43% = 0.0000344 ETH to attacker mask; pot +43% = 0.0000344; 2% Jekyll, 1% Fast.potSwap, 10% affiliate fallback→P3D/Divies, 1% air.
- pot at endRound = 0.013565130104987805 + 0.0000344 = 0.013599530104987805; win 48% = 0.006527774450394146; potSplit gen 25% = 0.003399882526246951 to sole keyholder; sum payout = 0.0000344 + 0.00652777445 + 0.00339988253 = 0.00996205698 ETH; net of buy = **0.00988205698 ETH**.

## 5. Economics (mainnet gas)
- Capital outlay: 0.00008 ETH (~$0.12 at $1,505/ETH); no flash loan needed.
- Gross net: 0.009882 ETH (~$14.87).
- Gas: two transactions ~200k gas each; at observed base fee 0.058 gwei ≈ 0.000023 ETH; block stuffing 2 blocks at 30M gas × 0.058 gwei ≈ 0.0035 ETH (or private builder bundle tip). Estimated net ≈ **0.0064 ETH (~$9.6)** if stuffing 2 blocks, or ~0.0098 ETH if confidence/private orderflow avoids stuffing.
- Trigger/gate: **timing/MEV**. Must be last qualifying buyer before expiry; competitor buys add 30s each. At current activity, rounds 170–172 show small 0.000076–0.000085 ETH buys and withdraws around round ends (e.g., 0x4444… at block 26670289 buy 0.0000762 ETH, 0x6d12… at 26666877 buy 0.00008 ETH + name registration), confirming active snipers. Extraction scales linearly with the pot (e.g., rounds 171/172 pot 0.045/0.054 ETH gave winner ~0.022–0.026 ETH for a 1-key buy).
- Other paths non-positive: airdrop PRNG precompute (Long `isHuman` bypass) prize < minimum 0.1/1/10 ETH buy + fees; Soon/Fast have `tx.origin` check or ICO phase; Divies `distribute()` buys P3D for Divies and pays only a referral bonus requiring 100 P3D (~0.37 ETH) vs 0.031 ETH bonus; JekyllIsland member functions gated.

## 6. Risks / caveats
- Competition/MEV: a competing sniper can buy in the final window; without block-stuffing/builder access the risk is losing the 0.00008 ETH stake + gas (bounded <$0.2).
- Current absolute value is small (~$10) because the live pot is 0.013565 ETH; the 1,091 ETH TVL is owner-bound player-vault liabilities, not extractable by this path. Historical exploit captured 10,469 ETH when the pot was large.
- Block stuffing relies on paying to fill/deny inclusion for 2 blocks; if the market is builder-dominated, use a private bundle with a buy in the last block before expiry (or bundle stuffing txs + final buy).
- No mainnet transactions were sent; PoC is fork-only.

## 7. Reproduction
```
cd research/campaigns/remaining-defi-categories/waves/wave_5/work/fomo3d/fuzz
FORK_URL=<ethereum archive rpc> forge test --fork-url $FORK_URL --fork-block-number 26676533 -vv
# PASS test_long_blockStuffing_lastBuyer_poc -> attacker_gain_wei 9882056976641095
```
`Fomo3DTest` also contains `testFuzz_unregistered_withdraw_cannot_extract` (256 fuzz runs PASS, unregistered EOA gets 0) as a negative control that other users' vaults are not reachable via `withdraw()`.
