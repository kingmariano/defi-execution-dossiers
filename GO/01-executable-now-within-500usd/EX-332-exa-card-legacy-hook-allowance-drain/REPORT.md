# EX-332 — Exa Card legacy ExaPlugin v0.0.2 hook() allowance drain — Optimism

**Verdict:** GO · **Category:** executable_within_budget
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:00:59Z (Optimism pin 161502241, hash `0x0b65874b...97891e7`)
**Dossier:** `extractables/executable_now/EX-332-exa-card-legacy-hook-allowance-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Three legacy Optimism `ExaPlugin` v0.0.2 contracts expose `hook(address sender, uint256 amount0Out, uint256 amount1Out, bytes data)` that checks the **caller-supplied `sender` argument** (`if (sender != address(this)) revert`) instead of `msg.sender`. Any external caller can pass the plugin's own address as `sender`, pick any borrower with a live fixed exaUSDC borrow position and any nonzero residual ERC-4626 collateral allowance to the plugin, repay 1 micro-USDC of debt at a valid maturity, and call `collateralMarket.withdraw(collateralAssets, msg.sender, borrower)` to receive the victim's residual collateral (WETH/OP/wstETH) directly.

At fresh pin **161502241** the bug is live and fully fork-executed. A full Approval scan from 123M to pin (2,042 events, 452 owners) finds **116 nonzero residual allowances across 99 owners**; **33 owners / 42 owner-market-plugin rows** also have live fixed exaUSDC borrow positions (the hook's `repayAtMaturity` requires a nonzero position). After applying live auditor liquidity caps, **40 rows drain successfully** for **0.032797146884328746 WETH + 0.238757363456356408 OP + 0.000229699476679868 wstETH**, valued after DEX exits at **$50.859891** (Uniswap V3 WETH->USDC quote at pin, implied ETH $1536.84). After ALL costs (Optimism 31.7M gas $0.050, L1 data $0.02, 60 micro-USDC dust $0.00006, USDC dust acquisition $0.02, OP->ETH bridge fee $0.358, ETH->OP funding L1 gas $0.185 + fee $0.001) the **expected net now is $50.23** with **minimum capital ~$0.49 from ETH treasury** (or ~$0.05 if already funded on Optimism). One-shot, no lock/loop. Dossier's single victim ($2.50) understated the live total by ~20x.

## 1. Dossier re-derivation against live state

### 1.1 Code / addresses / deployed bytecode

| Role | Address | Live at pin 161502241 |
|---|---|---|
| Legacy ExaPlugin v0.0.2 | `0x96889Bcf91f24efb6D68Ce27638dE4f374c7E73F` | 24,370 B, codehash `0xe9c92a9f1ef5f56829d2fecb4811414a0191a44cbc0f85ccfad0fa5820dc47a1`, `VERSION()=0.0.2`, hook selector `0x9a7bff79` present |
| Legacy ExaPlugin v0.0.2 | `0xBeE265C71eDDAEFA035b6966d8F744261E5dd182` | 21,943 B, codehash `0x4108f1a1fb3b8a978ecbcc79a3e6c24f912a0e6a4922865f03da714d55498078`, `VERSION()=0.0.2`, hook present |
| Legacy ExaPlugin v0.0.2 | `0x9aac010e4EE770168182A4a65E07aab36b1cA526` | 24,351 B, codehash `0xd61c89bb56640fc66fbc1711d18ec5d8fe8b338f3b6b1b6ca97e2659310155b2`, `VERSION()=0.0.2`, hook present |
| Legacy v0.0.1 | `0xED75D46c52184c1b42dD1BD6C6E1afEA2B91991D` | 12,962 B, `VERSION()=0.0.1`, no hook selector — excluded |
| Current v1 OP / Base plugins | `0x3d73d0fb...` / `0x0aa3529a...` | 24,567 B / 23,078 B, **no hook selector** — separate code, excluded |
| exaUSDC debt market | `0x6926B434CCe9b5b7966aE1BfEef6D0A7DCF3A8bb` | exaUSDC asset native USDC `0x0b2C639c...`, `penaltyRate=52083333333` |
| Collateral markets | exaWETH `0xc4d450...7EF`, exaOP `0xa430A4...CEdb`, exawstETH `0x22ab31...533F` | tested; exaWETH/OP/wstETH assets; exaUSDC.e/exaWBTC have no eligible residual approvals |
| Auditor | `0xaEb62e6F27BC103702E7BC879AE98bceA56f027E` | 6 listed markets; used for liquidity caps |

Etherscan V2 verified sources (Optimism) for the three v0.0.2 plugins show the exact vulnerable `hook`:
```solidity
function hook(address sender, uint256 amount0Out, uint256 amount1Out, bytes calldata data) external {
    if (sender != address(this)) revert Unauthorized();
    VelodromeCallbackData memory v = abi.decode(data, (VelodromeCallbackData));
    uint256 maxRepay = amount0Out == 0 ? amount1Out : amount0Out;
    uint256 actualRepay = EXA_USDC.repayAtMaturity(v.maturity, v.positionAssets, maxRepay, v.borrower);
    assert(actualRepay == maxRepay);
    v.collateralMarket.withdraw(v.collateralAssets, msg.sender, v.borrower);
}
```
(`evidence/verified_source_hook_excerpt.txt`; selector `hook(address,uint256,uint256,bytes)=0x9a7bff79`.) `repayAtMaturity` requires `positionAssets != 0` (else `ZeroRepay`), a valid `maturity % 4 weeks == 0` and `<= block.timestamp || < block.timestamp - block.timestamp%INTERVAL + 4 weeks*maxFuturePools`, and computes `debtCovered=min(positionAssets, position.principal+fee)`; for a future maturity with `positionAssets=1`, `actualRepay=1` (verified in fork); for a matured position it is `1 + floor((block.timestamp-maturity)*penaltyRate/1e18)` (2–3 micro-USDC). Using a maturity with zero borrower position reverts in `scaleProportionally` division-by-zero, so only owners with live fixed exaUSDC positions are drainable. Withdraw calls `Auditor.checkShortfall`, so each withdrawal is capped by the victim's excess collateral liquidity (dynamic computation in helper).

### 1.2 Fresh live state vs dossier

- Full Approval log scan from block 123,000,000 to pin 161,502,241 across all 6 auditor markets, filtered to the 3 vulnerable plugins and topic0 `Approval`: **2,042 events**, 452 unique owners, 546 unique owner-spender-market pairs; 1,992 events to plugin 0x9688, 29 to 0xBeE2, 21 to 0x9aac. 116 rows still have **nonzero current allowance** at pin across 99 owners, on exaWETH (84), exaOP (24), exawstETH (8) — `evidence/approval_scan_summary.json`, `nonzero_allowances_pin161502241.json`.
- Fixed borrow positions queried for all 99 owners across 70 valid maturity timestamps (grid 2022–2028 anchored at 1799884800, 4-week interval): **33 owners, 102 live fixed borrow positions**. 42 owner-market-plugin rows have both a nonzero allowance and a live position; helper withdraws 40 (2 duplicate rows skip due shared owner balance exhausted by first plugin) — `eligible_rows_with_liquidity_pin161502241.json`, `fixed_borrows_pin161502241.json`.
- Live asset prices at pin from Exactly feeds (8 decimals): WETH `$1538.52641032`, OP `$0.06070125`, wstETH `$1933.29976616`; Uniswap V3 Optimism WETH/USDC exit implied ETH `$1536.83646` (`evidence/economics_calculations.json`).
- Same PoC victim `0x7882Bf99EDbd11f2E10bcE90A98Aef322BC0aaA3` is still live: MKT_WETH allowance `1,533,561,452,565,486` shares, balance `4,974,582,752,616,036,417`, previewRedeem `1,626,666,504,091,342` wei WETH (~$2.50), fixed debt at maturity 1799884800 principal `712,906,535` + fee `10,474,318`. Dossier's `1,626,603,224,355,771` differs by +63,279,735,571 wei (0.0000039% interest accrual) due later pin.
- Fork proofs at pin 161502241: direct hook test `ExaCardAllVictimsTest` PASS (40 RowResult events + Totals: WETH `32,797,146,884,328,746`, OP `238,757,363,456,356,408`, wstETH `229,699,476,679,868`; `evidence/fork_test_all_eligible_pin161502241.log`); actual broadcast helper `ExaDrainerForkTest` PASS (`evidence/fork_test_drainer_contract_pin161502241.log`); dry-run Execute.s.sol `FinalBalances` exact WETH `32,797,146,884,328,746`, OP `238,757,363,456,356,408`, wstETH `229,699,476,679,868` (`evidence/dryrun_execute_script.log`).

### Difference table (dossier vs live)

| Item | Dossier | Live at fresh pin 161502241 | Difference |
|---|---|---|---|
| Pin | 161431921 | 161502241 (`0x0b65874b...`) | +70,320 blocks (~39h); state still live |
| PoC victim WETH | 1,626,603,224,355,771 wei (~$2.49 @$1533.16) | 1,626,666,504,091,342 wei (~$2.50 @$1538.526) | +63,279,735,571 wei interest; price +$5.37 |
| Nonzero residual allowances | 88 rows / 74 owners (partial scan stopped ~133.6M due RPC 429) | 116 rows / 99 owners (full scan 123M→161.502M) | +28 rows / +25 owners; dossier lower bound |
| Approval events | 1,214 to ~133.6M | 2,042 to pin | +828 events |
| Extractable total | single victim ~$2.49, "likely larger" unquantified | 40 rows / 33 owners → gross $50.86, net $50.23 | live total ~20x dossier single victim |
| Vulnerable plugins | 4 legacy factories; exploit proven on 0x9688 only | 3 legacy v0.0.2 plugins all have hook; v0.0.1 no hook; current v1 no hook | 3 exploitable, 1 excluded |
| Gas | "tiny relative to WETH" | 31,702,804 total for batch; 1,020,761 wei/gas → $0.050 | quantified |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Optimism gas:** live LI.FI quote at pin for `0.0002 ETH` Ethereum→Optimism (route `gasZipBridge`): output `0.000199429724631688 ETH`, fixed fee `0.0000005 ETH` ($0.0008), Ethereum L1 `gasCosts` `0.000120558587754915 ETH` ($0.1853) — total upfront ~`0.0003206 ETH` ≈ **$0.49**. Fallback: Across V3 SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Optimism SpokePool `0x6f26Bf09B1C792e3228e5467807a900A503c0281`, asset ETH (LI.FI `allowBridges=across` quote at 0.001 ETH gave output `0.000997200771784852 ETH`, relayer fee ~0.0001% + relayer gas fee, ~2 s); further fallbacks Optimism L1StandardBridge (7-day), Coinbase/Relay.
- **Optimism → ETH profit:** swap small OP and wstETH to WETH via Uniswap V3 QuoterV2 / pools: OP→WETH fee 500 output `9,402,509,508,065` wei; wstETH→WETH fee 100 output `287,336,858,624,773` wei (`evidence/dex_quotes_pin161502241.json`); keep WETH and unwrap to ETH. Exit bridge quote via LI.FI `allowBridges=across`, input `33,093,886,252,461,584` wei ETH → output **`0.032861219428728466 ETH`** on Ethereum (`evidence/bridge_quotes_lifi.json`), all-in fee ~`0.0002327 ETH` ($0.3576 incl LI.FI 0.25% fixed fee $0.1274; direct Across saves ~$0.13). Fallbacks: direct Across depositV3 (no LI.FI fee), Relay/Stargate, Coinbase ETH withdraw, native OP StandardBridge (7-day).
- **Net repatriated value:** gross exit after DEX swaps `0.033093886252461584 WETH`; Uniswap V3 WETH→USDC quote = `50,859,891` raw USDC = **$50.859891** at implied ETH $1536.84. Subtract exit bridge $0.3576, OP gas `31,702,804 × 1,020,761 wei = 0.00003266 ETH` ($0.0497), L1 data reserve $0.02, dust USDC $0.00006, dust acquisition swap $0.02, funding L1 gas $0.1853, funding fixed fee $0.0008, leftover funding bridge fee $0.001 = **net ~$50.23 to ETH treasury**.

## 3. Private mempool / front-running

- Optimism is an OP-stack L2 with a centralized sequencer and **no public p2p mempool**. Submit raw tx directly to the sequencer (`https://mainnet.optimism.io` / `https://optimism-rpc.publicnode.com`) or own/private RPC via `PRIVATE_RPC_URL` / `submit.sh --broadcast`. Flashbots Protect is Ethereum mainnet only; MEV Blocker/Titan/bloXroute bundle relays are not verified on Optimism at pin — use own node or private sequencer forwarding if available.
- Copycat: all allowances and positions are public state; anyone can call the same hook. On Optimism, without a public mempool, a copycat only sees your tx at/after sequencer inclusion unless you leak calldata. Mitigation: batch 8 rows per tx, 6 batches sent back-to-back; helper sweeps assets to `msg.sender` immediately. If front-run/sandwiched, affected rows are already drained and helper skips them; worst-case loss is gas + dust USDC ~$0.5. No victim signature/action can be front-run because path is permissionless.

