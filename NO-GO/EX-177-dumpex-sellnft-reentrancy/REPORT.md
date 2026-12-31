# EX-177 — DumpEX — Multi-chain (Gnosis primary; 10 other EVM v1 deployments)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:05:00Z / Gnosis block 49958790 (all 11 v1 chains pinned individually in `evidence/live_state_all_chains.json`; see table)
**Dossier:** `extractables/conditional/EX-177-dumpex-sellnft-reentrancy.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- `DumpEX.sellNft` still has the CEI reentrancy (`lastSaleNfts[nft]` written after `.call{value:price}`); anyone can deploy a fake ERC-721, `buyNft(fake,1)` for 1 wei + 0.0001 native fee, wait `k` blocks so `P=1e18+1-k*1e15`, then `buyNft(fake,2)` + `sellNft(fake,3)` and re-enter in `receive()` to drain the contract's native balance. Code and balances are unchanged at fresh pins across all 11 readable v1 deployments (plus 4 non-extractable v0).
- **Every chain holds only native dust.** Fresh pins confirm: Gnosis 0.999999999999999999 xDAI; Cronos 10 CRO; BSC 0.001 BNB; Fantom 1 FTM; Arbitrum 0.000249999999999998 ETH; Base 0.00025 ETH; Avalanche 0.01 AVAX; Linea 0.00025 ETH; Ethereum 0.00025 ETH; Optimism/Polygon 100 wei each.
- **Best single-chain net (Gnosis, optimized k=991, 112 payouts): +$0.9985** gross `0.99863 xDAI` = $0.99851 minus gas $0.000045 = **$0.99847**. Dossier's k=1 path yields gross `0.96893 xDAI` = **$0.9688 net** (fork-confirmed). **Sum of positive net across all chains is $1.7751** (before L1 data fees and before any bridge/repatriation; includes only positive chains); total including negatives is $1.6055. **Max single-chain $0.9985 < $5 floor.**
- **Flashloan impossible/unnecessary:** the exploit requires two transactions in different blocks (prime, then strike after k≥1 blocks); same-block k=0 is a verified negative control (−0.0301 xDAI, 0 reentries). Gnosis lenders exist with live liquidity (Aave V3 aWXDAI 242,063.12 WXDAI @0.05% = ~121 xDAI fee at full size; Balancer V2 Vault 157,589.96 WXDAI @0%) but cannot span blocks; capital is dust and any fee exceeds profit. `flashloan_feasible=false`, fee $0.
- **Min capital:** $1.03 all-in on Gnosis k=1 reference (0.0001 prime + 1.02897 strike + ~0.00002 gas); optimized k=991 needs only ~$0.0094 on-chain (0.00927 strike + 0.0001 prime + gas) but cross-chain funding fixed fee ~$1-5. Fits $500 easily; one-shot per chain, not repeatable.
- **NO-GO** because profit < $5 (decisively) and every bridge/CEX fixed cost exceeds each chain's profit → net repatriable $0. Bug is real, not a false positive; what would flip it: new native deposits raising any chain's balance >$5 equivalent with same code/state, or a zero-cost/waived on-chain exit and >$5 per-chain value.

## 1. Dossier re-derivation against live state

**Protocol / chains / fresh pins.** Dossier primary pin Gnosis 49,944,958; fresh pins were taken 2026-12-24 from public RPCs (`evidence/live_state_all_chains.json`, raw `eth_getCode`, `eth_getBalance`, `eth_getBlockByNumber`, `eth_getStorageAt` not needed; no proxy—DumpEX is immutable bytecode). All balances and code hashes match the dossier snapshot; no drains occurred.

| Chain (id) | DumpEX v1 | Code len | Full hash prefix | Balance wei | Pin block | Pin timestamp |
|---|---|---|---:|---|---:|---:|
| Gnosis (100) | `0x35629b4749E0bF0396A11bD626CeD54c6A4c2F55` | 9,632 | `0xd58ca3dba8...` | 999,999,999,999,999,999 | 49,958,790 | 1798142700 |
| Cronos (25) | `0x404df8Bc73d3632338c4E43c4971BF469a849D79` | 9,632 | `0x1c7866c7c6...` | 10,000,000,000,000,000,000 | 113,834,941 | 1798142701 |
| BSC (56) | `0xAB6aab4eb37fa4309cF22E6E65a16426fDd8E4C7` | 9,632 | `0x1c7866c7c6...` | 1,000,000,000,000,000 | 141,277,513 | 1798142701 |
| Fantom (250) | `0xAB6aab4eb37fa4309cF22E6E65a16426fDd8E4C7` | 9,993 | `0x23b84ca05d...` | 1,000,000,000,000,000,000 | 124,503,814 | 1798142688 |
| Arbitrum (42161) | `0xA570F965681D15A2b760Adda2693d624295221d4` | 9,632 | `0x3ac75f76df...` | 249,999,999,999,998 | 536,383,315 | 1798142697 |
| Base (8453) | `0xAB6aab4eb37fa4309cF22E6E65a16426fDd8E4C7` | 9,632 | `0x3ac75f76df...` | 250,000,000,000,000 | 74,761,623 | 1798142700 |
| Avalanche (43114) | `0xAB6aab4eb37fa4309cF22E6E65a16426fDd8E4C7` | 9,632 | `0xd58ca3dba8...` | 10,000,000,000,000,000 | 104,003,589 | 1798142696 |
| Linea (59144) | `0xFFadfa2855513f353B10cbbaAd23c7d8DBa5a068` | 9,993 | `0x23b84ca05d...` | 250,000,000,000,000 | 32,983,207 | 1798142703 |
| Ethereum (1) | `0xbc06b693a1B6A02739EA7c6B3d3660BCEA3Fd186` | 9,632 | `0x3ac75f76df...` | 250,000,000,000,000 | 26,702,499 | 1798142687 |
| Optimism (10) | `0x404df8Bc73d3632338c4E43c4971BF469a849D79` | 9,632 | `0x3ac75f76df...` | 100 | 161,271,961 | 1798142699 |
| Polygon (137) | `0xAB6aab4eb37fa4309cF22E6E65a16426fDd8E4C7` | 9,632 | `0x28e6947168...` | 100 | 99,624,779 | 1798142701 |

Full 32-byte code hashes and raw block headers are in `evidence/live_state_all_chains.json`. `admin()` = `0xb55d5B59f121E497b2833d658a8093B38d3A7c64` on every v1 chain; `pendingAdmin()` = 0. Legacy v0 deployments also live on Ethereum (`0x3e85b944...`, 3,840 B, 0.01 ETH + 4 NFTs + 49,198 FRANCE), BSC (`0x404df8bc...`, 3,948 B, 0.0001 BNB), Avalanche (`0xffadfa28...`, 3,948 B, 0.01 AVAX + spam NFT), Fantom (`0x404df8bc...`, 3,948 B, 1 FTM); v0 pays only 1 wei on sell, buy paths underflow after decay, adminWithdraw gated → non-extractable (source review; see `evidence/unverified.md` item 6).

**Exact bug path (verified source `research/.../wave_26/work/dumpex/source/DumpEX_v1_ethereum.sol`, Solidity 0.8.25; excerpt in `evidence/source_verified.md`)**

```solidity
function sellNft(address nftAddress, uint256 tokenId) external {
    IERC721 nft = IERC721(nftAddress);
    if (nft.getApproved(tokenId) != address(this)) { revert("Not approved"); }
    nft.transferFrom(msg.sender, address(this), tokenId);
    uint price = _getNftSellPrice(nftAddress);          // lastPurchase.price if newer than lastSale
    if (address(this).balance < price) { revert NotEnoughEther(); }
    (bool success, ) = payable(msg.sender).call{value: price}(""); // all gas
    require(success, "Transfer failed.");
    lastSaleNfts[nftAddress] = Deal(block.number, price); // EFFECT AFTER INTERACTION
    emit NftSold(msg.sender, nftAddress, tokenId, price);
}
```

`buyNft(fake,1)` on a fake ERC-721 (`getApproved` returns DumpEX; `transferFrom/safeTransferFrom` no-op) at fresh state reads `_getNftBuyPrice` = `_calculateDecay(1500e18, block.number-0, 1e15)` = 1 wei (clamped), costs `1 + fee(1)=0.0001e18`, records `lastPurchaseNfts[fake]=(block,1)`. After `k` blocks, `P(k) = max(1, 1e18 + 1 - k*1e15)`; `buyNft(fake,2)` with value `P+fee(P)` records `(block,P)`. `sellNft(fake,3)` transfers `P` to attacker via `.call`, and attacker `receive()` re-calls `sellNft` while `lastSaleNfts` is still stale (0). Starting from pre-existing balance `B` (plus prime's 1 wei, plus strike's `P`), number of payouts `n = floor((B + 1 + P)/P)`; net gross before gas = `n*P - (P + fee(P)) - (1 + fee(1))`, with `fee(x) = max(3% * x, 0.0001e18)` (threshold `x*3 > 0.01e18`).

**Live state / fork proof.** Fresh forks at the pinned blocks (`evidence/fork_test.sol`, `evidence/forge_fresh_fork.log`, `gnosis_optimization_17m_gas.log`):

- Gnosis k=1: `P=999,000,000,000,000,001`, fee `29,970,000,000,000,000`, reentries=1 (2 payouts), attacker profit **`968,930,000,000,000,000` wei** = 0.96893 xDAI, DumpEX after `999,999,999,999,999` wei.
- Gnosis same-block k=0 negative control: PnL **`-30,100,000,000,000,001` wei**, 0 reentries, DumpEX delta +1 wei; proves multi-block requirement.
- Gnosis optimized k=991 (17M block gas limit): `P=9,000,000,000,000,001`, 111 reentries (112 payouts), profit **`998,630,000,000,000,110` wei** = 0.99863 xDAI, strike gas 1,894,267 (~1.89M), total test gas 2,714,887; DumpEX residual ~`1.9999999999995e15` wei. k=992..999 exceed recursive 63/64 gas/call-depth envelope and OOG-cascade to partial caught drains (profit ≤0.46366 xDAI), so not better (`gnosis_optimization_17m_gas.log`).
- Cronos k=1: profit **`9,959,930,000,000,000,009` wei** (9.95993 CRO), 10 reentries (11 payouts), DumpEX after `9,999,999,999,999,991`; fresh fork matches dossier log.
- BSC k=999: `P=1,000,000,000,000,001`, profit **`800,000,000,000,000` wei** (0.0008 BNB), DumpEX drained to 0, 1 reentry.
- Arbitrum k=999 + topup `750,000,000,000,002` wei (aligns `B'=P-1`): profit **`49,999,999,999,998` wei**, DumpEX 0.
- Base k=999 + topup `750,000,000,000,000`: profit **`50,000,000,000,000` wei**, DumpEX 0.

