# Stealcam — EXTRACTABLE: `steal()` writes `_ownerOf` directly, leaving stale ERC-721 approvals and desynced `balanceOf`, letting a seller/approved address reclaim the NFT after a paid steal

- **Campaign / wave:** remaining-defi-categories, wave 43, agent 16
- **Slug / queue rank:** `stealcam` / 2129
- **Category / track:** NFT Marketplace / `nft-gaming`
- **Chain:** Arbitrum One (chain id 42161), only chain
- **Pinned block:** `537419459` (timestamp `1798455271`, 2026-12-28 10:54:31 UTC)
- **Verdict / confidence:** **EXTRACTABLE — HIGH** (no EX number assigned; parent assigns campaign EX IDs from EX-01)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_43/work/stealcam/fuzz/test/StealcamExploit.t.sol`
- **Address set / lineage:** `research/campaigns/remaining-defi-categories/addresses/stealcam.json`
- **Dossier path:** `extractables/stealcam-stale-approval-reclaim.md`

## Protocol and deployments

Stealcam is an Arbitrum ERC-721 photo game: an owner-signed `mint(id, creator, signature)` creates a photo NFT, and anyone can `steal(id)` by paying at least `previousStealPrice[id] * 110 / 100 + 0.001 ETH`. The payment is split: the previous owner receives the previous price plus 45% of the surplus, the creator receives 45% of the surplus, and the remaining 10% of the surplus stays in the contract (withdrawable only by the owner).

The target used by DefiLlama's fee adapter (`fees/stealcam.ts`) is the main contract:

| Chain | Role | Address | Runtime / hash | State at pin |
|---|---|---|---|---:|
| Arbitrum | **Stealcam main (target)** | `0x2f60c9cee6450a8090e17a79e3dd2615a1c419eb` | 7,404 bytes / `0xc960c218ffa0294154c843ab5aa2026ae3c1862c509f0c133a25ad70f2d205e4` | owner `0x1d97...`, ETH balance `22548970597314995` wei; Sourcify exact match 150922; live mints/steals through 2026 |
| Arbitrum | Stealcam v1 (earlier live) | `0x3ea91aea450ec50058609ba70bab05a6a32d2f45` | 7,381 bytes / `0x97e1fd94bb2877f95fe7811e8f9ec08c011130e4fd0620c2649890653b747eca` | 18 Stolen logs, 21 txs; balance 0; same steal bug |
| Arbitrum | Stealcam v0 test | `0x40bb86987054b7e07db0f64d2fd4853f1addc56b` | 6,020 bytes / `0x312d3dab0b90ab6eb51da55955c3b9a3fedebe2616621e805eab77a82f32642d` | creation only, balance 0; same steal bug |
| Arbitrum | Stealcam v0.5 test | `0xc78c64dd3d07713292b4d3c525b9fb8f37a42fa7` | 7,260 bytes / `0x0ec26988e7fe40ff938ba556c489f1c25f40e70e7399469b0d8b582061f9fe5a` | creation only, balance 0; same steal bug |
| Arbitrum | StealcamPeek helper | `0xdc33a4a2c9d73029e9eaa8be50437649408f81ee` | 1,531 bytes / `0x5ab4e1d62e7016bf770170c2d0df7d3e66f64e6e1458bf0a1aa4f318b73ca71b` | creation only, balance 0; reads `stealcam.creator(id)` |

Deployer `0x1d97d5c7d68e03bae6fbb1ec6e5887d6eaaaaa7d` created all five contracts on Arbitrum via direct EOA CREATE (nonces 0, 1, 2, 12, 296; no factory). The same deployer has unrelated Ethereum/Base creations (`KosettoWearables`, `FriendtechSharesV1`), not Stealcam. All four Stealcam versions have verified exact source (`src/Stealcam.sol`, solc 0.8.19) and share the same custom `steal()` code.

## Bug: custom `steal()` bypasses Solmate ERC-721 transfer bookkeeping

Source (verified Etherscan/Sourcify; identical in all four Stealcam versions):

```solidity
function steal(uint256 id) public payable {
    require(_ownerOf[id] != address(0), 'Does not exist');
    require(msg.value >= previousStealPrice[id] * 110 / 100 + 0.001 ether, 'Insufficient payment');

    address previousOwner = ownerOf(id);
    uint256 surplus = msg.value - previousStealPrice[id];
    uint256 creatorPayment = surplus * 45 / 100;
    uint256 previousOwnerPayment = previousStealPrice[id] + creatorPayment;

    _ownerOf[id] = msg.sender;                 // <-- direct write; not _transfer(...)
    previousStealPrice[id] = msg.value;

    emit Transfer(previousOwner, msg.sender, id);
    emit Stolen(previousOwner, msg.sender, id, msg.value);

    payable(previousOwner).transfer(previousOwnerPayment);
    payable(creator[id]).transfer(creatorPayment);
}
```

Solmate `ERC721.transferFrom` expects every ownership change to go through `_transfer` / `_mint` / `_burn` and accordingly:

```solidity
require(from == _ownerOf[id], "WRONG_FROM");
require(msg.sender == from || isApprovedForAll[from][msg.sender] || msg.sender == getApproved[id], "NOT_AUTHORIZED");
unchecked { _balanceOf[from]--; _balanceOf[to]++; }
_ownerOf[id] = to;
delete getApproved[id];
```

Because `steal()` writes `_ownerOf[id]` directly:

1. **`getApproved[id]` is never deleted.** A per-token approval granted by the seller (or by any prior owner) survives the paid steal.
2. **`_balanceOf` is never updated.** The seller keeps their old `balanceOf` and the buyer receives `ownerOf(id)` with `balanceOf == 0`.
3. **The stale approval + unchecked underflow complete the takeover.** The buyer now has `balanceOf == 0`, but `transferFrom` uses `unchecked { _balanceOf[from]--; }`, so a transfer from the buyer succeeds and underflows the buyer's balance to `type(uint256).max`. `msg.sender == getApproved[id]` still authorizes the stale approved address.

On the live main contract only one historical `Approval` event exists (token id `39802`, later cleared by a normal `transferFrom`); there is no pre-existing stale approval on chain today. The exploit does not need one: a malicious seller grants their own alt address approval before offering the NFT for a steal.

## Attack path (malicious seller / prior approved address reclaim)

1. Attacker is an unprivileged current owner of a live Stealcam token. On-chain live example at the pin: token id **19280**, owner `0xb146a64D0650A195dBFf4aF35e0753A2400a4F83` (EOA), `previousStealPrice = 109181765377272086` wei (`0.109181765377272086 ETH`), creator `0x91eD722E42D3BF37786cE3F583fa8F26caf7B213`, `getApproved = 0`, and `balanceOf(owner) = 0` (already desynced by prior steals).
2. Seller calls `approve(alt, 19280)` where `alt` is an address they control.
3. A buyer calls `steal(19280)` with the required minimum `121099941914999294` wei (`0.121099941914999294 ETH`):
   - `ownerOf(19280)` becomes the buyer;
   - `balanceOf(buyer)` remains `0`; `balanceOf(seller)` remains `0` (or unchanged);
   - `getApproved(19280)` remains `alt`;
   - seller receives `114544944819249329` wei (`0.114544944819249329 ETH`);
   - creator receives `5363179441977243` wei (`0.005363179441977243 ETH`);
   - the Stealcam contract keeps `1191817653772722` wei (`0.001191817653772722 ETH`).
4. Seller's `alt` calls `transferFrom(buyer, alt, 19280)`. The call passes because `from == _ownerOf[id]` and `msg.sender == getApproved[id]`. Solmate's unchecked decrement underflows the buyer's zero balance to `type(uint256).max` instead of reverting.
5. Result: `alt` owns token 19280, `getApproved` is cleared, `balanceOf(alt) == 1`, `balanceOf(buyer) == type(uint256).max`, and the seller has kept both the buyer's payment and the NFT. The token's `previousStealPrice` is now `121099941914999294` wei, so the same token can be offered again (next minimum `0.134209936106499223 ETH`) and the cycle repeated.

The same path applies to any **pre-existing per-token approval** if a token with `getApproved[id] != 0` is stolen: the approved address can take the token from the buyer for zero additional payment (none currently live on main; v1/v0 have no approvals).

## Before / after state (live fork PoC, token 19280)

| State | Before `steal` | After `steal` | After `alt.transferFrom` |
|---|---:|---:|---:|
| `ownerOf(19280)` | seller `0xb146...` | buyer (test) | `alt` |
| `getApproved(19280)` | `alt` (after approve) | **still `alt`** | `0` (cleared by transferFrom) |
| `balanceOf(buyer)` | `0` | **`0`** | `type(uint256).max` (unchecked underflow) |
| `balanceOf(seller)` | `0` | `0` | `0` |
| `balanceOf(alt)` | `0` | `0` | `1` |
| Seller ETH | `0` | `+114544944819249329` wei | same |
| Creator ETH | `0` | `+5363179441977243` wei | same |
| Contract ETH | `0` | `+1191817653772722` wei | same |
| Buyer ETH | `1 ETH` (test) | `-121099941914999294` wei | same |

## Economics

- ETH/USD at the pin (Arbitrum Chainlink ETH/USD `0x639Fe6aB...`): **$1,532.29379904**.
- Buyer payment: `121099941914999294` wei = **$185.56**.
- Seller receipt: `114544944819249329` wei = **$175.52**, while seller/alt still holds the NFT (next steal price `0.134209936106499223 ETH` = $205.65).
- Creator receipt: `5363179441977243` wei = **$8.22**; Stealcam contract receipt: `1191817653772722` wei = **$1.83**.
- Attacker net: receives **+$175.52** ETH in the steal and retains the token (which can be relisted at the higher `previousStealPrice`); the only economic cost is Arbitrum gas (a few ten-thousand gas at past 10M wei/100 gas ≈ <$0.01 at current gas) and capital lockup of the token (recovered immediately by `alt`). The buyer loses **$185.56** with no lasting NFT.
- Gate: attacker must be the current token owner (or hold a live per-token approval from a prior owner) and a buyer must submit a `steal(id)` transaction while that approval is live. No admin/governance/insider role is required; the seller is an unprivileged holder. The attacker can mint or acquire a token and repeat after each buyer steal; a cautious buyer inspecting `getApproved` would see the approval, so the gate is user/buyer action + approval visibility, stated explicitly.

## PoC / reproduction

Harness: `research/campaigns/remaining-defi-categories/waves/wave_43/work/stealcam/fuzz/test/StealcamExploit.t.sol`.

- It embeds the exact deployed runtime bytecode of `0x2f60c9cee6450a8090e17a79e3dd2615a1c419eb` (keccak `0xc960c218...`, asserted in the test), `vm.etch`es it at the real address, and writes the live storage slot values read at block 537419459 for token id 19280:
  - `_ownerOf[19280]` slot `keccak256(abi.encode(19280,2))` = `0xb146...` (verified live `cast storage`);
  - `_balanceOf[0xb146...]` slot `keccak256(abi.encode(0xb146...,3))` = `0` (live);
  - `previousStealPrice[19280]` slot 8 = `109181765377272086` (live);
  - `creator[19280]` slot 9 = `0x91eD...` (live);
  - `getApproved[19280]` slot 4 = `0` (live);
  - contract owner slot 6 = `0x1d97...` (live).
- `test_exploit_seller_reclaims_nft_after_steal`:
  1. seller (`vm.prank` live owner) calls `approve(alt, 19280)`;
  2. buyer calls `steal{value: 121099941914999294}(19280)`;
  3. asserts buyer owns, `getApproved` still `alt`, `balanceOf(buyer) == 0`, seller/creator/contract payments exact;
  4. `vm.prank(alt)` calls `transferFrom(buyer, alt, 19280)`;
  5. asserts `ownerOf == alt`, `balanceOf(alt) == 1`, `balanceOf(buyer) == type(uint256).max`.
- `test_control_unapproved_seller_cannot_take_back`: without the prior approval, previous owner's `transferFrom` reverts `NOT_AUTHORIZED`.

Local result:
```
Ran 2 tests for test/StealcamExploit.t.sol:StealcamExploitTest
[PASS] test_control_unapproved_seller_cannot_take_back() (gas: 165977)
[PASS] test_exploit_seller_reclaims_nft_after_steal() (gas: 345397)
minStealWei: 121099941914999294
sellerPaymentWei: 114544944819249329
creatorPaymentWei: 5363179441977243
protocolKeepWei: 1191817653772722
buyerBalanceOfAfter: 115792089237316195423570985008687907853269984665640564039457584007913129639935
```

Reproduce locally:
```bash
cd research/campaigns/remaining-defi-categories/waves/wave_43/work/stealcam/fuzz
forge test -vv
```

## Fix / risks

- **Primary fix:** do not write `_ownerOf[id]` directly. Use Solmate's `_transfer(previousOwner, msg.sender, id)` (or explicitly update `_balanceOf` and `delete getApproved[id]` before the ETH sends) so approvals are cleared and balances stay consistent. Note that existing v0/v1/v2/main storage already contains desynced `_balanceOf` values from historical steals; migrating or redeploying needs a fresh supply/balance snapshot or permissions/transfer wrappers that do not rely on `balanceOf`.
- **Secondary issues:** `steal()` uses `transfer` (2300 gas) to previous owner/creator, so a contract wallet or reverting creator can permanently brick stealing; the signature `mint(uint256,address,bytes)` is not bound to `msg.sender` or `address(this)`/chainId, so a pending mint signature can be copied from the mempool and minted by another address, and signatures can replay across the four same-owner Stealcam deployments if the id is unminted there.
- **Scope caveat:** the live contract ETH balance (0.02255 ETH residual fees) is owner-withdrawable only (`withdraw()` is `onlyOwner`), and no unprivileged path was found to drain that ETH. The demonstrated extraction is the theft of the buyer's paid steal amount / NFT ownership via the stale approval and balance desync.
