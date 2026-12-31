# PumpXY — v1 bonding-curve non-inverse `power` creates a reservable wedge that lets an existing holder steal up to ~85% of any new buyer’s deposit

- **Protocol:** PumpXY (Zircuit launchpad, DefiLlama slug `pumpxy`; queue rank 1171; track `prediction-launchpad`)
- **Chain:** Zircuit (chain id 48900), pinned block **39064903** (`0xa0265188a00893251c2707b434bf2038b6421d7cc7bf8cb8984bbee5a148691e`)
- **Primary family:** v1 factory `0x2FB9FbFF266CED68FCfEEC850e3ce9c58BB68Ec3`, formula `0x9223016B9688681c383BF65784A4a9c95fF544Bb`, listing manager `0xD2e47c02B8AaB3A80B056d548FD3914e7Da261C3`, 9 memecoin contracts (all 8,381-byte runtime; nearest live target `0xdFe9Ce0Ce67ABE5e3bA158591345F49AbCCE53b2`).
- **Verdict:** **EXTRACTABLE** (confidence **HIGH**)

## Bug

`v1` coins implement a Bancor-style bonding curve by calling `formula.power(baseN, baseD, expN, expD)`:

- `buy()` sets `targetSupply = 1e18 * power(55 * balance / 20, 5, 11)` and mints `targetSupply - totalSupply`.
- `sell(q)` computes `payout = address(this).balance - (20/55) * power(totalSupply - q, 1e18, 11, 5)` (minus 3% treasury fee), where `address(this).balance` is the **current ETH balance** of the coin contract.

The formula contract’s `power` is not an exact inverse for the exponent pair `(5/11)` vs `(11/5)` at the curve’s large bases: at the current state `inv(totalSupply) = (20/55)*power(totalSupply, 1e18, 11, 5)` equals the current balance only **after** a sell; after any buy, `balance > inv(totalSupply)`. The difference is a wedge equal to nearly all of the buyer’s net ETH deposit. Because `sell(q)` pays `balance - inv(totalSupply - q)`, any pre-existing token holder can sell **1 raw token wei** right after a buyer’s buy and receive the entire wedge (`balance - inv(totalSupply-1)`), abandoning the buyer with tokens backed only by the much smaller invariant reserve.

This is not merely rounding: on the live coin `0xdFe9Ce0Ce67ABE5e3bA158591345F49AbCCE53b2` at pinned block 39064903, `inv(totalSupply) = (20/55)*power(99,526e18, 1e18, 11, 5) = 33,933,290,744 wei` equals the contract balance exactly, while `F(balance) = 1e18*power(55*33,933,290,744, 20, 5, 11) = 96,904,000,000,000,000,000,000` tokens versus actual `totalSupply = 99,526,000,000,000,000,000,000` — the two functions have already diverged by 2,622,000,000,000,000,000,000 raw tokens on this coin. On coin `0x802D…` the divergence is larger: `F(balance) = 30,848,496,820,960,455,000,000` raw tokens vs `totalSupply = 71,019,080,000,000,000,000,000` after prior buys/sells, while `inv(totalSupply)` still equals the 10,894,493,538,870,711 wei balance. This confirms the non-inverse wedge is real on deployed state.

## Path

1. Attacker acquires the minimum token position on a v1 coin cheaply (on `0xdFe9…` the minimum successful buy is tiny):
   - `attackerBuy.buy{value: 1e12}(0)` at pinned state:
     - 3% fee `30,000,000,000` wei to treasury `0x7337f7DcB89F26ce0a169F1Fd84608E458309C4A`;
     - net `970,000,000,000` wei added to coin balance (balance `1,003,933,290,744` wei);
     - supply rises from `99,526,000,000,000,000,000,000` to `451,873,000,000,000,000,000,000`;
     - attacker receives `352,347,000,000,000,000,000,000` raw tokens.
2. A victim buys `0.1 ETH` (`1e17` wei) on the same coin:
   - 3% fee = `3,000,000,000,000,000` wei to treasury;
   - net `97,000,000,000,000,000` wei added; coin balance becomes `97,001,003,933,290,744` wei;
   - supply becomes `83,308,739,000,000,000,000,000,000`; victim receives `82,856,866,000,000,000,000,000,000` raw tokens.
