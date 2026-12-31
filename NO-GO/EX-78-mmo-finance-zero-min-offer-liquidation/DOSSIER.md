# MMO Finance — stale-interest accrual + zero minimum-offer liquidation seizes NFT collateral for ~0.01 ETH

- **Verdict:** EXTRACTABLE (confidence HIGH)
- **Slug / queue rank / track:** `mmo-finance` / 681 / `lending-credit-nft` (NFT Lending)
- **Chain / pinned block:** Ethereum mainnet, block **26,681,460** (2026-12-21; block.timestamp 1,797,888,623; ETH price at that timestamp $1,474.36 via DefiLlama historical API)
- **Target code:** MMO Finance, a Compound-v2-style NFT lending fork with 8 live NFT collections and per-collection Mtroller / mEther / mNFT proxy triples plus TokenAuction / mortgage receivers. All 141 deployer creations (120 runtime codehash clusters; 142 live code addresses + 25 proxies) mapped in `addresses/mmo-finance.json` and `waves/wave_14/work/mmo-finance/discovery/`.
- **Deployer / admin:** deployer EOA `0xac184d1ca1977688ee68b611fb587eeffb2124ab` (141 creations; Mtroller admin on 7 collections); Glasses proxy admin EOA `0xc90b162011575a890c52f54b24959b552f67267e`.

## Affected deployment (Glasses collection)

| Role | Address |
|---|---|
| Glasses Mtroller | `0xB960a46A104bA43d20007a2A63C327F58AFbCa40` |
| Glasses mEther (ETH market proxy) | `0xDdf26F3529CA4dC30f484b4F9d3A7ce0b7BD1562` |
| Glasses mNFT (collateral wrapper proxy) | `0x628edd22D7064f8983674cc10b667288E4a3C968` |
| Glasses TokenAuction (old implementation, proxy) | `0xEAAd05Ad0D315f4c9D01D523Ded8bc5a84117396` |
| Underlying Glasses NFT (`name()` = "Glasses", `symbol()` = "GLSS") | `0xe1A6c315Ea52cC5A80AC312096fEAf490E80a410` |
| Glasses mNFT token ID / underlying ID | `0x2000000000000000003628edd22d7064f8983674cc10b667288e4a3c968` / tokenId **4** |
| Borrower / collateral owner | `0x8d481496c355f5d4318618a8365ab1d51d440a2c` |
| Glasses oracle | `0x3bfD3dC23d7764F969D4dB3230a5cC03666bB519` (price slot) |

## Bug and root cause

1. **Stale interest index (permissionless `accrueInterest`):** Glasses mEther's `accrualBlockNumber(ethId)` is **16,204,860** (2022) while the pinned block is **26,681,460** — **10,476,600 blocks** of unpaid interest with `borrowIndex = 1.342702717340488715` and `borrowRatePerBlock = 264,027,106,808` (per 1e18). The mEther market's `accrueInterest(uint240)` is **public/permissionless**. Accruing at the pinned block multiplies the stored debt by `1 + 264,027,106,808 * 10,476,600 / 1e18 = 3.766106387184693`:
   - borrower debt before accrual: **515,659,660,501,559,961 wei (0.5156596605 ETH)**;
   - debt after accrual: **1,942,029,141,028,415,220 wei (~1.942029 ETH)**;
   - collateral: 1 Glasses NFT with oracle price **1.0 ETH** and collateral factor **0.8** = **0.8 ETH** collateral value;
   - account liquidity before accrual = `0.8 - 0.5156596605 = +0.2843403395 ETH`; after accrual shortfall = **-1.1420291410 ETH** (`liquidateERC721Allowed(mToken)` switches from error code 3 "not underwater" to **0**).
