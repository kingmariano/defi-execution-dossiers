# EX-119 — JamFrens v1 `sharesSupply` overwrite — Polygon PoS

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-24T21:52:22Z (Polygon block 99,629,073; fresh fork/test run 2026-12-24T21:56Z; prior pin 99,625,128 also verified)
**Dossier:** `extractables/executable_now/EX-119-jamfrens-reentrancy-supply-overwrite.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The unprivileged reentrancy in `JamfrensKeysV1` v1 (`0x3dbeA36CEd3cd155605b725faf7E3f66Dc5d6B2b`, creatorId 29009, supply 1) is **real, live, and re-proven on a fresh fork at block 99,629,073**: deployed bytecode is unchanged (keccak `0xd0aaa2...0031`, 9,298 bytes), v1 holds `7.48 POL`, and the exploit extracts **+5.425 POL pre-gas** exactly. At live POL price **$0.05652** (on-chain Uniswap V3 WPOL/USDC pools) and measured gas **~1,759,891 gas @ 280 gwei = 0.4928 POL ($0.02785)**, the all-in net is **+4.9322 POL = $0.27878** today. That is positive but **far below the $5 GO floor**; the v1 balance caps any extraction at 7.48 POL (≈$0.395 net after gas), there is no loop, and Across repatriation has `minDeposit` 0.000323 WETH (~$0.500) plus fees that exceed the entire profit. **NO-GO: real bug, dust economics.** Flashloan is unnecessary because total capital is ~$1.314 (22.75 POL inventory + gas), far under the $500 budget.

## 1. Dossier re-derivation against live state

- **Chain / pin:** Polygon PoS chain id 137, fresh pinned block **99,629,073** (`0xaee1e863f6ba198bca1d0e121e2e42d40195e30f869ea26fc91a26c896906d30`), timestamp `1798149142` = 2026-12-24T21:52:22Z, baseFee `250 gwei`, `eth_gasPrice` `280 gwei`, priority `30 gwei`. RPC reads at pin: `https://polygon.drpc.org` (read-only; prior pin 99,625,128 used publicnode/drpc). Raw: `evidence/fresh_pin_99629073.json`.
- **Deployed code:** v1 `0x3dbeA36CEd3cd155605b725faf7E3f66Dc5d6B2b` runtime 9,298 bytes, keccak `0xd0aaa2287ff7222552f3244aa054285e4cae6705a55e343851ab377181680031` (matches Etherscan verified source and dossier). LensKey `0x7bF16a338E846Db68d0617f1CcA3dFDC431C79aB` code present; LensHub ownerOf(29009) = `0xe908c2d5613d24d49e376f19715c795db8e04f81`.
- **Bug path (deployed source):** `buyShares(creatorId, amount)` reads `supply = sharesSupply[creatorId]`, checks payment, calls `jamfrensLensKey.mint(msg.sender, amount, creatorId)` (ERC721A `_safeMint` invokes `onERC721Received`), and only **after** that writes `sharesSupply[creatorId] = supply + amount`. There is no `nonReentrant` on `buyShares`/`sellShare`/`sellShares`. In the receiver callback the attacker sells 4 already-owned keys: `_sell` reads the still-old supply 6, decrements it to 2, burns the 4 keys and pays 98% (`13.23 POL`) + protocol fee; the outer `buyShares` then overwrites supply to the stale `afterSupply = 7`, restoring the higher-price band so the remaining 2 keys sell for `14.945 POL` net instead of the correct lower band. No owner/role/oracle/victim action is used.
- **Live state at pin:** v1 balance `7,480,000,000,000,000,000` wei (7.48 POL); `sharesSupply(29009)=1`; `sharesSupply(65632)=1`; buy fees 0/0; sell fees 1% protocol + 1% creator; `getBuyPrice(29009,5)=13.75 POL`; `getBuyPrice(29009,6)=22.75 POL`; `userClaimable(owner 29009)=0`; v1 balance and supply unchanged for >600k blocks / 125,128 blocks since dossier pin. Raw JSON: `evidence/live_state_pin.json`.
- **Fresh fork proof:** `broadcast/test/Ex119Fork.t.sol` runs at block 99,629,073 against deployed bytecode via `https://polygon.drpc.org`. Both tests PASS (`evidence/fork_test.log`): `attacker profit = 5,425,000,000,000,000,000` wei, v1 loss `5,712,500,000,000,000,000` wei (incl 0.2875 protocol fee), final supply 5, attacker key balance 0, creator fee liability 0.2875; measured deploy gas ≈872,382 and attack call gas ≈887,509. Negative/lineage controls: v2 balance 0 and sell fee 1e18 (100%, sells bricked), v3 balance 4,743.9425 POL, early1 balance 61.07 POL, creator 65632 supply 1.
- **Difference table:** dossier vs live is in `evidence/dossier_diff.md`. Key corrections: live POL price $0.05652 at fresh pin (vs dossier TVL-implied $0.059, −4.2%; prior pin $0.05595); gas price 280 gwei (vs 275); our guarded contract measures ~1.76M total gas (vs dossier ~1.3M estimate); v3 exact balance is `4743.9425`, not `4743.94`; net USD live is **$0.2788** (dossier ~$0.30); the fork test found a 0.1 POL prebalance at the deterministic test CREATE address (zeroed before measuring; real deployment would sweep any such dust). Core bug, addresses, codehash, balance and creator supply match.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Polygon:** Ethereum native ETH → WETH `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` → **Across V3** Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Polygon SpokePool `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096` → WETH on Polygon `0x7ceB23fD6bC0adD59E62ac25578270cFf1b9f619` → swap to native POL on Uniswap V3 WPOL/WETH pools `0x86f1d8390222a3691c28938ec7404a1661e618e0` (fee 500; 1,780,061 WPOL / 14.439 WETH at pin) / `0x167384319b41f7094e62f7506409eb38079abff8` (fee 3000; 1,198,031 WPOL / 16.825 WETH) or QuickSwap. **Fresh live Across quote** (`suggested-fees`, 0.01 WETH, chain 1→137, timestamp 1798149695): total fee `3,730,709,003,832` wei WETH = `0.000003731 WETH` ≈ $0.00577 at implied $1546.98/WETH, fill ~2 s, `minDeposit` `323,022,456,521,177` wei WETH ≈ $0.4997. Ethereum deposit gas at 0.1393 gwei ≈ $0.03–0.08. Fallback: official Polygon PoS RootChainManager `0xA0c68C638235ee32657e8f720a23ceC1bFc77C77` on Ethereum (verified code) with POL ERC20 `0x455e53CBB86018Ac2B8092FdCd39d8444aFFC3F6`, or CEX POL withdrawal (KYC/fees UNVERIFIED). Failure modes: relayer/LP outage, paused/upgraded SpokePool, chain-id mismatch, slippage on WETH→POL.
- **Polygon → ETH:** exploit profit is native POL. Swap POL→WETH on the same Uniswap V3 pools, then Across `0x9295ee...` → `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`. **Fresh live Across quote** (4.9 WETH, chain 137→1, timestamp 1798149695): total fee `0.000478771 WETH` ≈ **$0.7406**; fill ~10 s; `minDeposit` `323,022,456,521,177` wei WETH ≈ **$0.4997**. Our entire net profit (≈4.932 POL ≈ $0.2788 ≈ 0.0001802 WETH) is **below Across minDeposit** and relay/swap costs exceed the profit. Fallback CEX POL deposit/withdraw (fees/KYC UNVERIFIED) or official PoS bridge (7-day challenge period, unsuitable).
- **Gas token acquisition:** POL is native gas; obtain via bridged WETH→POL swap or CEX withdrawal. Exploit+deploy gas at live 280 gwei = 0.4928 POL ≈ $0.02785.
- **Net repatriated value:** on-chain net **$0.27878** before bridge; after minimum Across deposit/swap/fees, **≤ $0** realizable to ETH treasury for the standalone profit (needs batching/own funds and still far <$5). Detail: `evidence/bridge_and_mempool.md` and `evidence/calculations.json`.

