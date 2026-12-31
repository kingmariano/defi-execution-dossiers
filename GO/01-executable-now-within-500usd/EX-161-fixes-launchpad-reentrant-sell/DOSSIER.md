# Fixes Launchpad — `FixesTradablePool.sellTokens` recipient reentrancy drains bonding-curve FLOW reserve

- **Target:** `fixes-launchpad` (queue rank 1149; category Launchpad; track prediction-launchpad; wave 23 / agent 25)
- **Chain:** Flow mainnet
- **Pinned block (fork height):** `175335350` (flow-mainnet)
- **Verdict:** EXTRACTABLE — confidence HIGH
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_23/work/fixes-launchpad/fuzz/poc_reentrancy_test.cdc`
- **Control:** `research/campaigns/remaining-defi-categories/waves/wave_23/work/fixes-launchpad/fuzz/control_normal_sell_test.cdc`
- **Reproduce (on Prized):**
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_23/work/fixes-launchpad/fuzz
  /tmp/flowcli/flow-cli test poc_reentrancy_test.cdc --output inline
  /tmp/flowcli/flow-cli test control_normal_sell_test.cdc --output inline
  ```

## Protocol and addresses

Fixes Launchpad is the Fixes World `fixes-coins` launchpad on Flow mainnet. Its
DefiLlama TVL (`FixesTVL.getAllLockedCoinFlowValue()`) is the sum of:

1. FLOW held in each child token account's active `FixesTradablePool`
   bonding-curve `flowVault`;
2. tokens locked in `FixesTokenLockDrops` lockdrop pools (valued at FIXES
   benchmark / stFlow conversion); and
3. FLOW value of `FGameLottery` pools estimated through the same bonding curve.

At pinned height `175335350`, `getAllLockedCoinFlowValue()` returned
`2557.86930838 FLOW`. 17 pools were active local bonding curves with
`744.0085 FLOW` of FLOW-equivalent flow reserves; the largest was `$RDB`
(`0x84509c2a28c0de41`) with `301.32536912 FLOW` in its pool.

| Role | Address |
|---|---|
| Fixes main account (38 verified Cadence contracts) | `0xd2abb5dbf5e08666` |
| `FixesTradablePool` contract | `0xd2abb5dbf5e08666` |
| `FixesBondingCurve` contract | `0xd2abb5dbf5e08666` |
| `FixesTokenLockDrops` / `FixesTokenAirDrops` | `0xd2abb5dbf5e08666` |
| `FixesTVL` | `0xd2abb5dbf5e08666` |
| `$RDB` pool child account (PoC target) | `0x84509c2a28c0de41` |
| `$RDB` token contract (template on child) | `0x84509c2a28c0de41` (`FixesFungibleToken`, sha256 `df99965f564805af...`) |
| Other active pools | `0x763991b1118c20e7` ($SFF, 199.61 FLOW), `0x50a5877cb54ce2fb` ($WAVE, 137.67 FLOW), `0x9f8b11f87bdbde26` and other child accounts listed in `addresses/fixes-launchpad.json` |
| LockDrops pools | `$FIX` `0xb9cd93d3bb31b497`, `$FFR` `0x0ad212f89f63aded`, `$TBH` `0xef4162279c3dabaf`, `$BUCKSY` `0x790b8e6b2fa3760b` |

Source verified: all 38 contracts at `0xd2abb5dbf5e08666` have the same SHA-256
hashes at height `175335350` as `fixes-world/fixes@0794e94` (normalized); the
on-chain bytecode hash of `FixesTradablePool` is
`sha256:64881c3e1049fe09fcbebba0a630c6ef4eb4feee3a3412b21553bec2c8c0b588`
(size 97,984). Fork tests execute the deployed mainnet contracts.

## Bug

