# EX-423 — Jade Protocol — BSC

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-31T00:35:33Z (BSC fresh pin 142,463,548; dossier pin 142,435,000)
**Dossier:** `extractables/executable_now/EX-423-jade-protocol-jade-redeem-stale-price.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The stale fixed-price `JadeRedeem` path is still live on BSC at block **142,463,548**: its proxy holds exactly **0.032011997384412537 BUSD** (`32,011,997,384,412,537` wei) and anyone can buy **3,833,772 raw JADE** for **76,416,789,899 wei BNB** (`$0.0000358`) and redeem it for **0.0320119962 BUSD**. A fresh fork simulation at pin **PASS**es and returns `32,011,996,200,000,000` wei BUSD; the BUSD→USDT exit yields **0.031975570038470072 USDT**. After **527,545 gas** at 0.05 gwei (`$0.01236`) the chain-level net is only **$0.01955**. **The gross contract balance is a hard ceiling of $0.03198, i.e. 156x below the $5 GO threshold**, and the contract cannot be redeemed again (residual 1,184,412,537 wei < 8,350,000,000 wei minimum payout per raw JADE unit). Non-loopable one-shot dust. **NO-GO.** No transaction was signed, broadcast or moved.

## 1. Dossier re-derivation against live state

- Protocol: Jade Protocol (dead OlympusDAO fork), chain BSC chain id **56**. Fresh pinned block **142,463,548** hash `0xb448d699f384ec815f41618103974b81aac697c0f87507da767672fd8c33b4ab`, timestamp `1798676854` (2026-12-31T00:27:34Z); dossier pin **142,435,000** hash `0x88754f9bce1173f7c36d6b2623842fb2e8169972ddb16ec6b0374671b841b1a0`, timestamp `1798663977` matches dossier exactly.
- `JadeRedeem` transparent proxy `0x169169A50d9a8fbF99EDacF9aA10297e2b3C92DD`: live code size **3,132 B**, keccak **`0x2a8ff25215bc559bff850acd857367c4e2d75039c060ecd605c4d1eb4b2f3141`**; EIP-1967 implementation slot = `0x06f43796d0193c3949921cb904a26bab558636db` (identical at dossier pin and fresh pin); implementation code size **4,067 B**, keccak **`0xf250ffc20d086003ae76a146d51ff863ef9ad5a62f7808a4f4dcb85139f838a1`** (unchanged).
- Live config via raw `eth_call`: `jade() = 0x7ad7242A99F21aa543F9650A56D141C57e4F6081`, `stable() = 0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56` (BUSD 18 dec), `jadePriceInUsd() = 835`, `priceDecimals() = 2` → **$8.35/JADE**, `vaultPct() = 10000` (100%), `burnVault() = 0x9448e099761da0253ef2fa9296d2ba77d322e28c`, `burnWallet() = 0x000000000000000000000000000000000000dEaD`; `owner()` returns the burnVault EOA `0x9448…`; proxy admin slot value and code `0x5731889731ecb3718ffa0f3e072ed552845cd0aa` unchanged.
- Bug path in deployed bytecode (verified by fork call): `redeemJade(uint256,uint256)` is permissionless, pulls `amountToRedeem` JADE from `msg.sender`, burns it via burn vault/wallet, and transfers `stableAmount = amount * 835 * 10^(18-9) / 100` wei BUSD from its own balance at the stale $8.35 price. No oracle/live price check, no owner-only gate on the residual.
- Live state at fresh pin: `BUSD.balanceOf(REDEEM) = 32,011,997,384,412,537` wei; `JADE.balanceOf(REDEEM) = 0`; `USDT.balanceOf(REDEEM) = 0`; `BNB.balanceOf(REDEEM) = 0`. **Identical to dossier pin 142,435,000** (same balance and code hashes at both pins). JADE is 9 decimals; JADE/WBNB pair `0x73a348…` reserves `713,477,915,780` raw JADE / `14,185,792,875,818,794` wei WBNB (unchanged from pin); JADE/BUSD pair `0x46503d…` reserves `5,208,021,156,270` raw JADE / `48,060,345,954,859,185,753` wei BUSD; BUSD/USDT exit pair `0x7efaeF…` reserves `1,355,784,500,164,593,241,339,816` BUSD / `1,357,635,886,832,122,866,714,390` USDT (fresh live read).
- Max redemption: `jadeNeed = floor(32,011,997,384,412,537 * 100 / (835 * 10^9)) = 3,833,772` raw JADE; `expectedStable = 3,833,772 * 835 * 10^9 / 100 = 32,011,996,200,000,000` wei BUSD; residual `1,184,412,537` wei. Minimum payout per 1 raw JADE = `8,350,000,000` wei > residual → second redemption impossible.
- Fresh fork evidence (`evidence/fork_test_fresh.log` at block 142,463,548; `fork_test_pin.log` at 142,435,000): both PASS; fresh logs `actual_busd_out_wei: 32011996200000000`, `residual_left_wei: 1184412537`, `usdt_out_wei: 31975570038470072`, gas components swap 162,472 / approve 46,934 / redeem 120,827 / sell 113,312. Negative controls: over-max redeem reverts, no-approval redeem reverts.
- Difference table:

| Claim | Dossier | Live/fresh | Difference / reconciliation |
|---|---|---|---|
| Pin block/hash | 142435000 / 0x88754f9b… | identical hash at 142435000; fresh pin 142463548 | confirmed |
| JadeRedeem BUSD residual | 32,011,997,384,412,537 wei | identical | confirmed |
| JADE price / config | 835 / priceDecimals 2 / vaultPct 10000 | identical | confirmed |
| Path / PoC | PASS at 142435000, BUSD out 32,011,996,200,000,000 | PASS at both 142435000 and 142463548, same out | confirmed |
| JADE buy cost | 76,416,789,899 wei BNB | identical quote at fresh pin | confirmed |
| Net profit | ~+$0.0244 before conversion / ~$0.0202 after | **$0.01955** chain-level after exact 4-tx gas and BUSD→USDT exit | Dossier did not include BUSD/USDT 0.11% exit slippage/fee and used fewer exact gas units; live is $0.00065 lower. Still dust. |
| AVAX sibling | holds 7,953 USDC base units = $0.007953 | live at Avalanche block 104,492,215: exactly 7,953 USDC (6 dec) = $0.007953, gas 20.73 gwei | confirmed; max ≤ $0.007953 < $5 |
| "Residual dust" | acknowledged | hard ceiling $0.03198 gross; 156x below $5 | confirmed decisive NO-GO |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → BSC (gas + JADE):** live LI.FI quote (`evidence/bridge_routes.json`, raw via public proxy because direct li.quest rate-limited): **Relay depository** `0.001 ETH -> 3,397,861,963,161,137 wei BNB` (toAmountUSD `$1.5870`, 1 s); **Relay depository** `0.005 ETH -> 17,166,633,435,525,734 wei BNB` (fromAmountUSD `$8.1036`, toAmountUSD `$8.0180`, 1 s). Both give far more BNB than the 0.0000264 BNB operational need. Chain: 1 → 56; protocol: LI.FI diamond `0x1231DEB6f5749EF6cE6943a275A1D3E7486F4EaE` routing to Relay/Layerswap. Failure modes: route pause, bridge minimum/fee, wrapped BNB; fallbacks: LI.FI Stargate/deBridge/cBridge, CEX BEP20 BNB withdrawal (KYC).
- **BSC → ETH (repatriation):** live 0.032 USDT request returns **no route** (below minimum; saved raw response message: No available quotes for the requested transfer). A 1 USDT quote (saved/evidence from live LI.FI response) requires ~$0.0472 in fees (LI.FI fixed $0.0025 + Relay gas $0.0200 + service $0.0216; plus $0.0040 BSC send gas) and pays `0.000584816127010878 ETH` (min `0.000578967965740769`, ~$0.9520) in 5 s; i.e. fixed cost ~$0.047 **exceeds the entire $0.03198 gross profit by ~1.5x**, so net repatriated value to the ETH treasury is **≤ $0**. Fallbacks: Relay/Layerswap, deBridge, Stargate, CEX BEP20 deposit→sell (KYC); none can make $0.03 economical.
- **Gas-token acquisition:** buy BNB on BSC via the same ETH→BSC bridge or hold BNB; operational minimum 0.000026377 BNB gas + 0.0000000764 BNB JADE = **0.00002645 BNB = $0.01238** (exact). Funding from ETH requires the bridge minimum (~0.001 ETH = $1.62); that alone is >50x the gross extractable value.
- **Net repatriated value after all bridge/swap costs:** **≤ $0** (chain-level after gas/exit $0.01955; BUSD/USDT exit $0.03194; no economical bridge at $0.032). ETH→BSC funding costs ~$1.59–1.62 + L1 send gas ~$0.10, making any round-trip deeply negative.

## 3. Private mempool / front-running

- BSC is EVM (chain id 56). Flashbots Protect / MEV Blocker are Ethereum-mainnet products and do not serve BSC. Exact private route: bloXroute BSC private transaction endpoint (e.g. `https://bsc.rpc.blxrbdn.com`, passed via env `PRIVATE_RPC_URL`) or direct/owned BSC node; no private relay is required for dust. Submission command: `PRIVATE_RPC_URL=<private BSC endpoint> ./run.sh --broadcast` (env only; no key in files).
- Copycat/front-run analysis: a searcher who sees the swap/approve/redeem sequence can front-run with their own 3,833,772 raw JADE (cost ~$0.000036) and take the 0.032 BUSD residual; the victim then reverts on `redeemJade` (contract balance < expected payout) and loses only gas spent on the prior txs (~$0.010). The entire extraction is ~$0.02 net and not worth builder/MEV competition. Worst-case loss = gas of failed txs (~0.0000197 BNB = $0.0092) + JADE acquisition if tx layout leaves JADE stranded ($0.000036); no principal at risk.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** required working capital is dust: JADE purchase `76,416,789,899 wei BNB = $0.00003575` plus gas `0.00002637725 BNB = $0.012357`; total **$0.01239**. Live provider checks: Aave V3 BSC Pool `0x6807dc923806fE8Fd134338EABCA509979a7e0cB` exists (1,933 B) and aWBNB `0x9b00a09492a626678E5a3009982191586c444df9` holds **124,893,903.347 WBNB** liquidity; Aave V3 `getReserveData(JADE)` and `getReserveData(BUSD)` are all-zero (configuration=0, aToken=0x0 → not listed/no liquidity). Borrowing WBNB to buy JADE is feasible: borrow `76,416,789,899` wei WBNB, fee 5 bps = `38,208,395` wei, repay `76,454,998,294` wei WBNB; redeemed 0.032 BUSD swaps to ~0.000068 WBNB, ~897x repayment (Aave repay path via BUSD→USDT→WBNB). Pancake V2 flash-swap on JADE/WBNB pair (reserves 713.477915780 JADE / 0.014185792875818794 WBNB): borrow 3,833,772 raw JADE, 25 bps flash fee = 9,585 raw JADE, repay 3,843,357 raw JADE (~0.003843 JADE ≈ $0.0000355 via JADE/BUSD pair), covered by the 0.032 BUSD redeem payout. Both atomic routes are mathematically feasible but **add fee + atomic contract gas for a $0.032 hard cap**; gas BNB cannot be flash-borrowed anyway.
2. **Acquisition-only flashloan:** identical to above — borrow WBNB/JADE just to acquire JADE, repay from redeem proceeds in the same tx; feasible with fee $0.000000018 (WBNB 5 bps on $0.0000358) or 9,585 raw JADE (25 bps), but unnecessary because purchase cost is $0.00003575 (dust).
3. **LP/receipt/PT token flashloan:** not applicable. No receipt/PT token exists for JADE; Pancake LP token is just a DEX pair LP with no lending market accepting it on BSC. Borrowing LP itself would require redeeming/reminting it (impossible within fees) and does not help.
4. **Flashloan + collateralized loop:** not applicable. Aave V3 BSC has no JADE or BUSD reserve; no Morpho/Euler market for JADE identified on BSC; no collateral/loop exists.
5. **Cross-chain / non-atomic variant:** not applicable; exploit is fully atomic on BSC. Cross-chain is only funding/repatriation and cannot raise the 0.032 BUSD residual (AVAX sibling is separate $0.007953).
6. **Final determination: unnecessary (capital is dust).** On-chain working capital = **$0.01239**, far below the $500 budget and below any flashloan worth executing; flashloanable routes exist but add fee/gas and cannot beat the hard $0.032 gross ceiling. `flashloan_feasible=false` (none needed), `flashloan_fee_usd=0`. Gas BNB cannot be flash-borrowed.

