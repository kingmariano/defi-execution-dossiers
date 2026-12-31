# EX-158 — Vingt.io ExchangeIssuanceZeroEx / 0x AllowanceHolder residual drain — Arbitrum / BNB Chain

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-24T21:06:44Z / Arbitrum 536381000 + BSC 141276100 (fork pins 536391669 / 141283292; provider pins 536392730 / 141283636)
**Dossier:** `extractables/executable_now/EX-158-vingt.io-exchangeissuance-allowanceholder-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is real and live on both chains.** The new `ExchangeIssuanceZeroEx` routers have `swapTarget = 0x0000000000001fF3684f28c67538d4D072C22734` (0x AllowanceHolder), max allowances to it, and pass caller-supplied `bytes[] _componentQuotes` into `swapTarget.call(_quote)`. A 1-wei SetToken redemption whose checked component is untouched drains arbitrary residual ERC20s via `AllowanceHolder.exec` → `transferFrom`.
- **Live residual balances are unchanged from the dossier pins:** Arbitrum router `0x72A4…b4d2E` holds USDC `221492`, WBTC `28`, ARB `122,754,793,083,177,044`; BSC router `0x0d09…E3B` holds USDT `0.749597398690208136`, USDC `0.205360105346901125`, DAI `0.198269414663273290`, WBNB `0.001786893596544581`, ETH `0.000126561532771145`, BTCB `0.000006902349772610`.
- **Fresh fork tests at Arb 536391669 / BSC 141283292 PASS** and transfer every pre-existing residual to the attacker (`evidence/fork_arb_drain.log`, `evidence/fork_bsc_drain.log`).
- **Gross value now = $2.7474** (Arb $0.2480 + BSC $2.4994 at live DefiLlama prices). **All-in net now ≈ $2.0748** after measured L2 gas, conservative 1M-gas helper/approval buffer, Arb L1 data estimate, DEX fees and CEX funding/repatriation fees (on-chain net before CEX fees ≈ $2.53). **Both are below the $5 threshold.** Minimum capital from an ETH treasury ≈ **$0.60** (on-chain working gas ≈ $0.25).
- Old BSC router `0xaa8B…6216` still holds ~$6.71 of tokens, but its legacy 0x ExchangeProxy `0xDef1…25EfF` returns implementation `address(0)` for all tested selectors and calls revert; this sibling is not realizable and is excluded from value. **NO-GO because gross and net are below $5; one-shot residual drain only.**

## 1. Dossier re-derivation against live state

- **Protocol / chains:** Vingt.io (Set Protocol `ExchangeIssuanceZeroEx`) on Arbitrum One (42161) and BNB Chain (56). Target routers:
  - Arbitrum: `0x72A476AB4085228F31562210E9B28D5C21Cb4d2E`, live bytecode size 12,113 B, keccak `0xf0af64c77175b1e61a3ba679b0bb01ef3bb4590f40a984a93e5ed21821eb815c`.
  - BSC: `0x0d098EA275531eB2C4d82773A48C31524e035E3B`, live bytecode size 12,113 B, keccak `0x34060e7a036ad020ad09e29cb3d25942508f796bc6c9a6267553964e263df925`.
  - Both report `swapTarget() = 0x0000000000001fF3684f28c67538d4D072C22734` at the fresh pins and both are verified `Verified` source files in the dossier artifacts (`custom/42161_…ExchangeIssuanceZeroEx.sol`, `custom/56_…ExchangeIssuanceZeroEx.sol`).
- **Exact bug path in deployed code:** `redeemExactSetForToken(ISetToken, IERC20 outputToken, uint256 amountSetToken, uint256 minOutputReceive, bytes[] componentQuotes, address issuanceModule, bool isDebtIssuance)` → `_redeemExactSet` (burns 1 wei of SetToken and sends the underlying components from the SetToken to the router) → `_sellComponentsForOutputToken` loops `i < _swaps.length`; for each i it only checks `componentAmountSold_i <= maxAmountSell_i` where `componentAmountSold_i = balanceBefore(components[i]) - balanceAfter(components[i])`, and `_fillQuote` does `swapTarget.call(quote)`. Because `_swaps.length` is caller-controlled and a quote can call `AllowanceHolder.exec(operator, token, amount, target, data)`, the quote can transfer any token the router has approved to AllowanceHolder — while the checked component delta remains 0 (`<= maxAmountSell`) and `minOutputReceive = 0`. `AllowanceHolder` sets an ephemeral allowance for `operator` over `msg.sender`'s (the router's) tokens and invokes attacker `target`; the callback calls `AllowanceHolder.transferFrom(token, router, attacker, routerBalance)`. The router's existing `type(uint256).max` allowances to AllowanceHolder (read live for every token: `115792089237316195423570985008687907853269984665640564039457584007913129639935`) make the pull succeed.
- **Live state reads (raw in `evidence/vingt_live_state.json`):** At Arb pin 536381000 and BSC pin 141276100, `swapTarget()` = AllowanceHolder; router code hashes match above; router ERC20 balances are exactly the dossier values; all tracked allowances to AllowanceHolder are max; native ETH balances of both routers are `0`. SetToken component lists and BasicIssuanceModule addresses match the dossier (`Arb BASIC 0xf376…dfA1`, `BSC BASIC 0x375b…4B16`).
- **Fork verification (fresh pins):** `evidence/VingtFresh.t.sol` + `evidence/fork_arb_drain.log` `[PASS] testArbDrainAll()` gas 2,346,825 at Arb pin 536391669 (balances drained: USDC 221492, WBTC 28, ARB 122,754,793,083,177,044; router residual <=20 wei) and `evidence/fork_bsc_drain.log` `[PASS] testBscDrainAll()` gas 5,177,960 at BSC pin 141283292 (all six tokens drained). The test sources 1 wei of each component from the SetToken's own backing via `vm.prank` as **test setup only**; an attacker acquires 1 wei components externally for <$0.001 (or sources from own balance/DEX) as described in §5.
- **Path still reachable?** Yes: immutable deployed bytecode, no pause/role gate on `redeemExactSetForToken` beyond `isValidModule` (BasicIssuanceModule is whitelisted in Set Controller), residual balances live, max allowances live. No upgrade/proxy observed (codehash stable throughout capture).
- **Dossier difference table:**

| Item | Dossier claim (Arb 536067415 / BSC 141081292, 2026-12-23) | Fresh live observation (Arb 536381000 / BSC 141276100; fork 536391669 / 141283292) | Difference / assessment |
|---|---:|---:|---|
| Router addresses / `swapTarget` | Arb `0x72A4…`, BSC `0x0d09…`; AllowanceHolder | same addresses; `swapTarget` AllowanceHolder live | unchanged |
| Router balances | Arb USDC 221,492 / WBTC 28 / ARB 122,754,793,083,177,044; BSC six tokens as tabled | exactly identical raw balances at fresh pins and fork pins | unchanged |
| Router allowances to AllowanceHolder | max | max (`type(uint256).max`) for all tracked tokens | unchanged |
| Gross USD | ~$2.72 (Arb $0.2478 + BSC $2.4770) | **$2.7474** (Arb $0.2480 + BSC $2.4994) | +$0.027 price marks only; balances identical |
| Gas cost | "300k–1M per drain; <$0.10 total" | fork gas 2,346,825 Arb + 5,177,960 BSC; at live gas 0.020034 gwei Arb / 0.05 gwei BSC + 1M deploy/approval buffer + Arb L1 data est ≈ **$0.245** | dossier underestimated gas ~2.5×; still tiny |
| Net after gas | ~$2.6 positive | on-chain ~$2.53; all-in after CEX funding/exit fees **$2.0748** | dossier omitted CEX/bridge fixed fees |
| Max/net verdict | EXTRACTABLE HIGH; ~$2.6 net | **NO-GO**: gross $2.7474 and net $2.0748 both < $5 threshold | economic threshold, not bug false-positive |
| Old BSC router residual | ~$6.05 locked (legacy proxy zero impls) | **$6.7094 locked** (USDT 2.4190, USDC 0.09294, DAI 0.09839, WBNB 0.000045, ETH 0.0008638, BTCB 0.00004337 + 0.001 BNB); legacy proxy 0xDef1 returns 0 for transformERC20/sellToUniswap/sellToPancakeSwap/multicall/bootstrap/migrate and transformERC20 call reverts (`testOldBscDead` PASS) | value mark higher, still non-realizable |
| Post-PoC residual | "router balances 0 for all three" | exploit leaves 1-wei redemption dust per component (<=20 wei), attacker receives full pre-existing balances | immaterial difference |
| Dossier pin codehash | not stated | live codehash recorded; historical state at dossier pin not served by free archive (Arb/BSC miss trie) | `UNVERIFIED` historical-only; fresh codehash and fork behavior match verified source |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Arbitrum:** Primary **Across V3 SpokePool** Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Arbitrum `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A`, native ETH, live quote for 0.005 ETH: fee `0.004963339655650 ETH` ($7.65) because fixed relay gas dominates tiny notional; ~2s; `isAmountTooLow=false`. Fallback canonical Arbitrum Delayed Inbox `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAB3f` (L1→L2 ~10 min, L2→L1 challenge ~7d) or **Binance CEX**: ETH deposit from Ethereum gas $0.0036; withdraw ETH on Arbitrum min `0.0003 ETH` ($0.4624), fee `0.00005 ETH` ($0.0771), enabled, 1 conf. Gas token = native ETH.
- **ETH → BSC:** Primary **Across WETH** route (ETH/WETH `0xC02a…6Cc2` → Binance-Peg ETH `0x2170Ed0880ac9A755fd29B2688956BD959F933F8`, `allowUnmatchedDecimals=true`), live quote 0.005 ETH fee `0.002222707959089 ETH` ($3.43), ~2s. Fallback **Binance CEX**: buy BNB, withdraw BNB on BSC min `0.0001 BNB` ($0.0458), fee `0.00001 BNB` ($0.0046), enabled; or BSC Token Hub `0x0000000000000000000000000000000000001004` (code 8,309 B). Gas token = BNB.
- **Arbitrum → ETH:** Primary **Across** Arbitrum `0xe35e…5f2A` → Ethereum `0x5c7B…35C5`; live 2 USDC quote fee `0.027426 USDC` (~1.37%), ~7s. Fallback canonical Arb bridge (~7d) or Binance: deposit USDC Arbitrum (min 30 conf, deposit enabled), trade to ETH, withdraw ETH on Ethereum min `0.001 ETH` ($1.54), fee `0.00015 ETH` ($0.2312), enabled. DEX exit: USDC/USDT/WETH/WBTC/ARB pools all >$1.2M top-pair liquidity (`evidence/prices_exit_liquidity.json`); swap 0.3% fee = $0.0007 on Arb leg.
- **BSC → ETH:** Primary **Across** BSC `0x4e8E101924eDE233C13e2D8622DC8aED2872d505` → Ethereum `0x5c7B…35C5`; live 2.5 BSC-USDC (18 dp) → Ethereum USDC quote fee `0.025362 USDC` (~1.01%), ~8s, `allowUnmatchedDecimals=true`. Fallback Binance: deposit USDC/USDT BEP20 free, trade to ETH (0.1%), withdraw ETH on Ethereum fee `0.00015 ETH` ($0.2312), min `0.001 ETH` ($1.54); or BSC Token Hub. DEX exit: BSC USDT/USDC/DAI/WBNB/ETH/BTCB top pools $1.48M–$35.8M; 0.3% fee ≈ $0.0075.
- **Gas-token acquisition:** ETH on Arbitrum and BNB on BSC as above. Funding fees included in §5 calculations; surplus minimum withdrawals remain owned by the wallet (not consumed).
- **Net repatriated value:** gross $2.7474 − $0.245 gas/L1 buffer − $0.0082 DEX fees − $0.0036 ETH deposit gas − $0.0771 ETH-Arb withdraw fee − $0.0046 BNB-BSC withdraw fee − $0.05 component sourcing gas − $0.0027 CEX trade fee − $0.2312 ETH-Ethereum withdraw fee = **$2.0748**. Even ignoring all bridge/CEX costs, on-chain net ≈ $2.53, still <$5.

## 3. Private mempool / front-running

- **Arbitrum One (EVM, chain 42161):** No canonical private mempool; transactions are ordered by the centralized sequencer in arrival order and the sequencer feed is public. Exact route: submit through `https://arb1.arbitrum.io/rpc` (direct sequencer RPC) or a private relay such as bloXroute/Merkle if configured (paid/UNVERIFIED); no Flashbots Protect/MEV Blocker on Arbitrum. Copycat analysis: the exploit calldata is self-contained and visible once sequenced; a watcher could replay it, but the first successful tx drains the router residuals and later replays revert/transfer ~0. Single atomic transaction per chain; use direct sequencer connection to minimize propagation gap.
- **BSC (EVM, chain 56):** Public validator mempool; no canonical private mempool. Use a private RPC/relay (bloXroute/NodeReal/Merkle private tx, paid/UNVERIFIED) or direct validator submission if available; never submit to public mempool if a real attempt were made. Copycat risk is HIGH on public mempool because calldata reveals the exact quote; private submission + atomic tx is the mitigation. Because the profit is <$5, no live submission is recommended.
- **Worst-case MEV loss:** gas/helper deployment (~$0.25) and 1-wei component dust; front-run copycat can deny the $2.75 residual, worst-case all-in loss remains funding/gas ≈ $0.60.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / fee / liquidity (live at pin) | Result / exact math |
|---|---|---|
| 1. Atomic flashloan of required asset | Required asset is **1 wei of each SetToken component** (not the stolen residual, which sits in the router). Arbitrum Aave V3 Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD` premium `FLASHLOAN_PREMIUM_TOTAL=5` (5 bps); live aToken underlying liquidity: USDC 19,410,825.40, WBTC 3,665.91298657, WETH 14,853.256590528008, ARB 17,173,802.64, USDT 9,635,056.65, DAI 341,604.57. Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` fee 0%; Vault balances USDC 6,969.268552, WBTC 2.91277754, WETH 107.356680, ARB 45,131.9145, USDT 67,983.104573, DAI 38,150.7906. BSC Aave V3 Pool `0x6807dc923806fE8Fd134338EABCA509979a7e0cB` premium 5 bps; aToken liquidity USDT 26,434,678.66, USDC 3,672,506.81, WBNB 124,832.19, ETH 6,008.84, BTCB 1,123.48, DAI 0. Balancer Vault BSC: USDT 500,461 wei, USDC 14.19005086, WBNB 0.000435287, ETH 16 wei, DAI 0, BTCB 0. | **Technically available for 1 wei components on Aave (all except BSC DAI) and partially Ballancer; fee on 1 wei is 0-1 wei (on 1 USDC, 5 bps = 500 units = $0.0005; Balancer 0). However borrowing components does not cleanly repay:** issuing 1 wei SetToken deposits components into the SetToken; redeem moves 1 wei of each to the router; each quote index can recover at most 1 wei of its checked component, while the same array slot is needed to drain the residual, leaving at least one component 1-wei un-recovered in the router (loss <$0.001). Extra gas for flashloan > cost of owning 1 wei components. **Unnecessary/dominated.** |
| 2. Acquisition-only flashloan | Borrow 1 USDC (or 0.0001 WETH) from Aave/Balancer, swap/bridge to 1 wei components, repay from exit proceeds same tx. Live liquidity/lender fees as row 1. | Feasible in principle (5 bps on 1 USDC = $0.0005), but component value is <$0.001 (1 wei WBTC = $0.0004837, USDC 1 wei = $0.000001, others <$1e-12); flashloan fee + approval/wrap gas (~$0.02+) exceeds buying dust directly and reduces net. **Unnecessary.** |
| 3. LP / receipt / PT token flashloan | No LP/receipt/PT token is used by this path; SetToken components are standard ERC20s and the 1-wei issue/redeem is through BasicIssuanceModule. | **Not applicable**; no LP/PT/receipt token exists to borrow for this exploit; sourcing 1 wei SetToken from a holder/DEX also requires gas and is not needed because issuance is permissionless. |
| 4. Flashloan + collateralized loop | No leverage/loop; router residual is finite one-shot state. | **Not feasible/not useful**: borrowing 1 wei components or USDC against collateral costs more than dust; no repeatable loop because after one drain router balances are ~1-20 wei dust; borrowing to loop adds fee/gas and cannot increase extractable residual above $2.7474 gross. |
| 5. Cross-chain / non-atomic substitute | Two independent chain exploits (Arb + BSC); no atomic cross-chain tx needed. Funding via Across/CEX per §2. | **Best non-atomic route = own capital** ~$0.60 (or ~$0.24 already-funded on-chain); flashloan cannot span chains; separate chain txs are non-atomic but independent. |
| **Final determination** | **Unnecessary** — working capital is dust and below $500; Aave V3/Balancer V2 liquidity is live for all meaningful components except BSC DAI (aToken=0, Balancer=0), where 1 wei DAI must be sourced on DEX/own balance for ~$0.000001. | `flashloan_feasible=false` (not needed; only component dust), `flashloan_provider="none needed — component dust; Aave V3/Balancer V2 live but unnecessary"`, `flashloan_fee_usd=0` (fee on 1 wei rounds to 0-1 wei; on 1 USDC 5 bps = $0.0005). |

