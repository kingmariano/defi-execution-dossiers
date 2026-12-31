# EX-39 — Fractional Art — Ethereum

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH (live bug + zero realizable exit verified) · **State checked at:** 2026-12-22T01:01:16Z / pinned block `26682390` (block ts 2026-12-22T00:36:23Z)
**Dossier:** `extractables/executable_now/EX-39-fractional-art-zero-supply-vault-redeem.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is live and unchanged:** Vault `0xC20DeE172C6f08EA552558f7D6DEbc1732b858Be` (Factory `0x04BB...` vault 12, fractionId 28) is still `inactive` (`auctionState=0`), `FERC1155.totalSupply(28)=0`, and still owns NFT Basket `0x3A6B...` token 0 containing all five 1/1 The Healing Project ERC1155 items. Code hashes identical at dossier pin `26679203` and live pin `26682390`.
- **Path:** anyone can call `FERC1155.setApprovalForAll(Vault,true)` then `Vault.redeem()`; the zero-value burn succeeds, Basket token 0 transfers to the caller, and all five items are withdrawable. Fork proof at pin passes.
- **Economics / decisive NO-GO blocker:** **realizable exit now = `$0`.** OpenSea `the-healing-project` (all five items + Basket) shows `bestListing=null`, `bestOffer=null`, `lastSale=null`; collection `listedItemCount=0`, `ownerCount=0`, `volume=0`, `floorPrice=null`, `topOffer=null`. Rarible pages show no listing/offer/bid/price markers; Blur has no collection page (HTTP 404); LooksRare/X2Y2 return Cloudflare 403; Reservoir API unreachable. No live bid, listing, or sale exists on any reachable venue.
- **Numbers:** extraction costs only **`$0.134` gas** (986,776 gas × pinned 0.0914 gwei; max-fee bound `$0.242`), but the acquired assets have **`$0` current realizable cash exit**. **`expected_profit_now_usd = $0`**, **`max_profit_usd = $0`** (realizable); attempting it burns `$0.134` of gas for zero cash return. The historical `0.0365 ETH/fraction` launch quote (`$271.35` nominal mark) and `365 ETH` launch-implied package math (`$542,690.91` theoretical) are **not live bids and not realizable** — retained only as non-cash context, never as expected/max.
- **NO-GO `no_go` under the campaign brief:** profit `< $5` (realizable `$0`) and no credible live path to exit/repatriate value. Complete guarded broadcast package remains for verification only.
- **What flips to GO:** a live, reproducible bidder/listing/sale on any venue for the Basket or five items yielding **≥ $5 net after gas** (ideally ≥ $5 after exit fees), pinned with venue/order evidence; current state has none.

## 1. Dossier re-derivation against live state

- **Chain / pins:** Ethereum mainnet chainId `1`; dossier pin `26679203` (2026-12-21); live pin **`26682390`** (ts `2026-12-22T00:36:23Z`, baseFee `89,289,802 wei`, `eth_gasPrice=91,405,563 wei`). Delta +3,187 blocks (~10.6 h). Read-only public RPC `https://ethereum-rpc.publicnode.com`.
- **Code unchanged (dossier pin vs live pin, `evidence/code_hash_pin_comparison.json`):**
  | Contract | Address | Size | keccak256 (both pins) |
  |---|---|---|---|
  | Vault | `0xC20DeE172C6f08EA552558f7D6DEbc1732b858Be` | 10,652 B | `0x140eb8f80c7c2c2c233d5a54cc990d7e0a2bee1e530aaaea2a48799bb48b2664` |
  | VaultFactory | `0x04BB19E64d2C2D92dC84efF75bD0AB757625A5f2` | 14,875 B | `0xf620bc29059438f9dc2070067c9c38bc5b96ad8f8054ad3e9a40a84a7acdacea` |
  | FERC1155 | `0xb2469a7dD9E154c97B99b33E88196F7024F2979e` | 11,662 B | `0x5195d4c2f14a61fc4ac7dac8a3c06abba6006f6d2d541614ef88e6918ac2ea86` |
  | Basket | `0x3A6BDFded31a3988cD89Dd46C48333Aae2B188b0` | 12,915 B | `0x611886cc2a887cf93f794f3012edfbc885fbd0ef88621aec1fc3f46bbfbb4a38` |
  | OS Storefront | `0x495f947276749Ce646f68AC8c248420045cb7b5e` | 17,141 B | `0xc12268b564690e00720ff1749ccdc2f4f285541dde54445fc5d5ca1f36f24918` |