## 5. Minimum capital and loopability

- **All-in minimum capital:** on-chain: `0.00002637725 BNB` gas + `0.00000007641679 BNB` JADE = **0.0000264537 BNB = $0.01238** at BNB `$467.819` (DefiLlama timestamp 1798677313). From an ETH treasury the LI.FI Relay quote requires **0.001 ETH = $1.62** (plus ~$0.10 L1 send gas; toAmount 0.00339786 BNB = $1.587) → all-in minimum **~$1.72** including the bridge minimum. Both are far under the **$500 budget**; shortfall $0.
- **Loopability:** **not loopable**. One-shot residual: after max redeem, remaining BUSD `1,184,412,537` wei (1.18e-9 BUSD) is below the smallest payout `8,350,000,000` wei for 1 raw JADE. The contract has no accrual/refill function; `JADE.balanceOf(REDEEM)=0`, no other stable at REDEEM, and the remaining BUSD cannot be extracted by any permissionless call. Loops = 1; profit per loop = $0.01955; cumulative stays $0.01955; decay = n/a; stop condition = residual < minimum unit or third party redeems first; no maturity/lock. This is **not** a time-accruing mechanism, so maturity_gated is not applicable. Break-even to reach $5 requires **156x** more BUSD in the contract (or zero-cost does not help).

