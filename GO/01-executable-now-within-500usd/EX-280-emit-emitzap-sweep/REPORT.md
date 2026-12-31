# EX-280 — EMIT (EmitZap stranded-balance sweep) — PulseChain

**Verdict:** GO · **Category:** executable_within_budget
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:37:45Z / PulseChain block 28435178 (`0xa8ffaaef…571f5`)
**Dossier:** `extractables/executable_now/EX-280-emit-emitzap-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`EmitZap.zap(poolId)` at `0x61BAc6bad7c863A4C10f85950fAc7Dc2A7C51eEF` uses its **entire stranded token balances** as `addLiquidity` inputs and credits the resulting LP to `msg.sender` via `EMISSIONS.depositOnBehalfOf`. The dossier demonstrated only the single pool-10 vPLS/WPLS sweep (~$4.83) and noted other pools in prose without computing them. I re-derived the deployed code, live state, and all 95 EMISSIONS pools at fresh block 28435178, and built/fork-tested an optimized multi-pool sweep (`broadcast/src/EmitSweeper.sol`).

**Live fork-verified full sweep: net +11,044,245.2065 WPLS = $54.79 before target gas/bridge, or expected net now $54.25 after all target-chain gas, PulseX funding/return swaps, 0.3% WETH bridge-out fee and Ethereum L1 gas.** Minimum all-in capital is **$27.76** (working capital 5.0856M PLS = $25.23; official bridge minimum 0.018 ETH = $27.66), far under the $500 budget. One-shot finite sweep (not loopable; no maturity gate); execute atomically in 8 guarded transactions. **GO / executable_within_budget.**

## 1. Dossier re-derivation against live state

- **Chain/addresses:** PulseChain chainId 369. EmitZap `0x61BAc6bad7c863A4C10f85950fAc7Dc2A7C51eEF` = 4,623 bytes, keccak `0x5497295c4ad51b4bb94d3226eb55a38d2409c55f887c1a6147be513c32ba0b3a` — identical to dossier codehash. EMISSIONS `0x7Cc0a0ca2f9346AceAdd5110cfa15C4FA12f9251` = 16,684 B / `0xfa3a35…f3e4`; EMIT `0x32fB5663619A657839A80133994E45c5e5cDf427` = 10,042 B / `0xfc47a5…3542`; router `0x165C3410fC91EF562C50559f7d2289fEbed552d9` 21,961 B; factory `0x29eA7545DEf87022BAdc76323F373EA1e707C523` 14,151 B. Zap config: `emissionsContract=0x7Cc0…`, `router=0x165C…`, `wpls=0xA1077a…`, `owner=0xb8386e00b81281fafed09bda6ac490a1dcf548d1` (admin only; exploit needs no role). Not paused/upgradable; code unchanged.
- **Fresh pin:** block 28435178, hash `0xa8ffaaef1b0925a5f64c78175acd9ae60bdaf808bee59933b4ac1c750ce571f5`, timestamp 1798594665 (2026-12-30T01:37:45Z). All reward/pool reads in `evidence/rpc_state.json`, 95 pools in `evidence/pools_pin.json`.
- **Bug path (deployed code `0x61BAC6…sol`):** lines 68–79 read `balanceToken0 = IERC20(token0).balanceOf(address(this))` and `balanceToken1 = IERC20(token1).balanceOf(address(this))`, pass both whole-contract balances to `router.addLiquidity(token0,token1,balanceToken0,balanceToken1,0,0,address(this),block.timestamp+120)`, measure `newBalanceLPInSystem - previousBalanceLPinSystem`, approve `EMISSIONS`, and call `depositOnBehalfOf(poolId, amountLPAdded, feeAddress, msg.sender)`. Any unprivileged caller chooses any current EMISSIONS pool whose LP token equals the PulseX V2 router pair and receives all LP minted from Zap's pre-existing token balances. No role, allowlist, signature, oracle or victim tx. `zap` requires `msg.value > 0` (we use 1e15–1000e18 PLS for dust/token-decimal reasons).
- **Live stranded balances at pin:** Blockscout returns 40 non-zero ERC20 balances; every single one was re-read via `eth_call balanceOf(Zap)` at block 28435178 and saved in `evidence/rpc_state.json`. 32 tokens are reachable via current EMISSIONS pools (27 EMIT-paired + 5 tokens through 4 WPLS-paired pools: pool 10 vPLS/WPLS, 27 ISLAND/WPLS, 52 RHINO/WPLS, 81 IMPLS/WPLS; vPLS/WPLS captures both vPLS and WPLS). Top reachable balances: WETH 0.014647857 (`14,647,856,750,286,778` wei), WBTC(from Ethereum) 0.00018303 (`18,303` sats), GEL 730,628.02, WPLS 682,432.81, PRVX 107,642.90, PCOCK 222.1325, ACTR 12,722.985, INC 14.4944, PLSX 775,173.93, vPLS 405,670.98, HEX 1,992.0143, PLSB 158.8811, TruFarm 35.0336, TETRAp 295,331.01, PULSERA 233,912.41, YEP 156,383.38, pTGC 26,869.76, VOX 1,348.20, WBTC(0x2260 fork copy) 0.0039934, DAI 0.46057, INDIKIN 6,410,156.5 (9dp), IMPLS 23.8488, RHINO 1,333.78, VETS 33.080, SOLIDX 0.5306, SURF 957.07, VOUCH 2,126.82, UFO(0x4565) 1,461,285.7, DE-DY 25,075.19, YIELD 0.07887, FARM 0.002791, ISLAND 8.7906. Unreachable: UFO `0x49eD…` 1,426,954.09 (~$4.826, no EMISSIONS pool includes it), RHPEPE 369 (~$0.0099), VDO 10 (~$0.0033), MOST 0.2586 (~$0.00065), 4 zero-priced spam tokens.
- **Pools:** current EMISSIONS `poolLength=95`; 91 router-pair matches; pools 3,4,6,13 use PulseX V1 pairs (`isRouterPair=false`) and would strand LP, so our sweep skips them. Pool 10 deposit/withdraw fees 100/100 bps; pool 81 fees 100/100; all 27 EMIT pools used have 0/0 fees. 27 emit pools all verified runtime `token0/token1`, reserves, and router pair in `evidence/pools_pin.json`.
- **Fork proof:** `evidence/emit_fork_sequence.log` (Foundry fork at block 28435178, harness `evidence/emit_fork_harness.t.sol`): full sequence passed, 53,011,340 gas, net `11,044,245,206,531,282,714,554,701` WPLS. `broadcast/script/Sweep.s.sol` local dry-run at the same pin (`evidence/broadcast_dryrun.log`) passed with net `11,043,966,591,127,934,231,731,737` PLS (0.003% difference from RHINO sweep buffer). Both include real token transfers/approvals/removals/sales on the fork; no mocks or `vm.store`.
- **Dossier differences:**

| Claim | Dossier (pin 28419072) | Live (pin 28435178) | Reconciliation |
|---|---|---|---|
| WETH in Zap | 14,568,083,612,769,649 wei | 14,647,856,750,286,778 wei | +79,773,137,517,129 wei ongoing zap leftovers; slightly increases profit |
| PLSX in Zap | 775,173,813,946,162,813,328,112 | 775,173,929,035,228,285,720,221 | +115,089,065,472,392,109 wei; fresh pin used |
| Token count | 34 ERC-20 balances | 40 non-zero ERC20 balances | 6 additional small/spam tokens; all cited 12 verified at dossier pin too |
| Max profit | ~$4.83 per pool-10 call | $54.79 pre-bridge ($54.25 after all costs) | Dossier only computed pool 10; pool 86 WETH ($21.6 realized), pool 71 WBTC ($8.39), GEL ($4.25), PRVX/PCOCK/ACTR/INC/PLSX/... are capturable by pre-funding EMIT; ~11× understatement |
| Pool-10 amounts | 397,598.130077 vPLS / 490,554.374250 WPLS | 397,598.130075 vPLS / 492,842.987541 WPLS removed; sold vPLS for 491,148.976855 WPLS, total 983,991.964395 WPLS ($4.88) | Pair reserves moved slightly; same bug; fork output authoritative |
| Old EmitZaps | only 0x61BA non-zero | 0xB66C… and 0xD74a… hold 0 WPLS/WETH/WBTC/vPLS | matches |
| Inaccessible UFO `0x49eD` | not flagged | $4.826 marked value but no EMISSIONS pool includes token | excluded from max; confirmed over all 95 pools |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> PulseChain:** official OmniBridge. Ethereum token mediator proxy `0x1715a3E4A142d8b698131108995174F37aEBA10D` (1,222 B, keccak `0xbc28aa…2256`), PLS mediator `0xe20E337DB2a00b1C37139c873B92a0AAd3F468bF` (1,222 B), AMB `0xd0764FAe29E0a6a96fF685f71CfC685456D5636c`; PulseChain mediators `0x4fD0aaa7506f3d9cB8274bdB946Ec42A1b8751Ef` / `0x0e18d0d556b652794EF12Bf68B2dC857EF5f3996` and AMB `0x6ef79FD6f9f840264332884240539Ed7A2dA8b2b` (code probes in `evidence/bridge_and_private.json`). Published fee schedule (docs fetched 2026-12-30): **0% into PulseChain**, **0.30% out**, wait 65 blocks (~13 min + validator signatures), minimum **0.018 ETH** for ETH/WETH (~$27.66) or **50,000 WPLS** (~$0.25) for WPLS→PLS. Funding 0.018 ETH yields bridged WETH `0x02DcdD…` on PulseChain; swap needed portion (~$25.2) to WPLS/PLS on PulseX (0.2% fee ≈ $0.05, negligible price impact on $490k WETH/WPLS pool). **Fallback:** PulseSwap/Hyperlane USDC route, Liberty Swap, or CEX.
- **PulseChain -> ETH (profit repatriation):** swap profit WPLS/PLS to bridged WETH `0x02DcdD…` on PulseX (0.2% ≈ $0.11 on $54.8), send WETH to PulseChain token mediator `0x4fD0aaa…` (0.30% fee ≈ $0.164), wait ~65 PulseChain blocks (~11–15 min), claim WETH on Ethereum via `0x1715a3…` (≈200k L1 gas at 0.0854 gwei ≈ $0.026), unwrap WETH to ETH. 0.018 WETH minimum is met by the ~$54 profit. **Net repatriated after all bridge/swap/L1 costs:** ~**$54.25** (0.018 ETH principal is recovered in the profit). **Fallback:** swap to USDC and bridge via PulseSwap/Hyperlane or CEX; WPLS mediator `0xe20E…` min 50,000 WPLS. Failure modes: upgradeable bridge admin keys/5-of-8 validators, delay, wrapped-asset risk; a live bridge API quote is UNVERIFIED but fee is 0.3% (~$0.16), immaterial to the $54.25 net.
- **Gas-token acquisition:** bridged WETH is swapped to WPLS on PulseX then `WPLS.withdraw` gives native PLS needed for `msg.value` and gas (~33.6k PLS ≈ $0.17); pure PLS can also be purchased on PulseX or received via the PLS mediator from Ethereum WPLS.

## 3. Private mempool / front-running

- **Exact route:** PulseChain has no Flashbots Protect (Ethereum mainnet/testnets only). A PulseChain MEV-Boost v1.9 fork exists (`atlasbuilderxyz/mev-boost`), and **BlockFerret** exposes a private PulseChain RPC **`https://rpc.blockferret.win`** (chainId 369, no API key) that accepts signed txs and forwards them privately through the Vouch Orderflow Hub to participating builders; reads/simulations normally use public RPC. Broadcast command: `forge script script/Sweep.s.sol:Sweep --rpc-url https://rpc.blockferret.win --broadcast` (or `cast send --private-key $PRIVATE_KEY --rpc-url https://rpc.blockferret.win ...`), with env vars only. Fallback: own full node / direct validator RPC; never public mempool.
- **Copycat analysis:** `zap(poolId)` is permissionless and calldata is copyable; a searcher seeing your tx could replicate the same pools. `EmitSweeper` batches are `onlyOwner` atomic txs (8 txs, each < 45M gas), so the attacker cannot steal funds already inside `EmitSweeper`; they can only drain Zap first. Worst case if front-run: loses gas (~$0.006/tx) plus ~$3.8 EMIT buy/sell spread on the 5.05M PLS working capital, recoverable via `finalize([])`; max total worst-case loss ~$4.0, not principal. Prefer BlockFerret/private submission and execute promptly after funding.