- **Source check:** VaultFactory verified Etherscan V2 standard-JSON (solc `0.8.10`) contains `contract Vault` with exact `redeem()`; FERC1155 verified (solc `0.8.7`) has `burn(account,id,value)` requiring `account==_msgSender() || isApprovedForAll(account,_msgSender())` then `_burn(account,id,value)` and `_totalSupply[id]-=value`; Basket verified (solc `0.8.7`) has `withdrawERC1155` guarded only by `_isApprovedOrOwner(msg.sender,0)`. Details in `evidence/verified_source_excerpts.md`.
- **Exact deployed bug path:**
  1. `FERC1155.setApprovalForAll(Vault,true)` from attacker (no victim/role).
  2. `Vault.redeem()`: `require(auctionState == State.inactive)` passes (state 0). `FERC1155.burn(msg.sender=attacker, 28, totalSupply(28)=0)` passes because Vault is approved; OZ `_burn(attacker,28,0)` succeeds (`0>=0`), `Vault.onTransfer(...,0)` subtracts 0, `_totalSupply[28]-=0`. `IERC721(Basket).transferFrom(Vault, attacker, 0)` moves Basket token 0; sets `auctionState=3 (redeemed)`, `winning=attacker`.
  3. Attacker calls `Basket.withdrawERC1155(OS, id, 1)` for all five Episode IDs.
- **Live raw state (`evidence/live_state_eth.json`):** `auctionState=0`; `token=0x3a6b...`; `id=0`; `fractions=0xb246...`; `fractionsID=28`; `winning=0x0`; `reservePrice=(0,0)`; Vault ETH balance `0`; `FERC1155.totalSupply(28)=0`; `totalSupply(31)=10000`; `Basket.ownerOf(0)=Vault`; `isBasket=true`; each of five items `balanceOf(Basket,id)=1`; Factory `vaultCount=1256`, `vaults(12)=Vault`, `owner=0xB090...`, `fnft=FERC1155`, `feeReceiver=0`.
- **Upgrade/pause/guard?** Vault standalone with immutable settings/fractions/fractionsID/underlying/underlyingID/curator; no proxy/pause/admin path affecting inactive `redeem()`; Vault ETH balance 0.
- **Fork proof (`evidence/fork_test.log`, `fork_test.t.sol`):** at block `26682390` 5/5 tests PASS: positive atomic redeem + all five items, gas measure, and three negative controls (no-approval revert, normal-supply vault non-holder revert, second-redeem revert `"redeem:no redeeming"`).

### Difference table (dossier vs live)
| Item | Dossier claim | Live at block 26682390 | Difference / note |
|---|---|---|---|
| Vault state | `inactive`, `totalSupply(28)=0`, owns Basket | identical | still vulnerable |
| Five items | 5 × balance 1 held by Basket | identical | unchanged |
| Code | Vault/FERC/Basket bytecode | identical hashes at both pins | no upgrade |
| Factory vaultCount | 1,256 | 1,256 | unchanged |
| Dossier net USD | `~$250` using 0.0365 ETH/fraction historical mark | **`$0` realizable now** (all venues no bid/listing/sale); extraction gas `$0.134` | decisive difference: nominal mark is not a bid; NO-GO |
| Exit liquidity | "sale liquidity marketplace-dependent/dormant, resale caveat" | OpenSea 0 listed/0 owners/0 volume, all bestListing/bestOffer/lastSale null; Basket same; Rarible no markers; Blur 404; LooksRare/X2Y2 403 | verified zero order-book exit; no path to `>= $5` |
| Secondary old vault 0x0551 | 5000 ETH reserve, 2-day gate | live state inactive, supply 10000 | capital-gated, not relied on |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → target chain:** **none required.** Ethereum mainnet is the treasury chain; gas is native ETH already held (~`0.0000902 ETH` = `$0.134` at pin; max-fee bound `$0.242`). No bridge fee/minimum/time/gas-token swap.
- **Target chain → ETH / exit:** **no live exit exists.** Assets are Ethereum-native (Basket ERC721 + five ERC1155), but current liquidation paths are empty:
  - OpenSea `the-healing-project`: all five items `bestListing=null`, `bestOffer=null`, `lastSale=null`; Basket token 0 same nulls; collection `listedItemCount=0`, `ownerCount=0`, `volume=0`, `floorPrice=null`, `topOffer=null`.
  - Rarible token pages for Basket and Item #31 show no buy/offer/bid/price markers; Rarible public API returns 403 requiring key.
  - Blur collection URL HTTP 404 (no collection page); LooksRare/X2Y2 HTTP 403 Cloudflare challenge (no bid retrievable); Reservoir API DNS unreachable.
  - Fallback "hold the NFTs" is a storage option, not a cash exit; no DEX/AMM container exists for these NFTs.
