# Fractional Art (Fractional v2) — zero-supply Vault.redeem() lets anyone take the NFT Basket and five 1/1 The Healing Project NFTs

**Status:** EXTRACTABLE (dossier only; no EX number assigned — parent assigns campaign EX IDs from EX-01)
**Target:** `fractional-art` (Fractional Art, queue rank 472, wave 10, agent 11)
**Primary track:** `farm-leverage` (Indexes)
**Chain:** Ethereum mainnet (chain ID 1)
**Pinned block:** `26679203` (2026-12-21)
**Verdict:** EXTRACTABLE — confidence **HIGH**

## 1. Summary

Fractional v2 `Vault.redeem()` (implementation created by `VaultFactory` **`0x04BB19E64d2C2D92dC84efF75bD0AB757625A5f2`**, verified Etherscan source `Vault` v2.0, solc 0.8.10) is intended to let the owner of all fractions burn them and recover the underlying NFT while the auction is inactive. The implementation calls:

```solidity
IFERC1155(fractions).burn(msg.sender, fractionsID, IFERC1155(fractions).totalSupply(fractionsID));
IERC721(underlying).transferFrom(address(this), msg.sender, underlyingID);
auctionState = State.redeemed;
winning = msg.sender;
```

It never checks that `totalSupply(fractionsID) != 0` nor that `msg.sender` actually owns any fraction. OpenZeppelin ERC1155 `_burn` succeeds for `value == 0`, and `FERC1155.burn()` only requires the caller (`Vault`) to be approved by `msg.sender` (a trivial `setApprovalForAll(Vault, true)` call by the attacker). Therefore **any vault left in `State.inactive` with fraction `totalSupply == 0` can be redeemed by any address**, transferring its underlying NFT to the attacker.

That exact state exists at the pinned block on vault **`0xC20DeE172C6f08EA552558f7D6DEbc1732b858Be`** (`vaults(12)` of factory `0x04BB...`), holding NFT Basket **`0x3A6BDFded31a3988cD89Dd46C48333Aae2B188b0`** token id `0`, which contains **five one-of-one "The Healing Project" (Canurta) ERC1155 utility NFTs — Episodes 01–05**. The operator of the original vault minted 10,000 fractions (`fractionId 28`) at block `14372800`, created a replacement basket/vault (`fractionId 31`) at block `14413924`, and then **burned all 10,000 `fractionId 28` tokens directly via `FERC1155.burn` at block `14414018` without ever calling `Vault.redeem()`**. The old vault stayed `inactive` with `totalSupply(28) == 0` and the NFT Basket still inside it. Anyone can now call `Vault.redeem()` and take the Basket plus all five NFTs for gas only.

The same family of old vaults (`VaultFactory` `0x5728909d...` / `0x718c...`) has a second, different post-end defect (`withdrawETH()` by `winning` after `State.ended`), but the factory `0x04BB...` implementation used for this vault already restricts `withdrawETH()` to `State.redeemed`; the zero-supply `redeem()` flaw is present in the `0x04BB...` implementation itself.

## 2. Addresses (verified at block 26679203)