## 4. Flashloan feasibility

Required working capital is dust: 60 micro-USDC **total** (51 to plugin 0x9688, 6 to 0xBeE2, 3 to 0x9aac; exact per-row actual repay sum: future maturity 1 unit, matured 2–3 units) = 0.00006 USDC (~$0.00006). Capital cannot scale extraction because size is capped by 116 existing allowances / 42 borrower positions.

| Hypothesis | Provider / interface / asset / amount / fee / repayment | Live evidence / math | Verdict |
|---|---|---|---|
| 1. Atomic flashloan of required asset | USDC 0.00006; Optimism Aave V3 Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD` (`flashLoanSimple`, premium 5 bps = 0.00000003 USDC) or Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` (0 fee) | Live lenders at pin: Aave aUSDC `0x38d693cE1dF5AaDF7bC62595A37D667aD57922e5` = `1,676,778.899156` USDC; Balancer Vault = `5,165.074012` USDC; premium `5` bps (`evidence/flashloan_lenders_pin161502241.json`). Loan fee on 0.00006 is $0.00000003, but flashloan tx gas >$0.10 vs no need; cannot fund native gas; cannot increase fixed allowance cap. | **Unnecessary** (dust capital; exact numbers) |
| 2. Acquisition-only flashloan | No token acquisition; only 0.00006 USDC seed; attacker holds/acquires dust via tiny DEX swap (0.0002 ETH -> ~0.31 USDC, leftover recoverable) | No repayment leg; flashloan adds fee/gas only | **Unnecessary** |
| 3. LP/receipt/PT token flashloan | Not applicable: exploit spends victims' existing ERC-4626 market allowances; no LP/receipt/PT token needed or acquired | No such token in path | **Not applicable** |
| 4. Flashloan + collateralized loop | No loop: withdrawing victim collateral is capped by allowance + auditor liquidity; attacker has no position to lever; repaying victim matured debt costs more than unlocked extra (rows 15/33/27/2 capped by liquidity; extra allowance ~0.00657 WETH on 0x6ab5 costs > maturity penalty $16 for $10.8 debt; other capped rows smaller/negative) | Math in `eligible_rows_with_liquidity_pin161502241.json` | **Unnecessary / non-profitable** |
| 5. Cross-chain / non-atomic variant | Exploit is atomic Optimism-only; non-atomic alternative = direct EOA calls per row (no benefit); cross-chain not needed | Fork proofs both direct EOA and helper | **Not applicable** |