## 4. Flashloan feasibility

1. **Hypothesis 1 — atomic flashloan of required asset:** not required. Native PulseChain assets used are PLS/WPLS and EMIT; required working capital is only $25.23 (5.05M WPLS + msg.value + gas), under the $500 budget. Providers checked live at pin: Aave V3 Pool at canonical fork-copy `0x87870Bca…4E2` has code (2,400 B) and copied reserves list (17 Ethereum assets: WETH `0xC02a…`, USDC `0xA0b8…`, WBTC `0x2260…`, etc.; **no EMIT, no WPLS, no bridged WETH `0x02DcdD…`**), with copied aEthWETH balance 1,656,927 WETH, aUSDC 8,080 raw (0.00808 USDC), aWBTC 39 sats — not the required assets; Balancer V2 Vault `0xBA1222…B2C8` (24,512 B) holds **93.2785 WPLS (~$0.00046)** and **0 EMIT** (shortfall vs $25.23 needed); Morpho Blue code=0; Uniswap V3 WPLS/WETH pools (500/3000) have `liquidity()=0`; PulseX V2 EMIT/WPLS pair `0x1D05cC44…2A3` holds **50,809.18 EMIT / 869,959,626.63 WPLS** and supports UniswapV2 flash swaps. Even if flash-borrowing EMIT, EMIT's 5% transfer fee applies twice (pair→borrower, borrower→pair) plus Zap transfers; flash swap does not remove the tax/donation cost and adds 0.2% fee. No lender has the bridged WETH `0x02DcdD…` or EMIT in size except the PulseX pair; **not needed**.
2. **Hypothesis 2 — acquisition-only flashloan:** not applicable; captured tokens already sit in Zap; only EMIT is prefunded, and buying 5.05M WPLS of EMIT from the $29.8k-liquidity EMIT/WPLS pool is under budget; no leverage needed.
3. **Hypothesis 3 — LP/receipt/PT token flashloan:** no LP/receipt/PT token is needed or helpful; the EMISSIONS LP is received *after* `zap` and immediately withdrawn; no liquid staking/receipt token exists for the transient LP.
4. **Hypothesis 4 — flashloan + collateralized loop:** no lending market accepts these LP tokens as collateral; no positive carry loop; principal is $25.23 and one-shot; looping would only add fees.
5. **Hypothesis 5 — cross-chain/non-atomic variant:** not applicable; exploit is atomic on PulseChain (Zap, EMISSIONS, PulseX, all tokens on chain 369). Cross-chain is only treasury funding/repatriation route, not execution.
6. **Final determination: unnecessary (capital is dust / within budget).** Exact numbers: working capital 5.0856M PLS = $25.23; plus bridge minimum 0.018 ETH = $27.66; vs $500 budget. No flashloan needed.