## 6. Maximum profit and siblings

- **Maximum extractable at current state:** `32,011,996,200,000,000` wei BUSD gross = **$0.03197998** at USDT `$0.99899`. Exit via BUSD/USDT direct pair gives `31,975,570,038,470,072` wei USDT = **$0.03194359** (0.11% exit fee/slippage). Subtract JADE cost `$0.00003580` and gas `$0.01235671` = **net $0.01955108**. Hard ceiling even with zero costs: **$0.03198 < $5 by 156.3x**. No size optimization can exceed the contract balance; buying more JADE only loses money.
- Arithmetic shown: `net = 0.031975570038470072 × 0.998990168 − 0.000000076416789899 × 467.81936855 − 0.00002637725 × 467.81936855 = $0.01955108`.

Sibling table:

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status / evidence |
|---|---|---|---:|---:|---|
| This finding — BSC JadeRedeem | BSC | `0x169169A50d9a8fbF99EDacF9aA10297e2b3C92DD` | 0.032011997 BUSD | $0.01955 net ($0.03198 gross ceiling) | LIVE at 142,463,548; fork PASS; one-shot dust `evidence/raw_state_fresh.json`, `fork_test_fresh.log` |
| AVAX JadeRedeem proxy | Avalanche C-Chain | `0xaeA6B4AAd5e315a40aFD77a1F794F61161499Fa5` | 7,953 USDC (6 dec) = $0.007953; AVAX gas 20.73 gwei at block 104,492,215 | ≤ $0.007953 | LIVE but sub-$0.01 hard cap; not economically viable after gas/bridge `evidence/sibling_avax_state.json` |
| Other chains (Ethereum/Arbitrum/Optimism) | — | lineage `addresses/jade-protocol.json` | no JadeRedeem contract; bonds CLOSED and owner-only `recoverLostToken` | $0 | no reachable residual; internals of non-target contracts UNVERIFIED but no permissionless path identified |
| JADE/BUSD and JADE/WBNB pools | BSC | `0x46503d…`, `0x73a348…` | 48.06 BUSD / $95.56 and 0.01419 WBNB / $13.05 | n/a (exit/acquisition depth) | live reserves confirm trivial depth for 0.00383 JADE buy; DexScreener 4 pairs `evidence/dexscreener_jade.json` |
| Duplicate/overlap check | all | 435 `pocs/INDEX.csv` + reports EX-01..EX-416 | n/a | n/a | only EX-423 covers BSC Jade Protocol/JadeRedeem; EX-310 is unrelated Solana Jade CompoundYield; no prior report mentions JadeRedeem/Kronos overlap |

