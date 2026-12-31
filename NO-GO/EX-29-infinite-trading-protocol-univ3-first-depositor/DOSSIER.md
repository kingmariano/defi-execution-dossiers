# Infinite Trading Protocol — UniV3 auto-compounder first-depositor share inflation (unseeded live vaults)

**Slug:** `infinite-trading-protocol` · **Campaign:** remaining-defi-categories, Wave 8 Agent 21 (queue rank 392) · **Primary track:** `privacy-ai` (AI Agents)
**Chain:** Base (8453) · **Pinned block:** 73314539 · **No EX number assigned (parent assigns from EX-01).**

## Protocol / affected code

Infinite Trading Protocol (ITP) operates `UniV3AutoCompounder` vaults on Base as ERC-1967 proxies. All five
vaults currently delegate to implementation **`0x1c0D7650E200199395b1b5AB109f7914D13D724d`**:

| Vault (proxy) | Pair | totalShares @ 73314539 | totalLiquidity @ 73314539 |
|---|---|---:|---:|
| `0xf0e3305e81744e4dfa2d01c0a145814357a89018` | ITP/USDC | 0 | 0 |
| `0x2fe57c7a0978d5bA39461572b87db41131b43646` | ITP/cbXRP | 0 | 0 |
| `0xa1bCA9F6d9618348e7C33284082e2959a3449aA8` | ITP/cbEGGS | 0 | 0 |
| `0xd75d5d3ef0880ff25fd66d4fdf5b461ffb97674d` | ITP/AERO | 0 | 0 |
| `0xd248b1e882c4444674D83eF912713113B719f7Ce` | WETH/cbEGGS | 3.745e18 | 3.834e18 (seeded, not first-depositor exposed) |

Implementation `0x1c0D...` is the pre-fix UUPS build created by deployer/ops wallet `0xE6C312...`
(creator tx `0x100b5f4c...`). Its selector set contains `initialize(address,address,uint24,address,address,address,address)`
and UUPS functions but **does not contain** `MINIMUM_LIQUIDITY()` (`0xba9a7a56`). The repository's own fix
commit `ce5c2126` (2026-09-05, "fix: prevent first-depositor share inflation attack in UniV3AutoCompounder")
reports the same deployed clones run this initializer-based vulnerable build and says two live vaults were
unseeded/exploitable at that time; now four live vaults have `totalShares == 0`.

## Bug

In the deployed `deposit` path (matched by the vault ABI and by runtime behavior; historical vulnerable
source is commit `393e6a6d` `contracts/src/UniV3AutoCompounder.sol` deposit):

- Subsequent deposits call `increaseLiquidity(tokenId, amount0Desired, amount1Desired)` and compute
  `shares = uint256(liquidityAdded) * totalShares / liquidityBefore` (floor division) with no
  `MINIMUM_LIQUIDITY` lock and no `require(shares > 0)`.
- A first depositor can:
  1. Seed the unseeded vault with a dust deposit so `totalShares = liquidityAdded` is as small as 1.
  2. Call `NonfungiblePositionManager.increaseLiquidity(tokenId, ...)` **directly from the attacker wallet**
     (Uniswap V3 `increaseLiquidity` is permissionless for any tokenId) to donate liquidity to the vault's
     existing NFT position without minting any vault shares. `liquidityBefore` becomes huge while `totalShares`
     stays tiny.
  3. When a victim later calls `deposit`, their `liquidityAdded` is divided by the inflated
     `liquidityBefore` and multiplied by tiny `totalShares`; floor division yields **0 shares**. The victim's tokens
     remain in the vault's position).
  4. The attacker (still the sole shareholder) calls `withdraw(totalShares)`, removing all liquidity and
     receiving the victim's deposited tokens in addition to recovering the donation.

This is the classic first-depositor/first-deposit share-inflation attack on an ERC-4626-like liquidity vault
with no dead-shares lock. It is an agent-vault share-accounting bug (`PRI-12`, `U-05`, `U-08`, `U-03`).

## Live proof of concept (Base fork, block 73314539)

Harness: `research/campaigns/remaining-defi-categories/waves/wave_8/work/infinite-trading-protocol/fuzz/test/UniV3FirstDepositor.t.sol`
(`forge test --fork-url <Base archive RPC> --match-contract UniV3FirstDepositorTest -vv`, 1,000-run fuzz + deterministic PoC).

Deterministic witness on vault `0xa1bC...` (ITP/cbEGGS):

1. Attacker `deposit(200 wei ITP, 1 wei cbEGGS, -887200, 887200)` → **shares = 1, liquidity = 1**
   (initial `totalShares=0, totalLiquidity=0`, tokenId `5168834`).
2. Attacker calls `NFPM.increaseLiquidity(tokenId=5168834, amount0Desired=50 ether ITP, amount1Desired=1 ether cbEGGS)`
   directly → **liquidity donated = 322,490,018,577,790,231** (used 49.999999999999999998 ITP + 0.002079996241646070 cbEGGS);
   totalShares remains 1; totalLiquidity becomes 322,490,018,577,790,232.