- **Net repatriated value:** **`$0` realizable now.** Even if a future buyer appeared, no bridge is needed (ETH proceeds stay on Ethereum); current value after all costs = `$0` cash, with extraction costing `-$0.134` gas if attempted. This confirms NO-GO.

## 3. Private mempool / front-running

- **EVM (Ethereum):** Flashbots Protect (`REDACTED`) or MEV Blocker (`https://rpc.mevblocker.io`); exact command in `broadcast/README.md` and `broadcast/run.sh --broadcast` (private RPC set as `RPC_URL`).
- **Why private:** a public pending `setApprovalForAll`+`redeem` can be copied/front-run; helper executes atomically in one deployment tx; private RPC prevents deployment-bytecode copy pre-inclusion.
- **Copycat/MEV analysis:** publicly visible state could be replicated by any watcher; first private atomic tx wins. Given `$0` realizable exit, copycat risk is economic noise; do not broadcast given NO-GO.
- **Non-EVM:** not applicable.

## 4. Flashloan feasibility

- **Verdict: unnecessary; `flashloan_feasible=false`, fee `$0`.** No principal/token acquisition required, only `$0.134` gas.
- **Hypotheses:** (1) atomic flashloan of required asset: required principal = 0, flashloans can't pay gas and 0.05% fee > benefit; (2) acquisition-only: no premium/fraction to acquire; (3) LP/receipt/PT: no position; (4) collateralized loop: no collateral/yield; (5) non-atomic substitute: EOA 2+5 sequence possible but front-runnable and still has no exit. All add cost/risk with zero realizable revenue.

## 5. Minimum capital and loopability

- **All-in minimum:** gas `$0.1341` (986,776 gas × `91,405,563 wei`; max-fee `$0.2423`) + principal `$0` + bridge `$0` + slippage `$0` + token acquisition `$0` + lock `$0` = **`$0.1341`**. Fits `$500`; shortfall `$0`.
- **Attempted monetization net now:** `-$0.1341` cash (spend gas, receive assets with `$0` current realizable exit).
- **Loopability:** **not loopable** (`loopable=false`), one-shot (`loops=1`); binding constraint `Vault.auctionState` `inactive -> redeemed` and sole zero-supply inactive vault; profit per execution realizable `$0`; stop condition state redeemed / no buyer.

## 6. Maximum profit and siblings

- **Optimized size:** no size parameter; whole-vault extraction. **Realizable exit liquidity capped at `$0`** because there are zero bids/listings/sales across reachable venues.
- **Realizable now:** **expected profit now = `$0`; max realizable profit = `$0`.** Current cash exit is zero; only extraction gas outlay `$0.134` is certain.
- **Non-realizable historical/theoretical context (explicitly not expected/max):**
  - Historical primary launch quote `0.0365 ETH` per fraction; multiplying by 5 as a nominal "one fraction price per entire 1/1 NFT" = `5 × 0.0365 ETH = 0.1825 ETH` = `$271.35` at Chainlink ETH `$1,486.8244`. This is **not a bid**, not backed by any live order, and not realizable.
  - Launch-implied package math `10,000 fractions × 0.0365 ETH = 365 ETH` = `$542,690.91`. This is a theoretical primary-sale extrapolation, **not** a live valuation and **not** max profit.