## 3. Private mempool / front-running

- **EVM route:** Polygon PoS has **no permissionless Flashbots-Protect-style private mempool** verified (Flashbots Protect / MEV Blocker are Ethereum-mainnet only; LiFi quote API rate-limited). Use a **bloXroute Protect/protected RPC** if your account has one (requires API key/terms; UNVERIFIED; key only from env) or a **trusted Bor validator/own-node RPC**. Never broadcast via a public RPC with more funds than you can lose. Command pattern: set `RPC_URL` to the private/validator endpoint and `CONFIRM_BROADCAST=YES_BROADCAST_EX119 ./submit.sh` after exporting `PRIVATE_KEY` locally.
- **Copycat analysis:** a searcher observing `buyShares(29009,5)` can buy creator 29009 first (supply ≠1) making our `require(supply==1)` revert; loss is gas only (~0.49 POL ≈ $0.028). Alternatively a copycat executing the same sequence first captures the ~$0.28 dust. Because the prize is dust and requires 22.75 POL capital, rational MEV is unlikely, but public-mempool risk is high in principle; atomic single-tx execution bounds loss. Bundle/ordering: deploy+attack in one private-orderflow bundle or deterministic single tx sequence; verify nonce/chainId 137.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** needs 22.75 POL same-tx inventory to pay `buyShares` buys; a contract can flashloan WMATIC/WPOL `0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270` and unwrap -> POL, but **it is unnecessary**: capital 22.75 POL ≈ **$1.2859**, total all-in minimum capital ≈ **$1.3137**, far below the $500 budget. Live provider liquidity/interface reads at fresh pin 99,629,073 (`evidence/fresh_pin_99629073.json`): **Aave V3 Polygon Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD`** WMATIC reserve aToken `0x6d80113e533a2C0fe82EaBD35f1875DcEA89Ea97` holds **28,308,031.97 WPOL** available underlying (aToken totalSupply 43,752,954.65 WPOL); `FLASHLOAN_PREMIUM_TOTAL()` = **5 bps**, so 22.75 WPOL costs 0.011375 POL ≈ $0.00064 and repay = 22.761375 WPOL. **Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8`** holds **869,093.62 WPOL** (flash fee 0). **Uniswap V3 WPOL/WETH pools** hold 1,780,061 WPOL (fee 500 = 0.011375 POL) and 1,198,031 WPOL (fee 3000 = 0.06825 POL). Any route also needs WPOL wrap/unwrap and extra callback/contract gas (~0.05–0.15 POL), reducing the already-dust net; none can change the <$5 verdict.
2. **Acquisition-only flashloan:** not needed/applicable — no external token/position must be acquired; value comes from v1's own 7.48 POL balance; capital is the 22.75 POL buy inventory.
3. **LP/receipt/PT token flashloan:** not applicable — no LP/receipt/PT token is used; keys are ERC721 tokens minted by the vulnerable contract itself during the exploit; no borrowing of LP tokens helps.
4. **Flashloan + collateralized loop:** not applicable — no collateral loop or external lender position exists; the exploit is a self-contained same-tx buy/sell roundtrip bounded by v1's 7.48 POL balance.
5. **Cross-chain / non-atomic variant:** not needed; exploit is atomic on Polygon in one `attack()` call (deployment can be separate or bundled). Funding gas/POL from ETH treasury is described in §2; non-atomic funding does not increase extractable value.
6. **Final determination:** **unnecessary** — capital is dust (22.75 POL inventory + 0.493 POL gas ≈ **$1.314** all-in, <$500). `flashloan_feasible=false`, `flashloan_provider="unnecessary — capital is dust ($1.31 all-in); Aave V3/Balancer/Uni V3 WMATIC flashloan feasible (28.3M WPOL liquidity, 5 bps) but fee/gas reduce dust profit"`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum:** 22.75 POL buys (`13.75 + 9`) + 0.4928 POL gas (measured deploy 872,382 + attack 887,509 at 280 gwei) = **23.2428 POL ≈ $1.3137** on Polygon; cross-chain funding overhead adds ~$0.01–0.50 (Across), still **≈$1.31–$1.81**, well within the $500 wallet budget (no shortfall). If the user already holds POL, gas+inventory = $1.31.
- **Loopability:** **not loopable**. The single exploit drains 5.7125 of v1's 7.48 POL (attacker nets 5.425); remaining balance 1.7675 POL. Creator 65632 also has supply 1 but any second sequence must still buy at the curve and v1's total balance is a hard 7.48 POL cap, with 2% sell fees leaking each round; total extraction cannot exceed the contract balance. No repeatable loop, no new deposits/escrow stream. Binding constraint: v1 contract balance (7.48 POL) and dust economics. `loopable=false`, `loops=0`.

