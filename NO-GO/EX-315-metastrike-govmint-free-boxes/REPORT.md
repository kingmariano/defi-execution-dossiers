# EX-315 — Metastrike — BSC

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:38:03Z / BSC block **142,305,078** (`0x2f4d90683517b23a46187a3d503ea4230e3086438cf301a5a2b5d2ac04e57580`)
**Dossier:** `extractables/executable_now/EX-315-metastrike-govmint-free-boxes.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The missing access control in `MetastrikeBoxV3Operator.govMint` / `govMintBatch` is **real and live** in unchanged verified BSC bytecode (`0xc81C42411c65eD25FE70dc2661D7b0374E51b1a7`, codehash `0x84c2efe7…a0c9df`, 16,243 bytes): any address can call `govMintBatch` and mint the entire remaining paid BoxV3 ERC-1155 inventory — `[9897, 9967, 9966]` = **29,830 boxes** — for **0 USDT**. Fresh fork tests at block 142,305,078 reproduce it (ctx: USDT balance unchanged, BoxV3 balance 29,830, 4/4 + 2/2 tests PASS).
- **But realizable value is $0.00.** The only on-chain marketplace (`MetaMarketplace`) has BoxV3 disabled (`nfts(BoxV3)=(false,false)`), offers are disabled/empty, PancakeSwap V2/V3 have zero BoxV3 pairs, BoxV3 has no public open/redeem path, legacy `MetaStrikeBox` `openBox` has `randomRegistry=0`, the game is dead, and `metastrike.io` is now a crypto-casino spam page. The dossier's $756,723.70 nominal list value (and even its 1% = $7,567 assumption) has no observable exit and is rejected per the campaign standard.
- **Expected net now = $0.00; max = $0.00** (executing costs 308,169 gas = 0.00001540845 BNB = **$0.0070** at 50,000,000 wei / 0.05 gwei). All-in minimum capital from ETH treasury ≈ **$0.0312** (BSC gas $0.007 + bridge/L1 overhead ~$0.024); $0.007 if BNB is already held. Well inside $500.
- Flashloan is **unnecessary**: required principal is 0 USDT (attacker USDT balance 17,475,777,989,545,457 wei before and after in the fork test), no token acquisition, no LP/receipt loop; only native BNB gas (~$0.007), which cannot be flash-borrowed. Attacker can float the minted boxes but cannot convert them to value.
- Secondary issues confirmed live: `BattlePassV2Operator.govRenew` lacks access control (can set unlimited expiry; soulbound entitlement, no direct USD value); `MetaMarketplace` offer bug is latent (offers length 0, `offerOperating=false`). **NO-GO.**

## 1. Dossier re-derivation against live state

**Chain:** BSC mainnet, chain id 56; public RPC `https://bsc-dataseed.bnbchain.org` for the pin snapshot + `https://bsc.publicnode.com` for additional pinned reads. Fresh pin **142,305,078**, timestamp `1798605483` = **2026-12-30T04:38:03Z**, hash `0x2f4d90683517b23a46187a3d503ea4230e3086438cf301a5a2b5d2ac04e57580`; raw header/calls in `evidence/raw_rpc_pin.json`, decoded in `evidence/live_state_pin.json`.