2. **Zero minimum-offer liquidation with legacy public `TokenAuction.addOfferETH`:** The Glasses collection's mNFT/auction configuration has `minimumOfferMantissa = 0` and `auctionGracePeriod = 10,000` blocks. Because Glasses uses an **older TokenAuction implementation** (`0xEAAd...`, proxy pointing at old logic), `addOfferETH(uint240 mToken)` (`0x93ccb45f`) accepts an arbitrary ETH offer directly from any caller (verified in decompilation `decompiled_TokenAuction_0xeaad.sol`; the newer verified queue only allows the token contract to call it). The attacker can:
   - call `mNFT.startGracePeriod(mToken)` as first caller (`grace_err = 0`, `lastBlockGracePeriod = 26,691,460 = block+10,000`), becoming the preferred liquidator with exclusive head-start;
   - submit a **0.01 ETH** bid via legacy `TokenAuction.addOfferETH{value: 0.01 ether}(mToken)` (`getMaxOffer = 0.01 ETH`, `getCurrentOfferCount = 1`);
   - advance/roll past the grace period (`vm.roll(graceEnd + 1)`) and call `mNFT.liquidateToPaymentToken(mToken)` as the preferred liquidator (`liquidate_err = 0`);
   - liquidation sells the borrower's wrapped Glasses position (mNFT token `0x2000...3628...`) to the attacker's highest (only) bid for **0.01 ETH**, repays the mEther market/auction fees, transfers the mNFT ERC721 wrapper (`ownerOf(mToken) = attacker`; `gl_mtoken_owner_is_attacker = 1`), and leaves the ~1.142 ETH bad-debt shortfall with the protocol/borrower;
   - attacker calls `mNFT.redeem(mToken)` (`gl_redeem_err = 0`), which burns the wrapper and transfers the underlying Glasses NFT #4 from mNFT custody to the attacker (`ownerOf(4) = attacker`; `gl_new_owner_is_attacker = 1`).
3. **No admin/privileged path needed:** attacker is a fixed EOA `0xA11CE` in the PoC (`vm.prank`); no owner role, signature, whitelist, oracle manipulation or governance is used. The only precondition is the public `accrueInterest` call and the expired grace period roll (10,000 blocks; no capital beyond 0.01 ETH).

## Before / after state (pinned block 26,681,460 — reproduced fork PoC)

| Observable | Before accrual | After exploit |
|---|---:|---:|
| `borrowBalanceStored(borrower, ethId)` | 515,659,660,501,559,961 wei (0.51566 ETH) | 1,942,029,141,028,415,220 wei (1.94203 ETH) after `accrueInterest` |
| `getAccountLiquidity(borrower)` | `(err=0, liquidity=284,340,339,498,440,039, shortfall=0)` | shortfall ~1,142,029,141,028,415,220 wei |
| `liquidateERC721Allowed(mToken)` | 3 (`INSUFFICIENT_LIQUIDITY`/not liquidatable) | 0 (allowed) |
| Glasses mNFT wrapper owner (`ownerOf(mToken)`) | borrower `0x8d4814...` | attacker `0x...A11CE` after `liquidateToPaymentToken` (`gl_mtoken_owner_is_attacker = 1`) |
| Glasses NFT `ownerOf(4)` (underlying) | `0x628edd22...` (mNFT contract holding collateral) | attacker `0x...A11CE` after `mNFT.redeem(mToken)` (`gl_redeem_err = 0`, `gl_new_owner_is_attacker = 1`) |
| Attacker ETH cost | — | 0.01 ETH bid (`gl_attacker_spent = 10000000000000000` wei, gas not counted in fork test) |
| Attacker proceeds | — | Glasses NFT #4 with protocol oracle price 1.0 ETH (collateral value 0.8 ETH) + bad-debt write-off ~1.142 ETH |
| Existing auction state | `getCurrentOfferCount(mToken) = 0`, auction ETH balance 0.1 ETH | attacker offer succeeds via legacy `addOfferETH`; `getMaxOffer`/`offer_count` logged in PoC |

Exact PoC event values: `gl_debt_before=515659660501559961`, `gl_allowed_before=3`, `gl_accrue_err=0`, `gl_short_after=1142029141028415220`, `gl_debt_after=1942029141028415220`, `gl_allowed_after=0`, `gl_grace_err=0`, `gl_grace_end=26691460`, `gl_maxoffer=10000000000000000`, `gl_offer_count=1`, `gl_liquidate_err=0`, `gl_mtoken_owner_is_attacker=1`, `gl_redeem_err=0`, `gl_new_owner_is_attacker=1`, `gl_attacker_spent=10000000000000000` — full trace in `waves/wave_14/work/mmo-finance/evidence/poc_run.log` (suite PASS 2/2).

## Economics / net positive

