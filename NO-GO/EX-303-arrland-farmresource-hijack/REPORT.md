# EX-303 — Arrland — Polygon

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T02:17:10Z / Polygon block 99927663 (hash `0x101678afce1871e3b51a26d0dfbae0af835ed5fb2c627fe43521027c47d25afe`)
**Dossier:** `extractables/executable_now/EX-303-arrland-farmresource-hijack.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is live and works on a fresh fork: `ResourceFarming.farmResource(..., isRestake=true)` at Polygon `0x2B448C5218c3aABf8517B5B3DE54b0E817231daF` checks an expired pirate is staked but never checks the previous `farmingInfo.owner == msg.sender`; overwriting `owner` makes `isPirateStakedByOwner` return true, and `IslandManagement.transferResourceToCapital` drains the island storage assigned to that pirate to the attacker's capital island. Fresh pin 99927663: 577 staked Inhabitants, 400 expired, 392 assigned to 105 islands, 102 islands with resources, 106,503.914814 total units; token 487's island 3475 holds 1,555.544268 units; fork test PASS (gas 7,953,593). **But the stolen resources are internal game accounting balances with no live conversion/market/exit**: no resource ERC20, no live TradeManager (`TRADE_MISSION`/`MARKETPLACE_STORAGE` registry keys = 0, 32 live authorized contracts, TradeManager not current), ARRC has 0 DEX pairs, RUM has only $5,912 liquidity / $15.33 24h volume, and no observable bid for loaded islands (OKX external floor 2,039.3 POL ask, 0 transactions in 24h). **Realizable value = $0; expected net now = $0**. Min capital ≈ $110.2 (island NFT floor + fee/gas/bridge), under $500, but there is no cash exit. NO-GO: unmonetizable asset, no live exit, and even paper replacement value is <$5 per 6,000-unit island.

## 1. Dossier re-derivation against live state

- Chain Polygon (137). Registry `0xdAf8728C9eD7CBCCf8E24226B0794943E394f778` (8,390 B); `IResourceFarming` → `0x2B448C5218c3aABf8517B5B3DE54b0E817231daF` (18,416 B), `IIslandManagement` → `0xa28F15cf6F9E616A8870563325A47765B92a0290` (6,663 B), `IStorageManagement` → `0x9E01862A7Ec1865e047834356B19d8E81111C45D`, `IResourceManagement` → `0x526edd73d8F331f7469B36e8485FcE643b09bACB`, `IPirateEquipmentRegistry` → `0xaf7b1ee03c21d957c04cfd511b9ff508ba32642d`. `isAuthorized(ISLM)`=1 and `isAuthorized(RF)`=1 at the fresh pin; `Inhabitants` ERC-721 `0xa1B3Afc3e025C617BAc5BF89ed259FDb789d506C` (12,606 B), `IslandNft` `0xd861AE58F9F098Ed0D6Fe6347288Ff26bda6aAD1` (12,159 B), FeeManagement `0x83823206c23B3570027050D5dA8B18bd1f5c814c` with `maticFeePerDay=0.05 POL` and `calculateMaticFee(1)=0.05 POL`.
- Source re-checked at fresh pin: Etherscan chain 137 returns verified `ResourceFarming` solc 0.8.25 (154,440 B source) matching the dossier's branch. Live decoded `farmingInfo(Inhabitants,487)` = owner `0x0124b3ef...6AE2`, token 487, endTime 1787486476 (< pin timestamp), so expired; `ownerOf(487)` = ResourceFarming; `getAssignedStorage(Inhabitants,487)` = `(IslandNft, 3475)`; `getTotalResourcesInStorage(IslandNft,3475)` = 1,555,544,267,999,999,999,459 wei = 1,555.544267999999999459 units. The exact victim state from the dossier is unchanged.
- Fresh fork at pin 99927663 (`evidence/fork_arrland_fresh.log`): test hijacks token 487 with `farmResource(Inhabitants,487,"cotton",1,false,"",true)` (msg.value 0.05 POL), new owner attacker, new endTime now+1 day; pre-hijack negative control `transferResourceToCapital(...,"cotton",0.1e18)` reverts; after hijack 10 resource transfers move all 1,555.544267999999999459 units from island 3475 to donor island 2; victim after = 0. Solidity `via_ir=true`, foundry.toml in harness. Gas 7,953,593.
- Live enumeration of all 577 staked ids at pin 99927663: 400 have `endTime < 1798597030`; all 400 still escrowed to RF; 392 assigned to islands; 105 distinct island storage ids; 102 hold resources; total 106,503.91481378888 units (18 decimals). Top: island 1088 5,639.045925 units; 1097 5,548.433; 1098 5,224.055; 3275 4,360.514; 3311 4,262.235; 22 3,645.375; 3279 3,634.915; 3330 3,397.197; 1110 2,780.447; 1111 2,682.742. Island 2 capacity = 6,000 units (on-chain `getStorageCapacity`).
- **Difference table**

| Item | Dossier (block 99827581, ts 1798446904) | Fresh (block 99927663, ts 1798597030) | Difference |
|---|---|---|---|
| Reg target / code | RF `0x2B448...31daF`, verified source | same code size 18,416; registry still points to it; isAuthorized=1 | none |
| Expired staked Inhabitants | 405 | 400 (577 staked both) | 5 fewer expired (restaked/updated in ~2.3 days) |
| Distinct assigned islands / with resources | 112 / 101 | 105 / 102 | island assignment consolidation; resources remain on more islands |
| Total resources | 100,616.424121 units | 106,503.914814 units | +5,887.49 units accrued; still large but not cash |
| Authorized registry contracts | dossier says 86 authorized | fresh `getAuthorizedContracts()` returns 32; `isAuthorized` true for RF/ISLM/storages | dossier's "86" is stale/historical list, not current enumerable set |
| Victim 487 / island 3475 | 1,555.544267999999999459 units | identical 1,555,544,267,999,999,999,459 wei | none |
| Economic value | 2.5 RUM/unit "illustrative replacement value"; aggregate $17.78 gross at old units, net positive claimed for top islands | no resource market/conversion; 106,504.9 units paper at $18.54 gross, but realizable $0 | dossier used replacement-cost mark, not observable exit; corrected |
| Authorized exit | not mentioned | TradeManager not in live 32-contract registry; `TRADE_MISSION`, `MARKETPLACE_STORAGE`, `RESOURCE_MANAGEMENT` keys = 0; ARRC 0 DEX pairs; RUM pool $5,912 with $15.24h volume | no live cash exit |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Polygon gas token (POL)**: Relay live quote 0.01 ETH -> 284.30502443634755941 POL, fee 0.0000029128 ETH gas + 0.0000347115 ETH relayer = ~$0.058, ~1s. Fallback: Polygon PoS canonical bridge (7-day exit) / Stargate v2 / CEX (Binance/OKX POL withdraw). POL is native gas on Polygon.
- **Polygon → ETH**: Relay 1,000 POL -> 0.034883827688197065 ETH, relayer fee 0.061063 USDC + gas 0.266610 POL = ~$0.075, ~4.5s. For tiny 1 POL the fixed fee is ~45% (quote 0.00001921 ETH vs $0.054 input). Fallback: QuickSwap/Sushi WPOL/USDC.e pair `0xcd353f79d9fade311fc3119b841e1f456b54e858` (reserves 629,622.41 WPOL / 33,965.59 USDC.e) then Relay USDC->ETH or CEX.
- **Gas-token acquisition**: bridge 0.01 ETH via Relay for ~284 POL (plenty for fees/gas); for the island purchase, OKX marketplace accepts POL/ETH/stable on Polygon; exact checkout/fill not verified (UNVERIFIED). No profit asset to repatriate: resources cannot be bridged/sold; if an island with resources were sold, proceeds would be POL via marketplace then Relay to ETH, but no observable bid/sale exists.
- **All-in net**: $0 realizable; any bridge/exit costs deepen negative ROI.

## 3. Private mempool / front-running

- Polygon PoS has a public Bor mempool (no keyless Protect RPC verified; `polygon.rpc.blxrbdn.com` did not answer). Exact private route: **bloXroute `polygon_private_tx`** via `https://api.blxrbdn.com` (Authorization from env; paid per-tx, docs updated 2026-07; params: raw `transaction` hex without 0x, optional `backrunme_reward_address`), or **Polygon Private Mempool** (paid/contact via Polygon team), or your own node with atomic batching. Mitigation if no private route: batch setCapitalIsland/farmResource/transfers atomically and submit quickly, minimize value at risk.
- Copycat/front-run analysis: a copycat observing `farmResource(Inhabitants, pirateId, ..., true)` before inclusion could call it first on the same expired pirate and overwrite `farmingInfo.owner` to themselves; the copycat's call sets `endTime = now + 86400`, so the original attacker cannot re-hijack the pirate until that 1-day period ends. Thus an unprivate tx could lose the pirate for 1 day to a copycat. With no cash exit the value stolen is $0, but the race exists; use private submission if ever positive.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (POL)**: Aave V3 Polygon Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD` verified (proxy 2,400 B), `FLASHLOAN_PREMIUM_TOTAL()` = 5 bps; Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` verified (24,512 B), flashloan fee 0%, 877,380.1967 WPOL (~$47.3k) at pin. POL for the 0.05 POL hijack fee + ~2.19 POL gas is trivially borrowable. However the exploit also requires an **IslandNft ERC-721** (capital island) and the output is internal resource balances with no same-tx buyer/conversion; the flashloan cannot be repaid from extraction, so atomic full exploit is impossible. A POL-only fee flashloan would not solve the island or exit and adds complexity/fee, so unnecessary.
2. **Acquisition-only flashloan**: flashborrow POL to buy an IslandNft from OKX/SeaPort requires seller signature/listing fill; cannot resell the loaded island same-tx (no bid/DEX), so repayment impossible. No verified ERC-721 island flashloan/lending pool (NFT lending markets not verified for IslandNft; UNVERIFIED/absent).
3. **LP/receipt/PT token flashloan**: resources are not LP/receipt/PT tokens; IslandNft is an ERC-721; no relevant flashloanable position token exists. Not applicable.
4. **Flashloan + collateralized loop**: no verified lending market accepts IslandNft at observable price; no loop; and loop wouldn't create an exit.
5. **Cross-chain / non-atomic variant**: required because island acquisition and resource conversion are multi-tx/off-chain; best funding is ETH->POL via Relay ($0.058 fee, 1s) then buy island on OKX/marketplace (external floor ~$110, UNVERIFIED fill) + pay 0.05 POL fee/gas from the same POL. Not atomic, not profitable.
6. **Final determination: impossible for the full exploit** (non-atomic ERC-721 capital + no same-tx resource→cash conversion/exit); POL fee leg lender verified but unnecessary. `flashloan_feasible=false`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- All-in minimum: 1 IslandNft (external OKX floor 2,039.3 POL ≈ **$110.01**; 4 listings, 0 transactions 24h; UNVERIFIED actual fill) + hijack fee 0.05 POL ($0.0027) + gas for 10-resource PoC 7,953,593 × 275 gwei = 2.187238 POL ($0.1180) + Relay ETH→POL fee ~$0.058 = **~$110.19**. Fits the $500 budget (no shortfall); if a larger footprint/multiple islands were needed, 17.75 islands of 6,000 capacity would cost ~$1,953 > $500 (capital-gated) and is unnecessary because no cash exit exists. Worst-case loss if executed = island cost + fees/gas ~$110.2 with an unsellable loaded island.
- Loopability: **false**. The 102 islands are one-shot targets; hijacking overwrites owner and drains existing storage once. Staked pirates regenerate resources only while farming and the victim's future production is not a repeatable cash stream; with no conversion/exit, loops generate $0 revenue. Binding constraint: no live market/conversion and no observable buyer; no decay/break-even curve because revenue = $0.