## 5. Minimum capital and loopability

- **All-in minimum:** initial EMIT purchase 5,050,000 WPLS = $25.05 (buys 277.77 EMIT at pin; first pool 86 needs 275.49 EMIT, recovered EMIT reused for all 27 pools; final 165.28 EMIT sold at finalize); zap msg.value 2,000 PLS across the two 8-decimal WBTC pools plus 1e15 PLS dust for other calls = $0.0099; target gas 53,011,340 gas × 0.0006339 PLS/gas (conservative `cast gas-price` at pin; base fee 595,095,002,250,423 wei) = 33,601 PLS = $0.167. Total target working capital **5,085,601 PLS = $25.23**. From ETH treasury, official bridge minimum 0.018 ETH = $27.66 (covers working capital) + L1 deposit/claim gas ~$0.046 + funding swap ~$0.05 = **$27.76 all-in minimum** (use ~$30 buffer). Fits $500 budget with ~$470 headroom.
- **Loopability:** one-shot finite sweep of existing stranded balances; `loopable=false`, loops=0 (one execution pass of 8 txs). Binding constraint is the static Zap balances (not liquidity or capital). No repeatable stream after balances are drained. Stop condition: finalize transfers all PLS/tokens; re-run preflight if new donations/zaps refill Zap later. Profit per pass $54.79 pre-bridge; no decay/epochs/maturity.