- Bid cost: `0.01 ETH` (~$14.74 at $1,474.36/ETH pinned historical price).
- Acquired collateral: Glasses NFT #4, protocol oracle value **1.0 ETH** ($1,474.36) and protocol collateral value 0.8 ETH ($1,179.49). Net edge vs oracle value ≈ **0.99 ETH ≈ $1,459.6** before gas; gas on a ~few-hundred-thousand-gas liquidation at mainnet gas prices is a few dollars, far below edge. Even if the Glasses NFT market floor is only 0.05–0.10 ETH, the 0.01 ETH bid is 5–10× below floor.
- External preconditions/gates: none beyond holding 0.01 ETH + gas; no capital lockup (grace period is block-based; no flash loan needed), no oracle manipulation, no privileged role. Race risk: other liquidators can call `startGracePeriod` first; the first caller becomes preferred liquidator and wins exclusive liquidation window (preferred headstart 500 blocks / grace 10,000 blocks). A real attacker can front-run/be first; alternatively any caller can start grace after the stale accrual and bid.
- Systemic scope: all 8 collections share `minimumOfferMantissa = 0` and stale accrual blocks (2022–2023); the same stale-accrual → underwater → zero-min-offer auction pattern applies to any Glasses-like collection with a borrower undercollateralized after permissionless accrual, subject to each collection's TokenAuction implementation. Glasses is the proven instance.

## PoC / reproduction

- Harness: `waves/wave_14/work/mmo-finance/fuzz/test/MmoLiquidation.t.sol`
- Script: `bash waves/wave_14/work/mmo-finance/fuzz/run_poc.sh` (runs `forge test --fork-url <archive> --fork-block-number 26681460 --match-test testExploit -vvvv`; uses DRPC paid Ethereum archive RPC from `.env` because public RPCs rate-limited historical state).
- Core evidence logs to inspect: `gl_debt_before`, `gl_allowed_before`, `gl_accrue_err=0`, `gl_short_after > 0`, `gl_grace_err=0`, `gl_maxoffer`, `gl_offer_count`, `gl_liquidate_err=0`, `gl_new_owner_is_attacker=1`, `gl_attacker_spent=10000000000000000` (0.01 ETH).
- Source/decompilation evidence: `waves/wave_14/work/mmo-finance/discovery/decompiled_MERC721TokenUser_0x3ca0.sol`, `decompiled_TokenAuction_0xeaad.sol`; verified sources for current implementations fetched during recon (Etherscan V2); original old Glasses implementation bytecode decompiled into `decompiled_MERC721TokenUser_0x3ca0.sol` and `decompiled_TokenAuction_0xeaad.sol`; state snapshot `mmo_state.json`.

## Risks / caveats

- Value realization depends on Glasses NFT sale/liquidity (oracle price 1.0 ETH; floor not independently guaranteed). Edge remains positive for any floor above 0.01 ETH + gas.
- The PoC uses `vm.roll(graceEnd + 1)` to model 10,000 blocks passing after grace starts; on mainnet the attacker must wait ~10,000 blocks (~33 hours at 12s/block) unless another address has already started grace earlier (then they can bid/liquidate after expiry; if another preferred liquidator started, attacker can still be highest bidder but preferred liquidator gets exclusive window/can act).
- If another bidder outbids 0.01 ETH, attacker must bid up; still the auction clears at tiny fraction of 1 ETH because `minimumOfferMantissa=0` and preferred liquidator can start grace before bidding. Recommended fix: enforce non-zero minimum offer / fair reserve relative to oracle, accrue interest on time or cap stale accrual, restrict legacy TokenAuction offers to the token contract, and migrate Glasses off the old auction implementation.

## Evidence files

- `waves/wave_14/work/mmo-finance/fuzz/test/MmoLiquidation.t.sol`
- `waves/wave_14/work/mmo-finance/evidence/poc_run.log`
- `waves/wave_14/work/mmo-finance/fuzz/run_poc.sh`
- `waves/wave_14/work/mmo-finance/discovery/{mmo_state.json,deployer_creations.json,proxies_impls.json,creation_meta.json,codehash_clusters.json,decompiled_MERC721TokenUser_0x3ca0.sol,decompiled_TokenAuction_0xeaad.sol}`
- `addresses/mmo-finance.json`
