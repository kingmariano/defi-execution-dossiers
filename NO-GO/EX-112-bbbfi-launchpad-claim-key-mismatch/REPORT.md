# EX-112 — BBBFi Launchpad — XDC Network

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:00:12Z / XDC block **110708549**
**Dossier:** `extractables/executable_now/EX-112-bbbfi-launchpad-claim-key-mismatch.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **The bug is real, live and permissionless.** `BBBPumpFun.claim(index, account)` at `0x2E24…ab5Ec` checks `claimed[msg.sender][index]` but writes `claimed[account][index]` and mints `claimAmt` to `msg.sender`. Using a snapshot holder as `account`, the same `claimAmt` can be minted repeatedly. Fresh-pin fork reproduces repeated mints and the 1000-claim/swap behaviour.
- **Economics are decisive NO-GO.** At live XDC gas 13.5 gwei and XDC $0.02477277, the optimized extraction across all six graduated tokens nets **3.5774 XDC = $0.0886** after gas (gross 14.3098 WETH out; gas 10.7325 XDC). Even if gas were **zero** and every wei of WETH in all six vulnerable pairs (123.703038 WETH) were captured at 100%, the ceiling is **$3.0645 < $5**. At XDC minimum 0.25 gwei, optimized net is only 94.97 XDC = $2.35.
- **No economic exit/repatriation at size:** WanBridge XDC→WAN/BNB requires min 12.8 XDC and charges 1.6 XDC networkFee + 6.4 XDC minimum operationFee = 8 XDC ($0.198); the USDC route min is 0.4 USDC. Standalone profit 3.58 XDC / $0.089 cannot cover these fixed costs; standalone realizable value to ETH treasury = **$0**.
- **No flashloan needed or useful:** zero token principal is required (claims mint tokens; only ~10.73 XDC gas). Canonical Aave/Balancer/Morpho addresses have zero code on XDC; same-pair flash swaps cannot nest swaps (pair lock). Flashloan determination: **unnecessary (capital is gas dust)**.
- **What would flip it:** a new liquid market for any mintable token (the unlimited mint could dump there), or XDC price >$0.0404 with near-100% pool drain plus negligible gas — not plausible from current state. See §10.

## 1. Dossier re-derivation against live state

- **Chain/addresses:** XDC mainnet chain id 50; main `BBBPumpFun` `0x2E24BFdE1EEDa0F1EA3E57Ba7Ff10ac6516ab5Ec`; factory `0x9E6d21E759A7A288b80eef94E4737D313D31c13f`; WETH `0x951857744785E80e2De051c32EE7b25f9c458C42`; SHIFU `0x8a731E5cED8B35E9106630989D98Cc08C5BB9768` pair `0x70C0d7A6493C4510039932EC28A5a3934B65BeCA`; BTST `0x63549246B9893850d3cED4050B8242796d725018` pair `0x36882f8fB918e4Fc98153bec7e323A4a8032c322`.
- **Fresh pin:** block **110708549**, hash `0xe357b208745f201cee970af26259f9c204f6d162217cd171f5294d73d40b1ca2`, timestamp 1798142412 (2026-12-24T20:00:12Z), `eth_gasPrice` = **13.5 gwei**, block gasLimit **420,000,000**; raw reads in `evidence/live_reads/xdc_live_state.json`, headers in `block_headers.json`.
- **Code:** main pump runtime 23,934 B keccak `0x5f8a24a4994b1a888df8043057db7a9c5489f91df760a97bc64bc31607de816f`; SHIFU/BTST runtime 2,522 B keccak `0xa431add1…d445`; pairs runtime 8,841 B keccak `0x656e6e48…1f93`; factory runtime 11,015 B keccak `0x9ade7b22…ce18`; WETH runtime 3,449 B keccak `0x4e0fcac3…cc57e`. All read at fresh pin.
- **Deployed bug path:** verified source `contracts/BBBPumpFun.sol` lines 563–570 (from dossier raw verified source) shows `if (!claimed[msg.sender][index]) { ... getClaimAmt(index, account); PointToken(token).mint(msg.sender, claimAmt); claimed[account][index] = true; }`. Fresh-pin state confirms guard key: probe `claimed(0x…bEEF,20)=false`; fork test at block 110709910: after 100 claims `claimed[actor][20]==false`, `claimed(0x4A55…,20)==true`, actor received `100 × 153,712.057549386603473318` SHIFU. BTST top-holder call gives 10,146.367573196091697452 BTST per call and 2 claims mint 20,292.735146392183394904 BTST. All four graduated old pumps (Test2/FB/gp/GC) likewise mint 2×claimAmt to actor with `claimed[actor]` staying false.
- **Live opening state:**
  - SHIFU pair: token reserve `37,806,816,467.073814…`? exact `37806816467073809068786896820` wei, WETH `115,632,485,297,109,724,002` wei; SHIFU totalSupply `37808558635079733229645739037`.
  - BTST pair: token `786544233388867270782471000`, WETH `5580005923511840243`; totalSupply `816651448956835564096527768`.
  - Old pairs: Test2 `0xe31caa…1a99` reserves 8765.386471799175609923 / 0.490546755237608585 WETH; FB `0x34569e…4f2` 4472.135954999579390581 / 1 WETH; gp `0xbe57e3…da3c` 4293.250516799596217105 / 1 WETH; GC `0x5724a2…1b1d` 214662.525839979810855264 / 1 WETH.
  - Main pump native XDC balance `36,122.830808489563950846`; `getDropTokenLength()=670`.
  - Ungraduated drop 1 has snapshotId 0 and `getClaimAmt(1, victim)=0`; graduated drops have `removed=1`, so `sell()` reverts `liquilty already removed`; pump XDC reserve is not reachable through this bug.
- **Dossier pin reconciliation:** public XDC RPC returns `missing trie Node 94860dd1…` for state at dossier pin **110,665,727** (state pruned as of 2026-12-24). We verified all static values against fresh pin 110,708,549; pair `blockTimestampLast` values (SHIFU 1796057731, BTST 1785174902) are old, confirming no pair state change since dossier creation. Contract/pair code unchanged.

| Dossier claim | Live observation at fresh pin (block 110708549 / fork 110709910) | Difference / assessment |
|---|---|---|
| SHIFU claimAmt 153,712.057549386603…; totalSupply 37,808,558,635.079735 | claimAmt `153712057549386603473318`; totalSupply `37808558635079733229645739037` | Exact match (rounding in text only) |
| BTST claimAmt 5,676.841943813321461426 using holder `0x9192…` | `getClaimAmt(663,0x9192…)=5676841943813321461426`; **top holder `0x4A559132…` gives `10146367573196091697452` (1.788×)** | Dossier used 2nd holder; top holder doubles claimAmt, but BTST is still unprofitable at 13.5 gwei (n_opt=0) |
| SHIFU pair 115.632485297109724002 WETH; BTST 5.580005923511840243 | Exact same values | Match |
| Old-family residual 3.490547 WETH (0.490547 + 1 + 1 + 1) | Test2 0.490546755237608585 + FB 1 + gp 1 + GC 1 = 3.490546755237608585; 4 graduated old tokens; FB's `getClaimAmt` returns one uint instead of four, claim selector identical and works | Match; 0x759c/0xb4f33 have 0 drops; 0x4743 has 1 ungraduated snapshot-0 drop |
| Current PoC: 1,000 claims + swap gives 0.466827 WETH out, gas 28.33M, net +0.0843 XDC; positive region ~1k–5k claims | Marginally positive at 1,000 claims; exact gas ~28,223,616 for 1,000 claims + 111,122 swap; optimizer n_opt SHIFU = 26,921 claims (759.9M gas), total all pools net **3.583 XDC=$0.0886** | Dossier understated greedy optimum for SHIFU/old pools and missed old-family optimization; its "positive region 1k–5k" is wrong; still far below $5 |
| BBBPump XDC balance 36,122.83 not reachable | balance `36122830808489563950846`; ungraduated snapshotId=0; graduated removed=1 | Match |
| Historical: SHIFU pair drained 999,884 WETH; BTST 9,994 WETH | Receipts verified: tx `0x499ade…` block 104,999,932 status 1 gas 17,689,477 logs 536; `0x7df08f…` block 105,129,391 status 1 gas 50,399,651 logs 1,805; BTST `0xcc2074…` block 85,819,032 status 1 logs 812 | Historical fact confirmed; exact log-sum not recomputed |
| Seven older pumps have same bug | All 4 older pumps with graduated drops tested on fresh fork; all mint 2×claimAmt with `claimed[actor]=false` | More precise than dossier: 0x759c/0xb4f33 empty; 0x4743 ungraduated only |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → XDC (gas token):** live WanBridge quote pair 133 (`ETH USDT -> XDC xUSDT`): `minQuota=0.4 USDT`, `networkFee=0.0000048 ETH ($0.0074)`, `operationFee=0.2% min 0.2 USDT`; then swap xUSDT→XDC on XSwap V2 pool `0x2f9423c785734f27b5cad494948e98c4e4e8a4e0` (live reserves ≈230,512 WXDC / 5,808.79 xUSDT). Sending ~0.6 USDT nets enough for ~16 XDC (> full-run gas 10.73 XDC); all-in funding floor ≈ **$0.62** (plus small Ethereum gas). USDC pair 136 identical fee structure. Fallback: CEX XDC withdrawal (Kraken/Bybit/Bitget/Gate/KuCoin list XDC/USDT per CoinGecko; exact withdrawal fee/min UNVERIFIED).
- **XDC → ETH (profit):** live WanBridge XDC→WAN pair 114 and XDC→BNB pair 116 both have `minQuota=12.8 XDC`, `networkFee=1.6 XDC`, `operationFee=0.2% min 6.4 XDC` (fee floor 8 XDC = $0.198). XDC→ETH USDC pair 1156 has `minQuota=0.4 USDC`, operation min 0.2 USDC, networkFee 140 XDC. Max optimized profit 3.58 XDC ($0.089) is below the 12.8 XDC min and below the 8 XDC fee. **Standalone net repatriated value = $0**; only piggybacking on a larger existing bridge (>3,200 XDC) makes the marginal 0.2% opFee ~0.007 XDC and preserves ~$0.088.
- **Fallbacks/why worse:** CEX route requires account/KYC + XDC withdrawal fee (UNVERIFIED exact, likely fixed >$0.09) plus ETH/USDT withdrawal; cross-chain via xUSDC→ETH still needs 0.4 USDC min quota ($0.40) > profit. Keeping extracted XDC on XDC is the only non-dust outcome.

## 3. Private mempool / front-running

- **Route:** No verified public Flashbots-style/builder private relay exists for XDC chain 50 (no documented Flashbots Protect/MEV Blocker/bloXroute/Merkle/Titan XDC endpoint found). Set `PRIVATE_RPC_URL` to an own full/validator node or a trusted validator RPC; `run.sh --broadcast` refuses unless `CONFIRM_BROADCAST=YES` and `PRIVATE_RPC_URL` are set. Do not use a public mempool.
- **Copycat analysis:** Helper is `beneficiary`-only so nobody can call it or steal tokens/WETH between slices. Copycat can deploy its own helper and call `claim` with the same victim: because guard checks `claimed[msg.sender][index]` while writing `claimed[account][index]`, a third party does not set our helper's claimed flag, so copying cannot block our mint; it only races the pair swap and shifts price. `MIN_OUT` (95% of current-reserve expectation) makes our tx revert if the pool moved adversely, capping loss to gas already spent (~0.13–0.38 XDC per slice). Ordering risk is low value but non-zero because SHIFU optimum (759.9M gas) exceeds the 420M block gas limit and must be split across at least 3 transactions; claims themselves have no pair impact until final swap.

## 4. Flashloan feasibility

| Hypothesis | Provider / interface / asset / amount / fee | Proof / result |
|---|---|---|
| Atomic flashloan of required asset | Required capital is **native XDC gas**, not tokens; no XDC flash lender on XDC. Canonical Aave V3 Pool `0x87870B…4E2`, Balancer V2 Vault `0xBA1222…2C8`, Morpho Blue `0xBBBB…FFCb`, Uniswap V3 Factory `0x1F9843…F984` all have **0 bytes code** on XDC (`evidence/live_reads/lender_probes.json`) | **Not feasible / not needed**: zero token principal; only 10.73 XDC gas (~$0.266), dust under $500 budget |
| Acquisition-only flashloan | Borrow WETH/token to acquire position then repay at exit | Not applicable: `claim` mints tokens for free; nothing to acquire. Borrowing WETH would add fee with no benefit |
| LP/receipt/PT token flashloan | Pair LP / receipt / PT | Not applicable: no LP/receipt/PT token is required or redeemable; LP tokens have no lending market on XDC |
| Flashloan + collateralized loop | Collateralized borrow/loop | Not applicable/no lender; and no leverage increases pair WETH ceiling (fixed 123.703 WETH) |
| Same-pair Uniswap V2 flash swap | Borrow SHIFU/WETH from pair and run callback | **Cannot nest** the claim-and-swap in the same pair callback: pair is locked (`UniswapV2: LOCKED`) during flash swap; borrowing from another pair cannot repay without tokens and is unnecessary |
| Cross-chain / non-atomic substitute | Multi-block claims (required by 420M block gas limit for SHIFU optimum) | No borrowed capital involved, so non-atomicity only creates state/price drift risk; `MIN_OUT` guards it. No flashloan needed |
| **Final determination** | — | **Unnecessary (capital is gas dust)**: on-chain working capital 10.73 XDC = $0.266; all-in bridge funding floor ~$0.62; no flashloan fee; no lender exists for the minted assets |

## 5. Minimum capital and loopability

- **All-in minimum capital:** on-chain gas for the optimized sequence = `794,996,516` gas × 13.5 gwei = **10.7325 XDC = $0.2659**; plus WanBridge USDT→xUSDT minimum route (0.4 USDT minQuota + 0.2 USDT min opFee + 0.0000048 ETH networkFee + swap/Ethereum gas) ≈ **$0.62**. Fits the **$500** budget trivially.
- **Execution size / binding constraint:** optimizer runs six pools independently; old pools total 1,244 claims (~34.1M gas) fit one block. SHIFU optimum 26,921 claims needs 759.9M gas > 420M block limit, so package splits SHIFU into 9,000 + 9,000 + 8,921 across 3 txs. Total gas ≈ 795M at 13.5 gwei → 10.73 XDC.
- **Loopability:** **false / loops 0** as a profitable repeated strategy. Each claim is repeatable but marginal WETH out declines with pair imbalance; after the optimum, gas cost (0.0003807 XDC/claim) exceeds marginal output. BTST already has negative marginal at n=0. The entire addressable WETH reserve in all six pairs is only 123.703 WETH; capturing near it requires millions of claims whose gas exceeds value. Stop condition: execute the optimized counts once; do not retry after `MIN_OUT`/reserve change.

## 6. Maximum profit and siblings

Measured per-claim gas on fresh fork: main pump SHIFU/BTST **28,224** gas; old pumps **27,423** gas; swap 111k–145k (modeled 130k). Optimizer (exact formula out = 0.997·n·c·R_out / (R_in + 0.997·n·c), marginal out = gas/claim × 13.5 gwei):

| Target pool | n_opt | Gross WETH out | Gas (claims+swap) | Gas cost XDC | Net XDC |
|---|---:|---:|---:|---:|---:|
| SHIFU | 26,921 | 11.376889685 | 759,948,304 | 10.259302 | 1.117588 |
| BTST | 0 | 0 | 0 | 0 | 0 (marginal 0.0000718 WETH/claim < 0.0003807 cost) |
| Test2 | 255 | 0.363009233 | 7,122,865 | 0.096159 | 0.266851 |
| FB | 290 | 0.877352204 | 8,082,670 | 0.109116 | 0.768236 |
| gp | 299 | 0.873515242 | 8,329,477 | 0.112448 | 0.761067 |
| GC | 400 | 0.819072299 | 11,099,200 | 0.149839 | 0.669233 |
| **Sum + deploy/tx/unwrap (414k gas)** | **28,165** | **14.309838664** | **794,996,516** | **10.732453** | **3.577386 = $0.08862** |

- **Maximum at live state = $0.0886 net after gas** (before bridge); standalone realizable to ETH treasury **$0**. **Absolute gross ceiling** (zero gas, 100% of all six pair WETH) = **123.703037975859 WETH = $3.0645 < $5**. Sensitivity: at 0.25 gwei, optimizer net = 94.9681 XDC = **$2.3525** (still < $5); at gas 0, ceiling $3.0645.
- **Sibling table (live factory/reserve scan, `evidence/live_reads/factory_pool_scan.json`, `xdc_live_state.json`):**

| Target | Chain | Address (pump / token / pair) | TVL / WETH | Est. extractable net now | Status / evidence |
|---|---|---|---:|---:|---|
| SHIFU graduated drop #20 | XDC | 0x2E24… / 0x8a73… / 0x70C0… | 115.632 WETH | $0.0277 (1.118 XDC) | Live, fork-verified repeat claim |
| BTST drop #663 | XDC | 0x2E24… / 0x6354… / 0x3688… | 5.580 WETH | $0 (n_opt=0 at 13.5 gwei) | Live; top holder claim 10,146.37/call |
| Test2 old pump | XDC | 0x19Ba… / 0x7a1f… / 0xE31C… | 0.4905 WETH | $0.00661 (0.267 XDC) | Live; old claim variant verified |
| FB old pump | XDC | 0x3ff5… / 0x4998… / 0x3456… | 1.000 WETH | $0.0190 (0.768 XDC) | Live; single-return getClaimAmt; claim works |
| gp old pump | XDC | 0x5F3F… / 0x1774… / 0xbe57… | 1.000 WETH | $0.0189 (0.761 XDC) | Live; XSwap V2 factory pair |
| GC old pump | XDC | 0xB151… / 0x1908… / 0x5724… | 1.000 WETH | $0.0166 (0.669 XDC) | Live; XSwap V2 factory pair |
| 0x759c / 0xb4f33 / 0x4743 older pumps | XDC | 0x759c..., 0xb4f3..., 0x4743... | 0 WETH | 0 | 0 drops / 0 drops / 1 ungraduated snapshot0 |
| Other factories (Globiance 0xA833…, unknown 0x1443…, XSwap V3 0x30f3…) | XDC | getPair(WETH, all 6 tokens) | 0 | 0 | No pairs found; DexScreener/GeckoTerminal no other pools |
| Other EX dossiers / prior reports | all | grep across `extractables/`, `pocs/`, `execution-campaign/reports/` | — | — | Only EX-112 / `pocs/INDEX.csv` row 112; no duplicate sibling |

- Cap: finite WETH in the six pair vaults (123.703 WETH gross), pair constant-product slippage, 13.5 gwei gas. No CEX/other DEX liquidity found for SHIFU/BTST; unlimited mint cannot be sold elsewhere economically.

## 7. Timing, locks and maturity

- **Gate:** none — `claim(index,account)` is permissionless; snapshot ids 18/19 and 14–17 are fixed in the past; no lock/epoch/oracle gate. `maturity_days=0`, `maturity_date=""`.
- **Execution calendar:** T0 = preflight (chain/code/reserves/balance); T0+seconds: deploy helper + two SHIFU `claimOnly` slices (9k each, ~254M gas each) + SHIFU `claimAndSwap` 8,921 + 4 old-pool `claimAndSwap` txs + `sweep` (allow 1–3 XDC blocks; ~2s block time, total wall time <1 min). Best window is immediately while reserves match fresh pin.
- **Locks >24h:** none. Locks are zero; no maturity risk. If pair reserves change or WETH falls below baseline, abort (script preflight) and re-simulate.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: pump upgraded/changed or claim logic fixed | L | H | Preflight checks pump codehash `0x5f8a24…816f`, pair codehash, owner/foundation reads; abort on mismatch | Immutable/non-proxy main pump; low residual |
| Smart contract: pair reserve/state already drained by another actor | M | H | Require SHIFU WETH ≥115.632e18 and Test2 ≥0.4905e18; `MIN_OUT` 95% of expected; abort on revert | Value ceiling already <$5; residual loss gas only |
| Market: WETH/XDC price or pair impact worse than modeled | M | M | Live prices pinned; optimizer uses exact constant-product; minOut guards; note ceiling $3.06 even at zero gas | Profit <$0.09; market risk immaterial to NO-GO |
| Execution: gas price >13.5 gwei, RPC failure, block gas limit split | M | L | Fixed gas snapshot; slices ≤9000 claims (~254M < 420M limit); private/trusted RPC; abort if balance <11 XDC | Gas loss ≤~0.3 XDC per aborted slice |
| MEV/front-running/copycat | M | L | Beneficiary-only helper; private RPC; atomic claimAndSwap with MIN_OUT; no third-party claimed flag block | Copycat can move pair price and make tx revert (gas loss ~0.13–0.38 XDC) |
| Bridge: WanBridge route failure/delay/min fee or destination mint issue | M | M | Live quotaAndFee captured; fallback CEX/Kraken/Bybit; keep profit on XDC if bridge not economical | Repatriation standalone net $0; funding min 0.4 USDT could be lost on bridge failure (~$0.60 max) |
| Regulatory/legal: XDC/token sale, sanctions/allowlist/KYC | L | M | No KYC/allowlist on contracts; CEX fallback only for user's own account; consult local law; no securities offering action by exploiter (pure mempool claim) | Low for on-chain permissionless claim; CEX route KYC-dependent |
| Counterparty/admin: owner/foundation can change swapFee/foundation but not claim logic; pair LP locked | L | L | `owner()==foundation()==0x2475…` read; claim path unaffected by swapFee; LP burned/locked in pair | No privileged action can block claim |

- **Worst-case loss:** full-run gas 10.73 XDC = **$0.266** plus funding/bridge fixed fees ~$0.10–$0.62 if bridge fails before execution = **≤~$0.9**; no token principal is required; helper holdings between slices are beneficiary-only and recoverable via `sweep`. Not a capital-destroying exploit.

## 9. Execution package

- **Files:** `broadcast/README.md` (addresses, commands, expected output, aborts, private route, route/repatriation, rollback), `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/src/BBBClaimExploit.sol`, `broadcast/script/Execute.s.sol`, `broadcast/unsigned_txs.json`.
- **Exact commands:** see `broadcast/README.md`; core: `cd execution-campaign/reports/EX-112-bbbfi-launchpad-claim-key-mismatch/broadcast && ./run.sh --dry-run`; live: `CONFIRM_BROADCAST=YES PRIVATE_RPC_URL="$OWN_XDC_NODE" ./run.sh --broadcast`. Env names only: `RPC_URL`, `PRIVATE_KEY`, `PRIVATE_RPC_URL`, `CONFIRM_BROADCAST`, optional `MIN_XDC_WEI`.
- **Preflight/expected output:** `Preflight OK: chain=50 pump_hash=0x5f8a24… sender=… xdc_balance=… required=11000000000000000000`; 9 txs (CREATE + 2 claimOnly + 5 claimAndSwap + sweep); fork/dry-run evidence `evidence/broadcast_dryrun_summary.log` (full 56MB trace trimmed; preflight + all tx summaries + trace head/net), gate abort `evidence/broadcast_gate_abort.log` (exit 2), fork proof `evidence/xdc_fork_test.log` + `evidence/XdcFresh.t.sol`.
- **Private-mempool submission:** `CONFIRM_BROADCAST=YES PRIVATE_RPC_URL=<own/validator XDC RPC> ./run.sh --broadcast` (no verified public private relay).
- **Rollback/exit:** If any tx aborts, helper retains tokens/WETH and only beneficiary can `claimOnly`/`claimAndSwap`/`sweep`; no approvals leaked. If `MIN_OUT` triggers after a partial slice, stop and re-simulate; sweep WETH→XDC and hold XDC (bridge min > profit).

## 10. Verdict and reasoning

**NO-GO (`no_go`) — decisive economics.** The bug is live and permissionless (HIGH confidence in state/exploit), but:
1. Maximum on-chain net at live state = **3.5774 XDC = $0.0886** after gas (gross 14.3098 WETH out; gas 10.7325 XDC). No profitable repeated loop exists; BTST is already negative marginal.
2. **Even the impossible gas-free, 100%-pool-drain ceiling is 123.703 WETH = $3.0645 < $5.** At XDC minimum 0.25 gwei, optimized net is $2.35 (< $5).
3. Standalone XDC→ETH repatriation is impossible at this size: WanBridge minQuota 12.8 XDC > profit and fee floor 8 XDC > profit; USDC min 0.4 USDC > profit; realizable value to ETH treasury **$0**.
4. Flashloans are unnecessary (only gas capital; no lender/code on XDC; same-pair flash swap locked); dust capital ~$0.62 all-in fits $500 but cannot make profit reach $5.

**What would change the verdict:** (a) a new liquid DEX/CEX/OTC market for SHIFU/BTST/old tokens with >$5 WETH equivalent depth (unlimited mint could dump there — none found on known factories/DexScreener/GeckoTerminal); or (b) XDC price >$0.0404 with near-total pool drain and near-zero gas (currently $0.02477, gas 13.5 gwei, realistic net $0.089). Not a false negative: all six graduated pools, top snapshot holders, old-pump ABI quirks, and exit/bridge constraints were re-derived live and fork-tested.

**Residual caveats for parent:** XDC RPC pruned dossier pin state (fresh pin used; static values match); historical drain log-sum not recomputed (receipts confirm txs); CEX XDC fee schedule UNVERIFIED.

## 11. Evidence index

- `evidence/live_reads/block_headers.json` — fresh pin 110708549 + head headers.
- `evidence/live_reads/xdc_live_state.json` — raw eth_call/getCode/getBalance reads, decoded drop structs, max holder scan, old pumps, old pairs.
- `evidence/live_reads/lender_probes.json` — canonical Aave/Balancer/Morpho/UniV3 code/balance probes on XDC (all 0).
- `evidence/live_reads/factory_pool_scan.json` — all known XDC factories × 6 tokens getPair/reserves; external indexer no-pair note.
- `evidence/live_reads/historical_exploit_txs.json` — historical SHIFU/BTST exploit receipts.
- `evidence/live_reads/bridge_routes_prices.json` — prices + live WanBridge quotaAndFee (pairs 133/135/136/114/116/1156) + XSwap xUSDT/WXDC pool.
- `evidence/calculations.json`, `evidence/calculations.md` — exact optimizer/gas/USD/sensitivity arithmetic.
- `evidence/xdc_fork_test.log`, `evidence/XdcFresh.t.sol` — fresh-pin fork proof (block 110709910): repeated claims, old pumps, gas per claim, swap outputs.
- `evidence/broadcast_dryrun_summary.log` — dry-run preflight + all 9 tx summaries (full trace trimmed).
- `evidence/broadcast_gate_abort.log` — broadcast gate abort exit 2.
- `evidence/unverified.md` — exact UNVERIFIED items/blockers.