## 5. Minimum capital and loopability

- **All-in minimum capital from ETH treasury:** Binance ETH withdrawal minimum on Arbitrum `0.0003 ETH` ($0.4624) + fee `0.00005 ETH` ($0.0771); BNB on BSC minimum `0.0001 BNB` ($0.0458) + fee `0.00001 BNB` ($0.0046); Ethereum deposit gas $0.0036; component dust/approval working ~$0.01 → **≈$0.60**. Surplus minimum withdrawals stay in the wallet and are not lost.
- **On-chain working capital already funded:** conservative gas buffer $0.245 + component dust <$0.001 → **≈$0.25**. Fits the **$500** budget with ~$499 headroom; no shortfall.
- **Loopability:** **not loopable**. Router residual balances are finite and after one drain become 1-20 wei redemption dust; second attempt yields ~$0.00. Both chains are one independent pass each (Arb 3 tokens, BSC 6 tokens); `loops=0` repeatable loops, `loopable=false`. Binding constraint = finite residual balances (~$2.75 gross) and sub-$5 economics, not capital or flashloanability. Stop condition: router balances ≤20 wei or net < gas.

## 6. Maximum profit and siblings

- **Optimized size:** drain all residual balances on both new routers; no price impact (pool liquidity > $1.2M/token vs <$1 sale). Gross:
  - Arbitrum: USDC 0.221492×$0.999800=$0.221448; WBTC 0.00000028×$48,366.115=$0.013543; ARB 0.122754793083177044×$0.105996=$0.013012 → **$0.2480**.
  - BSC: USDT 0.749597398690208136×$0.999498=$0.749221; USDC 0.205360105346901125×$0.999745=$0.205308; DAI 0.198269414663273290×$1.001869=$0.198640; WBNB 0.001786893596544581×$457.5565=$0.8176; ETH 0.000126561532771145×$1,539.959=$0.1949; BTCB 0.000006902349772610×$48,353.05=$0.3338 → **$2.4994**.
  - Total **$2.7474** gross; all-in net **$2.0748**; `max_profit_usd=2.7474` (gross live mark).