| Contract | Address | Live code size | Live keccak codehash |
|---|---|---:|---|
| MetastrikeBoxV3Operator (vulnerable) | `0xc81C42411c65eD25FE70dc2661D7b0374E51b1a7` | 16,243 | `0x84c2efe7c702284c2b837102c40e70742f8ead1c3624368a3c37488ed0a0c9df` |
| MetastrikeBoxV3 (ERC-1155) | `0xA80baC5965c4b2393a20Df13E99646159cBDaCAA` | 13,757 | `0x8bae7778a4d7db58444b63453118c5927a1bbfd4589add94e59caf2ae2ae38b0` |
| BattlePassV2Operator | `0xD087C6Ca708f07c14a0ACD1bbD9e1AbeeF38e93D` | 7,746 | `0x0403c495f6130bd0331101f73471d20b2017682ecbdb663e97c76323278ed603` |
| BattlePassV2 | `0x3E631958f870660f2AAAA9760D4281217bA2D214` | 12,475 | `0x6aa75d333a0ee35593a73ec2235d15eeb98f2f5ff43ef160d307ebc2a5f0f21a` |
| MetaMarketplace | `0x5AFeD82daEdc7Fb94FF3Bc3fC81D46dd2F65D5E9` | 10,268 | `0x4c82be7e33c154a7dae4080b71d7ddbddd8aeb1b4624e4aa1abb422395b8a975` |
| MTS token | `0x496cc0b4ee12aa2ac4c42e93067484e7ff50294b` | 6,318 | `0x52bb4ff98fa1b590665f77a17c986ef47c3280bd8e5efe8e806b3fe1a5288f05` |
| USDT | `0x55D398326f99059fF775485246999027B3197955` | 4,413 | `0x97a48aa4c129657440dafdacd4c836389734d28cc4a0ca7403e68da660a74a59` |
| Old MetaStrikeBox | `0x3a7d3a7c38e49a7b1fe893b1ca197e57292cd602` | 17,756 | `0xd2f7b890189bcdb14004826673f49ef89bb6e71b29287cf95aa67849b2c07c91` |

The operator codehash is unchanged from the dossier/fresh prior pin and matches the verified solc 0.8.20 source. Live state at block 142,305,078 (all raw calls saved):

- `maxAmount() = 10`; `paused() = false` (operator); BoxV3 `paused() = false`; `metastrikeBoxV3() = 0xA80b…dCAA`.
- `boxTypes(0)` Donate Box: supply 10,000, minted **103**, burned 90, price `5.99e18` USDT, token USDT, active true → remaining **9,897**.
- `boxTypes(1)` Genesis Box: supply 10,000, minted **33**, burned 27, price `19.99e18`, active true → remaining **9,967**.
- `boxTypes(2)` Beginner Box: supply 10,000, minted **34**, burned 34 (all burned? minted 34, burned 34; totalSupply id2 = 0), price `49.99e18`, active true → remaining **9,966**.
- `BoxV3.hasRole(MINTER_ROLE, operator)=true`; `hasRole(BURNER_ROLE, operator)=true`; `totalSupply(0/1/2) = [13, 6, 0]`; attacker `0xBEEF` box balances `[0,0,0]`; attacker USDT balance `17,475,777,989,545,457` wei (`0.0174758 USDT`, not 0 as dossier said); operator USDT balance `837,117,900,000,000,000,000` (837.1179).
- `BattlePassV2Operator.price = 29.99e18`, `expirationSeconds = 3,888,000` (45 days), USDT balance 90.57, `holders(0xCaAde…3Aec).expiration = 1,716,089,344` (unchanged), ownerOf(1)=0xCaAde….
- `MetaMarketplace`: `nfts(BoxV3)=(false,false)`, `nfts(oldBox)=(false,false)`, `listingOperating=true`, `offerOperating=false`, `marketFee=2500`, `getNoListings()=269`, storage slot 2 = 269, **storage slot 3 (offers length) = 0**, `marketTreasury(MTS)=9,885,325,000,000,000,000,000` = MTS balance of marketplace.
- Old `MetaStrikeBox`: `openBoxOperating=true`, `openBox2Operating=false`, `randomRegistry=0x0`, MTS balance 7,220 MTS.
- PancakeSwap V2 `getPair(BoxV3, WBNB)=0x0`; PancakeSwap V3 `getPool(BoxV3,WBNB,500)=0x0`, `(…,3000)=0x0`; MTS pools unchanged (MTS≠BoxV3, no BoxV3 redeem).
- Block gas price = `50,000,000` wei (0.05 gwei); chain id 56.

