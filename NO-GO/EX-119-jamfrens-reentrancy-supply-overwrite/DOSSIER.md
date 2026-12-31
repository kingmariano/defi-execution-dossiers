# JamFrens — v1 `sharesSupply` overwrite via `_safeMint` callback (unprivileged reentrancy)

- **Slug/target:** `jamfrens` (queue rank 988), SoFi / `payments-fintech`, Polygon
- **Status:** EXTRACTABLE (confidence HIGH) — no EX number assigned; parent assigns from EX-01
- **Chain / pinned block:** Polygon (chain id 137), fork at block **99500000** (timestamp 1798039135)
- **Vulnerable contract:** `JamfrensKeysV1` (v1) `0x3dbeA36CEd3cd155605b725faf7E3f66Dc5d6B2b` — 7.48 MATIC residual balance
- **Related:** `JamfrensLensKey` v1 `0x7bF16a338E846Db68d0617f1CcA3dFDC431C79aB` (ERC721A keys), LensHub `0xDb46d1Dc155634FbC732f92E853b10B288AD5a1d`
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_20/work/jamfrens/fuzz/test/JamfrensExploit.t.sol` (test `test_exploit_v1_supply_overwrite_single_tx`, PASS at block 99500000; log `test_pass.log`)
- **Source verification:** verified Etherscan source; runtime codehash `0xd0aaa2287ff7222552f3244aa054285e4cae6705a55e343851ab377181680031`; foundry executes deployed bytecode at pinned block on `https://polygon.drpc.org` (no model reimplementation).

## Bug / path

`JamfrensKeysV1.buyShares(creatorId, amount)` in v1 reads `supply = sharesSupply[creatorId]`, computes `afterSupply = supply + amount`, performs the payment check, then calls `jamfrensLensKey.mint(msg.sender, amount, creatorId)` **before** writing `sharesSupply[creatorId] = afterSupply`. `JamfrensLensKey.mint` uses ERC721A `_safeMint(to, amount)`, which calls `onERC721Received` on a contract buyer. v1 has **no `nonReentrant`** on `buyShares`, `sellShare`, or `sellShares` (v2/v3 later added `nonReentrant` and reordered the write).

During the mint callback the attacker calls `sellShares` on tokens it already owns. `_sell` reads the **still-old** `sharesSupply[creatorId]`, decrements it, burns the sold tokens and pays the seller. When the callback returns, the outer `buyShares` overwrites `sharesSupply[creatorId]` with its stale `afterSupply = oldSupply + amount`, undoing the supply decrement. The same high-price supply band can therefore be sold twice.

### Exact step sequence against creatorId `29009` (on-chain `sharesSupply == 1`, LensHub owner `0xe908c2D5613d24D49E376f19715c795DB8E04f81`)

v1 fees: buy fees 0/0; sell fees protocol 1% + creator 1% (seller receives 98%, protocol receives 1%, creatorFee 1% credited to `userClaimable[creator]`).

| Step | Call | Supply before → after | Curve price | Seller receives | Contract inflow/outflow (excl. creatorFee liability) |
|---|---|---|---:|---:|---:|
| 1 | `buyShares(29009, 5)` | 1 → 6 | `P(1,5)=55/4=13.75 MATIC` | — | inflow +13.75 |
| 2 | `buyShares(29009, 1)` | outer reads 6; callback sells 4 old keys at supply 6 → temp supply 2; outer overwrites **7** | buy `P(6,1)=36/4=9 MATIC`; callback sell `P(2,4)=54/4=13.50 MATIC` | 0.98×13.50 = **13.23** | inflow +9; outflow seller 13.23 + protocol 0.135 |
| 3 | `sellShares([remaining 2 keys])` | 7 → 5 | `P(5,2)=61/4=15.25 MATIC` | 0.98×15.25 = **14.945** | outflow seller 14.945 + protocol 0.1525 |

- Total attacker cost = 13.75 + 9 = **22.75 MATIC**. Total attacker received = 13.23 + 14.945 = **28.175 MATIC**.
- **Net profit = +5.425 MATIC** at pinned block (contract v1 balance falls **7.48 → 1.7675 MATIC**, decrease 5.7125 including 0.2875 protocol fee and 0.2875 creatorFee liability).
- Capital is recovered in the same single transaction (`Attacker.attack()` executes all three steps); no flash loan needed beyond ~22.75 MATIC same-tx inventory.
- Gas: attack call 822,869 gas; contract deployment ~0.48M gas; at observed Polygon gas price 275 gwei (`cast gas-price` 2026-12-23) total gas ≈ 0.36 MATIC. **Net after gas ≈ +5.06 MATIC** (~$0.30 at the TVL-implied ≈$0.059/MATIC).
- Economic note: value is small in USD but strictly positive after gas; the vulnerable v1 contract still holds 7.48 MATIC and the state (creator supply 1) has been unchanged for >600k blocks.

## Before / after state (pinned block 99500000)

- Before: v1 balance `7,480,000,000,000,000,000` wei; `sharesSupply(29009)=1`; attacker owns 0 keys; `userClaimable(ownerOf(29009))=0`.
- After PoC: v1 balance `1,767,500,000,000,000,001` wei (rounded exact `1.7675e18`); `sharesSupply(29009)=5`; attacker key balance 0; `userClaimable(ownerOf(29009))=0.2875 MATIC` (unclaimable in full because contract is left undercollateralized).

## Why this is unprivileged

The attacker is an ordinary contract address calling public `buyShares` (paying the curve price) and public `sellShares`; no owner/role/oracle/Lens-profile privilege is used. `creatorId 29009` already has supply 1 so the "first key only profile owner" gate passes for anyone. Only the attacker's own ERC721 receiver callback is used.

## PoC reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_20/work/jamfrens/fuzz
forge test -vv --fork-url https://polygon.drpc.org --match-test test_exploit_v1_supply_overwrite_single_tx
```

Expected PASS logs: attacker profit `5425000000000000000` wei; v1 loss `5712500000000000000` wei; final `sharesSupply(29009)=5`.

## Risks / limitations

- Small absolute USD value (~$0.30 at Dec-2026 MATIC price implied by TVL); still net-positive after gas. If gas price rises above ~1,800 gwei, net after gas approaches zero (5.425 MATIC / 1.3M gas ≈ 4,170 gwei break-even).
- Another trader buying creator 29009 before the exploit changes supply; creator 65632 is an equivalent supply-1 target, and the attack can be parameterized for any small supply.
- v3 `0xF06B...` (4743.94 MATIC) is not vulnerable to this callback bug because it is `nonReentrant` and updates `sharesSupply` before minting. It is however insolvent by ~216 MATIC (curve + migrated/unclaimed creator liabilities ≈4959.6 vs 4743.94 balance), and v2 `0xda78...` has `protocolSellFeePercent=1e18` bricking sells; neither yields a zero-cost unprivileged profit path in this audit.
- Secondary lineage discovery: early internal-ledger contract `0x6941...` holds 61.07 MATIC and reconciles exactly to liabilities (curve div5 55.4 + unclaimed creator fees 5.67), with ReentrancyGuard and per-creator `sharesBalance`; no unprivileged path found.