- **Sibling / duplicate table:**

| Target | Chain | Address | Balance / TVL | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| **Vingt new ExchangeIssuanceZeroEx** | Arbitrum | `0x72A476AB4085228F31562210E9B28D5C21Cb4d2E` | USDC 0.221492, WBTC 28 sat, ARB 0.122755 | $0.2480 gross | **Live**; fork `testArbDrainAll` PASS; codehash `0xf0af…815c` |
| **Vingt new ExchangeIssuanceZeroEx** | BSC | `0x0d098EA275531eB2C4d82773A48C31524e035E3B` | six tokens = $2.4994 | $2.4994 gross | **Live**; fork `testBscDrainAll` PASS; codehash `0x3406…f925` |
| Vingt old router | BSC | `0xaa8BfcB1Bc18F0710699ba6852f1F91379266216` | $6.7094 locked (USDT 2.4190, USDC 0.09294, DAI 0.09839, WBNB/ETH/BTCB + 0.001 BNB) | $0 | Non-realizable: legacy proxy `0xDef1…25EfF` `getFunctionImplementation`=0 for transformERC20/sellToUniswap/sellToPancakeSwap/multicall/bootstrap/migrate; call reverts; fork `testOldBscDead` PASS |
| Vingt old router | Arbitrum | `0x4f90E3AE9492679C31ac72b51b258A62D3c22a8c` | 0 tracked tokens; 0 ETH | $0 | checked in `vingt_live_state.json` |
| FlashMintLeveragedExtended / BatchFlashMint | Arb/BSC | `0xB861…0dC`, `0x7f17…2cB9`, `0xdBB2…F36d` | 0 tracked tokens / 0 ETH | $0 | live balances zero |
| Other Vingt deployments | other chains | none | — | $0 | Vingt `/adapter.js` + DefiLlama only Arbitrum/BSC; dossier artifact `codehash_clusters.json` all mapped; no other chain deployment found |
| Other EX dossiers | all | pocs/INDEX.csv | — | 0 duplicate | grep Vingt/AllowanceHolder/EX-158 only this dossier |