**Bug path in verified deployed source (`/tmp` recon source `MetastrikeBoxV3Operator_main.sol`):** `govMint(address,uint256,uint256)` (lines 325–346) and `govMintBatch(address,uint256[],uint256[])` (lines 348–370) are `public nonReentrant` with **no role modifier**; `govMintBatch` also omits `maxAmount` and `_amount > 0` checks. They call `metastrikeBoxV3.mint(user, ids[i], amounts[i], "")`, which succeeds because the operator holds `MINTER_ROLE`. They pull zero USDT. All other admin functions (`govAddBoxType`, `govSetMaxAmount`, `govWithdraw`, etc.) carry `onlyRole(DEFAULT_ADMIN_ROLE)`.

**Fresh-pin fork proof (`evidence/fork_test_log.txt`):**
- `MetastrikeExploit.t.sol` at pin 142,305,078 — 4/4 PASS: fuzzed `govMint` free for arbitrary caller (1,000 runs); `govWithdraw` reverts as access-control control; two-tx drain mints 29,830 boxes with `nominal USDT value 75672370` cents; `govRenew` sets holder expiration 1,716,089,344 → 0.
- `FreshExtra.t.sol` at pin — 2/2 PASS: single-call `govMintBatch(0xBEEF,[0,1,2],[9897,9967,9966])` yields box balances 9897/9967/9966, attacker USDT `17,475,777,989,545,457` before and after, operator USDT unchanged `837,117,900,000,000,000,000`, `mkt_boxv3_allowed=0`, `mkt_offerOperating=0`, `govWithdraw` reverts; supply cap enforced control passes.
- Gas fresh: `eth_estimateGas` at pin `govMint=94,897`, `govMintBatch=213,272` (two-call sum **308,169**); single `govMintBatch` fork test gas including harness is 285,812; dry-run script reports 285,812 total. Cost at 0.05 gwei = **$0.0070**.

**Dossier difference table:**

| Dossier claim (block 141,957,000) | Live at block 142,305,078 | Difference |
|---|---|---|
| Operator codehash / source solc 0.8.20 | codehash `0x84c2efe7…a0c9df`, 16,243 bytes | unchanged |
| `boxTypes` minted `[103,33,34]`, burned `[90,27,34]`, supply 10,000 | `[103,33,34]`, `[90,27,34]`, 10,000 | identical |
| `maxAmount=10`, `paused=false`, operator has MINTER_ROLE | true, false, true | identical |
| Operator USDT 837.1179; attacker USDT 0 | 837.1179; attacker **17,475,777,989,545,457 wei (0.0174758 USDT)** | minor dossier error: attacker not zero; mint still costs 0 |
| Nominal list value 756,723.70 USDT; “even at 1% = ~$7,567 positive net” | $0 realizable: no MetaMarketplace allowlist, no DEX pair, no open/redeem, dead game; site now casino spam | **material dossier error**: 1% assumption has no observable buyer; realizable = $0 |
| Gas 518,605 for two calls | live `eth_estimateGas` 94,897 + 213,272 = 308,169 | fork harness gas differs from on-chain estimate |
| MetaMarketplace offers empty/offerOperating false | slot3=0, offerOperating=false, 269 listings | identical |
| `govRenew` missing role | confirmed; holder exp unchanged at pin; fork sets to 0 | identical |
| Old MetaStrikeBox `openBox2` modifier typo, randomRegistry=0 | openBoxOperating true, openBox2 false, randomRegistry 0 | identical |

## 2. Cross-chain funding and repatriation (ETH treasury)