## 6. Maximum profit and siblings

- **Optimized size / max:** payment amounts are fixed by the curve at supply 1 (`buyShares(5)+buyShares(1)=22.75 POL`); the maximum extractable is capped by v1's balance **7.48 POL**. At live $0.05652/POL the gross ceiling ≈$0.4228; after one deployment+attack gas (~0.493 POL) the net ceiling = 6.9872 POL ≈ **$0.3949**. The tested single-sequence exploit realizes 5.425 POL pre-gas / 4.9322 POL net = **$0.2788** now; `max_profit_usd = 0.39`. Rescuing the remaining ~1.77 POL via creator 65632 is constrained by minimum curve buys/fees and cannot exceed the contract balance; even the ceiling is <$5. Bridge min deposit ($0.500) exceeds even the ceiling.
- **Siblings table:** (also in verdict.json)

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| JamfrensKeysV1 v1 creator 29009/65632 (this bug) | Polygon | `0x3dbeA36CEd3cd155605b725faf7E3f66Dc5d6B2b` | 7.48 POL balance; supply 1 creators | +5.425 POL pre-gas ($0.279 net) | **LIVE, fork-proven at 99,629,073** | `evidence/fresh_pin_99629073.json`, `evidence/fork_test.log` |
| JamfrensKeysV1 v1 creator 65632 alternative | Polygon | same v1 | same 7.48 POL cap | shares cap, no additional value beyond 7.48 POL | LIVE supply 1 | `fork_test.log` |
| JamfrensKeysV1 v2 | Polygon | `0xda78c03A7e4C44e570FDB7c6046D3e6387d5fDDC` | 0 POL | 0 | sells bricked (protocolSellFeePercent=1e18) | `fork_test.log` |
| JamfrensKeysV1 v3 | Polygon | `0xF06B6dF2e5aabE6E53Cf496E7063bECbbFb50ABf` | 4,743.9425 POL | 0 via this bug | nonReentrant + write-before-mint (not exploitable); other insolvency paths not unprivileged | dossier + live balance |
| early JamFrens ledger / v0.5 | Polygon | `0x694164194D0100D63dfc3D5fe7eEd3eEfd003a44`, `0xB8239C09B0a6A7744Ed9A1F22109101831347C24` | 61.07 POL / 0.0025 POL | 0 found | no vulnerable callback path; backed | dossier lineage, live balance |
| Other chains / other JamFrens deployments | — | DefiLlama/address discovery | none | 0 | no other chain deployments found | dossier address map; pocs/INDEX search |
| Duplicate check vs other EX dossiers/reports | — | `pocs/INDEX.csv` EX-119 only; prior EX-01..83 reports contain no JamFrens | — | — | no overlap/duplicate | repo grep |