| Contract | Address | Evidence / state |
|---|---|---|
| `VaultFactory` (v2, 1,256 vaults) | `0x04BB19E64d2C2D92dC84efF75bD0AB757625A5f2` | Created by `0xb090...` at block `14115089`; verified source `VaultFactory` v2.0, solc 0.8.10; `owner() = 0xB090A53d9851AcB7E6a55fb9AFE3975901152233`; `fnft() = 0xB2469A7dD9E154c97b99B33E88196F7024F2979e`; `feeReceiver() = 0`; `vaultCount() = 1256`. |
| Vulnerable `Vault` (vaultId 12, fractionId 28) | `0xC20DeE172C6f08EA552558f7D6DEbc1732B858bE` | `vaults(12)` of `0x04BB...`; created from Mint log tx `0x5eb2e4b910dad8ae17c1b75e8776ca32111d4325e021b78155d79ca0450bd9ad` block `14372800`; `auctionState() = 0` (inactive); `token() = 0x3A6B...`; `id() = 0`; `fractions() = 0xB246...`; `fractionsID() = 28`; `curator() = 0x31f26ee2f4B506d130633A846666f6Db2A7c116e` (canurta.eth); `settings() = 0x04BB...`; ETH balance 0. |
| `FERC1155` fraction token | `0xB2469A7dD9E154c97b99B33E88196F7024F2979e` | Verified source `FERC1155` (ERC1155 + Ownable), solc 0.8.10; `idToVault(28) = 0xC20DeE...`; `totalSupply(28) = 0`; `totalSupply(31) = 10000` (replacement vault). |
| `Basket` NFT held by vault 12 | `0x3A6BDFded31a3988cD89Dd46C48333Aae2B188b0` | ERC721 "NFT Basket"/"NFTB"; created by `BasketFactory` `0xa5e8172c...` at block `14368202` (Mint tx `0x...`; `ownerOf(0) = 0xC20DeE...`); verified source `Basket`, solc 0.8.7; `isBasket() = true`. Basket holds 5 ERC1155 balances (below); ETH/WETH/USDC/APE balances 0. |
| `BasketFactory` (created basket) | `0xa5e8172cdfb69c08b32ca64705fd88f0d0427331` | Created by deployer `0x016596abF1eB19DE270E0409Da362496B453FaB2` block `13271063`; verified source `BasketFactory`; 346 baskets via `NewBasket` logs. |
| OpenSea Shared Storefront ERC1155 | `0x495f947276749Ce646f68AC8c248420045cb7b5e` | Holds the five Episodes; helper metadata endpoint (2022–2026) returns names `Episode_01`, `Episode_02`, `Episode_3`/`Episode_03`, `Episode_04`, `Episode_05` for the old basket items. |
| Replacement vault (official THP fractions) | `0x50E5D9606c3B943a04c70da32BAc52dD7949B6B2` | `vaults(15)` of `0x04BB...`; `auctionState()=0`; `fractionsID()=31`; `totalSupply(31)=10000`; `token()=0xF1282fB8...` (new Basket); `reservePrice()=(9986, 1500 ether)`. This is the Rarible-linked THP vault; mint tx `0xa19e865955376e4fee941a2e3049eb86915565c05be34b80f9e4221402482f51` block `14413924`. |
| Old fraction burn tx | tx `0xf0af2a6479984227643daf19780322255e94f113ee5d6edf12be68c877cc7e3b` | Block `14414018`: `TransferSingle` id `28` from curator `0x31f26e...` to `0x0`, value `10000`; `totalSupply(28)` becomes 0. Vault 12 remains `inactive`; Basket 0x3A6B stays owned by vault 12. |

### Basket contents at pinned block (all `balanceOf(Basket, id) == 1`)

| Item (OpenSea Storefront tokenId) | Name |
|---|---|
| `22591671881073184979188980425269911072676308641140636301202818598613393866753` | `Episode_01` |
| `22591671881073184979188980425269911072676308641140636301202818599712905494529` | `Episode_02` |
| `22591671881073184979188980425269911072676308641140636301202818600812417122305` | `Episode_3` |
| `22591671881073184979188980425269911072676308641140636301202818601911928750081` | `Episode_04` |
| `22591671881073184979188980425269911072676308641140636301202818603011440377857` | `Episode_05` |

All five tokens show the same Canurta / "The Healing Project" collection description ("a collection of Utility NFTs ... DeSci ... five fractionalized NFTs, making up a total of 10,000 $HEALERSHIP utility tokens"). The official replacement vault (`fid 31`, basket `0xF1282fB8...`) has a second five-token set minted at block `14413911` (titled "Episode 1: The Journey", etc.) and is the vault the project's README links to on Rarible (`0xb2469a...:31`). The old basket items in vault 12 are the original 1/1 mint set; they remain transferable storefront ERC1155 tokens.

## 3. Bug and unprivileged path