**ETH → BSC (live LI.FI quote at 2026-12-30T04:47Z, raw `evidence/quotes_lifi_eth_bsc_0.001.json`):**
- 0.001 ETH ($1.5422) → **0.00335657 BNB** ($1.5277), 23 s, tool **Layerswap**; fees LIFI fixed $0.0039 + LayerSwap $0.007772 = $0.01167; L1 gas $0.0201; total overhead **$0.03177**. (LI.FI then rate-limited further quotes; exact small-size minimum UNVERIFIED, but overhead at $0.007 gas need is ~$0.03.)
- On-chain alternative: Ethereum USDT → Stargate V2 USDT pool `0x933597a323Eb81cAe705C5bC29985172fd5A3973` → BSC pool `0x138EB30f73BC423c6455C53df6D89CB01d9eBc63` (LayerZero; ~6 bps + LZ fee, ~1 min), then PancakeSwap USDT→WBNB/BNB for gas. Fallback: Binance CEX ETH→BEP20 BNB (KYC, minutes, flat withdrawal fee) or Bungee/deBridge/Relay.
- Gas token: BSC native gas is BNB; the exploit needs only **0.00001540845 BNB ($0.0070)** for gas (two-call estimate) or ~0.0000143 BNB for the single-batch script.

**BSC → ETH (`evidence/quotes_lifi_bsc_eth_usdt10.json`):** LI.FI quote 10 USDT → 9.921055 USDC ($9.9185), 24 s, tool lifiIntents, fixed fee $0.025 + BSC gas $0.0048. Fallback Stargate V2 BSC USDT pool → Ethereum USDT pool (~6 bps + gas) or Binance CEX BEP20→ERC20. Expected exploit proceeds = $0, so there is nothing to repatriate; any funding roundtrip loses the ~$0.03+ overhead.

## 3. Private mempool / ordering

- BSC has a public mempool and this call is **trivially copy-cattable**: any searcher seeing a pending `govMintBatch` can replay it and take the remaining inventory first. Because realizable value is $0 this has no monetary consequence at pin, but any variant that later gains value is a priority race.
- Private routes (verified docs): **48Club Privacy RPC** `https://rpc.48.club` (recommended; submit via `cast send --rpc-url https://rpc.48.club ...`) or 48Club builder `https://puissant-builder.48.club/` with JSON-RPC `eth_sendPrivateTransaction` `["0x<signed_raw_tx>"]`; **Merkle free BSC private RPC** `https://bsc.merkle.io`; **bloXroute** `bsc_private_tx` at `https://api.blxrbdn.com` (Cloud API auth required; `mev_builders:["all"]` routes to bloxroute/48club/blockrazor/jetbldr/nodereal). Never send to the public mempool.
- Copycat/front-run analysis: a copycat cannot steal your existing funds (no approvals, no value transferred); it can only consume the free mint supply. Worst-case loss is gas (~$0.007); no sandwich exposure.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / amount | Live proof | Determination |
|---|---|---|---|
| 1. Atomic flashloan of required asset | Required principal = **0 USDT**, 0 token transfer; only gas BNB | `govMintBatch` does no `transferFrom`; FreshExtra fork: attacker USDT `17,475,777,989,545,457` before and after, operator USDT unchanged; USDT is not even touched | **unnecessary** (principal $0). Native BNB gas cannot be flash-borrowed. |
| 2. Acquisition-only flashloan | No token/position acquisition | No approval/prepayment; attacker can be any fresh EOA | **not applicable** |
| 3. LP / receipt / PT token flashloan | BoxV3 is ERC-1155; no receipt token | No LP/receipt/PT exists or is used by `govMintBatch`; even a borrowed LP cannot create a buyer | **not applicable** |
| 4. Flashloan + collateralized loop | No principal/collateral needed | Result is dead-game boxes with $0 observable exit; borrowing to mint more does not create value | **not applicable** |
| 5. Cross-chain / non-atomic substitute | Bridge BNB gas from ETH treasury | LI.FI 0.001 ETH → 0.00335657 BNB ($1.5277), $0.0318 overhead; min ~$0.03 all-in; Stargate/CEX fallback | **only practical funding route** |
| 6. Final | — | — | **unnecessary** (`flashloan_feasible=false`, provider `""`, fee $0). Lender probes at pin: Balancer V2 Vault canonical `0xBA12…F2C8` code 24,512 bytes, Aave candidate `0x6807…e0cB` 1,933 bytes, Venus Comptroller 1,508 bytes — all exist but are unused because required asset = 0. |