**Difference table (dossier vs live)**

| Claim | Dossier | Live re-derivation | Difference / reconciliation |
|---|---|---|---|
| Primary Gnosis pin | 49,944,958 | 49,958,790 | +13,832 blocks; balance/code identical |
| Other chain pins | Cronos 113,695,039; BSC 141,119,955; Arbitrum 536,129,274 | Cronos 113,834,941; BSC 141,277,513; Arbitrum 536,383,315; plus Base/Ethereum/etc fresh | Balances/code unchanged; dormant |
| Gnosis balance/code | 0.999999999999999999 xDAI, 9,632 B `0xd58ca3db...` | same | unchanged |
| Cronos balance | 10 CRO | 10 CRO; fork profit 9.95993 CRO | unchanged; matches |
| BSC profit | +0.0008 BNB | fresh fork +0.0008 BNB | matches |
| Arbitrum topup/profit | topup `750,000,000,000,002`, +0.00005 ETH | fresh fork exact same topup & profit `49,999,999,999,998` wei | matches |
| Gnosis max profit | +0.96893 xDAI (k=1) | k=1 exact; **optimized k=991 gross 0.99863 xDAI = net $0.99847** | Dossier understated max by ~$0.0297; did not optimize k / recursion budget |
| Profit "does not depend on capital lockup beyond one block" | implies k=1 everywhere | True for k=1, but max on Gnosis needs 991 blocks (~83 min at ~5 s); still <24 h and not maturity-gated | Clarified; capital lock is wait time, no principal lock beyond tx |
| Gas/price assumptions | ETH $1,527.15, BNB $453.68, CRO $0.03241, xDAI $0.99999; Linea 0.2487 gwei, Ethereum 0.0876 gwei | Live: ETH $1,530.66, BNB $456.98, CRO $0.03265, xDAI $0.99988; Linea 45,000,000 wei (0.045 gwei), Ethereum 99,711,981 wei (0.0997 gwei), Gnosis 16,647,079 wei | Linea net flips from dossier −$0.37 to ≈−$0.0014 (still negative); Ethereum net −$0.081 → −$0.096; BSC/Cronos net +$0.34/+$0.31 |
| Avalanche profit pre-gas | +0.0096 AVAX | +0.0096 AVAX at k=990 (`P=B+1`); gas 20 gwei → net −0.0122 AVAX = −$0.072 | Dossier formula matches; gas cost at fresh pin slightly lower (−$0.072 vs −$0.073) |
| Flashloanability | "No flash loan" | Multi-block exploit; same-block negative control; Gnosis Aave 242,063 WXDAI @0.05%, Balancer 157,590 WXDAI @0% but cannot span blocks; fee > profit | Dossier conclusion confirmed with exact lender liquidity/fee proof |
| v0 / Blast | non-extractable / dead | source review confirms v0; Blast not re-probed (dead-chain exclusion) | residual UNVERIFIED for v0 only; not counted |

