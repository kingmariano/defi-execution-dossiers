# EX-202 — Fliperino — EthereumPoW (chain id 10001)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH (bug live and permissionless; decisive <$5 economic ceiling) · **State checked at:** 2026-12-24T20:06:48Z (EthereumPoW block 25723591)
**Dossier:** `extractables/executable_now/EX-202-fliperino-fake-token-bet-flip-reward-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is real and still live at fresh EthereumPoW block **25723591** (hash `0xa457f49ca2f3099095eae46601b6a7f4c54e8e4234a8707d31c6ceabe017a451`, timestamp 1798142808 = 2026-12-24T20:06:48Z). `V2` `0x877929914e9854066FC4f1d4B1db2f8b029FeB79` still accepts arbitrary caller-supplied token `0x90062da5(address,uint256,address)` with no token whitelist/balance check; a mock ERC20 makes it transfer 100 FLIP gross (99.9 FLIP net) from V2's 852,915.084687 FLIP inventory and, on losing timestamp residues (`block.timestamp %10 ∈ {0,2,4,6,8,9}`), sets a claimable E124 ETHW reward.
- The dossier's economics are wrong in mechanism and amount. Live E124 uses **integer** `rewardPerToken = floor(100000 * E124.balance / totalIssued)` (initially 4), so each fresh address gets a quantized **0.0031968 ETHW** at rpt=4 (not the continuous harmonic decay assumed in the dossier). The reward steps down to 0.0023976 (rpt=3), 0.0015984 (rpt=2), 0.0007992 (rpt=1), then 0 once totalIssued >620,850e18 FLIP. At fresh pin, the maximum mapped/redeemable ETHW is **5.6335608 ETHW** over 4,737 fresh addresses; gas at live 1.1333311 gwei is **1.6969049 ETHW**; best net = **3.9366559 ETHW = $0.517** at live ETHW $0.131348. (Dossier estimated $0.30 net at N=3,193 using 4.234 gwei and harmonic math.)
- **FLIP has no observable exit:** DexScreener returns 0 pairs; DefiLlama lists no FLIP market; no CEX ticker/redemption found. The 852,915 FLIP inventory is valued at **$0** in realizable economics. Even the absolute ETHW-only ceiling (all 6.2085062418 ETHW in E124 + 0.869718453 ETHW native in V2 = 7.078224695 ETHW = **$0.929** at live price) is below the $5 GO threshold even with zero gas.
- **NO-GO reason:** decisive economic ceiling **<$1** (best actual net **$0.517**) far below **$5**; no lock/role/allowlist/flashloan needed (zero external principal, gas-only), min capital fits $500, but no path to ≥$5 net.

## 1. Dossier re-derivation against live state

- **Chain id:** 10001 (`eth_chainId` = `0x2711`). Fresh pin block **25723591**, header hash `0xa457f49ca2f3099095eae46601b6a7f4c54e8e4234a8707d31c6ceabe017a451` (`evidence/live_state_ethw.json`), timestamp **1798142808** (`1798142808 %10 = 8`, a losing residue). Dossier pin block 25718747 timestamp 1798079137 (`%10=7`) matched live header when queried.
- **Code unchanged (fresh RPC `eth_getCode`):** V2 size 9,833 bytes keccak `0xc1e5df9422483f708906938899363c9f26ea744e317056bbacec41d00782fc2c`; E124 `0xE124E2f50CdCcccEe8Ec30eF9408Ab6638cB1F9c` size 3,704 bytes keccak `0x4219a88613736c8e5645935b6c994c048e60ffefc34ca4762771884db3eb479c`; FLIP `0x82C0280AE03417c1dFa685a798c9Db193C922F7c` size 4,667 bytes keccak `0x6e2fd6ae160953b0801873e13e513123290dec8fc3fbd53ac75f7fabf183bb6d` — all exact match dossier. V2 selector bytes `0x90062da5` and `0x0474a68e` present; E124 selectors `0x99320b70` (increment totalIssued) and `0xb88a802f` (`claimReward`) present; FLIP transfer fee 0.1% (`10/10000`).
- **Live state at fresh pin:** V2 native `869718453011683693` wei (0.869718453 ETHW); V2 FLIP `852915084687278861575300` raw (852,915.084687 FLIP); E124 native `6208506241807689830` wei (6.2085062418 ETHW); FLIP totalSupply `1000000000000000000000000` raw; E124 storage slot4 `totalIssued = 147084915312721138424700`; E124 slot5 fee=2000; FLIP slot9 transferFee=10; V2 slots 4..17 unchanged (minBet 10, maxBet 10e18, slot8 cap 1,000,000e18, slot15=100, slot16=1). Invariant V2_FLIP+totalIssued = 1,000,000e18 holds.
- **Exact path verified on fresh fork:** deploy `MockTokenFresh` (`transferFrom`/`transfer` return true, `balanceOf(V2)=0`) → EOA calls V2 with calldata `0x90062da5(mock,100e18,address(0))` (`tx.origin==msg.sender`) → V2 moves no real token value, reads mock balance 0, reads E124 totalIssued ≤ slot8 cap, calls FLIP.transfer(caller,100e18) (caller gets 99.9e18 after 0.1% fee; feeCollector gets 0.1e18), calls E124 increment totalIssued +100e18, and on losing residue calls `E124.updateReward(caller)`. E124 `claimReward()` pays `rewards[caller]`. Fresh fork measured: MockToken deploy execution **169,345 gas** (dossier said ~100k), bet execution **199,407 gas** (subsequent 196,916), claim execution **39,061 gas**, attacker FLIP gain **99.9e18** on all residues, losing-residue reward **0.0031968 ETHW** and claim paid **0.0031968 ETHW** (`evidence/fork_fresh_ethw.log`).
- **Difference table:**

| Item | Dossier claim | Live at fresh pin 25723591 / verified fork | Difference / correction |
|---|---|---|---|
| Pinned block/time | 25718747 / 1798079137 (`%10=7`) | Fresh 25723591 / 1798142808 (`%10=8`); old pin header 25718747 matches 1798079137 | State unchanged; fresh pin re-proved |
| V2 FLIP / E124 ETHW / totalIssued | 852,915.084687 / 6.2085062418 / 147,084.915313 | Identical at fresh pin and storage slot4 | None |
| FEE_FLIP fixture | PoC state file set 91,950.190915 FLIP | Live feeCollector FLIP = **91,949.190915312721138410** (exact 1 FLIP less); 0 FLIP Transfer logs in blocks 25,700,000–25,723,591 | Dossier fixture was 1 FLIP high; irrelevant to exploit/profit |
| Gas price | 4.23404736 gwei (pinned) | **1.1333311 gwei** at fresh pin (`eth_gasPrice=0x438d429c`) | 2.7× lower; improves net vs dossier |
| Reward formula/E124 | Continuous harmonic `0.8*FLIP*ETH/totalIssued`; example 0.0031968 at pin but decayed model | Integer `rpt=floor(100000*ETH/totalIssued)` (4 initially); reward `(10000-fee)*FLIP*rpt/10000/100000`; constant 0.0031968 while rpt=4, quantized steps | Dossier formula was mathematically wrong; corrected quantization gives max gross 5.6335608 ETHW at N=4737 |
| Max net | $0.30 (N=3,193, 4.234 gwei) | **$0.517** (N=4,737, live gas; 3.9366559 ETHW) | Still <$5; corrected arithmetic in `evidence/calculations.json` |
| MockToken deploy gas | ~100k | measured **169,345** execution (~200k tx) | Corrected gas model |
| FLIP exit | No known external market | DexScreener 0 pairs; no CEX ticker/redemption found | Confirmed; realizable FLIP value **$0** |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → EthereumPoW:** **no live trustless bridge found.** LI.FI `/chains` supports 64 chains including Ethereum (1) and Kaia (8217) but **not** EthereumPoW (10001); official 2022 BridgeTech URL `app.bridgetech.network` fails DNS (NXDOMAIN); Multichain is defunct/compromised (`multichain.org` HTTP 522; app is a JS shell). **Primary route = CEX:** deposit ETH/USDT at OKX/Bybit/Gate/MEXC/HTX (all list ETHW spot per CoinLore/CEXQA as of 2026-12-24; KuCoin delisted Oct-2026, BIT delisted Apr-2026), sell for USDT, buy ETHW/USDT, withdraw ETHW on ETHW mainnet/chain 10001. CEXQA publishes ETHEREUMPOW/ETHW network withdrawal fees from **0.00036 ETHW (OKX, min 0.01 ETHW)** up to 1 ETHW/min 2 ETHW at other venues; Gate lists 0.01 ETHW. KYC/custody/delisting risk. **Fallback:** non-custodial instant swap (ChangeNOW/Changelly/SwapSpace ETH→ETHW) at embedded spread, 5–30 min, third-party custody/AML risk.
- **ETHW → ETH:** deposit ETHW to the same CEX on ETHW mainnet → sell ETHW/USDT → buy/withdraw ETH to Ethereum, or instant-swap ETHW→ETH via ChangeNOW/Changelly/SwapSpace. No on-chain bridge/aggregator route exists (LI.FI excludes 10001; BridgeTech dead; Multichain defunct). Fixed withdrawal/minimum fees and KYC dominate a $0.52 gross opportunity.
- **Gas-token acquisition:** ETHW is native gas on EthereumPoW. Acquire ETHW via CEX withdrawal on ETHW mainnet or instant swap, then fund attacker EOA. At pin gas 1.1333311 gwei: single-call execution gas (MockToken deploy ~200k tx + bet ~220,907 + claim ~60,131) ≈ **0.000545 ETHW ≈ $0.000072**; max 4,737-address loop gas ≈ **1.6969 ETHW ≈ $0.223** (min capital $0.23).
- **Repatriation math:** gross mapped ETHW 5.6335608 ETHW = **$0.73996**; gas 1.6969049 ETHW = **$0.22288**; net 3.9366559 ETHW = **$0.51707** before CEX withdrawal fee (~0.00036 ETHW = $0.000047) and conversion spread (~0.5–2% of $0.74 ≈ $0.004–0.015). FLIP inventory 852,915 FLIP has no exit → $0. All-in net to ETH treasury ≈ **$0.50–$0.52**, far below $5. Sources in `evidence/bridge_routes.json`.

## 3. Private mempool / front-running

- **EthereumPoW (chain 10001):** PoW public mempool with mining pools; **no private relay/Flashbots Protect/MEV Blocker support** for chain 10001 (no verified private bundle endpoint). Submit raw tx directly to own ETHW full node/mining pool RPC if available; otherwise public mempool. Each exploit call is a single atomic EOA tx (`tx.origin==msg.sender`); a copycat seeing the calldata cannot alter the sender's `rewards[msg.sender]`, but can send their own fresh-address call first, incrementing `totalIssued` and slightly lowering the victim's `rpt` (griefing/dilution) or competing for the same finite E124 tank. Worst-case copycat outcome: attacker spends gas (~0.00036 ETHW/tx) and receives 0/partial reward; no principal is at risk. Because value is <$1, front-run incentive is minimal; use low profile, direct node, and batch/execute quickly.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** **not needed / no required asset.** The attack requires zero external tokens or principal: only gas ETHW (~0.000359 ETHW per fresh address cycle, ~0.000072 USD single call) and deploy gas for the attacker's own `MockTokenFresh` (~200k gas). There is no borrow/repay in the exploit path. DefiLlama EthereumPoW protocol list (`evidence/ethw_protocols.json`) contains no Aave/Balancer/Morpho/Euler/Uniswap lending venue; listed protocols are DEX/CEX/bridge/dust CDP with negligible TVL. Verified atomic provider liquidity is not applicable because no flashloan is used; fee **$0**.
2. **Acquisition-only flashloan:** not applicable; ETHW gas is acquired from CEX/instant swap (or existing balance), not flash-borrowed; no token purchase is needed for the mock bet.
3. **LP/receipt/PT token flashloan:** not applicable; no LP/receipt/PT token is used or accepted by V2/E124.
4. **Flashloan + collateralized loop:** not applicable; no collateral/debt position; zero principal strategy.
5. **Cross-chain / non-atomic variant:** not applicable to exploit execution (single-chain, single-tx atomic call); cross-chain is only needed to fund/repatriate ETHW gas/profit via CEX/instant swap, and is economically uneconomic only at fixed-cost/margin level ($0.5 profit vs KYC/ops), not because of timing lock.
6. **Final determination:** **unnecessary (capital is gas dust)** — exact single-call gas ~0.000545 ETHW ($0.000072), full max-loop gas budget 1.6969049 ETHW ($0.22288); no flashloan fee/provider, no principal at risk. No atomic lender verification needed because zero borrow; no impossible claim.

## 5. Minimum capital and loopability

- **All-in minimum capital:** single atomic reproduction (deploy mock + one fake bet + claim if losing residue): ~0.000545 ETHW ≈ **$0.000072** plus CEX/swap fixed acquisition cost if coming from ETH treasury (CEX withdrawal 0.00036 ETHW + trade spread/min order/KYC; instant-swap minimums/fees can exceed $1). For the max-profit loop (4,737 fresh addresses + funding disperser), gas budget **1.6969049 ETHW ≈ $0.2229**; add ~$0.00005 CEX withdrawal fee and optional 0.5–2% conversion spread → all-in ~**$0.23** (verdict `min_capital_usd = 0.23`). Fits the $500 budget easily; not capital-gated.
- **Loopability:** yes, repeatable across fresh addresses; **max 4,737 loops** for positive `rpt` (rpt distribution: 81 addresses at rpt=4 → 0.2589408 ETHW; 517 at rpt=3 → 1.2395592; 1,035 at rpt=2 → 1.654344; 3,104 at rpt=1 → 2.4807168; total 4,737 addresses, gross **5.6335608 ETHW**). Each loop is one fresh EOA bet (+ claim at losing residue); binding constraint is the integer `rpt` floor becoming 0 when totalIssued > 620,850e18 FLIP (N=4,738), plus gas cost. Per-loop net at rpt=1 is 0.0007992 ETHW reward − 0.0003582 ETHW gas (316,038 gas/address) = positive ~0.000441 ETHW; cumulative net peaks at N=4,737 with **3.9366559 ETHW = $0.517**; decay thereafter is zero reward while gas remains positive cost, so stop at N=4,737. If claims are interleaved immediately, E124 balance falls and rpt drops faster (worse); defer claims until all 4,737 mappings are computed, then claim all (total mapped 5.63356 < E124 balance 6.208506, so all claims succeed).
- **Related strategy note:** accumulating FLIP on one address then waiting 86,400 s for `rewardTime` cooldown can produce one large reward, but totalIssued increases with FLIP paid so rpt falls; this yields at most ~3.79 ETHW at N≈4,737 and is strictly worse than 4,737 fresh-address mappings (5.6336 ETHW) and also requires a 1-day wait. Not needed.

## 6. Maximum profit and siblings

- **Optimized live max:** **3.9366559 ETHW = $0.517** net after gas (5.6335608 ETHW gross mapped, 1.6969049 ETHW gas at 1.1333311 gwei), FLIP valued $0. Even with **zero gas**, gross max mapped is **5.6335608 ETHW = $0.740**; absolute ETHW ceiling if all E124 6.208506 ETHW + V2 native 0.869718 ETHW were taken is **7.0782247 ETHW = $0.930** — all <$5. Sensitivity: at ETHW=$1, best net would be 3.9367 ETHW=$3.94 (<$5); at ETHW=$1.27 net ≈$5, but live price $0.13135.
- **Sibling table (fresh `evidence/siblings_ethw.json` at latest block 25723779):**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| Current V2 game | EthereumPoW 10001 | `0x877929914e9854066FC4f1d4B1db2f8b029FeB79` | 0.869718453 ETHW + 852,915.084687 FLIP | part of $0.517 max (ETHW leg) | Live bug; fresh fork confirmed fake bet pays 99.9 FLIP and E124 reward 0.0031968 ETHW |
| Current E124 rewarder | EthereumPoW 10001 | `0xE124E2f50CdCcccEe8Ec30eF9408Ab6638cB1F9c` | 6.2085062418 ETHW reward tank; totalIssued 147,084.915313 | max mapped/drained 5.6335608 ETHW gross | Live; integer rpt quantization limits drain below balance; fresh fork/loop evidence |
| Current FLIP token | EthereumPoW 10001 | `0x82C0280AE03417c1dFa685a798c9Db193C922F7c` | 1,000,000 totalSupply; ~85.29% held by V2; no DEX pairs | $0 (no exit) | DexScreener null; no CEX/binance/ticker found; would need new market |
| Manager/feeCollector balances | EthereumPoW 10001 | manager `0xAed4...`, feeCollector `0x0Fbb...` | manager 615.27411 FLIP; feeCollector 91,949.190915 FLIP; native tiny 0.1826/0.9294 ETHW | $0 unprivileged | No path to manager/feeCollector funds; ordinary roles, FLIP illiquid |
| Old game generations (V0a/V0b/V1/gen2/gen3 and old rewarders) | EthereumPoW 10001 | see `evidence/siblings_ethw.json` | total residual native ETHW: V0a 0.001, Rewarder gen1 0.00001, Game gen2 0.00098, Rewarder gen2a 0.00006; all others 0; 0 current FLIP | $0.00014 native total, $0 FLIP | Live balances fresh; no custody/approvals; not worth gas; no same-scale FLIP inventory |
| Duplicate/overlap | all 223 dossiers | `pocs/INDEX.csv` | — | — | Only EX-202 matches Fliperino/ETHW; no other EX report overlap |

- Cap: E124 integer reward quantization (`totalIssued` grows 100e18 per call; rpt floors to 0 after 4,737 calls), gas cost, and absence of a FLIP exit. Sibling old generations hold only ~0.00105 ETHW (~$0.00014) and no FLIP.

## 7. Timing, locks and maturity

- **Gate:** only `block.timestamp %10` determines whether the call additionally calls E124.updateReward and creates a claimable ETHW reward (winning residues {1,3,5,7} pay FLIP only; losing residues {0,2,4,6,8,9} pay FLIP + accrue 0.0031968 ETHW). FLIP payout works at every residue. Losing residues are permissionless/uncontrollable (miner timestamp influence in PoW) and occur ~60% of blocks; no need to force — simply execute at a losing-residue block or submit repeated calls across blocks. Fresh pin timestamp 1798142808 (`%10=8`) was a losing residue and fork test claimed immediately.
- **Locks/maturity:** none. Single-tx atomic calls; no capital lock; max strategy requires one tx per fresh address (funding + bet + claim) but no time lock.
- **Dated calendar:** T0 = acquire ETHW gas (CEX/instant swap) → deploy MockTokenFresh → for each fresh EOA at losing residue: bet 100e18 (FLIP paid + reward mapped) → optional claim same day → after N=4,737 stop (rpt=0). Repatriate ETHW via CEX/instant swap. Total execution minutes–hours (depending on tx pace); no maturity gate. Note ETHW blocks ~9–13s (sample timestamps 1798142751→1798142808 over 5 blocks ≈9–13s), so 4,737 sequential txs could take hours; can batch multiple fresh addresses per block from different funded EOAs if needed; gas cost model unchanged.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: V2/E124 paused/fixed/upgraded, FLIP paused, reward cap reached, state changed | L | H | Fresh pin codehash/owner/storage checks; `run.sh` checks V2 FLIP≥100e18 and E124 balance>0; re-verify before each batch | Owner/manager EOA could pause/fix; value tiny |
| Market/liquidity: FLIP has no exit; E124 ETHW price/CEX listing/delisting risk; ETHW price collapse or thinly traded | H | H | Value FLIP at $0; live ETHW CoinGecko/DefiLlama $0.13135; ceiling $0.93 ETHW-only computed; no reliance on FLIP sale | If FLIP market is discovered later, upside unverified; ETHW price moves directly change tiny USD net |
| Execution/gas: public ETHW RPC rate limits/1015 bans, wrong chain, EIP-1559/gas price spike, tx revert, funding dispersion | M | M | `run.sh` chain id 10001, code/balance preflight, dry-run default, CONFIRM_BROADCAST gate; use own node/alternate RPC; batch funding contract; gas budget 1.697 ETHW | Gas cost can exceed $0.52 profit if gas price >~2.8x pin; worst-case loss budgeted gas (~$0.22) |
| MEV/front-running: copycat reads public mempool and races fresh-address calls, increments totalIssued reducing rpt, or claims same pool | M | L | Direct submit to own ETHW node/mining pool; per-tx atomic; fresh EOA rewards keyed to caller; value <$1 reduces incentive; execute at losing residue | Copycat/dilution can reduce or zero expected net; no principal at risk |
| Bridge/CEX funding: no trustless ETHW bridge; CEX KYC/delisting/withdrawal suspension/minimums; instant-swap spread | H | M | Verified LI.FI excludes 10001, BridgeTech dead, Multichain dead; use only reputable CEX/instant swap with ETHW mainnet withdrawal tested; budget fixed withdrawal 0.00036 ETHW | CEX/counterparty risk and KYC/AML; funding fixed costs can exceed $0.52; cannot bridge on-chain |
| Regulatory/legal: exploiting a live gambling bug; unlicensed gambling/AML/sanctions, tax, disclosure | M | M | Authorized security research only; do not broadcast; coordinate disclosure; comply with sanctions/tax; no KYC-free large-scale cashout | Regulatory/legal action if exploited for profit; reputational/disclosure obligations |
| Counterparty/admin: owner/manager EOA `0x0Fbb...`/`0xAed4...` can change fees/withdraw/pause or migrate; E124 reward liabilities over-committed | M | H | Live owner/manager readings; no admin key needed; code hashes pinned; abort if state changes | Admin can fix/drain before execution; no legal recourse |
| Token behavior: mock token returns true no value; FLIP 0.1% fee-on-transfer; E124 2300-gas transfer to EOA | L | L | Fresh fork test exact balances; use plain EOA/contract without receive logic; assert payout `amount*999/1000`; only claim to EOA | If future FLIP changes behavior or reward formula, re-verify codehash/storage |

- **Worst-case loss:** gas spent for attempted calls (single call ~$0.000072; conservative full 4,737-address budget up to 1.6969 ETHW = $0.223 if all funded/spent and no reward), plus CEX/swap funding cost (~$0.00005–$0.05). No principal/debt/liquidation. No private-key risk if env-only. Upside capped at $0.517 before fixed fees.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/script/EX202Drain.s.sol`, `broadcast/src/MockTokenFresh.sol`, `broadcast/unsigned_txs.json`, vendored `broadcast/lib/forge-std/` (unlisted).
- **How it works:** `EX202Drain.s.sol` reads `RPC_URL` via `--rpc-url` and `PRIVATE_KEY` only in broadcast mode from env (never stored). It deploys `MockTokenFresh`, calls V2 `0x90062da5(mock, 100e18, address(0))` from the sender EOA (tx.origin==msg.sender), asserts FLIP gain ≥99.9% of amount, and if `E124.rewards(sender)>0` calls `claimReward()`. Dry-run uses local cheat-funded sender and `--skip-simulation`, no broadcast; fresh dry-run log in `evidence/broadcast_dryrun.log` shows MockToken deployed, FLIP gained 99.9e18, E124 reward 0.0031968 ETHW claimed, exit 0.
- **Exact commands (env names only):**
  ```sh
  cd execution-campaign/reports/EX-202-fliperino-fake-token-bet-flip-reward-drain/broadcast
  export RPC_URL=<EthereumPoW chain 10001 RPC>
  # Dry-run default: simulates deploy + fake bet + claim (if losing residue) from cheat-funded sender
  ./run.sh
  # Optional single live reproduction (NO-GO; use only with funded fresh EOA and explicit confirmation)
  export CONFIRM_BROADCAST=YES
  export PRIVATE_KEY=<env only>
  ./run.sh --broadcast
  ```
  For multi-call max loop use a fresh EOA per call (bet + claim) and fresh addresses for `rewards` mapping; do not reuse an address within 86,400 s if expecting reward update; refer to `evidence/calculations.json` for N=4,737 schedule.