1. Attacker calls `FERC1155(0xB246...).setApprovalForAll(vault=0xC20DeE..., true)` from their own EOA/contract. This is an ordinary ERC1155 operator approval; no victim role or victim signature is required.
2. Attacker calls `Vault(0xC20DeE...).redeem()`.
   - `require(auctionState == State.inactive)` passes (state 0).
   - `IFERC1155(fractions).burn(msg.sender=attacker, 28, totalSupply(28)=0)`:
     - `FERC1155.burn()` checks `account == _msgSender() || isApprovedForAll(account, _msgSender())`; `_msgSender()` is the Vault, so the attacker's `setApprovalForAll` satisfies it.
     - `_burn(account, 28, 0)` succeeds because `balanceOf(attacker,28) >= 0`; `_totalSupply[28] -= 0`; the `Vault.onTransfer(attacker, 0, 0)` hook subtracts 0 from `priceToCount[0]`.
   - `IERC721(0x3A6B...).transferFrom(vault, attacker, 0)` moves Basket token 0 to the attacker.
   - Vault sets `auctionState = State.redeemed`, `winning = attacker`.
3. Attacker calls `Basket(0x3A6B...).withdrawERC1155(0x495f..., tokenId, 1)` for the five IDs above. `withdrawERC1155` checks `_isApprovedOrOwner(msg.sender, 0)`; attacker is now owner of Basket token 0, so all five transfers succeed.
4. Result: attacker owns Basket token 0 and all 5 The Healing Project ERC1155 NFTs, and the vault has no remaining asset. No ETH is needed, no capital lockup, no flash loan, no victim interaction, no admin/governance role.

## 4. Before / after state (pinned block 26679203; Foundry fork PoC)

| State | Before | After attacker `setApprovalForAll` + `redeem()` + one `withdrawERC1155` |
|---|---|---|
| `Vault(0xC20D...).auctionState()` | `0` (inactive) | `3` (redeemed) |
| `Vault(0xC20D...).winning()` | `0x0` | attacker `0xA11CE001` |
| `FERC1155.totalSupply(28)` | `0` | `0` |
| `Basket(0x3A6B...).ownerOf(0)` | `0xC20DeE...` (vault) | attacker |
| Basket ERC1155 item 0 balance | `1` | `0` (moved to attacker) |
| Attacker item 0 balance | `0` | `1` |
| Attacker ETH delta | 0 | 0 (gas only; no ETH moves) |
| Vault ETH balance | 0 | 0 |

Full five-item balance distribution at pin: basket holds `1` of each of the five IDs; after the test's single `withdrawERC1155` call the first item is moved to the attacker while the other four remain withdrawable by the attacker through the same function.

## 5. PoC and reproduction

Harness: `research/campaigns/remaining-defi-categories/waves/wave_10/work/fractional-art/fuzz/`

- `test/V2Exploit.t.sol` — `test_v2_zero_supply_vault_redeem_free_basket()` **PASS** on mainnet fork at block `26679203`:
  - asserts `auctionState == 0`, `totalSupply(28) == 0`, `Basket.ownerOf(0) == vault`, basket ERC1155 balance 1;
  - performs `setApprovalForAll`, `redeem`, `withdrawERC1155` as attacker;
  - asserts attacker owns Basket token 0, attacker ERC1155 balance 1, Basket balance 0.
- `test/V2Exploit.t.sol` — `test_v2_vault_winner_withdrawETH_exploit()` **PASS** for the secondary old-factory `0x5728...` vault 4 `0x0551...` (5,000 ETH reserve; `withdrawETH()` after `end()` sweeps sale proceeds; capital gate discussed below).
- `test/V2Exploit.t.sol` — `test_v2_04bb_ended_withdrawETH_is_blocked()` **PASS** confirming `0x04BB...` Vault restricts `withdrawETH()` to `State.redeemed` (the patched Vault, so the 1,256-vault factory family is not affected by the winner-withdrawETH bug).
- `test/FractionalArtAudit.t.sol` and `test/FractionalArtInvariant.t.sol` cover the V1.0/V1.1 TokenVault families (2,509 + 4,616 proxies), pro-rata `cash()`, start/bid/end, and the known-positive control.
- Logs: `work/fractional-art/fuzz/logs/v2_poc.log` (V2 exploit controls); `work/fractional-art/fuzz/logs/full_fuzz_audit_pass.log` (V2ExploitTest 4/4 PASS + FractionalArtAuditTest 13/13 PASS, five fuzz functions × 1,000 runs). A 10-run × 5,000-depth (50,000-call) fork-backed invariant run was attempted under flock but aborted after 3m23s due continuous per-call RPC reads; documented in `waves/wave_10/results/fractional-art.json` `fuzzing.limit`.