## 6. Maximum profit and siblings

- **Optimized size:** capture all 32 reachable token balances across 4 WPLS pools + 27 EMIT pools + residual WPLS sweep; cannot optimize size beyond full stranded balances (Zap balances are fixed and all consumed). Fork-executed net **11,044,245.2065 WPLS = $54.79** before target gas/bridge; after all costs **$54.25**. Dossier's $4.83 was only pool 10; realized pool-10 value is still $4.88, so the dossier was ~11× low on max. Unreachable tokens excluded: UFO `0x49eD` $4.826, RHPEPE $0.0099, VDO $0.0033, MOST $0.00065 = $4.84 marked value with no current EMISSIONS pool; remaining Zap WPLS 2,469.38 ($0.0123) left by rounding in dry-run/harness; all capped by realizable fork outputs.
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| EmitZap current 0x61BA… | PulseChain | `0x61BAc6…1eEF` | 40 ERC20 balances; ~$70.4 marked reachable | $54.79 pre-bridge / $54.25 net | LIVE, fork full sweep PASS, pin 28435178 |
| EmitZap variant `0xB66C…` | PulseChain | `0xB66C9D…0927` | WPLS/WETH/WBTC/vPLS = 0 | $0 | live code 4,625 B; zero balances at pin |
| EmitZap variant `0xD74a…` | PulseChain | `0xD74a3B…1067` | WPLS/WETH/WBTC/vPLS = 0 | $0 | live code 5,043 B; zero balances at pin |
| EMISSIONS 95 pools | PulseChain | `0x7Cc0a0…9251` | user LP principal | not sweepable via zap | 4 V1 pools (3,4,6,13) skipped; current pool list in `pools_pin.json` |
| Unreachable UFO 0x49eD / RHPEPE / VDO / MOST | PulseChain | see valuations | $4.84 combined marked | $0 | no EMISSIONS pool includes 0x49eD/RHPEPE/VDO; MOST lacks EMIT/WPLS counterpart |
| EX-364 MintClub zap sweep | BSC | MintClubZapV2/ZapV5 | distinct protocol | n/a | same bug class only; not duplicate, different chain/address/assets |
| EX-232/EX-235/EX-116 zap/router sweeps | multi-chain | distinct | distinct | n/a | pattern siblings only; no duplicate target |