- **Caps:** live router residual balances (finite); DEX exit depth not a cap; owner sweep/upgrade is sole state risk; campaign $5 threshold is decisive.

## 7. Timing, locks and maturity

- **Best execution window:** any block while residual balances and max allowances remain; permissionless, no victim/keeper/oracle gate; one-shot per chain. Do both chains independently in one session.
- **Locks >24 h:** none; `lockPeriod=0` equivalently no time gate. `maturity_days=0`, `maturity_date=""`. Dated calendar: T0 approvals/drain Arb (~30s); T0+same day drain BSC (~30s); then DEX→CEX exit (~30–60 min including Ethereum withdrawal). Owner sweep can zero value at any time; re-read balances immediately before each tx.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: router upgraded/swept by owner, pause/hidden guard | L | H | Preflight codehash, swapTarget, live balances/allowances; abort on mismatch | Owner can `withdrawTokens` any time, zeroing value |
| Smart contract: AllowanceHolder behavior/interface change or helper callback rejected | L | M | Live state confirms AllowanceHolder code 1,009 B; fork test executes exact callback; abort if swapTarget/code changes | Unknown future 0x upgrade unlikely at immutable `swapTarget` |
| Market: token depeg/slippage | L | L | All assets major stables/WETH/WBTC/ARB/BNB; pools >$1.2M; tiny size; value marked from DefiLlama but could move few % | Not decisive vs <$5 cap |
| Execution: L1 gas spike/L1 data fee, RPC failure, helper deploy failure | L | L | 1M-gas buffer included ($0.245); atomic per chain; retry; no borrow/lock | Gas sunk ~$0.25 worst case |
| MEV/copycat/front-run on public mempool | H if public | H to profit | Private/direct sequencer RPC, single atomic tx; BSC private relay; no victim; copycat drains first otherwise | Residual $2.75 can be stolen; not a loss of principal |
| Bridge/repatriation: min withdrawal/fee > profit, CEX outage | H (fixed fees) | M | Include live Across/Binance quotes; keep tokens on target chain if needed; fallback canonical bridge/CEX | $0.60 funding/exit fees; net ~$2.07 on-chain/Cex route; <$5 either way |
| Regulatory/legal: sanctions/KYC, CEX freeze, DeFi access | L | M | Permissionless contract calls; use lawful self-custody wallet; no anonymity claim | CEX may freeze/deny withdrawal; keep on-chain if so |
| Counterparty/admin: Vingt owner sweeps, admin keys, upgradeability | M | H | Preflight live balances just before tx; no counterparty needed for exploit | Sweep zeroes opportunity; no funds at risk beyond gas |
| Token behavior: nonstandard ERC20 transfer/blacklist (USDC/USDT) | L | L | All tokens standard on Arbitrum/BSC; fork tests succeed; tiny amounts | Could block specific address |
| Economic: profit below $5 threshold | H | H | Documented NO-GO; complete package for audit only; run.sh requires explicit NO-GO acknowledgements | **Decisive NO-GO** |

