# Moret — unauthenticated repeated `rebalance()` drains perp-vault USDC to caller

## Protocol
- **Target:** Moret (queue rank 1655, wave 34 agent 04)
- **Category / track:** Options Vault / `basis-options`
- **Chain:** Polygon (chain ID 137)
- **Value-holding contract:** `0x6585Dbf25CD7A5952B1017F1C5A9081593E34D59` (early Moret perp token/vault; ERC-20 LP token with `totalSupply = 1e18` at discovery)
- **Related factory lineage:** Moret deployer EOA `0x015b5fd572de0a7c1478075e1710a0505184520d` created the contract directly (tx in `waves/wave_34/work/moret/evidence/creator_015b_creations_compact.json`); one of 336 direct creations clustered into 239 runtime-code clusters.
- **Pinned state:** Polygon block `99811250` (timestamp `1798422407`, hash `0xcfa3f2be9bf0cdc3577af5f1810fd8fafccfbaa790de8dcb423ba120a6c39039`)
- **Function:** `rebalance()` selector `0x7d7c2a1c`

## Bug
`rebalance()` has **no caller authorization, no keeper allowlist, and no cooldown/state guard**. On every call it computes a payout from the vault's entire current USDC balance and transfers it directly to `msg.sender`:

Trace of the first call in the PoC (`forge test -vvvv`):
1. `0x6585…::rebalance()` calls oracle `0x890428f554D69e9a3693a957c576205F35A1553B::unwindOption(0)`.
2. Reads `USDC.balanceOf(0x6585…)` = `47,810` units ($0.047810).
3. Arithmetic library `0xb935ADd053e6239B11CB3EdE728419a9E7233893`:
   - `muldiv(47810, 124641869, 86400)` = `68,971,386`
   - `ethmul(68,971,386, 100000000000000)` = `6,897`
4. `USDC.transfer(msg.sender, 6,897)` — recipient is the unprivileged caller.
5. Emits `PerpRebalance(0, msg.sender)`.

The state-changing path does not update any last-rebalance timestamp, debt/funding checkpoint, or caller receipt. Calling again immediately computes the same ~14.426% ratio on the remaining balance and pays the caller again. `totalSupply` is unchanged, so the payout is taken directly from LP backing.

## Path / reproduction
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_34/work/moret/fuzz/test/MoretPoC.t.sol`
- **Run:**
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_34/work/moret/fuzz
  forge test --match-contract MoretPoCTest -vv
  ```
- **Result:** `2 passed` (fork pinned at block `99811250`). PoC uses attacker `0xBEEF`; no prank on any privileged role, no state override, no model change.
- **Observed per-call payouts for attacker `0xBEEF`:**
  `6,897`, `5,902`, `5,050`, `4,322`, `3,698`, `3,165`, `2,708`, `2,317`, `1,983`, `1,697` USDC units.
- **After 10 calls:** attacker gains `37,739` units = **$0.037739 USDC**; vault balance falls `47,810 → 10,071` units (`$0.047810 → $0.010071`); `totalSupply` stays `1e18`.
- **Maximum direct drain:** 40 repeated calls move `47,713` units (`$0.047713`), leaving `97` units of dust.

## Before/after state

| State at pinned block 99811250 | Value |
|---|---:|
| Vault USDC balance | 47,810 units ($0.047810) |
| LP `totalSupply()` | 1,000,000,000,000,000,000 (`1e18`) |
| Attacker USDC before | 0 |
| Attacker USDC after 10 calls | 37,739 units ($0.037739) |
| Vault USDC after 10 calls | 10,071 units ($0.010071) |
| LP supply after | 1e18 (unchanged) |
| Protocol USDC fees involved | 0 (attacker takes LP principal directly) |

## Economics (net after gas)
At the observed pin-time market values:
- Polygon `eth_gasPrice` ≈ **275 gwei** (block base fee 250 gwei).
- POL price ≈ **$0.05575** (CoinGecko / DefiLlama, 2026-12-28).
- 10 separate calls: first call gas ≈ 140,383 + 21,000 intrinsic; next 9 calls ≈ 123,283 + 21,000 each → **~1,459,930 gas**.
- Gas cost: `1,459,930 × 275 gwei = 0.40148 POL ≈ $0.02238`.
- Gross extraction in 10 calls: **$0.037739**.
- **Net attacker profit: ≈ +$0.01536** at current gas/token prices.

This is a low-value but real positive-net path. It is gas/timing-gated: breakeven is ≈ $0.094/POL at 275 gwei for the 10-call sequence, or gas price ≈ 466 gwei at $0.05575/POL. Full 40-call drain (~$0.047713 gross vs ~$0.085 gas) is unprofitable; optimal is ~10–11 calls, leaving ~$0.008–$0.010 dust in the vault. No flash loan, bridge, capital lockup or private role is needed; only gas.

## Scope coverage of the exploit
All 17 identified Moret value-holding contracts were probed with the same `rebalance()` call:
- **Exploitable:** `0x6585Dbf25CD7A5952B1017F1C5A9081593E34D59` only.
- **Reverted:** `0xD60f…`, `0x3E91…`, `0x83A2…` → `>0denom`; `0x203a…`, `0x5ec0…`, `0xd327…` → `Not for rebalance`; `0x33ae…`, `0xE203…`, `0x00c8…`, `0x716d…`, `0x3cb4…`, `0x5241…`, `0x8a80…` → `unwind not allowed` or balance-check revert; `0x008e…`, `0x56e8…`, `0xc4c8…` (FixedIndex vaults) → `Capacity breached`. Details in `waves/wave_34/work/moret/fuzz/test/MoretAllReb.t.sol`.

## Impact and risk
- **Direct loss:** LP principal in vault `0x6585…` is siphoned to any caller. LP holders (including any address holding the `1e18` supply) cannot claim the drained amount; the share token becomes undercollateralized.
- **Materiality:** Tiny in USD terms (~$0.048 total vault balance) and depends on low gas/POL price; still economically positive at the observed pin, and the bug is unauthenticated and repeatable. It also demonstrates a general accounting flaw in the Moret perp/vault family (caller reward computed on total balance with no time/role gate); other vaults in the family may become exploitable if their oracle/withdrawal gates change.
- **Class mapping:** U-02 value custody, U-03 unprivileged entry, U-07 fee/reward accounting, BAS-06 LP/premium accounting, BAS-08 rate/funding accumulator sign/precision.

## Suggested fix
- Restrict `rebalance()` to an authorized keeper or require a signed keeper authorization.
- Never compute caller payout as a percentage of the entire vault balance; compute only from explicitly accounted accrued funding/yield since the last checkpoint, deduct it from LP NAV, and cap it.
- Persist `lastRebalance`/per-epoch checkpoint and enforce a cooldown/monotonic time delta so repeated immediate calls cannot compound.
- Add a solvency invariant: `sum(eligible LP claims) + pending fees <= USDC.balanceOf(vault)` after every rebalance.