`FixesTradablePool.TradableLiquidityPool.sellTokens` validates the caller's
token vault and computes the sale price from the **current** circulating supply,
withdraws FLOW from `self.flowVault`, pays protocol/subject fees, and then sends
the proceeds to a caller-supplied `recipient` **before** crediting the sold
tokens back into `self.vault`:

```cadence
// FixesTradablePool.cdc, sellTokens (active bonding-curve branch)
let totalPrice = self.getSellPrice(tokenVault.balance)
...
let payment <- self._withdrawFlowToken(totalPrice)
...
recipient.deposit(from: <- payment)      // line 1408: external call before state update

// deposit the tokens to the token vault
let tokenAmount = tokenVault.balance
self.vault.deposit(from: <- tokenVault)   // line 1412: supply/reserve update AFTER callback
```

`getSellPrice(amount)` calls
`curve.calculatePrice(supply: self.getTradablePoolCirculatingSupply() - amount,
amount)`, and `getTradablePoolCirculatingSupply()` reads
`minter.getTotalAllowedMintableAmount() - self.vault.balance`. Because the sold
tokens are not deposited into `self.vault` until after `recipient.deposit`
returns, a recursive call to `sellTokens` made from inside
`recipient.deposit(...)` sees the **old, higher circulating supply** and is paid
at the pre-sale curve price for every chunk.

Flow/Cadence does not enforce EVM-style reentrancy locking on capability
borrows, and `sellTokens` has no reentrancy guard. A custom
`FungibleToken.Receiver` resource can therefore re-enter
`FixesTradablePool.borrowTradablePool(poolAddr)!.sellTokens(...)` while the
outer sale is still unwinding. Each nested sale receives the same high unit
price and withdraws FLOW from `flowVault`, until the reserve is drained. The
token vaults are deposited only while unwinding, so the reserve stays
under-charged for every sale.

This is a coupled-state desync (supply/reserve ↔ payout) exploitable solely by
an unprivileged account that holds FRC20 tokens and deploys a receiver contract.

## Path (PoC on mainnet fork 175335350)

1. Attacker account acquires `$RDB` tokens from the active curve using the
   public `FixesTradablePool.buy` helper (creates ordinary Fixes inscriptions in
   its own account).
2. Attacker deploys `ReentrantSeller.Seller` implementing
   `FungibleToken.Receiver`, holding a capability to withdraw its own `$RDB`
   vault and a `rounds` counter.
3. Attacker calls `pool.sellTokens(firstChunk, recipient: seller)`.
4. Inside `sellTokens` → `recipient.deposit(FLOW)`, `Seller.deposit` deposits the
   FLOW, then if `rounds > 0` withdraws another token chunk from the attacker's
   FIXES vault and calls `pool.sellTokens(nextChunk, recipient: &self)`.
5. The nested `sellTokens` recomputes `getSellPrice` on the unchanged
   `vault.balance`/circulating supply, withdraws the same high FLOW price from
   `flowVault`, and calls `recipient.deposit` again. Recursion repeats for the
   configured depth (computation limit ~10,000 units caps depth at ~6–8 on
   mainnet transaction compute).
6. After unwinding, all sold token chunks are deposited into `self.vault`, but
   the pool's FLOW reserve has already been paid multiple times at the stale
   pre-sale price. Attacker forwards the accumulated FLOW to its own vault.

## Before / after state (fork height 175335350; UFix64 1e-8 FLOW units)

PoC parameters: attacker funded with `1000 FLOW` from the fork service account;
buy `900 FLOW`; chunk = `0.15 * tokens bought`; `rounds = 5` (6 sales total).

| Quantity | Before buy | After 900 FLOW buy | After reentrant attack | Delta vs. initial |
|---|---:|---:|---:|---:|
| `$RDB` pool `flowVault` (FLOW) | 301.32536912 | 1196.67622212 | **69.50883342** | **-231.81653570** |
| Attacker FLOW balance | 1000.00100000 | 100.21560000 | **1221.53255180** | **+221.53155180** |
| Attacker `$RDB` balance (tokens) | 0 | 1,187,669.39466453 | **118,766.93946651** | **+118,766.93946651** |
| `$RDB` pool tokens | 18,973,989.40181531 | 17,786,320.00715078 | 18,855,222.46261729 | -118,766.93946651 |