- **Worst-case loss:** if funding from ETH treasury and attempting both chains, ~$0.60 of CEX withdrawal fees/gas + Ethereum deposit gas; if a copycat front-runs, principal gas lost ~$0.25 and residual $2.75 goes to copycat. No flashloan/collateral/locked principal; loss bounded by ~$0.60.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh` (dry-run default, preflight chain id/codehash/swapTarget/residuals, double confirmation, component balance checks), `broadcast/submit.sh` (delegates to `run.sh --broadcast`), `broadcast/foundry.toml`, `broadcast/src/VingtDrainer.sol` (`attackArb()`, `attackBsc()`, callback, sweep), `broadcast/script/EX158Attack.s.sol` (DRY_RUN=1 default, env-only key/RPC), `broadcast/unsigned_txs.json`, `broadcast/calldata.txt`.
- **Commands (copy-paste):**
  - Dry-run Arb: `CHAIN=arbitrum RPC_URL="https://arb1.arbitrum.io/rpc" ./broadcast/run.sh --dry-run`
  - Dry-run BSC: `CHAIN=bsc RPC_URL="https://bsc-rpc.publicnode.com" ./broadcast/run.sh --dry-run`
  - Broadcast (NOT recommended / NO-GO): `export PRIVATE_KEY="<key-from-env>"; export CONFIRM_BROADCAST="YES_I_UNDERSTAND_EX158_NO_GO"; export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_SUB5_USD_EX158_NO_GO"; CHAIN=bsc RPC_URL="$RPC_URL" ./broadcast/run.sh --broadcast`