3. Victim calls `deposit(10 ether ITP, 10 ether cbEGGS, ...)` → vault pulls 10 ether of each; `increaseLiquidity`
   uses **9.999999999999999969 ITP + 0.000415999248329214 cbEGGS**; `shares = floor(liquidityAdded * 1 / liquidityBefore) = 0`.
   The vault returns unused cbEGGS dust, so victim's net loss = 9.999999999999999969 ITP + 0.000415999248329214 cbEGGS.
4. Attacker calls `withdraw(1)` → totalShares → 0, totalLiquidity → 0; attacker PnL:
   **+9.999999999999999967 ITP + 0.000415999248329212 cbEGGS** (exactly the victim's principal minus rounding).
   Pre-existing pending fees (`tokensOwed`: 26.132697034814230529 ITP + 0.001366274252861069 cbEGGS) are unchanged;
   this PoC does not rely on fee capture.

Fuzz test `testFuzz_firstDepositorVictimSharesZero` ran **1,000 runs** with victim deposit 1–20 ether and passed
all runs (victim shares always 0; attacker gains ITP and cbEGGS). The same implementation is behind the other
three unseeded vaults (`0xf0e3`, `0x2fe5`, `0xd75d`), so the same attack applies to each.

## Before / after state (pinned block 73314539, vault 0xa1bC...)

| State | Before attack | After seed | After donation | After victim deposit | After attacker withdraw |
|---|---:|---:|---:|---:|---:|
| vault totalShares | 0 | 1 | 1 | 1 | 0 |
| vault totalLiquidity | 0 | 1 | 322,490,018,577,790,232 | 386,988,022,293,348,278 | 0 |
| victim shares | 0 | — | — | **0** | — |
| position tokensOwed0 (ITP wei) | 26,132,697,034,814,230,529 | same | same | same | same |
| position tokensOwed1 (cbEGGS wei) | 1,366,274,252,861,069 | same | same | same | same |

## Economics

- **Victim loss / attacker gain (PoC):** 9.999999999999999969 ITP + 0.000415999248329214 cbEGGS. At 2026-12-21
  reference prices (ITP $0.005117686 from DefiLlama coins; cbEGGS NAV = 13.557409019287584172 ETH / 12,436.791481215966570221
  supply ≈ 0.00109010 ETH × ETH $1,490.39 = $1.6247), value ≈ **$0.05185**. Profit scales linearly with the
  victim's deposit; the PoC victim is small (10 ITP). A victim depositing 10,000 ITP (~$51) loses ~$51.
- **Attacker capital / gate:** temporary donation of ~50 ITP + 1 cbEGGS in the PoC (minimal donation > victim
  liquidity; with 1-share seed, donation ≈ victim's liquidity). Donation is fully recovered on `withdraw`; the
  attacker can use flash capital or own funds. **Gate:** requires a subsequent depositor into an unseeded vault
  (attacker is first depositor or front-runs the first deposit). Four listed vaults are unseeded at the pinned
  block; no existing depositor funds are at risk in those four (only pre-existing pending fees, which remain
  untouched by this exploit). The seeded 0xd248 vault is not affected by this first-depositor path.
- **Gas:** a handful of Base transactions; at 2026-12-21 Base gas costs, gas is far below the stolen deposit for
  any meaningful victim deposit. Net positive.
- **Source of profit:** the victim depositor's principal, not protocol backing; still an unprivileged extraction
  from a user who deposits while the vault has no shares. This is the exact attack class the project's commit
  `ce5c2126` documents as "unseeded and exploitable today" and says was being remediated separately.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_8/work/infinite-trading-protocol/fuzz
FORK_URL=<Base archival RPC at/after block 73314539> \
  FOUNDRY_FUZZ_RUNS=1000 forge test --match-contract UniV3FirstDepositorTest -vv
```

Test uses only local fork state; no mainnet transactions. See `recon/itp_chain_state.txt` for the on-chain
factory/vault/manager enumeration and `addresses/infinite-trading-protocol.json` for the full 96-address set and lineage.

## Risks / limits / remediation

- **Confirmed on deployed code:** selector scan of implementation `0x1c0D...` (no `MINIMUM_LIQUIDITY()`),
  proxy implementation slots, and direct fork execution at pinned block 73314539. No model-only harness.
- **Victim gate:** exploit is conditional on a new deposit into an unseeded vault; it is not a theft from
  existing shareholders of the seeded vault. The pending fees on unseeded vaults were not captured in the PoC.
- **Remediation:** upgrade the proxy implementations (owner is DAO Safe `0xb5dB6e5a301E595B76F40319896a8dbDc277CEfB` / owner)
  to a build with `MINIMUM_LIQUIDITY` dead shares + zero-share guard (commit `ce5c2126`), or seed/retire the four
  unseeded vaults; also reset `pendingReinvest0/1` when rescuing/switching implementations because stale values
  make `compound()` underflow (observed `pendingReinvest` nonzero while token balances are 0).
- **No EX number** is assigned here; parent assigns from EX-01.