The attacker spent `899.78540000 FLOW` (price `895.28647300` + protocol fee
`4.49892700` + inscription reserve `0.21460000`) to buy 1,187,669.39 RDB, then
received `1,121.31695180 FLOW` net from 6 sales that were all priced against the
stale post-buy supply. Immediate net FLOW gain is `+221.5315518 FLOW` while
still holding 10% of the bought RDB. In UFix64 units: pool reserve
`30132536912 -> 6950883342` (8-dec units, -23,181,653,570 units); attacker
`100000100000 -> 122153255180` units (+22,153,155,180 units).

**Normal-sell control** (`control_normal_sell_test.cdc`): same 900 FLOW buy then
a single ordinary `sellTokens` of all tokens returns attacker
`1000.00100000 -> 990.81546360 FLOW` (-9.18553640), with pool reserve
`301.32536912 -> 301.38530393`. The reentrant path is the difference.

## Economics and affected value

- At fork height 175335350, DefiLlama target TVL is `$28.564768426`
  (`2557.86930838 FLOW`, implied `$0.0111674/FLOW`). The PoC's immediate FLOW
  profit is `221.5315518 FLOW ≈ $2.47`, plus `118,766.94` RDB tokens. The
  targeted pool alone lost `231.8165357 FLOW` of its `301.32536912 FLOW` curve
  reserve (~77% of that pool's flow reserve).
- **All 17 active bonding-curve pools share the same code path**, with
  `744.0085 FLOW ≈ $8.31` of active FLOW reserves at the pinned block; the same
  attack can be applied per pool. The largest are `$RDB` (301.33 FLOW),
  `$SFF` (199.61 FLOW), `$WAVE` (137.67 FLOW), `$FFR` (51.71 FLOW), `$ROGER`
  (23.37 FLOW), `$BUCKSY` (13.64 FLOW). LockDrops locked-token value
  (~`1813 FLOW` of the TVL) is not drained by this path, but the active curve
  reserves are directly at risk.
- **Gate:** none requiring a role, signature, whitelist, or oracle. Attacker
  needs only its own Flow account, a custom `FungibleToken.Receiver` resource,
  FRC20 tokens bought from the public curve, and working capital (~3× the
  target pool's flow reserve to fully drain it; 900 FLOW / ~$10 in the PoC).
  A flash loan or own capital can supply it; Flow transaction compute limits
  cap recursion depth at ~6–8 sales, which is sufficient to drain ~77–100% of a
  pool with the chunk sizing above.
- Protocol fees are accounted: each buy/sale pays 0.5% protocol fee; the PoC's
  net numbers are already after those fees and the ~0.2146 FLOW inscription
  reserve.

## Risks and notes

- The function has no `nonReentrant`/callback guard and updates `self.vault`
  after `recipient.deposit`; the natural fix is to deposit `tokenVault` into
  `self.vault` before paying the recipient (or update supply/accounting before
  the external call) and/or restrict/validate recipients.
- Only the active local bonding-curve branch is affected. Once a pool is
  handed over to the SwapPair (`isLocalActive() == false`), `sellTokens`
  delegates to the AMM `pair.swap` before depositing to the recipient, so the
  1 inactive `$FIX` pool and inactive/handovered pools are not exposed to this
  exact stale-supply path.
- Existing fixes-world prior-wave finding (EX-102, `EVMAgent` signature replay)
  is separate and affects entrusted accounts, not the launchpad TVL; this
  dossier is the new launchpad-specific finding.
- No mainnet transaction was broadcast; PoC is a read-only Flow CLI fork test.