- **What caps total:** v1 contract balance 7.48 POL, fixed small curve supply, 2% sell fees, and dust USD value. No larger victim pool exists in this family.

## 7. Timing, locks and maturity

- **Best window:** immediate; state has been stable >600k blocks (creator 29009 supply 1, v1 balance 7.48 POL). No epoch/oracle/keeper/victim gate; the exploit is permissionless and atomic. Risk is only that another trader buys creator 29009 first (checked in preflight; creator 65632 as backup) or CALC/JamFrens admin changes sell fee (owner check in preflight). No locks, no maturity (`maturity_days=0`, `maturity_date=""`).
- **Calendar:** T0 preflight + deploy+attack (same block/tx preferred; 6–10 s Polygon block) → immediately receive POL in attacker/caller wallet in same tx → swap POL→WETH and bridge (10 s Across) or CEX. No lock period except Along bridge fill; source-locked host chain none.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: v1 owner/admin changes sell fee / pauses / upgrades or lens changes callback | M | H | Preflight checks codehash, fees, supply, lens owner, balance; abort on change | L–M (owner EOA can act anytime; atomic tx minimizes window) |
| Smart contract: revert due curve state/supply changes, unexpected callback count, rounding | M | L | `require(supply==1)`, price asserts, atomic `attack()`, fork test at pinned block; revert loses gas only | L |
| Market: POL price moves / liquidity thin on WPOL/WETH pool | M | M | Live pool quotes; dust size negligible impact; convert quickly | L (already <$5) |
| Execution: gas price spike, nonce/RPC failure, key handling | M | L | Live gas guard (break-even far above), 23.25 POL balance check, env-only key, private/trusted RPC | L |
| MEV/front-running: copycat buys creator first or replicates in public mempool | H | M | Private/validator RPC or bloXroute (UNVERIFIED), atomic tx, preflight supply recheck; dust prize discourages searchers | M; worst loss gas ~$0.028 |
| Bridge: Across SpokePool outage/upgrade/relayer failure, minDeposit/fee exceeds profit, wrapped asset | H (economics) / L (contract) | H (to net) | Do not rely on bridge for GO; batching/CEX fallback; minDeposit documented | H — repatriation uneconomic |
| Regulatory/legal: CEX KYC/sanctions, tax reporting, Polygon/POL jurisdiction | M | M | On-chain route possible in principle; legal review before CEX; not needed for NO-GO | M |
| Counterparty: admin EOA/upgradeability, LensHub/ERC721A dependency, Polygon validator liveness | M | M | Codehash/config preflight; short execution; no custody beyond tx | L–M |
| Token behavior: ERC721 receiver callback changes, ERC721A mint semantics | L | H | Fork test at fresh pin catches; abort if `owned.length` unexpected | L |
| Worst-case loss | — | — | Atomic revert → ~0.493 POL gas ($0.028); if manually mis-executed with 23.25 POL sent, up to ~$1.31 principal; bridge fees add ~$0.01–0.50 | **≤ $1.31** on-chain, ≤ $1.81 incl bridge |