- What caps total: the `JadeRedeem` contract balance itself (`0.032011997384412537 BUSD`) is 156x below $5; even the sum with AVAX sibling ($0.007953) is **$0.03993 < $5**. No liquidity, bridge, or legal constraint can raise the cap.

## 7. Timing, locks and maturity

- No lock, epoch, oracle print, keeper or victim signature is required: residual is funded and `redeemJade` is permissionless now. Executable in one block; best execution window is immediate (until any third party redeems the residual).
- Locks >24 h: **none**; `maturity_days = 0`; no way/need to shorten/bypass; no time-accruing stream exists. `maturity_date` = N/A.
- Dated calendar: **T0 = 2026-12-31T00:35:33Z** preflight at fresh pin 142,463,548; **T0+0** dry-run fork (already PASS in `evidence/broadcast_dryrun.log`); **T0+~3 s** 4 BSC txs (buy JADE → approve → redeem → sell BUSD/USDT) landing in one/few blocks; **T0+~5 s** hold 0.03198 USDT on BSC (realized value $0.03194); **T0+~10 s** BSC→ETH bridge is unavailable/uneconomic at $0.032 (minimum/fixed fee > gross) → do not bridge; economically **STOP**. No maturity gate.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: proxy upgraded/paused or implementation altered by owner/proxy admin | L | H | Preflight checks proxy codehash `0x2a8f…`, impl codehash `0xf250…`, EIP-1967 impl slot, config `835/2/10000`, exact residual; abort on any mismatch | Owner `0x9448…`/admin `0x5731…` can upgrade; run fast/preflight |
| Market / exit: BUSD depeg, BUSD/USDT liquidity/fee moves, JADE price moves | L | L | Live BUSD/USDT quote (`0.03198` out for 0.03201), deep pair reserves >1.35M each; profit dust | Depeg/fee could push net below $0.02 but gross ceiling still <$0.032; NO-GO fixed |
| Execution: gas price spike, RPC failure, nonce/ordering, key handling | M | L | Gas breakeven ~130+ gwei; live 0.05 gwei; dry-run fork preflight; env-only key; 4 small txs; abort if residual/config changed | A failed tx loses gas (~$0.003–0.01); if JADE bought but redeem reverts, holds $0.000036 JADE |
| MEV / front-run / copycat: searcher sees approve/redeem and drains residual first | M | H | Use private/direct BSC RPC (`PRIVATE_RPC_URL`), atomic if wrapped in helper, preflight residual immediately before send; low value means little competition | Copycat can take $0.032; victim loses only gas ~$0.009 + dust JADE; no principal at risk |
| Bridge: ETH→BSC route failure/minimum/fee; BSC→ETH no route/fixed cost > profit | H | M | Fund only 0.001–0.005 ETH via Relay/Layerswap; do not bridge $0.032 back; fallbacks CEX BEP20/Stargate/deBridge; if holding BNB already no bridge needed | Funding $1.72 > max $0.032; net to ETH treasury ≤$0; never bridge the dust |
| Regulatory / legal: interacting with abandoned protocol, sanctions/AML/tax | L | M | Read-only default; user legal review before broadcast; permissionless on-chain action; no KYC on-chain | Jurisdiction/tax reporting applies to any gain; magnitude dust |
| Counterparty / admin: owner EOA can `rescue`/upgrade/withdraw residual; proxy admin centralization | L | H | Preflight detects codehash/slot/config change; no off-chain keeper dependency; execute atomically if ever | Owner could remove the 0.032 BUSD at any block; not our role/privilege |
| Token behavior: JADE 9-dec legacy ERC20, no fee-on-transfer observed; BUSD 18-dec stable; burn wallet/vault path works | L | L | Fork test at two pins; verify balances/allowances and burn destinations; negative controls (no-approval/over-max revert) | None identified; JADE market depth is tiny but only 0.00383 JADE needed |