## 5. Minimum capital and loopability

- **Minimum capital:** all-in from an Ethereum treasury = **$0.0312** = BSC gas $0.00701 + LI.FI/Layerswap fixed $0.0039 + L1 gas $0.0201 + bridge fee ~$0.0002; if BNB is already held, $0.00701. Fits $500 with >$499.96 headroom.
- **Loopable:** no. The inventory is one-shot (29,830 boxes total; `minted` reaches supply 10,000 each, then calls revert `can not exceeds box type supply`). There is no repeatable reward, stream, epoch, or compounding mechanism; the box open/redeem path is absent for BoxV3 and broken for legacy boxes. `loops = 0`, maturity 0.
- **All-in economics:** gross exit $0.00; gas cost $0.00701; net if executed **-$0.00701**; expected net now **$0.00** (realizable value zero). Even if there were a buyer at 1% of nominal list price ($7,567), we cannot verify any buyer; under campaign standard "no observable exit → realizable value is $0", so we do not count it.

## 6. Maximum profit and siblings

- **Maximum extractable at current state:** **$0.00** (inventory nominal list $756,723.70 is not a cash flow; no DEX pair, no marketplace allowlist, no redemption, dead project). The max is capped by zero exit liquidity, not by inventory size.
- Sibling table (`evidence/siblings_overlap.json`):

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| MetastrikeBoxV3Operator/BoxV3 (primary) | BSC | `0xc81C…b1a7` / `0xA80b…dCAA` | 29,830 free-mintable boxes; nominal $756,723.70 list; realizable exit $0; operator USDT 837.12 admin-only | $0.00 | Bug live/fork-proven; NO-GO zero exit | `evidence/raw_rpc_pin.json`, `evidence/exit_liquidity.json` |
| BattlePassV2Operator.govRenew | BSC | `0xD087…e93D` | 90.57 USDT admin; soulbound pass price 29.99 USDT | $0.00 | Missing role live; no cash extraction; soulbound ERC-721 no resale | `evidence/fork_test_log.txt`, `evidence/live_state_pin.json` |
| MetaMarketplace latent offer bug | BSC | `0x5AFe…d5E9` | 9,885.325 MTS (~$0.07 at BUSD pool) + 57 Core NFTs | $0.00 | Not armed: offers length 0, `offerOperating=false` | `evidence/live_state_pin.json`, `evidence/exit_liquidity.json` |

- Other chains: `addresses/metastrike.json` lists 64 BSC-only deployments from two deployer EOAs; no other chain family.
- Duplicate/overlap check: all 416 `pocs/INDEX.csv` rows and prior `EX-01..EX-223` reports searched; only EX-315 targets Metastrike. **No overlap with EX-51, EX-150, EX-371, EX-400, EX-401**; no duplicate GO.

## 7. Timing, locks and maturity

