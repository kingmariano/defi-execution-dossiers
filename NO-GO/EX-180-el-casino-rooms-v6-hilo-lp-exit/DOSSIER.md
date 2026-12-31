# EL-Casino Rooms — V6 HiLo two-step exit pays gross pool share and shifts locked SAFE payout loss to the remaining LP

- **Protocol:** EL-Casino Rooms (DefiLlama `Luck Games`, track `nft-gaming`, queue rank 1265, wave 26 agent 8)
- **Chain:** Robinhood Chain (chain id 4663), single-chain deployment; live at pinned block
- **Pinned block:** `145270000` (`2026-12-24 00:40:57 UTC`)
- **Verdict:** **EXTRACTABLE — HIGH**
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_26/work/el-casino-rooms/fuzz/test/HiLoExitExploit.t.sol`
- **Evidence log:** `research/campaigns/remaining-defi-categories/waves/wave_26/work/el-casino-rooms/evidence/poc_exploit.log`
- **Inventory:** `research/campaigns/remaining-defi-categories/waves/wave_26/work/el-casino-rooms/evidence/{inventory.json,games.json}`

## Addresses (Robinhood Chain, block 145270000)

| Role | Address | Evidence |
|---|---|---|
| **Target V6 HiLo room (WTF pool)** | `0x7Fa82e87c6b72c323aA60E215376450A30536d61` | `version()=6`, `paused()=false`, `token()=0x334e...47fd`, `poolBalance()=1,999,102.891266431525139539`, `totalShares()=1,998,000.000000000000000415`, `totalStreaks()=0`, `lockedLiability()=0`, `config()=(rtp 9400, fee 0, maxWin 500, minBet 1e18, maxBetRatio 200)`; `getGameInfo` name `WTF`; code hash in inventory |
| **Sibling V6 HiLo room (TEST pool)** | `0x666C9c3C327047B6E57e0c2e12bff43374DB95F3` | Same V6 `HiLoFactoryV6` family, token `0xF60E...3537` (`TEST`), poolBalance 2,005,816.48 tokens, `version()=6`, `totalStreaks()=1` (lost), unlocked 0 |
| **V6 HiLo factory** | `0x69EeAB0020EbD064AFAA8e35D0E64f6b8a2842b4` | `src/v6/HiLoFactoryV6.sol:HiLoFactoryV6` (Sourcify verified); `getTotalGames()=2`; deploys `HiLoGameV6` rooms; created by deployer 0x12d2... nonce 169 |
| **WTF bet token** | `0x334eCF7C48AF13c035d17856f980699Aa76f47fd` | `symbol()=WTF`, 18 decimals, pool `WTF/WETH 1%` on Robinhood Chain (GeckoTerminal price $0.000002332155662, reserve $2,108.58 at snapshot) |
| **TEST bet token** | `0xF60E383667DDCdf98327601dAb236e41bF673537` | `symbol()=TEST`, 18 decimals, pool `TEST/WETH 1%` ($0.000002332268555, reserve $1,376.54) |
| **V6 base implementation** | inherited by game | `src/v6/CasinoGameBaseV6.sol:CasinoGameBaseV6` (Sourcify exact source) — `requestUnstake` L315-326, `claimUnstake` L328-348, `_autoSettle` L255-267 |
| **V6 fee hub** | `0x66DF90B6B074f7c49906c2bB0A8E5bf3773879d0` | `CasinoHubV6`; `feeInfo()=(0xB652489Fd7c54fae145AFa91300BE1c31832988f, 100)` → platform 1%, treasury `0xB652...` |
| **Room owner / initial LP** | `0xEFe0E7cFb9897Cc0A6EC49100342490E59a2Fbf3` | `owner()` of both V6 HiLo rooms; Sourcify deployer2 contract (nonce 174, code len 12,762); holds the initial 1,998,000e18 shares; protocol-created LP whose pool is drained |
| **Legacy factories** | 10 empty factories | `0x18feb...` … `0xa5A139...` created by 0x8522 nonces 2370–2379, `getTotalGames()=0`; logged in `addresses/el-casino-rooms.json` |

Full 290-entry address set (85 live factories, 10 empty legacy factories, 3 hubs, 191 rooms, ELCAS token) and deployer lineage (0x8522 nonce 3367: 277 creations; 0x12d2 nonce 528: 70 creations) are in `addresses/el-casino-rooms.json` and result `address_discovery.lineage`.

## Bug / root cause

In V6 `CasinoGameBaseV6.claimUnstake()` (verified `src/v6/CasinoGameBaseV6.sol:328-348`):

```solidity
uint256 v = _assetsForShares(e.shares);                 // shares*(poolBalance+VIRTUAL)/(totalShares+VIRTUAL)
amount = v < e.value ? v : e.value;                     // gross share value, ignores lockedLiability
if (amount == 0) revert TooSmall();
if (amount > availableLiquidity()) revert LockedByOpenBets(); // only checks amount <= poolBalance-lockedLiability
...
totalShares -= e.shares;
poolBalance -= uint128(amount);                         // pays a share of the reserve to the exiting LP
token.safeTransfer(msg.sender, amount);
```

`_assetsForShares` is computed against **gross `poolBalance`**, which includes liquidity reserved in `lockedLiability` for open bets. The only guard after that is `amount <= availableLiquidity() = poolBalance - lockedLiability`. For a moderate reserve (e.g. 27% of pool), this check passes (claim 2.786M vs available 4.063M in the PoC), so an LP can exit at the **full gross share value** while a known payout remains payable to the same bettor account. After the LP exits, `poolBalance` is reduced by the gross claim and the later `_closeBet` pays the loser's payout in full, so the full payout loss is borne by the remaining LP shares instead of pro-rata.

The coupled-state pair is:

```
totalShares / stakerShares  <->  poolBalance  <->  lockedLiability (pending bets)
```

`requestUnstake` fixes `e.value = _assetsForShares(shares)` gross. `claimUnstake` never nets `lockedLiability` out of the share price. V7 explicitly fixes this: `_exitValue()` uses `avail = availableLiquidity()` as the numerator (`src/v7/CasinoGameBaseV7.sol:389-394`) and `claimUnstake()` calls `_exitValue` (L430-436). V6 has no such netting.

Why a HiLo room makes this deterministic: `HiLoGameV6._expireBet()` (L214-231) on a `SAFE` run idling past `IDLE_BLOCKS = 36000` L2 blocks calls `_cash(s)`, which pays `_pay(s, s.multBP) = bet * 1 * rtpBP / BP = 0.94 × bet` **to the player**; the run does not depend on the dealt card or any guess. Thus a bettor account can back its own LP position, open N `SAFE` runs in its own room, exit its LP shares gross while the runs are still `SAFE`, and then collect the deterministic `0.94 × B` idle payouts from the remaining LP's pool.

## Trigger path (deployed code, pinned fork; L2 clock mocked only to skip real-time waits)

1. Attacker (`0xA11CE`) funds `10,000,000e18` WTF (working capital; market price $2.332e-6/token, pool $2,108 liquidity) and approves the game.
2. `stake(A = 2,000,000e18 WTF)` → receives `1,998,896.613804872400932184e18` shares; totalShares 3,996,896.61e18; pool 3,999,102.89e18.
3. Loop 20 times: `b = floor(availableLiquidity()*199/10000)` (~`79–80k WTF` each; config maxBetRatio `200 bp`) → `start(b)` returns ids 0..19; after 20 commits `B = 1,603,736.633637044072019730 WTF`, pool = 5,570,764.792230735e18, `lockedLiability = 1,507,512.435618821427698539e18`.
4. Advance mocked L2 block +3; call `reveal(id)` for all 20 ids (permissionless; payout/outcome doesn't matter as the idle path pays fixed 1x×rtp in `_cash`). Each status becomes `SAFE` with `lastBlock=commit+3`.
5. Call `requestUnstake(attackerShares)` at L2 +3; `e.value = 2,786,007.233970712376516140e18`.
6. Advance L2 clock +244 (`EXIT_DELAY = REVEAL_DELAY + REVEAL_WINDOW + 2`); call `claimUnstake()`.
   - `v = _assetsForShares(e.shares) = 2,786,007.233970712376516140e18`
   - `availableLiquidity = 5,570,764.792230735 − 1,507,512.435618821 = 4,063,252.357e18`
   - `amount = v < e.value ? v : e.value = 2,786,007.233970712e18`; passes `amount <= availableLiquidity` (4,063,252.357e18); transfers 2,786,007.23 WTF to attacker and zeroes the attacker's shares/totalShares.
7. Advance L2 clock past `lastBlock + 36000`; call `settleExpired(100)` (permissionless; scans all 20 SAFE runs, `_expireBet` calls `_cash` and pays `bet×rtp = 0.94×b` each). Total idle payouts = `1,507,512.435618821427698539` WTF to attacker. `lockedLiability` returns to 0.
8. Attacker ends with `10,689,783.035952489732194949` WTF vs `10,000,000` funded → **profit = 689,783.035952489732194949 WTF** (before gas). Final pool = `1,277,245.122641200911504216` WTF (down from 1,999,102.891266431525139539; the owner/initial LP bears the loss; attacker's principal A was returned in step 6). `finalTotalShares = 1,998,000.000000000000000415`.

## Before / after state (block 145270000, fork test output)

| Item | Before | After |
|---|---:|---:|
| WTF room `0x7Fa8...` `poolBalance` | 1,999,102.891266431525139539 WTF | 1,277,245.122641200911504216 WTF |
| `totalShares` | 1,998,000.000000000000000415 | 1,998,000.000000000000000415 (attacker shares removed) |
| `lockedLiability` | 0 | 0 (all 20 SAFE runs settled by idle) |
| Attacker WTF balance | 10,000,000 WTF (deal-funded) | 10,689,783.035952489732194949 WTF |
| Attacker shares | 0 → 1,998,896.613804872400932184 | 0 |
| `settleCursor` / expiry | 0 | 20 (all rounds CASHED) |

Fork tests (`forge test --match-test test_v6_hilo_lp_exit_exploit -vv`, block 145270000): **PASS**; gas 6,406,014 (test including setup/deal; real transactions are ~20 start + 20 reveal + request/claim/settle calls, gas comparable); log `evidence/poc_exploit.log`.

## Economics (pinned-block data, 2026-12-24)

- **WTF price:** $0.000002332155662 (GeckoTerminal `WTF/WETH 1%`, reserve $2,108.58). Gross token profit `689,783.0359524897 WTF` = **$1.608681**.
- **Gas:** Robinhood Chain `eth_gasPrice = 20,054,000 wei` (0.020054 gwei); test gas upper bound 6,406,014 → `0.0001284 ETH`; ETH $1,526.17 (DefiLlama Coins) → **$0.1961**. Net = **+$1.4126**.
- **Capital / lockup:** `A = 2,000,000 WTF` + `B = 1,603,737 WTF` = 3,603,737 WTF ≈ **$8.40**; `A` is returned in step 6 after 244 L2 blocks (~25–60 s); `B` is locked as pending reserves until `IDLE_BLOCKS=36000` (~1 h at ~10 L2 blocks/s) and then paid out; only `B` is locked past claim. No flash loan, no oracle, no bridge; capital can be bought on WTF/WETH pool or borrowed.
- **Scaling:** using the same integer accounting at `A=2,000,000`, `N=50` max-2% bets (`B=4,057,706 WTF`, capital ~$14) gives profit ~1,745,259 WTF ≈ $4.07 (and drains ~87% of the initial pool); the two V6 HiLo rooms alone hold ~$4.7 each in pool. Other V6 rooms sharing `CasinoGameBaseV6` (`Tower`, `Crossing`, `HiLo`, multi-step `Blackjack` states) are candidates for the same exit-vs-reserve accounting pattern; the exact safe-state payout path is game-specific.
- **Gate:** gas price/ETH must remain below ~0.165 gwei at 6.4M gas ($1.61 gross) — ~8× observed 0.020054 gwei; L2 clock advancement (244 + 36,000 blocks) is wall-clock only, not attacker-dependent; no off-chain trigger. Net positive executable-now (1h wait). PoC models the L2 clock with `vm.mockCall` on ArbSys 0x64 only; all game calls hit deployed bytecode.

## Fix (V7 already applies)

V7 `CasinoGameBaseV7._exitValue()` computes `shares * availableLiquidity() / totalShares` (net of `lockedLiability`), and `claimUnstake()` uses that value. Porting the same net-of-reserve share pricing to V6 closes the path.

## Secondary observation (not used for the verdict)

`RouletteGameV3.revealMultiBet()` derives its seed from `betIds[0]` (`packed=sha256(commitHash, player, amount, betIds[0])`, `src/RouletteGameV3.sol:276-286,~408-438`), so a 10-bet `commitMultiBet` permits selecting among 10 candidate results; fixed in V4/V7 by a commit-time `group` id. The legacy V3 Roulette rooms hold old AVLO (~7.3M tokens, shallow pool; ~$5 nominal) / ELCAS pools and are economically secondary to the V6 HiLo LP exit; the finding stands on the V6 HiLo exploit above.