- **Worst-case loss:** if funding from ETH treasury $1.72 is sent and txs fail/revert, loss is up to $1.72 (funding + gas) while max upside is $0.032; if BNB is already held, worst-case loss is gas ~$0.0123 plus $0.0000357 stranded JADE = **$0.0124**. No leverage/locked principal beyond the 0.0000265 BNB working dust; bridge minimum is the largest avoidable cost.

## 9. Execution package

- `broadcast/run.sh` — guarded runner; default dry-run fork simulation (`DRY_RUN=1`, no key, no broadcast), preflight checks chain id 56, proxy/impl code hashes, residual ≥32e15 wei; broadcast requires `--broadcast` + `CONFIRM_BROADCAST=YES` + `PRIVATE_KEY` env (never printed/stored); accepts `RPC_URL` / `PRIVATE_RPC_URL`.
- `broadcast/submit.sh` — guarded broadcast wrapper requiring `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY`, delegates to `run.sh --broadcast`.
- `broadcast/script/JadeRedeemDust.s.sol` — Foundry script with `_preflightLive()` and `_execute()`; dry-run forks RPC, funds `0xA11CE`, runs buy→approve→redeem→sell; broadcast uses `vm.startBroadcast(pk)` from env `PRIVATE_KEY`; logs expected/actual outputs.
- `broadcast/unsigned_tx.json` — representative unsigned 4-tx call spec (router buy, JADE approve, `redeemJade(3833772,0)`, BUSD/USDT sell) with expected amounts and calldata examples (placeholder recipient).
- `broadcast/foundry.toml` — solc 0.8.20, via_ir, no vendored libs.
- Exact commands:
  ```bash
  cd execution-campaign/reports/EX-423-jade-protocol-jade-redeem-stale-price/broadcast
  export RPC_URL=https://bsc-rpc.publicnode.com        # or keyless archive RPC
  ./run.sh                                             # default dry-run fork simulation; no key
  # Broadcast ONLY after explicit NO-GO waiver decision:
  # export PRIVATE_KEY (from your secret env; never paste into files/history)
  # export CONFIRM_BROADCAST=YES
  # PRIVATE_RPC_URL=<private BSC endpoint> ./run.sh --broadcast
  ```