**Final determination: unnecessary** (capital is dust: 60 micro-USDC + ~$0.05 Optimism gas; live lenders exist with ample USDC if one insisted, fee 5 bps Aave / 0 Balancer, but flashloan adds gas/fee and cannot increase the fixed residual-allowance cap). `flashloan_feasible=false`, `flashloan_fee_usd=0`, `loopable=false`, `loops=0`.

## 5. Minimum capital and loopability

- **All-in minimum from ETH treasury:** 0.0002 ETH funding + 0.0001205586 ETH L1 funding gas = 0.0003206 ETH ≈ **$0.49** (includes gas on OP ~0.0000327 ETH, dust USDC 0.00006, USDC acquisition swap ~$0.02 reserve, exit bridge fee proportional to profit). If already funded on Optimism: ~0.000033 ETH gas + 0.00006 USDC ≈ **$0.05**. Both fit **$500** with huge margin.
- **Loopability:** false / 0 loops. Each of the 40 rows is one-shot: `withdraw` burns the victim's residual allowance (and `repayAtMaturity` consumes 1 micro-USDC debt + plugin seed). After drain, allowances become 0 (verified in PoC: allowanceAfter=0); no recurring reward/emission/time stream, no repeat without new user approvals. Stop condition: all 40 rows drained or all allowances/caps zero. Multi-row batch gas 31.7M fits ≤2 Optimism blocks (40M gas limit).