- **Preflight / expected output:** prints chain id, latest block, router codehash, swapTarget, 3/6 raw token balances; aborts on codehash/swapTarget mismatch, all residual zero, missing confirmation, sender zero gas or <1 wei any component. Dry-run logs: `evidence/broadcast_dryrun_arb.log`, `evidence/broadcast_dryrun_bsc.log`; gate abort: `evidence/broadcast_gate_abort.log` (`ABORT: set CONFIRM_BROADCAST=...`).
- **Simulation/fork evidence:** `evidence/VingtFresh.t.sol` fork PASS at Arb 536391669 / BSC 141283292 (`fork_arb_drain.log`, `fork_bsc_drain.log`) and old-router negative control (`fork_old_bsc_dead.log`). **No broadcast performed.**
- **Private-mempool submission command:** Arbitrum: submit via `RPC_URL=https://arb1.arbitrum.io/rpc` (direct sequencer) or private relay `BROADCAST_RPC_URL=<private>`; BSC: `BROADCAST_RPC_URL=<bloXroute/NodeReal/Merkle private endpoint>`; no canonical private mempool on either. Use `./broadcast/submit.sh` with env; do not use public BSC mempool for live.
- **Rollback/exit plan:** after helper deploy, if a drain reverts, retry remaining components; `sweep(token)` recovers dust held by helper; approvals unlimited—revoke via `approve(helper,0)` after; no state rollback possible once router balance drained; if first chain succeeds and second fails, swap first-chain proceeds to USDC via Uniswap V3 and exit or hold.