- Expected output (fresh dry-run, `evidence/broadcast_dryrun.log`): `mode: DRY_RUN_FORK_SIMULATION_ONLY_NO_BROADCAST`, `jade_need_raw: 3833772`, `expected_busd_out_wei: 32011996200000000`, `jade_bnb_cost_wei: 76416789899`, `usdt_out_wei: 31975570038470072`, `residual_after_wei: 1184412537`.
- Preflight/abort conditions: wrong chain id; code hash/impl slot/config mismatch; residual < 32,000,000,000,000,000 wei; any revert in fork; key-bearing RPC URL refused; broadcast without `CONFIRM_BROADCAST=YES`/`PRIVATE_KEY`.
- Private-mempool submission command: `PRIVATE_RPC_URL=<bloXroute/direct BSC endpoint> ./run.sh --broadcast` (Flashbots/MEV Blocker do not serve BSC).
- Explorer links: `https://bscscan.com/address/0x169169A50d9a8fbF99EDacF9aA10297e2b3C92DD`, `https://bscscan.com/token/0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56?a=0x169169A50d9a8fbF99EDacF9aA10297e2b3C92DD`.
- Rollback/exit plan if the first tx lands but a later tx fails: if buy JADE succeeds but approve/redeem fail, attacker holds 0.003833772 JADE (~$0.000036) — sell back or abandon; if redeem succeeds but BUSD/USDT swap fails, attacker holds 0.0320119962 BUSD — swap later or keep; no principal at risk beyond gas. Re-running after partial success uses live residual balance (now 0) and preflight aborts safely.