## 6. Maximum profit and siblings

- Live-liquidity-capped maximum = **$0**. Resource balances are not ERC20; no live on-chain contract converts them to ARRC/RUM/POL (TradeManager source exists in the verified flattened bundle but is not in the current 32-contract authorized registry; constructor keys `TRADE_MISSION`, `MARKETPLACE_STORAGE`, `SHIP_STORAGE`, `ARRC_TOKEN` all return 0; authorized registry has no `TradeManager`). ARRC `0xe5fba6ddd3767175ae7125c334c665a2e018f785` totalSupply 13,491.64 has **0 DEX pairs** across QuickSwap/Sushi/Uniswap V2 and Uniswap V3 WPOL/USDC/USDC.e/WETH. RUM largest pool (Uniswap Polygon RUM/WPOL `0xc25aF6207C68380734Ae15acA88ca2D7B33312F5`) has $5,911.97 liquidity and $15.33 24h volume; even the whole paper 266,260 RUM could move the pool by only ~$18.3 if a conversion existed. Islands OKX page: floor ask 2,039.3 POL (~$110), 4 listings, **no transactions in last 24h** — no observable bid for loaded islands. External OKX page is labeled external/UNVERIFIED.
- Paper valuation for reconciliation: 106,503.9148 units × 2.5 RUM/unit = 266,259.79 RUM × $0.00006962 = **$18.54 gross** (not cash); top island 1088 = 5,639.046 × 2.5 × $0.00006962 = **$0.9815 gross**; a single 6,000-unit capacity island maxes at **$1.0443 gross**, net after gas/fee ≤ ~$0.92, far below $5 and still unmonetizable.
- Sibling table:

