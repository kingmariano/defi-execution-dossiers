# Picnic (DeFi Basket) — `createPortfolio` reentrancy lets attacker redirect `ownerOf(nftId)` and pull a victim's ERC-20 allowance into an attacker-controlled Wallet, then sweep it

## Identifier / scope
- Campaign: remaining-defi-categories, wave 39, agent 10, target `picnic` (queue rank 1918, DefiLlama category `Indexes`, track `farm-leverage`)
- Verdict: **EXTRACTABLE** (confidence HIGH; live victim-dependent allowance extraction proven at Polygon block **99820218**)
- Chain: Polygon (`chainId 137`) only (DefiLlama claims Polygon; full discovery found only this chain)
- No EX number assigned here; parent assigns the campaign-scoped EX ID.

## Protocol / addresses
| Role | Address | Notes |
|---|---|---|
| Core portfolio/NFT manager | `0xee13C86EE4eb1EC3a05E2cc3AB70576F31666b3b` | verified `DeFiBasket` (ERC-721 `DeFi Basket NFT`, Ownable), source v0.8.6; created block 21291940 by `0x13be...`; owner `0x13be18cee264d1bda8ed618a4b5d836ceca871ea` |
| Wallet implementation | `0x2b0c8762904fcce8112492a2d21ddc39e8bb5234` | `Wallet` created inside DeFiBasket constructor (internal CREATE, block 21291940); `_defibasketAddress` immutable = DeFiBasket; same source flattened in verified DeFiBasket source |
| Wallet clones (15,056) | first `0x394aa3f20ed82758ce7558bebc3fc4fb4a5a6525` | EIP-1167 clones of Wallet impl (`0x...3d73 2b0c8762...`), code hash `0xb8defae962468dc965c9cf806f5d227e84650fb304c40be05734aea003d86102`, created by DeFiBasket via `DEFIBASKET_CREATE(nftId,wallet)` (15,056 events, blocks 21292841–90394898). Full wallet list: `work/picnic/recon/wallets.txt` |
| Victim used in PoC | `0x15306610741d09355F6D6F68a963b40CF7580e10` | holds native USDC and has live max-minus allowance to DeFiBasket |
| Token pulled in PoC | `0x3c499c542cEF5E3811e1192ce70d8cC03d5c3359` | native USDC (6 decimals) |
| Deployer 1 (core + 5 bridges) | `0x13be18cee264d1bda8ed618a4b5d836ceca871ea` | nonce 0 DeFiBasket + nonces 1–5 bridges (AaveV2DepositBridge, QuickswapSwapBridge, QuickswapLiquidityBridge, AutofarmDepositBridge, WMaticWrapBridge) |
| Deployer 2 (helpers/bridges) | `0xeb81b099474a03b897016c4832a63ad444f4ba11` | TxSimulator `0xac9d...` + 13 bridge/helper contracts (JarvisV6MintBridge, BeefyDepositBridge, MeshSwapBridge, DodoV2SwapBridge, HarvestDepositBridge, etc.) |

All deployment creation transactions and code hashes are recorded in `addresses/picnic.json`, `work/picnic/recon/picnic_contracts_inventory.json`, and `work/picnic/recon/txlist_*.json`.

## Bug
`DeFiBasket.createPortfolio()` mints the NFT via `_mintNFT(msg.sender)`, which uses **`_safeMint`** and then returns to `createPortfolio`, after which `_depositToWallet(nftId, inputs, msg.value)` and `_writeToWallet(nftId, bridgeAddresses, bridgeEncodedCalls)` execute:

```solidity
function createPortfolio(...) payable external ... {
    uint256 nftId = _mintNFT(msg.sender);          // Clones.clone Wallet; _nftIdToWallet[nftId]=wallet;
                                                    // tokenCounter++; _safeMint(msg.sender, nftId)  <-- callback
    _depositToWallet(nftId, inputs, msg.value);    // reads ownerOf(nftId) TWICE per ERC20 and pulls tokens
    _writeToWallet(nftId, bridgeAddresses, bridgeEncodedCalls); // delegatecalls attacker bridges in wallet context
}
```

`_depositToWallet` pulls ERC-20 tokens from **`ownerOf(nftId)`** (not a cached `msg.sender`):

```solidity
defibasketFee = inputs.amounts[i] / 1000;
IERC20(inputs.tokens[i]).safeTransferFrom(ownerOf(nftId), owner(), defibasketFee);
IERC20(inputs.tokens[i]).safeTransferFrom(ownerOf(nftId), walletAddress, inputs.amounts[i] - defibasketFee);
```

and `_writeToWallet` invokes `Wallet.useBridges()` which **delegatecalls caller-supplied `bridgeAddresses[i]`** with caller-supplied calldata in the Wallet clone context.