- No time gate, oracle, epoch, keeper, or lock: bug is executable in a single transaction from any address at any block while `paused=false` and `minted<supply` (verified live at pin).
- No maturity >24h and no way/need to shorten; `maturity_days=0`. Only relevant timing is the one-shot race against copycats (private submission; atomic tx). Dated calendar: **T0 now** private submit `govMintBatch`; **T0+~3s** BSC block 3 s; **T0+~1 min** boxes held but unsellable ($0 exit). No exit/repatriation step exists.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract — hidden guard/data mismatch | L | M | Fresh pin state + 4/4 + 2/2 fork tests against deployed bytecode; codehash unchanged; `govWithdraw` reverts control | L |
| Market — zero exit liquidity / dead game | H | H | Confirmed no BoxV3 pair on Pancake V2/V3, no MetaMarketplace allowlist, no BoxV3 redeem/open, site repurposed | H (decisive) |
| Execution — copycat takes inventory | M | L | Use 48Club/Merkle private RPC; no funds at risk; only gas lost | L |
| MEV/front-run — searcher replays pending `govMintBatch` | M | L | Private submission; tx atomic; inventory has $0 value so no profit to steal | L |
| Bridge — LI.FI/Layerswap fee/outage, min amount | M | L | Fallback Stargate V2 USDT or Binance CEX; overhead only ~$0.03; expected proceeds $0 | L |
| Regulatory/legal — gambling/game token, jurisdictions | L | L | No KYC/allowlist/signature on contract; KYC only if using CEX funding route; avoid CEX if jurisdiction restricted | L |
| Counterparty — admin can pause/upgrade or drain operator USDT | L | L | `govMint`/`govMintBatch` have no `whenNotPaused`; admin USDT untouched; attacker has no claim on admin balance | L |
| Token behavior — ERC-1155 boxes unlisted on marketplace/AMM; old boxes revert | H | H | Already quantified as $0 exit; no approvals needed; boxes are transferable ERC-1155 but no bid | H (decisive) |
| Gas/funding — BNB gas cost > expected profit | H | L | Cost $0.007 < $500; but profit $0 → net negative; do not execute | L |

**Worst-case loss:** gas 0.00001540845 BNB ($0.0070) plus bridge/L1 funding overhead ~$0.024 if starting from ETH treasury, total **~$0.031**; no principal, no approvals, no external collateral. If a user executes the full mint, they hold 29,830 unsellable boxes and lost $0.007.

## 9. Execution package

`broadcast/` package files (dry-run default):
- `script/Exploit.s.sol` — preflight (`code exists`, `!paused` operator, `maxAmount==10`, supply 10,000, active, USDT, non-zero price, `remaining>0`), reads `PRIVATE_KEY`/`CONFIRM_BROADCAST` from env, or simulates from `ATTACKER_ADDRESS` (default `0xBEEF`); computes `amounts = supply - minted`; calls `govMintBatch(attacker,[0,1,2],amounts)`; asserts USDT unchanged and box balances equal amounts.
- `run.sh` — default dry-run `forge script script/Exploit.s.sol --rpc-url $RPC_URL -vv`, cleans `out/cache/broadcast` nested artifacts; `--broadcast` requires `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, `RPC_URL`.
- `submit.sh` + `unsigned_tx.json` — guarded raw tx template: chainId 56, to operator, value 0, data `0x34b5513c…` = `govMintBatch(0xBEEF,[0,1,2],[9897,9967,9966])`, gas 213,272, gasPrice 50,000,000 wei; default dry-run; `--broadcast` needs `CONFIRM_BROADCAST=YES`/`PRIVATE_KEY`.
- `README.md` — commands, env names, addresses, expected output, abort conditions, explorer link, private-mempool route, rollback.
- `foundry.toml`, vendored `lib/forge-std/` (not listed in verdict files).

Verified dry-run command (output at pin 142,305,078):
```bash
cd execution-campaign/reports/EX-315-metastrike-govmint-free-boxes/broadcast
RPC_URL=https://bsc-dataseed.bnbchain.org ./run.sh    # simulation only, no broadcast
RPC_URL=https://bsc-dataseed.bnbchain.org ./submit.sh # prints raw template only
```
Expected dry-run output: `chainId 56`, `attacker 0x000000000000000000000000000000000000bEEF`, `totalMintedFree 29830`, `operatorUSDTBefore 837117900000000000000`, `boxBalance` 9897/9967/9966, `USDT spent: 0`. Abort conditions in script: missing code, paused, maxAmount≠10, supply≠10000, inactive/non-USDT/zero-price box, exhausted supply, or USDT delta ≠ 0. Private submission: `cast send --rpc-url https://rpc.48.club --private-key "${PRIVATE_KEY}" ...` or `eth_sendPrivateTransaction` to `https://puissant-builder.48.club/`. Rollback/exit: no exit exists; if tx lands, boxes are held and unsellable; if front-run/reverted, lose only gas (~$0.007). Do not broadcast (NO-GO).