| Target | Chain | Address | TVL/liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| ResourceFarming (target) | Polygon | `0x2B448C5218c3aABf8517B5B3DE54b0E817231daF` | 102 islands / 106,503.9 units internal; no cash | $0 realizable | live, fork PASS | `arrland_live_state.json`, `fork_arrland_fresh.log` |
| ResourceTransferManager path (alt) | Polygon | `0xAa899BaBA49c0F0865eCc6ABe8659F449ccd37D7` | requires Ship NFT + burns 0.1 ARRC; ARRC no DEX | $0 realizable | source reviewed, same spoofed-owner trust | dossier/source |
| TradeManager (sell resources for ARRC) | Polygon | source in `137_0x437...` bundle; not in live authorized list; registry keys 0 | no live orders, no ARRC liquidity | $0 | dead/not live | `raw_rpc_reads.json`, `market_exit_observations.json` |
| Other Arrland chains | — | no cross-chain sibling deployment found in dossier lineage (65 Polygon creations) | — | — | none | dossier lineage |
| Other value contracts (staking/vesting/game rewards) | Polygon | per dossier (StakingRumARRC etc.) | RUM/LP | no direct unprivileged theft found; not re-audited | out of scope | dossier review |

- Total cap: zero realizable exit; gas and island capital exceed paper value per island; all-island paper requires >$500 in islands. Overlap checks: `pocs/INDEX.csv` only has EX-303 for Arrland; no prior EX-01..EX-223 report/verdict mentions Arrland or these addresses (`grep` returned none). No duplicate GO.