- **Cap:** static stranded balances (~$70.4 reachable marked) and exit depth; realized net $54.79 after EMIT 5% taxes, LP-ratio donation (~5% of captured token per EMIT pool), DEX 0.2% fees and price impact. **Duplicates:** `pocs/INDEX.csv` 416 rows has only EX-280 for EMIT/EmitZap/0x61BA; no prior/local report targets it (EX-227 only mentions EX-280 in prose); no duplicate target across `evidence/siblings_duplicates.json`.

## 7. Timing, locks and maturity

- **Gate:** none — permissionless now. `zap(poolId)` has no role/allowlist/signature/time gate; owner cannot pause Zap (no pause function). Only risk is owner rescuing stranded tokens via `emergencyWithdrawERC20`/`emergencyWithdrawPLS` (owner `0xb838…`, not observed acting) or another actor front-running the public calls. No lock, no epoch/oracle/report/victim.
- **Dated calendar:** T0 (now, block 28435178 / 2026-12-30T01:37:45Z): verify preflight, fund sender via 0.018 ETH official bridge (~13 min) or existing PLS; T0+15m: run `broadcast/submit.sh --broadcast` via BlockFerret private RPC (8 txs, ~1–2 min); T0+20m: swap final PLS/WPLS→bridged WETH and send to PulseChain token mediator `0x4fD0…` (0.3% fee, min 0.018 WETH); T0+35m: claim WETH on Ethereum via `0x1715…` and unwrap to ETH. No maturity delay; `maturity_days=0`, `maturity_date=""`.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: EmitZap/EMISSIONS owner rescue, upgrade, source change, pause-like behavior | L | H | Pin codehashes (Zap `0x549729…`, EMISSIONS `0xfa3a35…`), owner/config reads, fork test at pin; abort if codehash/owner/config changes; execute quickly | Low; owner EOA can rescue before tx, no pause exists |
| Smart contract: EMIT 5% transfer fee / fee-on-transfer causes slippage or revert; RHINO tax | H (known behavior) | M | Fork-measured full sequence; exact EMIT prefund math (`ceil(ePair*100/95)+2`); RHINO 2.5% buffer in broadcast; expected net already includes taxes | Medium-low; captured net $54 vs $5 threshold; residual dust <$0.02 |
| Market: exit price impact/liquidity on 32 tokens; some thin pairs (GEL/USDC etc.) | M | M | Live reserves/quotes at pin; sell only small balances via PulseX V2; actual fork swaps executed; 32-token gross $66 realized, $54.8 net | Low-medium; max profit capped by live depth |
| Execution: gas spike, tx revert, nonce/ordering, key handling | M | M | Conservative gas price 0.0006339 PLS/gas; 8 tx batches <45M gas each; `onlyOwner`; dry-run/logs; env-only key; preflight checks | Low; gas ~$0.17, failed tx can be finalized/rescued |
| MEV/front-running: public mempool copycat calls zap first | M | M | Use BlockFerret private RPC/Vouch or own node; atomic owner-only batches; worst-case loss gas + ~$3.8 EMIT spread, recover via `finalize([])` | Medium; value at risk ~$4 if copied |
| Bridge/cross-chain: official bridge delay/upgrade/0.3% fee, ETH L1 gas, min 0.018 ETH | L | M | Verified mediator/AMB code on both chains; 0.018 ETH min ~$27.8 >> 0.3% fee ~$0.16; fallback PulseSwap/Hyperlane/CEX; keep tx on PulseChain until profit realized | Low; if bridge fails funds remain as WETH/PLS on PulseChain |
| Regulatory/legal: sanctions/KYC/tax; exploiting unprivileged public function | L | M | On-chain permissionless, no CEX required; no sanctioned addresses; legal review before reporting/publishing if needed | Low |
| Counterparty/admin: owner EOA `0xb838…` can sweep; bridge admin single-key roles; PulseX pair upgrades none | L | H | Monitor owner/codehash; execute promptly; split bridge amounts only if large; fallback routes | Low-medium non-atomic admin risk |
| Token behavior: non-standard/honeypot/spam tokens in Zap; 4 unreachable tokens | M | L | Only sweep 32 verified-reachable tokens with live DEX pairs; skip unreachable UFO/RHPEPE/VDO/MOST; fork proves every transfer/sale; treat unknown spam as $0 | Low; dust stuck in Zap not counted |