## 6. Maximum profit and siblings

- **Optimized size:** extraction is capped by each victim's residual allowance/balance and Auditor liquidity, not by attacker size. Sum of per-row allowed assets after liquidity caps (dynamic on pin): WETH `32,797,146,884,328,746` wei, OP `238,757,363,456,356,408` wei, wstETH `229,699,476,679,868` wei. Gross exit USD `50.859891`; net **$50.23**. Any debt-repayment strategy on the 4 liquidity-capped rows is negative due matured penalties; accounting 2 duplicate-plugin rows as full would overcount by ~`0.00155 WETH` because same owner balance cannot be burned twice (helper skips them).
- Sibling table (evidence `live_state_pin_161502241.json`, `plugin_code_verification.json`, `approval_scan_summary.json`):

| Target | Chain | Address | Live TVL/liquidity | Estimated extractable | Status / evidence |
|---|---|---|---|---|---|
| Legacy ExaPlugin v0.0.2 | Optimism | `0x96889Bcf...7E73F` | 111 nonzero allowances; 37 eligible rows | part of $50.86 gross | live, codehash `0xe9c9...47a1`; fork-proven |
| Legacy ExaPlugin v0.0.2 | Optimism | `0xBeE265C7...5dd182` | 3 nonzero allowances; 3 eligible rows | part of total (OP/wstETH) | live, codehash `0x4108...8078`; helper test PASS |
| Legacy ExaPlugin v0.0.2 | Optimism | `0x9aac010e...1cA526` | 2 nonzero allowances; 2 eligible rows (one duplicate balance skip) | part of total | live, codehash `0xd61c...55b2`; helper test PASS |
| Legacy ExaPlugin v0.0.1 | Optimism | `0xED75D46c...91991D` | no hook function | $0 | excluded (no hook selector) |
| Other legacy factories' plugins? | Optimism | factories `0x8D49...`, `0x6E1b...`, `0x3427...`, `0xcbea...` | mapped to above 4 plugins only | — | no extra live plugins found |
| Current ExaPlugin v1.0.0/v1.1.0 | OP/Base | `0x3d73...` / `0x0aa3...` | no hook selector | $0 | separate code, not vulnerable |
| Non-debtor residual allowances | Optimism | 74 rows / 66 owners | allowance nonzero but `fixedBorrowPositions=0` → repayAtMaturity divides by zero/reverts | $0 | negative control in fork; not extractable |
| Total cap | Optimism | — | 40 drain rows | **$50.23 net** | fork `ExaDrainerForkTest` PASS |