- **Why no exit:** OpenSea order book empty for all five items and Basket; collection stats `listedItemCount=0`, `ownerCount=0`, `volume=0`, `floorPrice=null`, `topOffer=null`; Rarible pages no offer/listing markers; Blur 404; LooksRare/X2Y2 blocked (no evidence of bid); Reservoir unreachable. Historical project paused in 2023; relaunch pages do not create a bid for these old tokens.
- **Sibling/duplicate table (live scans at block 26682390):**
  | Target | Chain | Address | TVL/assets | Estimated extractable | Status | Evidence |
  |---|---|---|---|---|---|---|
  | Vault 12 / Basket 0x3A6B | Ethereum | `0xC20DeE...` | Basket + 5 ERC1155 (ETH 0) | `$0` realizable (no live exit); non-cash historical marks only | **Live bug, NO-GO economics** | `live_state_eth.json`, `market_liquidity_check.json`, `fork_test.log` |
  | Factory `0x04BB` other 1,255 vaults | Ethereum | `0x04BB...` | 1,256-vault live scan | `$0` zero-supply inactive | none | `sibling_scan_eth.json`: states `{0:1201,1:3,2:30,3:22}`, only vault 12 inactive supply 0 |
  | V2 factory `0x5728` 15 vaults | Ethereum | `0x5728...` | 15 vaults | `$0` | state 0 supplies 10000/100; state 3 supply0 redeemed | `sibling_scan_eth.json` |
  | V2 factory `0x718c` 1 vault | Ethereum | `0x333e58...` | Azuki #40, supply 50000 | `$0` (supply≠0) | inactive non-zero supply | `live_state_eth.json` |
  | V2 factory `0x8bd7` 0 vaults | Ethereum | `0x8bd7...` | 0 | `$0` | empty | `live_state_eth.json` |
  | V1.0/V1.1 factories | Ethereum | `0x85aa...` / `0x70d8...` | 2,509 + 4,616 | `$0` zero-supply inactive in prior scan | live counts unchanged | prior wave scan + live counts |
  | Old V2 vault 4 `0x0551...` | Ethereum | `0x0551...` | reserve 5000 ETH | capital-gated 5000 ETH / 2-day | not relied on | `sibling_scan_eth.json` |
- **Duplicate/overlap check:** only EX-39 references Fractional Art/vault; no other EX or prior report overlaps.

## 7. Timing, locks and maturity

- **Gate:** none for execution; `auctionState=inactive`, permissionless `redeem()` now. **Monetization gate exists but unfilled:** no buyer/bid/listing on any venue; value cannot be realized without a new bidder.
- **Best window:** not applicable for profit; do not execute for economic gain. State idle since block 14414018.
- **Locks >24 h:** none (`maturity_days=0`, `maturity_date=""`); holding assets awaiting a buyer is indefinite/unpriced.
- **Dated calendar:** `T0 2026-12-22 01:01` market recheck (all venues zero/no bid); `T0+1 min` dry-run optional verification; **no broadcast recommended (NO-GO)**; if a future credible bid ≥ $5 net appears, re-pin state/order evidence, then dry-run + private broadcast + list/accept buyer/exit on Ethereum.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Market exit: zero bids/listings/sales; cannot realize >= $5 | **H** (observed)** | **H** | **NO-GO; do not spend gas**; only reconsider with live credible bid/order pinned | Decisive blocker; current exit $0 |
| Smart contract: state changes before broadcast | M | L | Atomic constructor preflights; reverts | Only gas lost |
| Execution: gas/RPC/key | L | L | Dry-run, chain-id gate, private RPC, env-only key | Low |
| MEV/front-run/copycat | M | H | Atomic helper + Flashbots Protect/MEV Blocker | Low with private tx; moot at $0 exit |
| Bridge/cross-chain | L | L | None required; Ethereum treasury | None |
| Regulatory/legal | L | L | Permissionless NFT transfer; no KYC; user compliance | Low |
| Counterparty/admin: factory owner/curator | L | L | Vault immutable, no proxy/pause | Low |
| Non-realizable valuation marks mistaken for cash | M | M | Explicitly label 0.0365 ETH mark/365 ETH theoretical as non-bid, non-realizable; verdict uses $0 | Avoided in report/verdict |
| Worst-case loss | — | — | Gas `$0.134` if attempted with no exit; no principal/bridge/lock; economic downside = gas outlay for illiquid NFTs | `-$0.134` cash |