3. Attacker sells **1 raw token wei**: `sell(1, 0)`:
   - `calculateSaleReturn(1) = 97,001,003,933,290,744 - inv(83,308,739e18 - 1) = 82,762,624,364,108,702` wei;
   - 3% treasury fee `2,482,878,730,923,261` wei; attacker receives **80,279,745,633,185,441** wei.
4. Attacker sells its remaining `352,347,000,000,000,000,000,000 - 1` raw tokens: receives **97,497,947,945,216** wei (3% fee on that leg too).
5. Attacker gross receipts = call1 + call2 = **80,377,243,581,130,657 wei**; attacker paid `1,000,000,000,000` wei; **net attacker profit = 80,376,243,581,130,657 wei (≈0.080376 ETH, ≈ $123 at $1,533/ETH)**. (In `evidence_forge3.log`, the line “attacker total received” logs `address(this).balance - aStart` where `aStart` is the pre-buy balance, so it is already the net delta 80,376,243,581,130,657; the next line subtracts `paid` a second time and is a mislabeled duplicate — the two individual leg logs 80,279,745,633,185,441 + 97,497,947,945,216 give the gross 80,377,243,581,130,657.) The victim still holds 82,856,866e18 tokens, backed by only the residual curve reserve (≈0.0141 ETH before the victim’s own 3% exit fee) instead of the 0.097 ETH net deposit — a loss of ~0.083–0.086 ETH out of 0.1 ETH (≈83–86%) on the first transaction.

The attack requires no admin key, no upgrade, no flash loan, and no special contract: an ordinary attacker contract/EOA with one minimal buy plus a backrun/sandwich of any victim buy. The same logic applies to the other v1 coins as soon as a buyer deposits (larger coins require a larger setup buy to clear the existing underflow threshold before minting, but the wedge remains proportional; on the smallest live coin `0xdFe9…` setup is 1e12 wei).

### State before/after (all exact raw units)

| Item | Before attacker setup | After attacker setup buy | After victim 0.1 ETH buy | After attacker 1-wei sell | After attacker remaining sell |
|---|---:|---:|---:|---:|---:|
| Coin ETH balance (`0xdFe9…`) | 33,933,290,744 wei | 1,003,933,290,744 wei | 97,001,003,933,290,744 wei | 14,238,379,569,182,042 wei | 14,137,866,220,784,913 wei (curve residual) |
| `totalSupply` | 99,526,000,000,000,000,000,000 | 451,873,000,000,000,000,000,000 | 83,308,739,000,000,000,000,000,000 | 83,308,739,000,000,000,000,000,000 − 1 | 82,956,392,000,000,000,000,000,000 |
| Attacker token balance | 0 | 352,347,000,000,000,000,000,000 | same | same − 1 | 0 |
| Victim token balance | 0 | 0 | 82,856,866,000,000,000,000,000,000 | unchanged | unchanged (`82,856,866e18`) |
| Attacker ETH PnL | 0 | −1,000,000,000,000 wei (paid) | unchanged | +80,279,745,633,185,441 wei | **gross +80,377,243,581,130,657 wei; net +80,376,243,581,130,657 wei** |
| Treasury 0x7337f7… | — | +30,000,000,000 wei fee | +3,000,000,000,000,000 wei fee | +2,482,878,730,923,261 wei fee | + additional 3% on second sale |

(Coin balance after the remaining sell is derived: total attacker gross receipts 80,377,243,581,130,657 + total sell fees 2,485,894,131,375,174 (caller1+caller2+fee1+fee2) = 82,863,137,712,505,831 wei total saleReturn, the final coin balance is 97,001,003,933,290,744 − 82,863,137,712,505,831 = 14,137,866,220,784,913 wei, which equals the exact curve inverse `inv(82,956,392e18) = 14,137,866,220,784,913 wei` (the two caller proceeds plus two 3% treasury fees account for the difference from 97,001,003,933,290,744); that residual is the backing for the victim’s 82.86M tokens. If the victim sells all 82,856,866e18 tokens, `saleReturn = 14,137,832,287,494,169` wei and after the 3% sell fee the victim receives `13,713,697,318,869,344` wei.)

## Economics