- **Worst-case loss:** if front-run / Zap swept before execution, recover ~90% of 5.05M PLS EMIT working capital via `finalize([])`; loss ≈ EMIT buy/sell spread ~$3.8 + target gas ~$0.17 + L1 deposit/claim ~$0.05 ≈ **~$4.0** (not principal). If a batch partially fails, funds remain in owner-only `EmitSweeper` and `finalize([])` sells EMIT/unwraps WPLS; no third party can take them. If bridge out fails after profit, funds stay as PLS/WETH on PulseChain (retry/CEX fallback). Risk-adjusted EV strongly positive (~$54.25 net vs ~$4 worst case).

## 9. Execution package

- **Files:** `broadcast/README.md` (commands/addresses/preflight/MEV/rollback), `broadcast/run.sh` (dry-run default; `--broadcast` requires `CONFIRM_BROADCAST=YES`), `broadcast/submit.sh` (preflight chain 369/code/WETH balance, then broadcast), `broadcast/foundry.toml`, `broadcast/src/EmitSweeper.sol` (owner-only multi-pool sweep contract; thresholds/prefund math; finalize refund), `broadcast/script/Sweep.s.sol` (Foundry script with `vm.startBroadcast`, env `PRIVATE_KEY` only when confirmed; dry-run local simulation), `broadcast/unsigned_txs.json` (8-step unsigned tx plan incl. creation bytecode + call calldata/functions).
- **Commands:**
  ```bash
  cd execution-campaign/reports/EX-280-emit-emitzap-sweep/broadcast
  export RPC_URL="https://rpc.pulsechain.com"   # reads/dry-run; for broadcast use https://rpc.blockferret.win
  ./run.sh                                      # dry-run; no key, no tx
  # Broadcast (NOT executed here):
  export PRIVATE_KEY="<key from env>"
  CONFIRM_BROADCAST=YES ./submit.sh --broadcast
  ```