- Duplicate/overlap: `pocs/INDEX.csv` line 333 only EX-332 for Exa Card/plugin addresses; prior EX-01..EX-223 reports contain no Exa Card match. No duplicate GO.

## 7. Timing, locks and maturity

- **Gate:** none beyond live residual approvals + live fixed exaUSDC borrow position. Permissionless, immediate, no victim action/oracle/epoch/keeper. Pin block 161502241 timestamp 2026-12-30 04:00:59 UTC.
- **Locks/maturity:** none for attacker (repayAtMaturity works pre-maturity at 1 micro-USDC or post-maturity with penalty 2–3 micro-USDC; both fork-tested). No funds locked; no maturity date.
- **Dated calendar:** T0 2026-12-30 04:01 UTC pin → preflight (minutes) → acquire 0.00006 USDC dust via ~0.0002 ETH swap (minutes) → deploy ExaDrainer + 3 seed transfers + 6 drainBatch txs (same block/near-immediate, ~31.7M gas) → swap OP/wstETH to WETH + unwrap (minutes) → Across/LI.FI bridge Optimism→Ethereum (~2 s) → ETH treasury same hour.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: plugin/admin pauses? Legacy plugins are immutable non-proxy; hook callable while code live; market `whenNotPaused` could pause | L | M | Preflight checks plugin codehashes, `VERSION=0.0.2`, market operation not paused; helper skips reverting rows; fork at pin PASS | Low |
| Market: residual allowances/positions drained by another actor before inclusion; share price drift changes exact assets | M | M | Helper computes cap/preview/auditor cap on-chain dynamically per row and skips zero; atomic batches; monitor sampled allowances; worst-case gas+dust loss ~$0.5 | Medium |
| Execution: Optimism gas spike, RPC error, nonce failure, block gas limit | L | L | Gas 31.7M < 40M limit; batches of 8; private/own RPC; dry-run pinned fork; estimated gas reserve covers 2x | Low |
| MEV/front-running/copycat: observer calls hook first | M | M | No public OP mempool; own/private RPC; back-to-back batches; per-row dynamic skip; loss bounded to gas+seed ~$0.5 | Medium |
| Bridge/funding: Across/LI.FI quote changes, bridge minimum, stuck bridge, ETH price move | L | M | Live quote at pin; fallbacks direct Across/Relay/L1 native bridge/CEX; 50x profit margin absorbs fee variance | Low |
| Regulatory/legal: extraction from third-party residual allowances; jurisdiction/ToS | L | M | Permissionless on-chain; review local law; private submission; no KYC/allowlist in contracts | Medium |
| Counterparty/admin: Exactly market pause/frozen or auditor upgrade changes liquidity | L | M | Read `paused/isFrozen` in preflight; fork at pin; helper low-level call skips failures; no admin role needed | Low |
| Token behavior: WETH/OP/wstETH standard ERC20; USD price/FX | L | M | Live DEX quotes; swap with minOut; exit immediately; 20x margin over $5 | Low |