## 10. Verdict and reasoning

- **NO-GO — category `no_go`.** The vulnerability is confirmed live and fork-executed on both chains, but optimized gross value is only **$2.7474** and all-in net is **$2.0748** (even pre-CEX on-chain net ~$2.53), both below the campaign's **$5** GO floor; it is a one-shot residual sweep with no loop.
- **Decisive blockers:** (1) live extractable gross $2.7474 < $5 (binding economic threshold); (2) net after all-in gas/DEX/funding/exit fees $2.0748 < $5; (3) one-shot residual state, no loop to scale; (4) old BSC router $6.71 sibling locked by dead legacy 0x proxy (non-realizable); (5) component dust/path is real but cannot be scaled beyond router balances.
- **What would flip the verdict:** router residual balances growing above ~$5.50–$6.00 gross (e.g., new deposits/accruals) while codehash/AllowanceHolder unchanged, or a new Vingt/Set Protocol router on another chain holding >$5 residual with AllowanceHolder max approval; then rerun preflight + fork and fund ~$1 gas. Also if campaign threshold changed below $2 (not the case).
- **Residual caveats parent must know:** historical state/codehash at dossier pins not served by public RPC archive (fresh state/fork pins cover it; values match dossier raw balances); old BSC locked value depends on prices (~$6.71) and is excluded because legacy proxy has zero tested implementations; other protocols' routers with AllowanceHolder were not exhaustively enumerated; CEX fees from public endpoint not account-specific; no broadcast.