## 7. Timing, locks and maturity

- No future gate: all 400 expired pirates are already expired at pin; `farmResource(isRestake=true)` can be called immediately permissionlessly. The victim/keeper does not need to act; there is no epoch/oracle gate. The only "timing" is racing copycats for the same expired pirate (private submission/atomic batching). No >24h lock to extract: hijack is immediate; the attacker's new `endTime` is now+1 day but the existing resources are drained immediately in the same batch. Maturity 0 days; no dated calendar needed. The 400 expired pirates (392 assigned, 102 with resources) are a finite one-shot set; new pirates expire over time but owner can restake/recover to prevent further hijack, so no reliable accruing stream. Not a repeatable >=$5 stream because realizable revenue is $0.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract (revert/pause/registry change) | L | M | Fresh fork PASS; check registry/isAuthorized/code sizes preflight; admin can rotate registry/RF to kill path | M |
| Market (no resource exit; ARRC/RUM illiquid; loaded island no bid) | H | H | Count realizable $0; do not value at replacement cost; check live DEX pairs/registry keys; no bid/sales | H |
| Execution (gas/RPC/nonce/key; partial batch) | M | L | Atomic/private batch; preflight resource balances; dry-run default; env-only key; gas ~2.19 POL | L |
| MEV/front-running (copycat re-hijacks expired pirate first, sets 1-day lock) | M | L | Private `polygon_private_tx`/own node; atomic batch; value is $0 anyway | L |
| Bridge (Relay fixed fee, wrapped asset, delay) | L | L | Live quote verified; fallback CEX/Polygon bridge; no profit to repatriate | L |
| Regulatory/legal (game ToS, marketplace, sanctions) | M | M | Off-chain game terms may prohibit exploitation; comply local law/ToS; no KYC on contract | M |
| Counterparty/admin (admin Safe can upgrade/replace RF/registry; game backend could freeze) | M | H | RF code not proxy? registry can be changed by admin; no pause in RF source but admin can replace registry target; monitor | H |
| Token behavior (internal balances not transferable as ERC20; storage capacity 6,000 cap; anti-cheat/off-chain) | H | H | Verified no resource ERC20; capacity capped; do not assume convertibility | H |
| Accounting false positive (replacement cost 2.5 RUM/unit counted as cash) | H | H | Corrected realizable $0; paper cap per island $1.04; dossier overstated | L |