## 9. Execution package

- **Files (`broadcast/`):** `README.md`, `run.sh`, `foundry.toml`, `src/FractionalRedeemer.sol`, `script/Redeem.s.sol`, `unsigned_tx.json`. Complete guarded package is retained even though verdict is NO-GO.
- **Commands:** Dry-run only recommended: `RPC_URL=https://ethereum-rpc.publicnode.com ./run.sh --dry-run`; broadcast is guarded by `CONFIRM_BROADCAST=YES_BROADCAST_EX-39` + private RPC and should **not** be run for profit given NO-GO.
- **Preflight/expected output:** chain 1; vault state 0; supply 28 =0; Basket owner Vault; five items=1; dry-run reports 986,776 gas, simulation complete, no tx broadcast.
- **Simulation/fork evidence:** `evidence/fork_test.log`, `fork_test.t.sol` (5/5 PASS at block 26682390), `evidence/broadcast_dryrun.log`.
- **Private-mempool submission (if ever revisited):** `RPC_URL=REDACTED` or `https://rpc.mevblocker.io` per README.
- **Rollback/exit:** atomic constructor reverts cleanly if any step fails; on success deployer holds Basket + five items but has `$0` current market exit (NO-GO). No helper custody after construction.

## 10. Verdict and reasoning

- **NO-GO — `no_go`.**
- **Decisive blocker:** realizable cash exit is **`$0`** (no bids/listings/sales on OpenSea; Rarible no offer/listing markers; Blur 404; LooksRare/X2Y2 inaccessible; Reservoir unreachable). Campaign rule: NO-GO when profit `< $5` or no path to exit/repatriate. Extraction spends `$0.134` gas for assets with zero current exit; nominal `$271.35` historical mark and `$542,690.91` theoretical launch package are not live liquidity and not counted as expected/max.
- **Final numbers:** `expected_profit_now_usd = $0`, `max_profit_usd = $0` (realizable), `min_capital_usd = $0.1341`, `loopable=false`, `loops=1`, `maturity_days=0`.
- **What would flip to GO:** a credible live bidder/listing/sale (reproducible, pinned venue/order evidence) for the Basket or five items yielding **≥ $5 net after gas and exit fees**; then re-run state preflight, update evidence, and use the guarded atomic broadcast + private mempool route.
- **Residual caveats:** LooksRare/X2Y2/Reservoir could not be queried due WAF/DNS; absence of retrievable bid evidence there does not create a bid; OpenSea/Rarible/Blur are decisive no-bid evidence. Historical valuation remains non-realizable context only.

## 11. Evidence index

- `evidence/live_state_eth.json` — raw RPC/eth_call responses, block header, code hashes, state reads at pinned block 26682390, Chainlink ETH/USD.
- `evidence/code_hash_pin_comparison.json` — code hashes identical at dossier pin 26679203 and live pin 26682390.
- `evidence/sibling_scan_eth.json` — live 1,256-vault scan of factory 0x04BB + 0x5728/0x718c/0x8bd7 + V1 counts; only target zero-supply inactive.
- `evidence/market_liquidity_check.json` — **revised 2026-12-22T01:01:16Z**: OpenSea items/Basket/collection fields all null/zero; Rarible HTML/API, Blur 404, LooksRare/X2Y2 403, Reservoir DNS checks; conclusion zero exit = `$0`.
- `evidence/fork_test.log` + `evidence/fork_test.t.sol` — Foundry fork at block 26682390: 5/5 PASS incl. positive extraction and 3 negative controls.
- `evidence/broadcast_dryrun.log` — forge script dry-run at block 26682390 (986,776 gas, no broadcast).
- `evidence/calculations.json` / `calculations.md` — revised arithmetic: expected `$0`, max realizable `$0`, gas `$0.1341`; historical marks separated as non-realizable.
- `evidence/verified_source_excerpts.md` — verified Vault/FERC1155/Basket source + live code hashes/source SHA-256.
- `evidence/unverified_blockers.md` — venue-query limits (Rarible API key 403, Blur 404, LooksRare/X2Y2 403, Reservoir DNS), historical mark attribution, V1 prior scan reliance; **decisive verified blocker is zero live exit**.