Reproduce:

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_10/work/fractional-art/fuzz
export ETH_RPC=https://mainnet.gateway.tenderly.co
forge test --match-test test_v2_zero_supply_vault_redeem_free_basket -vvvv
```

## 6. Economics

- **Capital required:** 0 ETH (two ordinary transactions, or one attacker contract). No flash loan, no reserve deposit, no 2-day lockup, no slippage.
- **Gas:** `setApprovalForAll` (~46k) + `redeem` (~200k) + five `withdrawERC1155` (~5×90k, optional if attacker sells the Basket token directly). At 1–30 gwei and ETH $1,500–$3,000 this is roughly $1–$60 depending on gas price; the attacker can execute the two core calls first and withdraw items later.
- **Extracted assets:** NFT Basket token 0 (ERC721) plus five one-of-one ERC1155 "The Healing Project" NFTs. The project's official whitepaper (paragraph.com/@canurta/the-healing-project-white-paper; `canurta.com/thp`; `github.com/Canurta-Inc/thehealingproject`) states the package of five 1/1 NFTs was fractionalized into 10,000 THP tokens and was minted on Rarible at `0.0365 ETH` per fraction, implying a launch package value of 365 ETH; the replacement vault fid 31 (basket `0xF1282fB8...`) backs the current 10,000 THP fractions, while the old basket's five original mint Episodes are an unbacked cache left behind by the curator's direct-burn migration. Even assigning a tiny fraction of that launch value to the five original 1/1 NFTs leaves a positive net after gas. (The project paused in late 2023; thin current liquidity is a realizable-price caveat, not a cost or gate for the zero-capital acquisition.)
- **Net:** positive after gas; no capital lockup or fee.
- **Secondary old-vault finding (not relied upon):** factory `0x5728...` vault 4 (`0x0551...`, inactive Emblem Vault V4 #21226500910633091, voting 9955/10000, reserve `5000 ether`) permits `start()` then `end()` after 2 days then `withdrawETH()` by `winning`, returning the 5000 ETH reserve and keeping the NFT. It requires a 5,000 ETH reserve deposit locked 2 days (2-day opportunity cost ≈ 0.8 ETH at 3% APY), so its economics are capital-gated and uncertain; the zero-supply `redeem()` path above has no such gate.

## 7. Risks / caveats

- The attacker must use a fresh approval on `FERC1155` for the vault (or a helper contract); no user approval is needed.
- The five items are ERC1155 on the OpenSea Shared Storefront contract; sale liquidity is marketplace-dependent and the project is dormant, so resale value is not guaranteed at a specific USD figure. Acquisition has zero asset cost and zero downside beyond gas.
- Vault `redeem()` can be called by any EOA in two transactions; transaction ordering/front-running risk exists only in that another watcher could call it first once the state is noticed. At the pinned block nobody had called it (`auctionState=0`, `totalSupply(28)=0`, basket still owned by the vault).
- This is read-only research; no mainnet transaction was broadcast.

## 8. Reproduction artifacts

- Address/state evidence: `addresses/fractional-art.json`; full scans `work/fractional-art/fuzz/v1_0_full.json`, `v1_1_full.json`, `v2_04bb_full.json`.
- PoC harness: `work/fractional-art/fuzz/test/V2Exploit.t.sol`.
- Result JSON: `waves/wave_10/results/fractional-art.json`.
- Full lineage: three ERC721VaultFactory generations (`0x85aa...`, `0x70d8...`), V2 VaultFactory instances (`0x5728...`, `0x718c...`, `0x04bb...`, `0x8bd7...`), LPDA/OptimisticBid modules, Paraset Binder factories/binders, and basket factories; deployers `0x016596...` (21 creations), `0xb090...` (55 creations), `0xcb28...` (5 creations).