**Is the bug still present/reachable?** Yes on all 11 v1 deployments: immutable bytecode unchanged, balances unchanged, no owner/admin gate on `buyNft/sellNft`, arbitrary `nftAddress` accepted, `.call` forwards all gas, fake ERC-721 satisfies approval/transfer. No upgrade/pause function exists.

## 2. Cross-chain funding and repatriation (ETH treasury)

LiFi quote API returned HTTP 429 (rate limit), so live USD fee/time/min quotes are **UNVERIFIED**; canonical bridge contract code was verified on-chain (`evidence/bridge_quotes.json`). All routes are uneconomic vs dust profit.

- **ETH → Gnosis (primary):** Official Gnosis/xDai bridge Ethereum-side xDai Bridge `0x4aa42145Aa6Ebf72e164C9bBC74fbD3788045016` (live code 1,137 B) or OmniBridge `0x88ad09518695c6c3712AC10a214bE5109a655671` (live code 992 B). DAI is deposited on Ethereum and xDAI minted on Gnosis; convert ETH→DAI on Ethereum first or use OmniBridge/third-party bridge. Gas token **xDAI** is acquired by this bridge/swap; fallback CEX xDAI withdrawal if supported (UNVERIFIED). Fee/time/min: historically 0% bridge fee + Ethereum gas (~$0.2-1) + validator confirmations ~5-15 min; practical minimum funding ~$1-2; fast bridges fixed fee ~$0.5-5.
- **Gnosis → ETH:** swap xDAI→WETH/USDC on Gnosis DEX (Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8`, live code 24,512 B; SushiSwap), bridge via xDai/OmniBridge or Across/Stargate to Ethereum, swap to ETH; CEX fallback (KYC/account UNVERIFIED). **Net repatriated value $0:** best profit $0.9985 < fixed bridge/swap/CEX costs; dust left on-chain.
- **Other chains (funding/gas token):** BSC — Binance CEX withdraw BNB on BEP20 (~0.0005 BNB fee, minutes) or Stargate/Celer USDC→BSC then PancakeSwap V2 `0x10ED43C718714eb63d5aA57B78B54704E256024E` to BNB; fixed ~$1-5 > $0.34 profit. Cronos — Crypto.com CEX withdraw CRO to Cronos EVM or bridge/aggregator then swap to CRO; fixed > $0.31. Arbitrum/Base/Linea/Optimism — canonical/third-party ETH bridges or CEX; ETH is native gas; Arbitrum $0.042, Base $0.066, Linea −$0.001, Optimism dust: all destroyed by L1 deposit/withdrawal gas/fees. Fantom $0.018, Avalanche −$0.072, Ethereum −$0.096: bridge fees dominate or net already negative. Ethereum-side bridge contracts verified: Arbitrum Bridge `0x8315177aB297bA92A06054cE80a67Ed4DBd7ed3a` (2,147 B), Delayed Inbox `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAB3f` (2,092 B), Across SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` (680 B).
- **Failure modes / fallbacks:** bridge pause/validator downtime, Ethereum gas spike, relayer delay, wrapper asset confusion, slippage on DEX. Fallback: another bridge, swap to USDC/ETH and CEX, or leave native on target chain (still <$5). Because each chain's max profit <$1, no bridge is economic; **net repatriable $0**.

## 3. Private mempool / front-running

- **Gnosis (primary):** public validator mempool; no canonical Flashbots/MEV Blocker private relay verified (UNVERIFIED). Mitigation: strike is a single atomic tx; prime only sets state on attacker's own FakeNFT (no value to steal besides 0.0001 xDAI). A copycat who sees `strike()` before inclusion can copy it with their own FakeNFT/attacker and drain the DumpEX balance; worst-case loss to you if front-run is gas + prime fee (~0.0002 xDAI) because strike's buy+sell atomic reverts if balance gone, unless you pre-funded topup (not on Gnosis). Use direct/own RPC and do not publicize; no exact private endpoint verified for Gnosis.
- **BSC:** public mempool → use bloXroute Protect `https://bsc.rpc.blxrbdn.com`, 48Club `https://rpc.48.club` / `https://privacy.bsc-rpc.com`, or PancakeSwap MEV Guard `https://bscrpc.pancakeswap.finance`; set `PRIVATE_RPC_URL`. Command via `run.sh`: `PRIVATE_RPC_URL="${PRIVATE_RPC_URL}" PRIVATE_KEY="${PRIVATE_KEY}" CONFIRM_BROADCAST=YES STAGE=2 ./run.sh --broadcast`.
- **Arbitrum/Base/Linea/Optimism:** private sequencer mempool (no public pending-tx gossip per docs); use provider MEV-protected RPC via `PRIVATE_RPC_URL`; atomic strike.
- **Cronos/Fantom/Avalanche:** no canonical private relay verified; mitigation atomic strike, own/direct RPC; loss bounded to prime fee + gas + any pre-funded topup. **Ethereum mainnet:** Flashbots Protect `REDACTED` / MEV Blocker `https://rpc.mevblocker.io`; Ethereum net is negative anyway.
- **Copycat analysis:** after Stage 1 any observer sees your `FakeNFT` and prime state; they could reproduce the same k-wait and strike before you. Private submission for the strike helps where available; on chains where you top up before strike (Arbitrum/Base/Linea/Ethereum), a front-runner can also strand your topup in DumpEX, raising worst-case loss to topup + prime fee + gas (~0.00085 ETH + gas ≈ $1.30 on Arbitrum/Base). Gnosis/Cronos/Fantom/BSC/Avalanche have no separate topup.

## 4. Flashloan feasibility

Mandatory hypotheses and live evidence (`evidence/lender_liquidity.json`, `evidence/lender_summary.json`, `evidence/live_state_all_chains.json`, fork negative control):

1. **Atomic flashloan of required asset (native gas token):** **impossible/not feasible.** The exploit needs two transactions in different blocks: `prime` writes `lastPurchaseNfts[fake]=(block,1)`; after `k` blocks, `getNftBuyPrice = 1e18+1-k*1e15`. In the same block k=0 → `P=1e18+1`, which exceeds each contract's balance `B` (e.g., Gnosis B=1e18−1), so there is only one payout `P` after paying `P+fee`, net **loss of fee**. Fresh Gnosis negative control executed same block: PnL = **−30,100,000,000,000,001 wei (−0.0301 xDAI)**, 0 reentries. A flashloan cannot span blocks. **Live Gnosis lenders at pin:** Aave V3 Pool `0xb50201558B00496A145fE76f7424749556E326D8` (code 1,933 B), aToken aGnoWXDAI `0xd0Dd6cEF72143E22cCED4867eb0d5F2328715533` holds **242,063.124384774414936455 WXDAI**; `FLASHLOAN_PREMIUM_TOTAL()` = **5 bps (0.05%)** ⇒ fee for borrowing ~2 xDAI ≈ 0.001 xDAI, for full size ~121 xDAI; target token is native xDAI, requiring WXDAI wrap/unwrap and callback gas. Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` (code 24,512 B) holds **157,589.964308705011846941 WXDAI**; flashloan fee percentage = **0 bps** (collector `0xce886865...`). Both have ample liquidity but cannot bridge the mandatory `k≥1` block delay; fee/gas also exceeds the ~$1 total profit.
2. **Acquisition-only flashloan:** **not feasible/useful** — attacker needs native gas token held across blocks (prime→wait→strike), not an ERC-20 position acquired atomically. Capital is tiny ($1.03 max on Gnosis k=1; $0.0094 on-chain for k=991) and a flashloan cannot persist across blocks; repayment would fail in the prime block because no payout occurs until later. Best funding is non-atomic native acquisition via bridge/CEX.
3. **LP/receipt/PT token flashloan:** **not applicable** — exploit uses self-deployed `FakeNFT`; no LP/receipt/PT token is involved or produced.
4. **Flashloan + collateralized loop:** **not applicable** — no collateral/lending loop exists that helps; native dust profit (<$1) cannot service flashloan fee/collateral.
5. **Cross-chain/non-atomic variant:** **feasible only non-atomically** — bridge/CEX native gas token to target chain (routes §2), deploy Attacker once, prime, wait k blocks, strike atomic, sweep; capital dust and bridge fixed cost > profit, so economically NO-GO.
6. **Final determination:** `flashloan_feasible=false`; provider `none (atomic impossible: multi-block; Gnosis Aave V3 242,063 WXDAI @0.05%, Balancer 157,590 WXDAI @0%; capital dust, fee > profit)`; fee $0 in the actual (non-flash) path. No fork test of a lender is necessary because an atomic lender cannot satisfy the multi-block gate; exact on-chain liquidity/fee reads prove the lender space.

## 5. Minimum capital and loopability

**Exact per-chain economics at fresh pins (`evidence/calculations.json`, live prices CoinGecko/llama at 20:07Z: ETH $1,530.66, BNB $456.98, CRO $0.032646, xDAI $0.99988, AVAX $5.88, FTM $0.01841, POL $0.05595).** Gas estimates use fresh fork test total gas (deploy+prime+strike) and live gas prices; L1 data fees on L2s not included (small negative).

| Chain | Balance B (native) | Best k | Payouts n | Gross native | Gross USD | Gas est | Gas price | Gas USD | **Net USD** |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Gnosis | 0.999999999999999999 | 991 | 112 | 0.99863 | $0.99851 | 2,714,913 | 16.647 Mwei | $0.000045 | **+$0.99847** |
| Cronos | 10 | 91 | 12 | 9.97163 | $0.32553 | 1,257,079 | 378.75 gwei | $0.01554 | **+$0.30999** |
| BSC | 0.001 | 999 | 2 | 0.0008 | $0.36558 | 1,092,187 | 0.05 gwei | $0.02496 | **+$0.34063** |
| Base | 0.00025 | 999 (+topup 0.00075) | 2 | 0.00005 | $0.07653 | 1,131,932 | 0.006 gwei | $0.01040 | **+$0.06614** |
| Arbitrum | 0.000249999999999998 | 999 (+topup 0.000750000000000002) | 2 | 0.00005 | $0.07653 | 1,131,890 | 0.020192 gwei | $0.03498 | **+$0.04155** |
| Fantom | 1 | 973 | 38 | 0.99809 | $0.01837 | 1,654,000 | 1.025 gwei | $0.00003 | **+$0.01834** |
| Linea | 0.00025 | 999 (+topup 0.00075) | 2 | 0.00005 | $0.07653 | 1,131,900 | 0.045 gwei | $0.07796 | **−$0.00143** |
| Avalanche | 0.01 | 990 | 2 | 0.0096 | $0.05645 | 1,092,200 | 20 gwei | $0.12844 | **−$0.07199** |
| Ethereum | 0.00025 | 999 (+topup 0.00075) | 2 | 0.00005 | $0.07653 | 1,131,900 | 0.0997 gwei | $0.17276 | **−$0.09622** |
| Optimism | 100 wei | — | — | 0 | $0 | — | — | — | $0 (dust; min fee 0.0001 > balance) |
| Polygon | 100 wei | — | — | 0 | $0 | — | — | — | $0 (dust) |

- **Dossier k=1 reference (Gnosis):** `P=999e15+1`, fee `29.97e15`, 2 payouts; gross `0.999e18+... -0.0301e18 = 0.96893 xDAI`; total gas 1,113,533 × 16.647 Mwei = 1.853e13 wei ($0.0000185); **net 0.96891 xDAI = $0.96880**. Live Gnosis pin gas price differs from dossier only slightly; matches dossier +0.96893 gross.
- **Minimum capital (all-in):**
  - Gnosis k=1: prime `0.0001 xDAI` + strike `P+fee = 1.028970000000000001 xDAI` + gas ~0.0000185 xDAI = **~1.0291 xDAI ≈ $1.03** (wallet must hold Native xDAI; note strike returns payouts within same tx so only peak balance matters). **Fits $500** with ~$498.97 unused.
  - Gnosis optimized k=991: on-chain peak ≈ prime `0.0001` + strike `P+fee = 0.00927 xDAI` + gas `0.000046 xDAI` ≈ **0.00942 xDAI ≈ $0.0094**; but to obtain xDAI from ETH treasury bridge/CEX fixed fee ~$1-5 (practical floor ~$1+). Still <<$500.
  - Cronos min ~1.03 CRO + ~0.47 CRO gas ≈ $0.05; BSC ~0.0012 BNB ≈ $0.55; Arbitrum topup 0.00075 + prime 0.0001 + strike 0.0011 + gas 0.000023 ≈ 0.00197 ETH ≈ $3.06; Base ~$3.07; all under $500. Funding floor from ETH treasury dominates fixed bridge/CEX costs.
- **Loopability:** **Reentrancy loop inside one transaction** is loopable up to the balance/recursion limit: on Gnosis k=991, 111 reentrant calls (112 payouts) is fork-proven; binding constraint = (a) DumpEX native balance `B` (`payouts = floor((B+1+P)/P)`), and (b) EVM recursion 63/64 gas-forwarding + block gas limit/call depth (k=992+ with 125+ payouts OOG-cascades; caught partial drain yields less). Profit per payout = `P` (minus 3% fee on the single strike buy and 0.0001 prime fee); cumulative gross approaches `B - 0.0002 native`; decay = as P increases toward B/n payout count drops; stop condition = balance < P (receive stops naturally) and `payouts ≤ 112` safety cap. **Across chains: one-shot** — once a chain's DumpEX balance is drained, balance is dust/0 and not repeatable until new deposits (none; dead protocol). No multi-loop across same chain.

## 6. Maximum profit and siblings

- **Optimized size against live liquidity:** balances are the cap; math above. Gnosis optimum within proven envelope is k=991 (112 payouts), gross `0.99863 xDAI` ($0.99851), net `$0.99847`; theoretical max if unlimited recursion approaches `B − 0.0002 xDAI ≈ 0.9998 xDAI` (~$0.9997) — only ~$0.001 more, and not reachable within 17M gas/depth (evidence). Cronos best m=11 (k=91, 12 payouts) gross 9.97163 CRO net $0.310; BSC k=999 gross 0.0008 BNB net $0.341; Base +$0.066; Arbitrum +$0.0416; Fantom +$0.0183. **Max single-chain net $0.99847; sum of positive net across all 6 positive chains $1.7751; total including negative chains $1.6055.** Both < $5; after bridge/L1 data fees ~$0 or negative.
- **Sibling/duplicate table:**

| Target | Chain | Address | TVL/liquidity (native) | Est. extractable (net) | Status | Evidence |
|---|---|---|---:|---:|---|---|
| DumpEX v1 Gnosis | Gnosis | `0x35629b47...4c2f55` | 0.999999999999999999 xDAI = ~$1.00 | +$0.9985 optimized (k=991); +$0.9688 k=1 | LIVE, fork-proven | `forge_fresh_fork.log`, `gnosis_optimization_17m_gas.log` |
| DumpEX v1 Cronos | Cronos | `0x404df8bc...49d79` | 10 CRO = $0.326 | +$0.310 | LIVE, fork-proven | `forge_fresh_fork.log` |
| DumpEX v1 BSC | BSC | `0xAB6aab4e...8e4c7` | 0.001 BNB = $0.457 | +$0.341 | LIVE, fork-proven | `forge_fresh_fork.log` |
| DumpEX v1 Base | Base | `0xAB6aab4e...8e4c7` | 0.00025 ETH = $0.383 | +$0.066 | LIVE, fork-proven | `forge_fresh_fork.log` |
| DumpEX v1 Arbitrum | Arbitrum | `0xA570F965...921d4` | 0.00025 ETH = $0.383 | +$0.042 | LIVE, fork-proven | `forge_fresh_fork.log` |
| DumpEX v1 Fantom | Fantom | `0xAB6aab4e...8e4c7` | 1 FTM = $0.018 | +$0.018 | LIVE, fork-proven logic | `gnosis_k_grid.log` model |
| DumpEX v1 Avalanche | Avalanche | `0xAB6aab4e...8e4c7` | 0.01 AVAX = $0.059 | −$0.072 (gas > gross) | LIVE, forkable | `calculations.json` |
| DumpEX v1 Linea | Linea | `0xFFadfa28...5a068` | 0.00025 ETH = $0.383 | −$0.0014 | LIVE | `calculations.json` |
| DumpEX v1 Ethereum | Ethereum | `0xbc06b693...3fd186` | 0.00025 ETH = $0.383 | −$0.096 | LIVE | `calculations.json` |
| DumpEX v1 Optimism/Polygon | OP/Polygon | `0x404df8bc...` / `0xAB6aab4e...` | 100 wei each | $0 (dust; min fee > balance) | LIVE | `live_state_all_chains.json` |
| DumpEX v0 (4 chains) | Ethereum/BSC/Avalanche/Fantom | `0x3e85b944...`, `0x404df8bc...`, `0xffadfa28...`, `0x404df8bc...` | 0.01 ETH + 4 NFTs + 49,198 FRANCE; 0.0001 BNB; 0.01 AVAX + spam NFT; 1 FTM | $0 unprivileged (sell pays 1 wei; buy underflow; admin withdraw gated) | live; non-extractable | dossier source review / `unverified.md` |
| Blast mainnet/Sepolia | Blast | `0x0297697a...f9b6711` / testnet | unreadable/dead chain, TVL $0 | 0 | excluded | campaign evidence |
| Duplicate check | all 223 dossiers / prior EX-01..83 | `pocs/INDEX.csv` has only EX-177 for DumpEX; no earlier execution report for DumpEX | n/a | n/a | no duplicate/overlap | `pocs/INDEX.csv` |

- **What caps total:** per-chain native dust balances, recursive gas/OOG bound (≤112 payouts practical), and absence of profitable exit/repatriation; L1 data fees and bridge costs remove any residual. No sibling >$5; no hidden factory/CREATE2 lineage per dossier deployer sweep (nonce-created 17 contracts; verified live all value-holding ones).

## 7. Timing, locks and maturity

- **Gate:** pure block-number decay. Stage 1 `prime()` records `lastPurchase=(block,1)`; Stage 2 must be in a later block `k≥1` so `P=1e18+1-k*1e15` falls to ≤B+1 (or chosen payout count). Permissionless to manufacture: anyone can wait; no oracle/keeper/victim. Recommended k per chain: Gnosis 991 (best; ~83 min at ~5 s blocks; k=1 also profitable in ~1 block), Cronos 91 (12 payouts, ~5-10 min; k=1 11 payouts), BSC 999 (0.75 s blocks ~12 min), Arbitrum/Base/Ethereum/Linea k=999 (Arbitrum `block.number` is L1 number ~12 s → ~3.3 h; Base ~33 min; Linea ~?; topup auto in stage1), Avalanche k=990 (~2-3 min?), Fantom k=973 (~16 min) or k=991. Minimum k for any profit: Gnosis/Cronos/Fantom 1; BSC 999; Avalanche 990; Arbitrum/Base/ETH/Linea 999. **No >24h lock / maturity_gated:** `maturity_days=0`, `maturity_date=""`; max wait ~3.3 h (Arbitrum) well under 24 h. No way to shorten except accept lower k/payout profit; no secondary market for the pending payout.
- **Dated execution calendar:** T0 (now, any block) → Stage 1 dry-run + broadcast deploy/prime (1 tx; cost 0.0001 native + gas; on Arbitrum/Base/ETH/Linea also topup) → wait k blocks (Gnosis best ~83 min; k=1 ~5 s / next block) → T1 Stage 2 strike tx (`buyNft{value:P+fee}` + `sellNft` + reentrant `receive` loop, atomic) + `sweep()` → T2 hold native profit (max $0.9985 Gnosis) → repatriation uneconomic (net $0) / leave on-chain or spend as gas. There is no gate date beyond block number.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: code upgraded/changed/balance drained before execution | L | H | Immutable bytecode; preflight code len/hash prefix/admin/balance; fork reproduce at fresh pin; re-check immediately before broadcast | Low; protocol dormant but public/copycat risk |
| Smart contract: fake NFT interface mismatch / getApproved / transferFrom behavior | L | M | Script's FakeNFT mirrors interface; fork test executes deployed bytecode; stage2 preflight validates owner/fake/price | Low |
| Smart contract: recursion gas 63/64 decay / OOG cascade / call-depth | H for high n | M | Stage2 caps payouts ≤112 and checks gross; use proven k (Gnosis 991, Cronos 91, etc.); CatchingAttacker catches inner revert; k=992+ rejected | Moderate if user picks wrong k; script aborts over 112 |
| Market: native price move during wait (gas token USD value) | M | L | Profit is native gas token; tiny amounts; at most ~few % price move on <$1; no stable exit | Low |
| Market: no exit/repatriation, bridge fixed fees > profit (decisive) | H | H | Verified live prices/fees; max $0.9985 << $5; bridge costs $0.5-5; do not execute economically | **High — blocking** |
| Execution: wrong chain/RPC, nonce, key handling, insufficient balance for topup/P+fee | M | M | Preflight chain id/address/admin/balance; `--slow`; env-only keys; dry-run; stage2 checks sender balance | Low |
| MEV/front-running: copycat sees prime/strike and drains DumpEX first; strands topup on Arbitrum/Base/Linea/ETH | M | M | Private/MEV-protected RPC where available; atomic strike; Gnosis/Cronos/Fantom/BSC/Avalanche no topup so loss ≤ prime+gas; worst-case on topup chains ~0.00085 ETH + gas ≈ $1.30 | Moderate; bounded |
| Bridge/funding: bridge pause, validator delay, wrapped asset, ETH gas spike | M | M | Use canonical bridge/CEX; verify chain id, asset; amounts dust; fallback another bridge/CEX | Low impact on dust but still can exceed profit |
| Regulatory/legal: exploiting a public contract / property; tax; sanctions | M | M | Do not execute ($1 dust); legal review; avoid sanctioned jurisdictions | Moderate; not economically justified |
| Counterparty/admin: DumpEX admin keys can `adminWithdrawEther` (missing caller check sends to admin) or set admin; no upgrade | L | M | Any caller can trigger admin withdraw to admin; check admin/pendingAdmin; do not fund huge balances; preflight balance | Low within window; admin could sweep to admin via anyone |
| Token behavior: fake NFT/ERC-721 quirks, protocol fee `.transfer` to admin (can fail if admin contract changes) | L | M | Admin is EOA with live receive; fork succeeds; script checks admin constant | Low |
| Timing: block time assumptions for wait k; Arbitrum L1 block.number semantics | M | L | Script reads live price and computes payouts; abort if P=1 or P>B+1 or n outside [2,112]; wait longer/less accordingly | Low; README lists k per chain |
| v0 legacy false positive (0.01 ETH on Ethereum) | L | M | v0 source review: sells pay 1 wei; buy underflow; admin gated; not counted; UNVERIFIED fork for v0 | Low; would be ~$15 if buyable — no unprivileged buy path |

- **Worst-case loss:** Gnosis: prime fee 0.0001 xDAI + gas ~0.000046 xDAI ≈ **$0.00015** if abandoned, plus any strike value reverted (atomic; only gas). On Arbitrum/Base/Linea/Ethereum where top-up is sent to DumpEX at stage 1: if front-run/drained before strike, lose topup + prime fee + gas ≈ 0.00075 + 0.0001 + ~0.00002 = 0.00087 ETH ≈ **$1.33** (plus bridge funding fee if coming from ETH treasury). Cronos: prime + gas ~$0.01-0.02. Ethereum negative path worst case if executed: topup + prime + gas ≈ 0.00075 + 0.0001 + 0.000113 ≈ 0.000963 ETH ≈ $1.47. No principal lock/collateral beyond these; but expected value negative (<$1 gross vs bridge fees) and below $5 threshold.

## 9. Execution package

- **Files:** `broadcast/DumpEXExploit.s.sol` (multi-chain Foundry script with `Attacker`/`FakeNFT`, stages 1/2, guards, optional topup, sweep), `broadcast/run.sh` (chain-id/address/code-hash/admin/balance preflight, dry-run default, `--broadcast` + `CONFIRM_BROADCAST=YES`, optional `PRIVATE_RPC_URL`), `broadcast/submit.sh` (Gnosis unsigned tx template submitter), `broadcast/unsigned_txs.json` (stage-1 deployment bytecode+args for Gnosis and stage-2 strike/sweep templates at k=991), `broadcast/foundry.toml`, `broadcast/remappings.txt`, vendored `broadcast/lib/forge-std/` (unlisted). Keys come only from `PRIVATE_KEY` env; dry-run uses an ephemeral key and never prints it.
- **Commands:** (`cd` into `broadcast/`)
  - Gnosis dry-run stage 1: `RPC_URL=https://rpc.gnosischain.com STAGE=1 ./run.sh`
  - Gnosis broadcast stage 1: `export PRIVATE_KEY=<env>; export PRIVATE_RPC_URL=<optional>; CONFIRM_BROADCAST=YES STAGE=1 ./run.sh --broadcast`
  - Wait k blocks (Gnosis best k=991 or k=1), export `ATTACKER_ADDRESS` from stage 1 output; dry-run stage 2: `STAGE=2 ./run.sh`; broadcast stage 2: `CONFIRM_BROADCAST=YES STAGE=2 ./run.sh --broadcast`
  - Unsigned template: `TX_JSON=./unsigned_txs.json ./submit.sh`; broadcast `CONFIRM_BROADCAST=YES ./submit.sh --broadcast`
  - Other chains: set `RPC_URL` to chain RPC; stage 1/2 same; run.sh maps chain id to deployment/code hash; stage1 auto-computes topup for Ethereum/Arbitrum/Base/Linea.
- **Preflight checks / abort conditions:** supported chain id; code length/hash-prefix match; `admin()==0xb55d...7c64`; native balance > 0; `--broadcast` requires `CONFIRM_BROADCAST=YES` + `PRIVATE_KEY`; stage1 sender balance >= topup+prime cost; stage2 requires `ATTACKER_ADDRESS` with code, attacker dump matches, sender==owner, fake exists, `P>1`, `P<=B+1`, `2<=payouts<=112`, gross>0, sender balance>=P+fee. Script aborts otherwise.
- **Expected output:** stage1 dry-run logs chainid, dumpEX, balance, stage, sender, dry_run_attacker, dry_run_fakeNFT, topup_wei (0 on Gnosis), prime_cost_wei `100000000000001`; dry-run saved `evidence/broadcast_script_dryrun.log`. Stage2 at Gnosis k=991 expected `P=9000000000000001`, fee `270000000000000`, payouts 112, gross `998630000000000110` wei, strike gas ~1.89M, attacker_final profit ~0.99863 xDAI minus prime/fees = verify from evidence `gnosis_optimization_17m_gas.log`; fork proof `evidence/fork_test.sol` + `forge_fresh_fork.log` (Gnosis/Cronos/BSC/Arbitrum/Base + same-block negative control).
- **Private-mempool submission:** `PRIVATE_RPC_URL="${PRIVATE_RPC_URL}" PRIVATE_KEY="${PRIVATE_KEY}" CONFIRM_BROADCAST=YES STAGE=2 ./run.sh --broadcast` (per-chain routes §3). For BSC use bloXroute `https://bsc.rpc.blxrbdn.com` etc; Arbitrum/Base private sequencer/MEV RPC; Ethereum Flashbots Protect.
- **Rollback/exit plan:** Stage 1 can be abandoned, losing only prime cost (0.0001 native) + gas (+ topup on 4 chains, which is sent into DumpEX and is at risk until strike—on those chains do not top up unless immediately ready and accept ~$1.3 worst case). Stage 2 `strike()` is atomic; revert leaves DumpEX state unchanged (only gas lost). If strike succeeds but `sweep()` fails, Attacker remains owned by sender; call `cast send <ATTACKER> "sweep()" --private-key "$PRIVATE_KEY" --rpc-url "$RPC_URL"` again. No approvals to third parties; FakeNFT has no value; exit is native transfer to owner; repatriation uneconomic (net $0).

## 10. Verdict and reasoning

**NO-GO (`no_go`).** The bug is a true positive: live immutable DumpEX v1 bytecode on 11 chains reproduces the CEI reentrancy at fresh pins, and balances match the dossier exactly (Gnosis 0.999999999999999999 xDAI, Cronos 10 CRO, BSC 0.001 BNB, Fantom 1 FTM, Arbitrum 0.00025 ETH, Base 0.00025 ETH, Avalanche 0.01 AVAX, Linea 0.00025 ETH, Ethereum 0.00025 ETH; Optimism/Polygon dust). The decisive blocker is **economics**: best single-chain net is **$0.99847** (Gnosis optimized k=991, 112 payouts) and even summing every positive chain gives **$1.7751**, far below the **$5** floor. Every bridge/CEX funding+repatriation fixed cost ($0.5-5) exceeds each chain's profit, so **net repatriable value is $0**. Multi-block dependency makes atomic flashloans impossible (same-block fork negative control loses 0.0301 xDAI; Gnosis lenders have ample WXDAI—Aave V3 242,063 WXDAI @0.05%, Balancer 157,590 WXDAI @0%—but cannot span blocks and fee > profit); minimum capital ~$1.03 (or $0.0094 on-chain optimized) fits $500, not the constraint. Not loopable across repeats (one-shot per chain; recursion capped by balance/gas at ≤112 proven payouts). The dossier's core facts are correct, with corrections: optimized Gnosis max is ~$0.03 higher than dossier's k=1; live gas prices change Linea to ~−$0.001 and Ethereum to −$0.096; flashloan is proven impossible/dust-bound with live lender numbers. What would flip the verdict: DumpEX native balance on any chain rising above ~$5 equivalent at current gas/prices (e.g., new user deposits; dormant protocol makes this unlikely), or a chain with negligible bridge/exit cost and >$5 extractable native balance, or a same-chain token value; re-run preflight code/balance and economics before acting. No duplicate EX dossier; no prior EX-01..83 report overlaps DumpEX.

## 11. Evidence index

- `evidence/live_state_all_chains.json` — fresh raw RPC reads for all 11 chains × 15 deployments (block headers/hashes/timestamps/gas limits/base fees/gas prices, `eth_getCode` code length/hash, `eth_getBalance`, `admin()`, `pendingAdmin()`, `getProtocolFee` calls) at pinned blocks.
- `evidence/fork_test.sol` — fork tests (Gnosis k=1, Gnosis same-block negative control, Gnosis optimized k=998/k=999 grid, Cronos k=1, BSC k=999, Arbitrum k=999 + topup, Base k=999 + topup) against deployed bytecode.
- `evidence/forge_fresh_fork.log` — fresh fork output (Gnosis k=1 profit 0.96893 xDAI, same-block −0.0301, Cronos 9.95993 CRO, BSC 0.0008 BNB, Arbitrum +0.00005 ETH, Base +0.00005 ETH).
- `evidence/gnosis_optimization_17m_gas.log` — 17M block-gas single-k grid at Gnosis pin: k=991 succeeds with 112 payouts / gross `998630000000000110` wei / gas 1,894,267; k≥992 OOG-cascade partial (shows max feasible).
- `evidence/gnosis_k_grid.log`, `evidence/gnosis_catch_grid.log` — k grids and catch/recursion behavior (including failed/partial controls).
- `evidence/prices_live.json` — CoinGecko and coins.llama.fi live prices.
- `evidence/calculations.json` — per-chain balances, best k/payouts, gross/gas/net USD, totals (`sum_positive_net_usd_all_chains` = 1.775115; `max_single_chain_net_usd` = 0.998466).
- `evidence/lender_liquidity.json` — raw Gnosis Aave V3 Pool/aToken/Balancer Vault reads (aWXDAI balance 242,063.124..., premium 5 bps; Balancer 157,589.964..., fee 0 bps) and Arbitrum reads.
- `evidence/lender_summary.json` — all flashloan hypotheses and final determination.
- `evidence/source_verified.md` — full deployment table, verified source excerpts, v0 notes, fork proof summary.
- `evidence/bridge_quotes.json` — bridge contract code checks (Gnosis/Arbitrum/Across), cross-chain route descriptions, LiFi 429 attempts.
- `evidence/broadcast_script_dryrun.log` — dry-run of `broadcast/run.sh STAGE=1` on Gnosis (no broadcast).
- `evidence/unverified.md` — exact UNVERIFIED items: live bridge/CEX USD quotes (LiFi 429), L1 data/blob fee wei on L2s, exact block-time samples, CEX xDAI/CRO/FTM/AVAX support, deep optimization beyond 112 payouts on other chains, v0 fork reproduction (source review only), Blast dead-chain endpoints.