## 9. Execution package

- `broadcast/README.md` — explanation, addresses/explorer links, env names, exact commands, expected output, abort conditions, private-mempool route, cross-chain routes, rollback.
- `broadcast/run.sh` — guarded wrapper: default `--dry-run` read-only preflight (no key); chain-id 137 check, v1 balance/supply/price/fee checks, NO-GO economics print, broadcast requires `CONFIRM_BROADCAST=YES_BROADCAST_EX119` **and** `EX119_UNDERSTAND_NO_GO=YES`, sender balance ≥23.25 POL; `--fork-sim` runs forge test.
- `broadcast/submit.sh` — broadcast-only wrapper with the same gates.
- `broadcast/script/Ex119Jamfrens.s.sol` — `Ex119Attacker` (payable `attack()`, supply/price guards, atomic sells, sweep to caller) + Foundry `Script` (`PRIVATE_KEY` from env, `vm.startBroadcast` only when not preflight-only; `EX119_PREFLIGHT_ONLY=1` reads only).
- `broadcast/test/Ex119Fork.t.sol` — fresh fork test at block 99,629,073 (default, override via `PIN_BLOCK`) proving exploit + negative/lineage controls.
- `broadcast/unsigned_tx.json` — unsigned template for deployment (bytecode + constructor arg V1) and attack tx (`attack()` value 23 POL, chain id 137; no keys).
- `broadcast/foundry.toml`, `broadcast/remappings.txt`, vendored `broadcast/lib/forge-std/` (not listed in verdict files).