## 11. Evidence index

| File | Contents |
|---|---|
| `evidence/vingt_live_state.json` | Raw live reads at Arb 536381000 / BSC 141276100: block headers, chain ids, router/old router/AllowanceHolder/legacy proxy code bytes + keccak, `swapTarget`, `WETH`, `setController`, `owner`, all token balances/allowances, legacy proxy `getFunctionImplementation` selectors |
| `evidence/fork_pin_state.json` | Fork pin headers and balances for Arb 536391669 / BSC 141283292; note Arb RPC pruned after test |
| `evidence/VingtFresh.t.sol` | Independent no-dependency fork test: Arb + BSC full drain, old BSC router negative control |
| `evidence/fork_arb_drain.log` / `fork_bsc_drain.log` / `fork_old_bsc_dead.log` | Fork PASS logs, exact drained raw amounts, gas 2,346,825 Arb / 5,177,960 BSC; old router impl zeros + transformERC20 revert + onlyOwner withdraw revert |
| `evidence/provider_liquidity.json` | Aave V3 pools/premiums, aToken underlying liquidity, Balancer V2 Vault token balances + 0% fee at provider pins 536392730 / 141283636 |
| `evidence/prices_exit_liquidity.json` | Live DefiLlama prices (timestamp ~1798145498), gas/basefee/block at all chains, DexScreener top pools per token with liquidity USD + fee tiers, Binance public network withdrawal fees/minima |
| `evidence/bridge_routes.json` | Live Across suggested-fees quotes (ETH↔Arb/BSC/Poly), contract addresses/code sizes, routes/fallbacks |
| `evidence/legacy_old_router_dead.json` | Old BSC router residual $6.7094 table and zero-implementation proof summary |
| `evidence/calculations.json` | Exact balances, prices, gas, CEX fees, gross $2.7474, costs $0.6726, net $2.0748, min capital $0.6034 |
| `evidence/broadcast_dryrun_arb.log` / `broadcast_dryrun_bsc.log` / `broadcast_gate_abort.log` | Dry-run preflight outputs (current latest block, live balances) and missing-confirmation abort; no broadcast |

**UNVERIFIED blockers/caveats:** (1) Historical codehash/state at dossier pins 536067415/141081292 could not be served by free archive RPCs (missing trie); fresh pins and fork behavior confirm live code/balances equal dossier values. (2) Unknown future/undiscovered selectors on legacy BSC 0x proxy beyond tested implementations: all known token-moving selectors return 0 and transformERC20 call reverts; old router $6.71 is excluded as non-realizable, not counted. (3) Exhaustive discovery of other protocols' AllowanceHolder routers not performed. (4) Across quote is API estimate; on-chain bridge execution could differ; CEX minimum/fee from public API not account-specific. (5) L1 data fee on Arbitrum estimated conservatively $0.05; actual tx calldata not broadcast. (6) No transaction was signed, approved, transferred or broadcast; all tests on local forks.