### Attack sequence (1 transaction, no privileges)
1. Attacker deploys a contract implementing `onERC721Received` and a tiny `SweepBridge` helper (`sweep(token,to)` calls `IERC20(token).transfer(to, IERC20(token).balanceOf(address(this)))`; under delegatecall `address(this)` is the Wallet clone).
2. Attacker contract calls `DeFiBasket.createPortfolio(inputs, [sweepBridge], [sweep(token, attackerEOA)])` with one token (e.g. USDC) and `amounts[0] = victimBalance` (must be ≤ victim's live allowance to DeFiBasket).
3. `_mintNFT` calls `_safeMint(attackerContract, nftId)`; in **`onERC721Received`**, the attacker contract calls `DeFiBasket.transferFrom(address(this), victim, nftId)`. The NFT is now owned by the victim.
4. `_mintNFT` returns; `_depositToWallet(nftId, ...)` calls `ownerOf(nftId)` = **victim**, so DeFiBasket pulls `amounts[0]/1000` from the victim to `owner()` and `amounts[0]-fee` from the victim into the attacker-created Wallet clone (the victim has approved DeFiBasket).
5. `_writeToWallet(nftId, ...)` calls the Wallet clone's `useBridges([sweepBridge], [sweep(token,attackerEOA)])`; attacker-controlled delegatecall transfers the wallet's full token balance to `attackerEOA`.
6. Net: victim loses `amounts[0]` (fee 0.1% goes to protocol owner), attacker receives 99.9%; the freshly minted NFT is left with the victim.

The same root cause (`ownerOf(nftId)` read after external call + caller-supplied delegatecall) is reachable through `depositPortfolio()` too if a malicious token/callback moves the NFT to a victim mid-call; `createPortfolio` is the simplest clean trigger.

## Proof of concept / reproduction
- Harness: `research/campaigns/remaining-defi-categories/waves/wave_39/work/picnic/fuzz/test/PicnicAllowanceTheft.t.sol`
- Run (local fork, Polygon block 99820218):
```bash
cd research/campaigns/remaining-defi-categories/waves/wave_39/work/picnic/fuzz
forge test --fork-url https://polygon.drpc.org --fork-block-number 99820218 \
  --match-contract PicnicAllowanceTheftTest -vv
```
- Observed log (`work/picnic/recon/poc_local.log`):
```
pinned_block: 99820218
victim_usdc_before: 667728
victim_allowance_before: 115792089237316195423570985008687907853269984665640564039457584007913120079935
new_nft_owner: 0x15306610741d09355F6D6F68a963b40CF7580e10
new_nft_wallet: 0x14DF97a5642B698C97D40B0Dd3b2f8091EFCB717
victim_usdc_after: 0
attacker_usdc_after: 667061
fee_paid_to_owner: 667
wallet_usdc_after: 0
[PASS] testExploit_AllowanceTheftViaCreatePortfolioReentrancy() (gas: 1038391)
[PASS] testControl_NoTransferNoVictimDrain()
```
Before/after: victim USDC `667,728` units → `0`; attacker `667,061` units (`0.667061 USDC`); protocol owner fee `667` units (`0.000667 USDC`); wallet `0`; NFT owner is the victim.

## Live-state reconciliation at Polygon block 99820218
- All `Approval` logs with `spender = DeFiBasket` were fetched (65,645 logs, 60 token contracts, 6,566 owners, 13,317 owner/token pairs). For every pair whose latest Approval event had value > 0 (7,520 pairs), current `allowance(owner, DeFiBasket)` and `balanceOf(owner)` were queried at block 99820218 (`work/picnic/recon/live_allowances.json`).
- **43 live pairs (40 owners, 12 tokens)** currently have `allowance > 0` and `balance > 0`, total stealable ≈ **$0.709948** at DefiLlama prices (`work/picnic/recon/live_allowances_valued.json`); largest single is `0x153066...` USDC: 667,728 units = `$0.66760` (`min(allowance,balance)` = 667,728 units). Other live pairs are dust (amDAI 0.01, jEUR 0.0073, USDC.e ~0.0023 each across 8 owners, BRLA ~0.007 across 23, etc.).
- Gas: Polygon `eth_gasPrice` at pin = 280 gwei; PoC gas 1,038,391 (includes deploying attacker + SweepBridge); cost = `1,038,391 * 280e9 = 0.0002907 POL ≈ $0.0000163` at POL `$0.05596`. A single top-victim extraction nets ≈ **$0.66704**; sweeping all 43 live pairs nets ≈ **$0.7097** after gas (far below block gas if looped; ~17M gas total, <1,800 POL-wei equivalent cost).
- Full protocol wallet holdings were not fully enumerated; the extraction above uses only the victim's existing ERC-20 approval, not protocol-held balances.

## Economics / gate
- No attacker capital is required beyond gas; no privilege, signature, whitelist or oracle condition. The only "gate" is the current existence of third-party approvals to DeFiBasket (present at pin for 40 owners/43 pairs). The attacker chooses `amounts[i]` up to `min(allowance, balance)`; 0.1% fee goes to `owner()` and 99.9% to the attacker via the attacker-controlled delegatecall bridge.
- Net positive after gas: **yes** (~$0.667 for the largest live victim, ~$0.710 aggregate). Value is tiny because most historical approvals were fully spent/revoked and remaining balances are dust.
- Persistent exposure: any new approval/balance by a user who has not revoked DeFiBasket becomes immediately stealable in one transaction; users should revoke ERC-20 allowances to `0xee13...` (and the protocol should stop using `ownerOf(nftId)` inside `_depositToWallet` / stop passing caller-supplied delegatecall targets, or cache `msg.sender` and check ownership after the callback).

## Risks / notes
- Victim-dependent (needs a live allowance+balance); classified here as conditional/executable-against-current-state with a fork proof.
- The 15,056 owner Wallets have `useBridges` restricted to `DeFiBasket` (`_defibasketAddress == msg.sender`), so no direct Wallet drain; `createPortfolio`'s missing ownership cache is the exploitable path.
- Other bridge contracts and TxSimulator are stateless delegatecall libraries; they do not hold value. DeFiBasket itself holds 0 ETH/tokens at pin except transient fee flow; its owner is a single EOA `0x13be...` (admin path rejected as unprivileged).
- Address discovery/lineage: `addresses/picnic.json`; raw evidence in `work/picnic/recon/`.