- **Preflight/abort conditions:** chain id must be 10001; V2 FLIP balance ≥100e18; E124 native balance >0; broadcast requires `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, sender balance ≥0.001 ETHW; abort if chain/state/code changed, amount outside [10,100e18], V2 inventory too low, E124 empty, `tx.origin`/call fails, or FLIP gain <99.9%.
- **Expected output:** `Preflight OK: chain=10001 V2_FLIP=852915084687278861575300 E124_ETHW_wei=6208506241807689830 gasPriceWei=...`; logs `MockToken deployed 0x...`, `FLIP gained raw 99900000000000000000`, `V2 FLIP remaining ...`, `E124 rewards(sender) 3196800000000000`, `E124 claimed ETHW wei 3196800000000000` at losing residue; dry-run exit 0 evidence `evidence/broadcast_dryrun.log`.
- **Explorer links:** no reliable live ETHW explorer found at check time (ethwscan.com parked/dead per dossier; OKLink 403); verify transactions via chain RPC (`eth_getTransactionReceipt`) and chain id 10001. V2 `0x8779...`, E124 `0xE124...`, FLIP `0x82C0...` addresses listed above.
- **Private mempool:** none on ETHW; use own node/mining-pool direct RPC where possible, otherwise public mempool with atomic single-tx flow and minimal value; no Flashbots/MEV Blocker support.
- **Rollback/exit plan:** MockToken deployment and a failed bet cost gas only; no protocol state damage on revert. If bet succeeds, FLIP is received and E124 reward mapping set to caller (claim immediately on losing residue; if wrong residue, repeat next losing block with fresh address). To exit ETHW, deposit to CEX/instant swap; do not leave ETHW on temporary fresh keys. If claim fails due E124 balance/state change, rewards mapping remains for later claim; value is dust.

## 10. Verdict and reasoning

- **NO-GO (`no_go`).** Decisive: best verified net **3.9366559 ETHW = $0.517** (at live ETHW $0.131348, gas 1.1333311 gwei), absolute ETHW-only ceiling **7.0782247 ETHW = $0.930**, both far below the **$5** GO threshold; FLIP inventory 852,915 FLIP has no observable exit and is valued at **$0**. Dossier's $0.30 estimate was based on wrong continuous reward math and higher gas; corrected live economics is $0.517 net but still << $5.
- **No capital/role/timing blocker:** unprivileged, zero external principal, no lock/maturity, min capital ~$0.23 for full loop / $0.00007 single call; not capital-gated. Dossier's "executable_now" is technically true as a bug but not economically viable.
- **What would flip:** (a) a credible FLIP DEX/CEX market with exit liquidity enough to value drained inventory; or (b) E124 tank/V2 native balance growing by ~10× (e.g. >50 ETHW or price >~$1.27/ETHW) such that net ≥$5; or (c) another code path to drain full E124 balance at higher reward; all require fresh live verification and would still need fixed funding/repatriation costs.

## 11. Evidence index

- `evidence/live_state_ethw.json` — raw RPC calls at fresh pin 25723591: block header/hash/timestamp, code/codehash/sizes, storage slots 0..17/0..8/0..12, native balances, balances, selector hits, gas price, block-time samples, latest check.
- `evidence/market_prices_and_venues.json` — live DefiLlama/CoinGecko prices (ETHW $0.131348, KAIA, NPT), DexScreener FLIP pairs null, CoinGecko search (no FLIP listing), DefiLlama Fliperino current TVL 0.
- `evidence/calculations.json` — exact reward quantization (rpt counts/sums), gas model (deploy 200k tx, bet 220,907, claim 60,131, fund 35k/address), N=4,737 optimal net, zero-gas and absolute ceilings, CEX fee adjustment, sensitivity.
- `evidence/bridge_routes.json` — ETH→ETHW and ETHW→ETH CEX/instant-swap routes, no trustless bridge, LI.FI exclusion, fees/minimums, sources.
- `evidence/ethw_protocols.json` — DefiLlama EthereumPoW protocol list (no material lending flashloan venue; DEX/CEX/bridge/dust context).
- `evidence/siblings_ethw.json` — fresh native/FLIP balances and code sizes of all 16 deployer contracts plus feeCollector/manager at latest block 25723779.
- `evidence/fork_fresh_ethw.log` — fresh fork test at pin 25723591: exact state, mock deploy gas 169,345, bet gas 199,407, claim gas 39,061, FLIP +99.9, E124 reward/claim 0.0031968 ETHW.
- `evidence/local_loop_quantization.log` — local exact-bytecode loop tests confirming constant 0.0031968 reward per fresh address at rpt=4, exact reward mapping sum, E124 decay only when claims occur.
- `evidence/local_controls_and_invariant.log` — full local exact-bytecode suite re-run at pinned state: 7/7 exploit/control tests PASS (including `test_nativeBet_timestampWinAndLoss`, 2,000-run fuzz, all-10-residue payout) and invariant 256 runs × depth 200 = 51,200 calls, 0 reverts.
- `evidence/FreshEthw.t.sol` — fresh fork test source.
- `evidence/decompiled_E124_panoramix.txt` — Panoramix decompilation of E124 showing `rewardPerToken()` integer formula and `updateReward` reward assignment/fee split.
- `evidence/broadcast_dryrun.log` — dry-run of `broadcast/run.sh` on live ETHW state (exit 0, MockToken deploy + bet + claim).
- **UNVERIFIED / blockers:** no verified live ETHW block explorer; public ETHW RPC rate-limited/archived old pin state (missing trie node) after fetching; historical block 25718747 state could not be re-read for FEE_FLIP comparison due archive pruning, but fresh pin and code hashes match; FLIP market absence checked via DexScreener/CoinGecko/on-chain current holders; an unindexed OTC market cannot be ruled out but is not an observable exit. No secrets/keys in any file.