- Worst-case loss: no on-chain execution unless island acquired (~$110 floor ask, unverified fill) + 0.05 POL fee + 2.187 POL gas + bridge fee = **~$110.2** plus any OKX marketplace fee/slippage; the island NFT remains (resale unverified/no 24h sales), so illiquidity loss can approach full $110.2. If the attacker already owns an island, worst-case loss is just gas/fee ~$0.12 plus 1-day opportunity cost; no funds are locked beyond the hijacked pirate's 1-day `endTime` (which prevents re-hijack but doesn't take attacker funds).

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/foundry.toml`, `broadcast/script/ArrlandFarmResourceHijackDemo.s.sol`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/tx_unsigned.json`; evidence under `evidence/`.
- Exact commands:
```bash
cd execution-campaign/reports/EX-303-arrland-farmresource-hijack/broadcast
export RPC_URL="https://polygon-bor-rpc.publicnode.com"
bash run.sh                    # dry-run preflight/simulation; no tx
# broadcast only after reading report (NO-GO demo):
export PRIVATE_KEY="<env only>"
export ISLAND_ID="<island token you own>"
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX303_NO_GO bash submit.sh
```
- Env names only: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `ISLAND_ID`, `PIRATE_ID` (default 487). No keys/secrets in files or URLs.
- Preflight/abort: chain 137; RF/ISLM/INH/ISL code sizes; registry addresses for IResourceFarming/IIslandManagement/IStorageManagement; pirate escrowed and expired; assigned storage `(IslandNft, id)` with >0 resources; fee == 0.05 POL; clean dry-run output in `evidence/broadcast_dryrun.log`; fork test in `evidence/fork_arrland_fresh.log`.
- Private-mempool submission: use paid bloXroute `polygon_private_tx` at `https://api.blxrbdn.com` with Authorization from env (or Polygon Private Mempool/own node); `run.sh` currently uses standard RPC for dry-run; for broadcast point `RPC_URL` at a private/own node or wrap raw tx through `polygon_private_tx`. Do not use public mempool for a live positive edge.
- Rollback/exit: calls are atomic; if hijack reverts, no change. If hijack lands and a later transfer fails, attacker remains recorded owner of that pirate until its new 1-day endTime and can retry transfers; no funds beyond fee/gas are escrowed, but there is no cash exit or on-chain recovery of the island purchase price. Do not broadcast for profit.