- **Preflight/expected:** chain 369; EmitZap code present; Zap WETH >= 99.5% pinned `14,647,856,750,286,778`; script `start()` requires >=5.06M PLS and buys >270 EMIT; batch captures require stranded token>0 and LP>0; `sweepResidualWpls` computes RHINO need with tax buffer; dry-run expected log includes `Zap WETH balance: 14647856750286778` and `net PLS delta (excl gas): 11043966591127934231731737` (`evidence/broadcast_dryrun.log`). Abort if chainid !=369, codehash/owner changed, WETH balance changed, sender lacks 5.1M PLS + gas, or any batch reverts.
- **Private mempool:** `https://rpc.blockferret.win` (BlockFerret private RPC → Vouch Orderflow Hub; no Flashbots on PulseChain; MEV-Boost fork exists). Fallback own node/direct validator; atomic owner-only txs; never public mempool.
- **Rollback/exit:** if a batch fails, call `EmitSweeper.finalize([])` as owner to sell remaining EMIT, unwrap WPLS, and refund all PLS/extra tokens; if Zap already swept, capital remains recoverable minus EMIT spread. After finalize, swap PLS/WPLS→bridged WETH and bridge via `0x4fD0…`→`0x1715…` as in §2. No approvals/secrets left; contract has no third-party withdrawal path.

## 10. Verdict and reasoning

**GO — `executable_within_budget`.** Live deployed code is unchanged and vulnerable at block 28435178; path is permissionless and atomic; full multi-pool sweep was fork-executed at the fresh pin with real swaps and yielded 11,044,245.2065 WPLS (~$54.79 before target gas/bridge; expected net now ~$54.25 after all costs). Minimum all-in capital ~$27.76 (0.018 ETH bridge minimum; working capital ~$25.23) is far under the $500 budget. No lock, no maturity gate; one-shot sweep (not loopable). Decisive numbers: net now $54.25 ≥ $5; min capital $27.76 ≤ $500; worst-case loss ~$4.0. Residual caveats: owner EOA could rescue Zap before execution; public mempool copycat can front-run Zap calls (use BlockFerret private RPC; loss bounded ~$4); live bridge quote/status not API-verified (fee 0.3% immaterial); 4 unreachable tokens ($4.84 marked) excluded; ~$0.012 residual WPLS left in Zap.

## 11. Evidence index

- `evidence/rpc_state.json` — raw block header/state, code sizes+keccaks, Zap config/old Zap balances, all 40 token balances at pin (raw hex + decimal), lender probes, Dexscreener snapshot, bridge probes.
- `evidence/pools_pin.json` — all 95 EMISSIONS pools fresh token0/token1/reserves/LP/router-pair flags/fees.
- `evidence/token_valuations.json` — per-token balances, decimals, Dexscreener best pairs/prices/liquidity.
- `evidence/emit_fork_sequence.log` + `evidence/emit_fork_harness.t.sol` — fresh-block full fork execution logs/commands/source (gas 53,011,340; 32 reachable tokens; net 11,044,245 WPLS).
- `evidence/broadcast_dryrun.log` — Foundry dry-run of the actual broadcast script at pin (net 11,043,966.59 PLS).
- `evidence/calculations.json` / `calculations.md` — price, gas, bridge/swap/L1 arithmetic, min capital, unreachable value.
- `evidence/reconciliation.json` — dossier-vs-live differences; `evidence/siblings_duplicates.json` — 416 INDEX + reports scan + sibling table.
- `evidence/bridge_and_private.json` — exact bridge contracts/code hashes/fees/times/fallbacks + private mempool route; `evidence/unverified.md` — UNVERIFIED items (live bridge API quote, BlockFerret uptime, external archive duplicate scan).
- **UNVERIFIED:** live bridge API quote/status (docs-derived fee 0.3%, contracts live-verified); BlockFerret RPC operational status; earlier-campaign archive not present locally (local 416 INDEX/report scan complete).