- Worst-case loss: **~$0.5** (0.0002 ETH funding $0.31 + L1 gas $0.19 + OP gas $0.05 + dust) if front-run/bridge fails or all rows drained before inclusion; no principal at risk, no lock/collateral.

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/src/ExaDrainer.sol`, `broadcast/script/Execute.s.sol`, `broadcast/test/ExaDrainerFork.t.sol`, `broadcast/test/ExaCardAllVictims.t.sol`, `broadcast/unsigned_txs.json`.
- Commands:
  - Dry-run: `cd broadcast && RPC_URL=<Optimism archive RPC> FORK_BLOCK=161502241 ./run.sh` (default; no key/no broadcast; local collector seed via prank; expected `FinalBalances` WETH 32,797,146,884,328,746 / OP 238,757,363,456,356,408 / wstETH 229,699,476,679,868).
  - Fork tests: `OPTIMISM_RPC=<RPC> forge test --match-contract ExaDrainerForkTest -vv` and `--match-contract ExaCardAllVictimsTest -vv`.
  - Broadcast: acquire ≥60 micro-USDC (0.00006 USDC) on Optimism via tiny ETH→USDC DEX swap; `export CONFIRM_BROADCAST=YES_BROADCAST_EX332 PRIVATE_KEY=... PRIVATE_RPC_URL=...`; `./submit.sh --broadcast`.
- Preflight/abort conditions: run.sh checks chain id 10; codehashes of 3 plugins (`0xe9c9...`, `0x4108...`, `0xd61c...`); sampled victim allowances nonzero; broadcast checks confirm gate, key, attacker USDC≥60 raw, submit chain id; script checks chain/hashes; helper checks dynamic allowance/balance/liquidity and skips failed rows.
- Simulation evidence: `evidence/fork_test_all_eligible_pin161502241.log` (direct hook, 40 rows PASS), `evidence/fork_test_drainer_contract_pin161502241.log` (helper contract PASS), `evidence/dryrun_execute_script.log` (guarded script dry-run, `FinalBalances` full drain, 31.7M gas).
- Private mempool submission: `RPC_URL=<OP read> PRIVATE_RPC_URL=<private/own OP RPC> CONFIRM_BROADCAST=YES_BROADCAST_EX332 PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh --broadcast`.
- Rollback/exit plan: if a batch reverts, earlier batches' assets already in attacker EOA; retry remaining rows. If front-run, skip zero rows; stop if no assets. Post-drain swap OP/wstETH→WETH via Uniswap V3 router, unwrap WETH, bridge via Across/LI.FI; if swap/bridge fails, hold assets in EOA and retry alternate route; do not bridge dust below minimum.

## 10. Verdict and reasoning

**GO — `executable_within_budget`.** Live deployed code + fresh fork proof at Optimism pin 161502241: 40 drain rows across 33 owners extract `0.032797146884328746 WETH + 0.238757363456356408 OP + 0.000229699476679868 wstETH`, gross exit `$50.859891`, all-in net to ETH treasury **$50.23** (after DEX/exit bridge/gas/L1/seed/funding costs), min capital **$0.49** from ETH treasury (or $0.05 on Optimism), one-shot, no lock/gate. Flashloan unnecessary (dust 60 micro-USDC). Confidence HIGH: code source verified, live state re-read at pin, full allowance scan to pin, fork-tested actual broadcast helper, live DEX/bridge quotes, 50x margin over $5 threshold.

Residual caveats: residual allowances are publicly visible and first-come-first-served; send via private/own Optimism RPC and back-to-back batches; other actors could drain before you (bounded loss ~$0.5). Approval scan uses Ethereum JSON-RPC logs; completeness verified by sampling and full 123M-pin coverage of 3 plugins/6 markets. No duplicate/sibling conflict.

## 11. Evidence index

- `evidence/live_state_pin_161502241.json` — block header, codehashes/versions, USDC balances, market meta, seed math.
- `evidence/approval_logs_all_to_pin.json` (2,042 raw logs), `approval_scan_summary.json`.
- `evidence/nonzero_allowances_pin161502241.json` — 116 nonzero rows.
- `evidence/fixed_borrows_pin161502241.json` — 70 maturities tested, 33 owners/102 positions.
- `evidence/eligible_rows_with_liquidity_pin161502241.json` — 42 rows with allowances, balances, previewRedeem, auditor liquidity cap, extractable assets.
- `evidence/dex_quotes_pin161502241.json`, `evidence/bridge_quotes_lifi.json`, `evidence/economics_calculations.json`.
- `evidence/flashloan_lenders_pin161502241.json` — Aave aUSDC 1,676,778.90, Balancer 5,165.07, premium 5 bps.
- `evidence/plugin_code_verification.json`, `evidence/verified_source_hook_excerpt.txt`.
- `evidence/fork_test_all_eligible_pin161502241.log`, `evidence/fork_test_drainer_contract_pin161502241.log`, `evidence/dryrun_execute_script.log`.
- UNVERIFIED: none material. Omitted exact logs for exaUSDC.e/exaWBTC markets because zero residual approvals to legacy plugins at pin (query results in nonzero allowances JSON); bridge quote is third-party LI.FI API live response, not on-chain simulation.