Exact commands are in `broadcast/README.md`; simulation evidence: `evidence/fork_test.log`. Preflight command: `RPC_URL=https://polygon-bor-rpc.publicnode.com ./run.sh --dry-run`. Fork sim: `POLYGON_RPC_URL=https://polygon.drpc.org ./run.sh --fork-sim`. Broadcast (not recommended; NO-GO): export `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES_BROADCAST_EX119`, `EX119_UNDERSTAND_NO_GO=YES`, then `./run.sh --broadcast` using a private/validator RPC if possible. Rollback/exit: `attack()` is atomic; any failure reverts and costs gas only; a successful deployment with no attack holds 0 balance and can be abandoned; if third-party supply change makes attack revert, only gas lost.

## 10. Verdict and reasoning

**NO-GO** (`no_go`). The vulnerability is live and reproducible from deployed bytecode at fresh pin 99,629,073, but the maximum extractable value is dust: **+5.425 POL pre-gas**, **+4.9322 POL = $0.27878 net after measured gas** at live POL $0.05652 and 280 gwei. The hard contract-balance ceiling (7.48 POL) yields at most ≈$0.395 net after gas, still <$5. The only decisive blocker is economic (real bug, not a false positive): profit below the $5 GO floor, no loop, dust capital, and Across `minDeposit` 0.000323 WETH (~$0.500) plus relay fee ~$0.74 (at 4.9 WETH) exceeds the profit, so repatriation to ETH treasury is ≤ $0 for the standalone proceeds. What would change the verdict: POL price rising enough that even the contract cap 7.48 POL × price > $5 net (requires POL > ~$0.72 for ceiling; for current 5.425 POL sequence requires POL > ~$1.01 after gas), or v1 holding substantially more funds / another chain deployment with larger balance, or a cheap repatriation route where min deposit < profit. Residual caveats: fork test uses deterministic CREATE address with a 0.1 POL prebalance zeroed in test; exact deployed attacker address on mainnet will differ (and could coincidentally have prebalance); Polygonscan verified source matches runtime hash.

## 11. Evidence index

- `evidence/fresh_pin_99629073.json` — fresh pinned block header/hash/time/basefee/gasprice, raw call responses, code hashes/sizes/balances for v1/lens/v2/v3/early contracts, live fee/supply/owner reads, live pool prices/liquidity, exact Aave V3/Balancer/Uniswap flash-liquidity reads, fresh Across quotes, and derived economics.
- `evidence/live_state_pin.json` — prior pinned state at block 99,625,128 (retained for comparison; same values).
- `evidence/fork_test.log` — fresh `forge test -vv --match-contract Ex119ForkTest` at block 99,629,073 (2 PASS; profit/v1 loss/supply/gas logs; negative/lineage controls).
- `evidence/calculations.json` — exact fresh gas and profit arithmetic, min capital, max cap, flashloan determination with lender balances, Across live quotes (ETH→Polygon and Polygon→ETH), price/pool data.
- `evidence/bridge_and_mempool.md` — cross-chain routes/contracts/fees/time/min/fallbacks, private mempool options (none public permissionless on Polygon PoS), copycat/worst-case.
- `evidence/dossier_diff.md` — every dossier-vs-live difference and verdict impact.
- `evidence/source_excerpts.md` — verified-source excerpts for `buyShares`/`_sell` ordering and fork test assertions.
- `broadcast/test/Ex119Fork.t.sol` — live fork test source; `broadcast/script/Ex119Jamfrens.s.sol` — attacker + script; `broadcast/unsigned_tx.json` — unsigned tx templates; `broadcast/README.md`, `run.sh`, `submit.sh`, `foundry.toml`, `remappings.txt`.

**UNVERIFIED blockers/caveats:** bloXroute Polygon protected RPC availability/terms; CEX POL withdrawal fee/support; Polygon SpokePool code verification at `0x9295ee...` was not returned by public RPC on one attempt (Across API reports it as destination SpokePool; verify before any real use); dRPC historical archive required for `--fork-sim` (publicnode archive returns 403 for historical state); exact mainnet attacker-deploy address and any pre-existing balance; no live bridge quote for potential fallback CEX routes. None affects the decisive NO-GO economics.
