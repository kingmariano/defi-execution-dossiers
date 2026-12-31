# DumpEX — `sellNft` reentrancy drains all native balance (plus batch-price/multibuy accounting and v0 legacy families)

- **Protocol:** DumpEX (DefiLlama `Farm`, track `farm-leverage`, queue rank 1251, wave 26 agent 1)
- **Chains:** 15 verified readable deployments (DumpEX v1: Ethereum, Arbitrum, Optimism, Base, BNB Smart Chain, Polygon, Avalanche C-Chain, Fantom, Gnosis/xDai, Linea, **Cronos**; legacy DumpEX v0: Ethereum, BNB Smart Chain, Avalanche, Fantom). Blast mainnet deployment documented in `roinevirta/dumpex` README is excluded under the dead-chain rule (all RPC/explorer endpoints failed; DefiLlama TVL 0).
- **Pinned block (primary PoC):** Gnosis `49,944,958`; also Cronos `113,695,039`, BSC `141,119,955`, Arbitrum `536,129,274` (EVM `block.number` `26,696,628` L1 number on Arbitrum).
- **Verdict:** **EXTRACTABLE — HIGH**
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01).
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_26/work/dumpex/fuzz/test/DumpEXExploit.t.sol`
- **Evidence logs:** `work/dumpex/evidence/test_{gnosis,cronos,bsc,arbitrum}.log`, `test_gnosis_fuzz_1000.log`, `snapshot_part2.json`, `dump_summary.json`
- **Address set:** `addresses/dumpex.json`; source snapshots `work/dumpex/source/DumpEX_v0_ethereum.sol`, `DumpEX_v1_ethereum.sol`.

## Addresses (all live code verified via `eth_getCode` + balance at snapshot blocks)

| Chain (id) | Version | Address | Code / hash | Native balance | Other custody |
|---|---|---|---:|---:|---|
| Ethereum (1) | v1 | `0xbc06b693a1b6a02739ea7c6b3d3660bcea3fd186` | 9,632 B `0x3ac75f76...` | `250,000,000,000,000` wei (0.00025 ETH) | none (2 txs total) |
| Ethereum (1) | **v0** | `0x3e85b944d6388a95e366f3f8435affcfc79a3bda` | 3,840 B `0xeb4c44f5...` | `9,999,999,999,999,995` wei (~0.01 ETH) | 4 NFTs (SupDucks #4770, Jenkins #2678, troll-town #8941/#1649) + 49,198 FRANCE |
| Arbitrum (42161) | v1 | `0xa570f965681d15a2b760adda2693d624295221d4` | 9,632 B `0x3ac75f76...` | `249,999,999,999,998` wei | 2,545.274882099999932416 MYC; 7,090,102,980 DPWETH raw |
| Optimism (10) | v1 | `0x404df8bc73d3632338c4e43c4971bf469a849d79` | 9,632 B `0x3ac75f76...` | 100 wei | none |
| Base (8453) | v1 | `0xab6aab4eb37fa4309cf22e6e65a16426fdd8e4c7` | 9,632 B `0x3ac75f76...` | `250,000,000,000,000` wei | none |
| BNB Smart Chain (56) | v1 | `0xAB6aab4eb37fa4309cF22E6E65a16426fDd8E4C7` | 9,632 B `0x1c7866c7...` | `1,000,000,000,000,000` wei (0.001 BNB) | none |
| BNB Smart Chain (56) | **v0** | `0x404df8bc73d3632338c4e43c4971bf469a849d79` | 3,948 B `0x34219393...` | `99,999,999,999,811` wei | none |
| Polygon (137) | v1 | `0xab6aab4eb37fa4309cf22e6e65a16426fdd8e4c7` | 9,632 B `0x28e69471...` | 100 wei | 2 spam ERC-1155s (geteth.us / 5000usdt.us) |
| Avalanche (43114) | v1 | `0xAB6aab4eb37fa4309cF22E6E65a16426fDd8E4C7` | 9,632 B `0xd58ca3db...` | `10,000,000,000,000,000` wei (0.01 AVAX) | none |
| Avalanche (43114) | **v0** | `0xffadfa2855513f353b10cbbaad23c7d8dba5a068` | 3,948 B `0x083d1954...` | 0.01 AVAX | 1 spam NFT mint #9512 ("AVAX OFFICIAL AIRDROP") |
| Fantom (250) | v1 | `0xab6aab4eb37fa4309cf22e6e65a16426fdd8e4c7` | 9,993 B `0x23b84ca0...` | `1,000,000,000,000,000,000` wei (1 FTM) | 1 spam NFT #1 (`0x966954ea...`, "blast2l.com") |
| Fantom (250) | **v0** | `0x404df8bc73d3632338c4e43c4971bf469a849d79` | 3,948 B `0xd9e6efb0...` | `999,999,999,999,999,990` wei (1 FTM) | none |
| Gnosis (100) | v1 | `0x35629b4749e0bf0396a11bd626ced54c6a4c2f55` | 9,632 B `0xd58ca3db...` | `999,999,999,999,999,999` wei (~1 xDAI) | 1 wei GNO; spam airdrop log |
| Linea (59144) | v1 | `0xffadfa2855513f353b10cbbaad23c7d8dba5a068` | 9,993 B `0x23b84ca0...` | `250,000,000,000,000` wei | none |
| **Cronos (25)** | v1 | `0x404df8bc73d3632338c4e43c4971bf469a849d79` | 9,632 B `0x1c7866c7...` | **`10,000,000,000,000,000,000` wei (10 CRO)** | none (0 logs / 0 token transfers) |
| Blast (81457) | v1 | `0x0297697af2c3616d78cb7a3ad8d15acf8f9b6711` (docs only) | unverified — all RPC/explorer endpoints failed, TVL $0 | unknown | dead-chain exclusion |
| Blast Sepolia (168587773) | testnet | `0x76115Df0b591e22DfBD1F737bCCb7dbc2dED7567` (docs only) | testnet excluded | unknown | no economic value |

**Lineage / missing families:** deployer EOA `0x75832887ea97c03e4fa547bc825c278d7627a1c5` (`juuso.base.eth`, `hot.roinevirta.eth`; author Juuso Roinevirta, GitHub `roinevirta/dumpex`), no factories. CREATE nonce sweep across 46 EVM chains found all 17 protocol contracts: v1 nonces Ethereum 36, Arbitrum 14, Optimism 0, Base 3, BSC 3, Polygon 3, Avalanche 3, Fantom 3, Gnosis 2, Linea 1, Cronos 0; v0 nonces Ethereum 29, BSC 0, Avalanche 1, Fantom 0 (all v0 and **Cronos v1 were missing from the DefiLlama address set/adapter** and were added and audited). Sibling non-DumpEX creation: Arbitrum nonce 19 `0xadd8f6...` = ERC721SeaDrop NFT collection (code hash `0xa626c5e5...`, 18,914 B; unrelated to DumpEX custody). No hidden factory/CREATE2 lineage.

## Bug / root cause

Verified DumpEX v1 source (Etherscan V2 `getsourcecode`, Solidity `0.8.25`, optimizer disabled, runs 200; same runtime hash on Ethereum/Arbitrum/Optimism/Base; live exploit also confirmed against BSC/Cronos bytecode):

```solidity
function sellNft(address nftAddress, uint256 tokenId) external {
    IERC721 nft = IERC721(nftAddress);
    if (nft.getApproved(tokenId) != address(this)) { revert ("Not approved"); }
    nft.transferFrom(msg.sender, address(this), tokenId);

    uint price = _getNftSellPrice(nftAddress);          // lastPurchaseNfts[nft].price if newer than lastSale
    if (address(this).balance < price) { revert NotEnoughEther(); }

    (bool success, ) = payable(msg.sender).call{value: price}("");   // external call with all gas
    require(success, "Transfer failed.");

    lastSaleNfts[nftAddress] = Deal(block.number, price);            // EFFECT AFTER INTERACTION
    emit NftSold(msg.sender, nftAddress, tokenId, price);
}
```

`_getNftSellPrice(nftAddress)` returns `lastPurchaseNfts[nftAddress].price` whenever the last purchase timestamp is greater than the last sale timestamp. The write to `lastSaleNfts` happens only after the value call. Any calling contract can re-enter `sellNft` from `receive()` while `lastSaleNfts` is still stale; each nested call passes `address(this).balance >= price` and pays the same `price` again until the contract has less than `price` remaining.

The price is attacker-controlled and cheap to set up:
1. `buyNft(fakeNft, 1)` on a fake ERC-721 (one where `getApproved()` returns the DumpEX contract and `safeTransferFrom`/`transferFrom` are no-ops) costs `1 wei + protocolFee(1 wei) = 1 wei + 0.0001 native`; it sets `lastPurchaseNfts[fakeNft] = (block.number, 1)`.
2. After `k` blocks, `_getNftBuyPrice` computes `_calculateDecay(lastPurchase.price + 10e17, k, 10**15)` (`10e17 = 10^18 = 1 native unit`, decay `10^15 = 0.001 native/block`), so `P = 10^18 + 1 - k·10^15` wei. Calling `buyNft(fakeNft, 2)` with `msg.value = P + fee` sets `lastPurchaseNfts[fakeNft] = (block.number, P)`.
3. Calling `sellNft(fakeNft, 3)` pays `P` to `msg.sender`; the attacker's `receive()` checks `address(DUMPEX).balance >= P` and calls `sellNft` again before `lastSaleNfts` is written. Number of payouts `n = 1 + floor((B0 + 1)/P)` where `B0` is the pre-existing contract balance; attacker pays `P + fee` once and receives `n·P`.

Secondary accounting/edge defects in the same verified code:
- **`buyToken(token, 0)` zero-amount state corruption:** buying/pricing with `amount = 0` can set `lastPurchaseTokens[token] = (block.number, price, 0)`; any later `buyToken`/`getTokenBuyPrice` divides by `lastPurchaseTokens[token].amount` (`grossPrice = price * amount / 0`), permanently reverting the buy path for that token. No attacker profit (grief/DoS).
- **`multibuyNft` total-price stored in per-collection Deal:** `price = _getNftBuyPrice(nft) * tokenIds.length` is stored as `lastPurchaseNfts[nft] = Deal(block, price)`; the next `sellNft` of a single NFT returns the entire batch price (`_getNftSellPrice` returns `lastPurchaseNfts.price`), so a batch buyer can recover the whole batch payment by selling one NFT back (cost only the protocol fee; they keep `N-1` NFTs for free / at the auction unit price). For a fake collection this is a free ETH refund amplifier; for a real collection it lets the buyer keep `N-1` NFTs for the price of one when the contract holds them.
- **`adminWithdrawEther(uint256)` missing caller check:** declared external with no `msg.sender == admin` check; any caller can force the contract to send `amount` (`≤ balance-100 wei`) to `payable(admin)`. Funds go to the hardcoded admin EOA `0xb55d5B59f121E497b2833d658a8093B38d3A7c64`, not the caller, so no attacker gain (grief/DoS of the marketplace balance).
- **`buyNft`/`buyToken` do not refund excess `msg.value` and ignore ERC-20 `transfer` return values** (intentional/dust trap, no caller payout).
- **Legacy DumpEX v0** (`0x3e85...` Ethereum, `0xffad...` Avalanche, `0x404d...` BSC/Fantom): `sellNFT`/`sellToken` only pay 1 wei with `.call` after updating timestamp; `buyNFT`/`buyToken` underflow after the decay window (`block.timestamp - lastSale > 1,000,000s` NFTs / `>10,000s` tokens) rendering them bricked unless reset by a sale and timed to an exact second; adminWithdrawEther is correctly gated; 0.01 ETH + 4 NFTs + 49,198 FRANCE on Ethereum, 0.01 AVAX + spam NFT on Avalanche, 0.0001 BNB on BSC and 1 FTM on Fantom in v0 are not unprivileged-extractable (buy either reverts or requires an exact timestamp/11.6-day reset; NFT purchase requires owning another NFT of the same collection and waiting; FRANCE has no DEX price). v0 is audited and recorded as a non-extractable legacy family.

## Path (deployed code, Gnosis fork at block 49,944,958)

1. Attacker contract `Attacker` deploys `FakeNFT` whose `getApproved(uint256)` returns `0x35629b4749e0bf0396a11bd626ced54c6a4c2f55` and whose `transferFrom`/`safeTransferFrom` are no-ops (all calls behave like the deployed IERC721 interface expects).
2. `Attacker.prime()` calls `DUMPEX.buyNft{value: 1 + 100000000000000}(fake, 1)`. DumpEX pays the 0.0001 xDAI protocol fee to admin and records `lastPurchaseNfts[fake] = (block, 1)`.
3. `vm.roll(block.number + 1)`; `Attacker.strike()` reads `P = DUMPEX.getNftBuyPrice(fake) = 999000000000000001` and `fee = DUMPEX.getProtocolFee(P) = 29970000000000000`, calls `DUMPEX.buyNft{value: P + fee}(fake, 2)` (records lastPurchase `(block, P)`), then calls `DUMPEX.sellNft(fake, 3)`.
4. DumpEX checks `fake.getApproved(3) == address(DumpEX)`, calls no-op `transferFrom`, computes `_getNftSellPrice(fake) = P`, and calls `Attacker.receive{value: P}`. `receive` sees DumpEX balance `1e18 >= P` and re-enters `sellNft(fake, 4)` before `lastSaleNfts` is updated.
5. Inner call pays `P` again to `Attacker.receive`; balance after inner is `1e18 - P = 999999999999999 < P`, so the receive loop stops. Both calls finish and set `lastSaleNfts[fake]`; protocol fee paid on both buys, no fee on sells.

## Before / after state (Gnosis fork block 49,944,958; deployed bytecode)

| Item | Before | After |
|---|---:|---:|
| DumpEX native balance | `999,999,999,999,999,999` wei (1 xDAI) | `999,999,999,999,999` wei (~0.001 xDAI) |
| Attacker contract balance | `5,000,000,000,000,000,000` wei (funded 5 xDAI) | `5,968,930,000,000,000,000` wei → **+0.96893 xDAI profit** |
| Admin `0xb55d...` fee balance (credited via `.transfer`) | 0 | `30,070,000,000,000,000` wei (0.03007 xDAI from two buys) |
| Reentrant calls executed | 0 | 1 (2 total `P` payouts) |
| DumpEX `lastSaleNfts[fake]` | `0` | `(block.number, 999000000000000001)` |
| DumpEX `lastPurchaseNfts[fake]` | `0` | `(block.number, 999000000000000001)` |

Cronos fork (block 113,695,039, deployed code `0x404df8...`, 10 CRO): attacker starts `20 CRO`, ends `29.95993 CRO` (**+9.95993 CRO**); DumpEX falls from `10 CRO` to `9,999,999,999,999,991 wei`; 10 re-entrant calls/11 total `P` payouts. BSC fork (block 141,119,955, `0xAB6a...`, 0.001 BNB): attacker `5 BNB → 5.0008 BNB` (+0.0008 BNB), DumpEX drained to `0`; one re-entry. Arbitrum fork (block 536,129,274, L1 `block.number` 26,696,628): needs a 1-wei alignment top-up of `750,000,000,000,002` wei, attacker `5 ETH → 5.000049999999999998 ETH` (+0.000049999999999998 ETH), DumpEX drained to 0; one re-entry. `testFuzz_gnosis_reentrancy_drain` passed **1,000/1,000** fuzz runs over wait blocks `k = 1..50` on the deployed Gnosis contract.

## Economics (pinned-block prices from `coins.llama.fi` / CoinGecko at 2026-12-23/24)

Native prices used: ETH `$1,527.15`, BNB `$453.68`, AVAX `$5.8533`, FTM `$0.01922`, xDAI `$0.99999`, CRO `$0.03241`; gas prices from `eth_gasPrice` at audit block.

| Chain | Contract native before | Attacker profit (native) | Est. total gas incl. deploy+2 txs | Gas cost | Net (native) | Net USD | Verdict |
|---|---:|---:|---:|---:|---:|---:|---|
| **Gnosis** | 1 xDAI | +0.96893 xDAI | 1,135,482 (observed test) | 22 wei/gas ≈ 0.000000025 xDAI | +0.96893 xDAI | **+$0.969** | positive |
| **Cronos** | 10 CRO | +9.95993 CRO | 1,232,605 | 378.75 gwei → 0.4668 CRO | +9.493 CRO | **+$0.308** | positive |
| **BSC** | 0.001 BNB | +0.0008 BNB | 1,088,295 | 0.05 gwei → 0.0000544 BNB | +0.0007456 BNB | **+$0.338** | positive |
| **Fantom** | 1 FTM | +0.96893 FTM (same formula, k=1; `P=0.999e18+1`) | ~1.1M (est.) | 1.025 gwei → ~0.00113 FTM | +0.9678 FTM | **+$0.0186** | positive |
| **Arbitrum** | 0.00025 ETH | +0.00005 ETH (after 0.00075 ETH alignment top-up recovered in payouts) | 1,182,091 (observed) | 0.02 gwei → 0.0000236 ETH | +0.0000264 ETH | **+$0.040** | positive |
| **Base** | 0.00025 ETH | +0.00005 ETH | ~1.18M (same path) | 0.0061 gwei → ~0.0000072 ETH | +0.0000428 ETH | **+$0.065** | positive |
| Avalanche | 0.01 AVAX | +0.0096 AVAX | ~1.1M | 20 gwei → 0.022 AVAX | −0.0124 AVAX | −$0.073 | balance exposed; gas exceeds profit at 20 gwei |
| Linea | 0.00025 ETH | +0.00005 ETH | ~1.18M | 0.2487 gwei → 0.000294 ETH | −0.000244 ETH | −$0.37 | same code; gas exceeds profit |
| Ethereum | 0.00025 ETH | +0.00005 ETH | ~1.18M | 0.0876 gwei → 0.000103 ETH | −0.000053 ETH | −$0.081 | same code; gas exceeds profit at current gas |
| Optimism / Polygon | 100 wei | — | — | flat fee 0.0001 native > balance | — | — | dust; no profitable path |

Profit does not depend on capital lockup beyond one block (except Arbitrum where the contract's EVM `block.number` is the L1 block number, so `k=999` requires waiting ≈999 L1 blocks ≈3.32h; Gnosis/Cronos/Fantom/BSC k is 1 or 999 chain blocks). No flash loan, no oracle, no bridge; attacker supplies only the one-time buy price + protocol fee, and reentrant payouts recover it plus the pre-existing contract balance minus fees. Per-chain bridge/bridging/fee costs are irrelevant: each exploit is a two-transaction sequence on one chain (prime + strike, same attacker contract).

## Why this is unprivileged and why the gate holds

- `sellNft`/`buyNft`/`multibuyNft` are `external` with no access control, no whitelist and no signature; they accept any `address nftAddress`; the only validation is `IERC721(nft).getApproved(tokenId) == address(this)` and the ERC-721 call itself, both satisfied by the attacker's deployed `FakeNFT`.
- The attacker's `receive()` is ordinary bytecode; DumpEX uses `.call{value: price}("")` (all gas) rather than `.transfer` (2,300-gas stipend), so re-entrancy is not gas-limited.
- `adminWithdrawEther`'s missing access check is real but sends to `admin`, not the caller; it is not counted as extraction (only DoS/grief). Legacy v0's 0.01 ETH / NFTs / FRANCE are not counted as extraction for the reasons above.
- PoC executed directly against deployed runtime code on forks (no model/reimplementation; verified source matches deployed bytecode on Ethereum/Base; Gnosis/Cronos/BSC/Arbitrum fork tests actually drained the live balances).

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_26/work/dumpex/fuzz
forge test --fork-url https://rpc.gnosischain.com --fork-block-number 49944958 --match-contract DumpEXExploitTest -vv
forge test --fork-url https://evm.cronos.org --fork-block-number 113695039 --match-contract CronosDumpEXTest -vv
forge test --fork-url https://bsc-rpc.publicnode.com --fork-block-number 141119955 --match-contract BscDumpEXTest -vv
forge test --fork-url https://arb1.arbitrum.io/rpc --fork-block-number 536129274 --match-contract ArbitrumDumpEXTest -vv
forge test --fork-url https://rpc.gnosischain.com --fork-block-number 49944958 --match-test testFuzz_gnosis_reentrancy_drain --fuzz-runs 1000 -vv
```

## Risks / caveats

- Profit is small in USD on every chain (largest Cronos ≈ $0.31, Gnosis ≈ $0.97, BSC ≈ $0.34) because the contracts are abandoned and only native dust remains; the bug is still a direct unprivileged value drain with positive net after gas on Gnosis, Cronos, BSC, Fantom, Arbitrum and Base.
- The exploit is first-come / state-dependent: once any attacker drains a chain's DumpEX balance, the same chain's pool is dust (100 wei or 0) and not repeatable; resetting requires new user/token deposits (none expected for dead protocol). Secondary `multibuyNft`/`sellToken` paths may re-enable refunds only while inventory exists.
- Legacy v0 contracts remain live with ≈0.01 ETH (Ethereum) and 4 NFTs; v0 buy paths require an exact second (`dt == 1,000,000`/`10,000`) or a sale reset + 11.6-day decay, so they are recorded as conditional/locked value, not counted as extraction.
- Blast mainnet/Blast Sepolia are unreadable (all endpoints failed; TVL $0 / testnet); excluded per dead-chain rule and listed in `dump_summary.exit_attempts`.