## 10. Verdict and reasoning

- **NO-GO, category no_go.** Decisive verified blockers: (1) no live conversion/market for resources and no resource ERC20; `TradeManager` not in the 32-contract live authorized registry and `TRADE_MISSION`/`MARKETPLACE_STORAGE` registry keys are zero; (2) ARRC has 0 DEX pairs and RUM has only $5,912 liquidity/$15.33 24h volume, so even if conversion existed the paper aggregate is only ~$18.5 across all islands with ~$12.3 gas and ~$1,953 island capital; (3) no observable bid/24h sales for loaded island NFT (OKX floor is an ask at 2,039.3 POL with 0 transactions) — realizable value $0; (4) one 6,000-unit island caps paper gross at $1.04, far below $5, and the exploit is non-atomic for flashloan repayment.
- What would change the verdict: a live on-chain resource→ARRC/POL market with observable bids/depth and a live `TradeManager`/marketplace, or a liquid secondary market for resource-loaded IslandNfts with executable bids; then value could be realized, but must exceed gas + island capital + exit slippage and reach ≥$5 net within budget. Also if the protocol adds a resource withdrawal/redeem mechanism.
- Residual caveats for parent: the off-chain Arrland game/Telegram marketplace could theoretically let players trade resources off-chain for ARRC; that is not an on-chain observable/verifiable exit and is labeled UNVERIFIED. OKX floor/24h sales is external website data, not an on-chain receipt. Dossier's "86 authorized contracts" was stale (live 32); dossier's 405 expired/112 islands changed to 400/105; token 487 state unchanged. No keys were used; no tx signed or broadcast.

## 11. Evidence index

- `evidence/arrland_live_state.json` — fresh pin 99927663, registry keys, code sizes/hashes, all 577 farmingInfo decodes, 400 expired, 392 assigned, 105 islands, 102 with resources, total 106,503.914814 units, island owners/totals.
- `evidence/raw_rpc_reads.json` — raw JSON-RPC calls/responses (block, code RF/ISLM, registry addresses, farmingInfo 487, ownerOf 487, assignedStorage, island 3475 total, isAuthorized, fee, registry TRADE_MISSION/MARKETPLACE_STORAGE=0, ARRC supply, capacity 6000).
- `evidence/live_econ_and_lenders.json` — POL/BNB prices, RUM pools, Aave V3 Polygon 5 bps, Balancer 0% / 877,380.20 WPOL, island 2 capacity 6,000.
- `evidence/bridge_quotes.json` — Relay live quotes ETH→Polygon and Polygon→ETH.
- `evidence/market_exit_observations.json` — external OKX floor/0 tx, RUM DexScreener pool liquidity/volume, ARRC 0 pairs, NFTScan/AirNFTs observations.
- `evidence/fork_arrland_fresh.log` — Foundry fork test at block 99927663 PASS (gas 7,953,593), exact victim balances, negative control.
- `evidence/broadcast_dryrun.log` — `run.sh` dry-run preflight output (no tx).
- `evidence/calculations.json`, `evidence/calculations.md` — all arithmetic and caps.
- UNVERIFIED: OKX listing fill/actual island purchase and marketplace fees; off-chain Arrland player marketplace for resources/loaded islands; any future registry change/upgrade; no on-chain bids/sales observed for loaded island.