## 10. Verdict and reasoning

**NO-GO** (`category: no_go`). Decisive blocking fact: the target contract holds **0.032011997384412537 BUSD** (live, fresh pin 142,463,548; unchanged since dossier pin), so the absolute maximum gross extraction is **$0.03198**, and after the mandatory buy/approve/redeem/sell gas and exit fee the verified fresh-fork net is **$0.01955** — **156x below the $5 GO threshold** even at zero cost. The residual is one-shot (1.184e9 wei < 8.35e9 wei minimum unit payout), non-loopable, and its total cannot grow; there is no time-accruing mechanism. Cross-chain economics are also negative: the smallest live ETH→BSC funding quote costs ~$1.72 while the entire extractable value is $0.032, and BSC→ETH has no route at $0.032 with a 1 USDT fixed cost ~$0.06 > gross. What would change the verdict: a new/larger BSC JadeRedeem (or other chain) holding ≥$5 worth of BUSD/USDC at an effectively zero-cost entry, or a BUSD balance above ~156x current; none exists (AVAX sibling only $0.007953). No role/victim wait; confidence HIGH on the NO-GO.

Residual caveats for parent: prior `research/.../waves/wave_67/work/jade-protocol` harness directory was removed from the working tree by an unrelated cleanup during this session; we re-derived everything from live RPC and our own fresh fork harness (`evidence/fork_test.sol`, logs). LI.FI direct endpoint rate-limited (HTTP 429) during collection; quotes saved via public allorigins/r.jina.ai proxies with original URLs preserved, and earlier live direct quotes corroborated (0.001 ETH→BNB $1.5870; 1 USDT→ETH $0.9520) — this does not affect the <$5 hard cap.

## 11. Evidence index

- `evidence/raw_state_fresh.json` — raw JSON-RPC calls/results at fresh pin 142,463,548 (block header/hash/timestamp, code hashes, EIP-1967 slots, config, balances, pair reserves, quotes, gasPrice 0.05 gwei).
- `evidence/raw_state_pin.json` — same at dossier pin 142,435,000; identical balances/code hashes.
- `evidence/fork_test.sol`, `evidence/fork_test_fresh.log`, `evidence/fork_test_pin.log` — Foundry fork harness and PASS logs at both pins (fresh USDT out `31,975,570,038,470,072`, gas components, negative controls over-max/no-approval revert).
- `evidence/calculations.json` — exact arithmetic, hard ceiling $0.03198, net $0.019551, flashloan provider/liquidity checks.
- `evidence/negative_controls.json` — negative controls and live-state invariants.
- `evidence/siblings_overlap.json` — AVAX sibling live state, other chains, duplicate/overlap check against 435 INDEX + 416 reports.
- `evidence/sibling_avax_state.json` — Avalanche block 104,492,215 raw balance 7,953 USDC (6 dec) and 20.73 gwei gas.
- `evidence/prices.json` — DefiLlama live BNB/USDT/ETH/USDC prices with timestamps.
- `evidence/bridge_routes.json` — raw LI.FI quote responses (ETH→BSC 0.001/0.005 ETH; BSC→ETH 0.032 and 1 USDT), original URLs and proxy note.
- `evidence/dexscreener_jade.json` — live DexScreener JADE pair liquidity.
- `evidence/broadcast_dryrun.log` — actual `./run.sh` dry-run output at latest BSC state.
- `evidence/collect_state.py`, `evidence/fetch_market.py`, `evidence/fetch_bridge_quotes.py`, `evidence/compute_economics.py` — reproducible read-only collector/calculation scripts (no secrets; shared read-only `rpclib.py` helper also included).
- **UNVERIFIED:** exact BSC→ETH quote for 0.032 USDT (route returns below-min/no quote; 1 USDT quote provides the fixed-fee bound), and non-target bond contracts on other chains (no permissionless path identified; not counted). Neither affects the decisive $0.032 hard cap.