## 10. Verdict and reasoning

**NO-GO / `no_go`.** Missing access control is confirmed live at BSC block 142,305,078 and fork-proven: `govMintBatch` mints 29,830 paid BoxV3 ERC-1155 boxes for 0 USDT. But the boxes have **no observable exit**: MetaMarketplace BoxV3 allowlist false, offers disabled/empty, zero PancakeSwap V2/V3 BoxV3 pairs, no public BoxV3 open/redeem, legacy openBox reverts (`randomRegistry=0`), and the game website is repurposed. Realizable value = **$0.00**; expected net now **$0.00**; executing loses $0.007 gas.

**Single decisive blocker:** zero exit liquidity / unsellable asset (nominal list price $756,723.70 is not cash). **What would flip the verdict:** any observable buyer or redemption path for BoxV3 (e.g., MetaMarketplace enabling BoxV3 collection with real bid/liquidity, an AMM/wrapped market, restored game with paid box demand, or in-game open/redeem), or admin-enabling a sell path; then the zero-capital mint would be `executable_within_budget` with at least gas-level ROI. Secondary `govRenew` bug would matter only if a buyer valued battle passes (soulbound, no market observed).

**Residual caveats for the parent:** gas price 0.05 gwei at pin; single-batch script total gas 285,812 vs two-call estimate 308,169 (both ≈$0.006–0.007); LI.FI quote is live at 04:47Z but smaller-size bridge minimum was rate-limited (UNVERIFIED; not decisive since expected proceeds $0); BSC log scan chunks were partially rate-limited, so fresh state reads + fork tests are the authoritative unchanged-state proof.

## 11. Evidence index

- `evidence/raw_rpc_pin.json` — block 142,305,078 header, code/codehash for 8 contracts, raw `eth_call`/`eth_getStorageAt` results including boxTypes, roles, USDT balances, marketplace state, BattlePass, pools, gas price.
- `evidence/live_state_pin.json` — decoded live state.
- `evidence/fork_tests/MetastrikeExploit.t.sol`, `evidence/fork_tests/FreshExtra.t.sol` — fresh-pin fork harnesses.
- `evidence/fork_test_log.txt` — full forge output: 4/4 PASS + 2/2 PASS (29,830 boxes minted, 0 USDT spent, 1,000-run fuzz).
- `evidence/calculations.json` — inventory/nominal value, gas arithmetic, exit=$0, bridge quotes, min capital $0.0312.
- `evidence/exit_liquidity.json` — marketplace/DEX/pool/old-box/website exit checks, realizable value $0.
- `evidence/bridge_route.json`, `evidence/quotes_lifi_eth_bsc_0.001.json`, `evidence/quotes_lifi_bsc_eth_usdt10.json`, `evidence/prices.json` — fresh bridge/funding quotes and prices.
- `evidence/flashloan_probes.json` — lender probes and determination.
- `evidence/dossier_claims_check.json` — dossier-vs-live comparison and errors.
- `evidence/siblings_overlap.json` — sibling and duplicate/overlap checks.
- **UNVERIFIED:** exact minimum-size LI.FI bridge quote at <$0.001 ETH (rate-limited after 0.001 quote); full BSC log range scan (public RPC chunk rate-limit, 21/78 chunks returned 0 logs, remaining errored); off-chain secondary-market demand for BoxV3 (no observable on-chain market and dead website — treated as $0 per standard). None changes the NO-GO.