- Attacker setup: `1,000,000,000,000` wei (≈$0.0000015) + gas (Zircuit gas is low; <0.0005 ETH at observed gas price); attacker gross receipts `80,377,243,581,130,657` wei (≈0.08038 ETH) net of protocol fees → ~80,000× return on setup capital, +0.0803 ETH net.
- Victim loss: pays 0.1 ETH, receives 82,856,866e18 tokens; remaining reserve after attacker exits is 14,137,866,220,784,913 wei before exit fee (victim gets ≈0.013714 ETH after 3% fee on exit), i.e. ≈0.0863 ETH lost including exit fee (≈0.083–0.086 ETH before exit fee). The 3% buy fee (`3,000,000,000,000,000` wei) additionally goes to treasury.
- Gate: **a third-party buy must occur after the attacker’s setup position exists** (backrun/sandwich mempool or any future buyer). The attacker can hold the setup position indefinitely (no expiry; cap remains 9 ETH). There is no self-funded profit: two attacker accounts doing setup+buy+sell net lose the 3% fees; the extraction is specifically from an external buyer’s deposit.
- Reentrancy test (`test_reenter_smallcoin`): attacker buys 0.001 ETH and recursively re-enters `sell` during ETH receive; coin ETH delta = 0 and receiver got 0.0009409 ETH vs 0.001 ETH paid (loss) — reentrancy alone is not profitable because payout telescopes with current balance; the wedge path above is the positive finding.
- v2 family (`0x081B…` factory, `0xd7e6…` curve, `0x0Fe3…` listing, 6 coins including `0xAB0C…`) was checked separately: `curve.84d6183e(totalSupply)` equals coin balance exactly and `curve.ad267d3a(balance)` equals totalSupply exactly (exact inverse); `test_v2_roundtrip` paid 1e15 wei, received 980,100,843,520,107 wei (98.01%; 1% buy fee + ~1% sell-burn/fee), no wedge. v2 buy/sell have a reentrancy guard (`store_i` slot5 = 1/2). v2 is not part of this finding.
- Unused clone family (`b1D6…` factory, `A088…` formula, `f2E03…` listing) has 0 coins and zero balances; WETH9 clones `0x20CE…`/`0x26416…` hold zero ETH/supply. No other value-bearing v1 paths.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_24/work/pumpxy/fuzz/test/PumpXY.t.sol`
- Evidence log (passing 3/3 tests at pinned block 39064903): `research/campaigns/remaining-defi-categories/waves/wave_24/work/pumpxy/evidence_forge3.log`
- Run:
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_24/work/pumpxy/fuzz
  forge test -vv --fork-url https://mainnet.zircuit.com
  ```
  Test output:
  - `test_wedge_victim` PASS: attacker tokens `352347000000000000000000`, paid wei `1000000000000`, victim tokens `82856866000000000000000000`, coin balance after victim `97001003933290744`, attacker got for 1 wei token `80279745633185441`, got for rest `97497947945216`, total received `80376243581130657`, net profit `80375243581130657`.
  - `test_reenter_smallcoin` PASS: coin eth delta `0`, receiver eth delta `940900000000000` (loss vs 1e15 paid).
  - `test_v2_roundtrip` PASS: v2 paid `1000000000000000`, got `980100843520107`.
- Read-only state checks can be repeated with `cast call` at block 39064903: `totalSupply()` = `99526000000000000000000`, `balance` = `33933290744`, `cap()` = `9000000000000000000`, `calculatePurchaseReturn(970000000000)` = `352347000000000000000000`, formula `0x9223…` `0x32833d51(0xdfe9… counter)` etc.
- Two RPCs `https://mainnet.zircuit.com` and `https://rpc-zircuit-mainnet.t.conduit.xyz` return identical code at block 39064903 for all 26 discovered protocol contracts (verification block in work/pumpxy/recon/address_verify.json).

## Risks / caveats

- The finding is victim-dependent: it extracts a future buyer’s deposit; there is no pending victim at the pinned block. Existing holders could also capture the wedge once a buyer trades, but an attacker can cheaply become the dominant holder on `0xdFe9…` (setup cost 1e12 wei) and capture ~83–85% of a 0.1 ETH buy.
- If a victim uses a very small buy relative to the setup position, the wedge share scales with the victim’s net deposit; for 0.1 ETH it is ~83%, for larger buys up to ~85% (measured; see simulation in work/pumpxy/recon and forge output). If a victim sets a high `minOut`, their buy still succeeds because the check occurs before the attacker backrun; the victim only notices when exiting.
- 3% fees accrue to treasury `0x7337f7…` (EOA), not to the attacker; attacker profit already nets those fees out.
- No upgrade/proxy/admin path was used; the v1 coin `owner()` is an immutable creator address and has no mint/withdraw methods (only buy/sell/standard ERC20).
