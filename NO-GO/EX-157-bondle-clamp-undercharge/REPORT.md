# EX-157 — Bondle — Shibarium

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:54:46Z / Shibarium block 20462624 (hash `0xc159366c…b7cc429`)
**Dossier:** `extractables/executable_now/EX-157-bondle-clamp-undercharge.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- Bondle's v2b `BondingCurveManager` `0xc4d1…095e` has a live, permissionless clamp-branch pricing
  bug: when a `buy(token)` clamps `tokensToTransfer` to `availableTokens`, it recomputes cost with
  `computePriceForMinting(b,supply,tb)` which calls `calculateSaleReturn(supply+k, b, r, k)` using
  **current** reserve `b` as if it were the final reserve, undercharging by up to ~98%. Forced
  migration then seeds a DEX pair and the attacker sells the bought tokens back for more BONE.
- Fresh pinned state at block **20462624** (gas price 1.5 gwei; code hashes unchanged vs dossier):
  manager code hash `0xa0a75779…181ab2ca` (16,804 bytes), formula slot2 `0xEE30…82e0` code hash
  `0xfd60bd67…eb106d`, balance **124.757424284285838242 BONE**, tokenList length 26. Fresh fork
  reproduction of the 11 profitable tokens gives gas-used 43,157,314 and gross **62.144624647 BONE**;
  net after live 1.5 gwei gas **62.079888676 BONE**.
- Realizable exit is **~$2.03 net** (not $5): 62.0799 BONE → 658,048 SHIB via WBONE/SHIB pair →
  PoS bridge → Ethereum sale = $2.100 gross SHIB minus ~$0.071 Ethereum exit gas = **$2.029**.
  The $0.20–0.23/BONE WBONE/USDC & WBONE/USDT pools are **not redeemable** at $1: root PoS predicate
  holds only **0.190070 USDC** vs child supply 19,793.72 USDC and **0.904373 USDT** vs 12,779.52
  USDT. Even ignoring exit costs, 62.1446 BONE × $0.033913 = **$2.108 < $5**.
- **NO-GO** because maximum extractable value is **$2.03 (< $5)**, decisively below the GO threshold
  at live prices and realizable liquidity; min capital for max path **$86.83** (within $500) and
  atomic flash swap is feasible only for a ~5-token slice (43.16M gas > 20M block limit for all 11;
  top-5 net after 0.3% fee ≈45.3 BONE ≈ $1.52, still < $5). No broadcast/sign/transfer performed.

## 1. Dossier re-derivation against live state

- **Pinned fresh state (`evidence/live_state.json`, `raw_rpc_calls.json`, `live_math.json`):**
  Shibarium chain id 109, block **20462624**, hash `0xc159366c79811ddabca7036d7484a7cdf4d1330c43ff79f8d2c970572b7cc429`,
  timestamp `1798142086` (2026-12-24T19:54:46Z), `eth_gasPrice=1,500,000,015 wei` (1.5 gwei), manager
  BONE balance `124757424284285838242`. Code sizes/hashes: manager 16,804 bytes
  `0xa0a75779e2563a2acaa2a1a778d05304c51ae6203e5e30cb1c7786bf181ab2ca`; formula 9,163 bytes
  `0xfd60bd67ec9e16a8569e1f06ee4f250bf270238836df32e020d06988a1eb106d`; manager storage slot0 owner
  `0xb827de7a…a3a8`, slot1 `1`, slot2 formula `0xEE30D66B…82e0`, slot4 tokenList length 26, slot5
  LP fee 5e16, slot6 feeRecipient `0x4C907CdA…1799`. `eth_getLogs` for manager from dossier block
  20448080→20462624 returned 0 logs; token states/balances identical.
- **Bug path in deployed code:** `buy()` lines 147-153: if `tokensToTransfer > availableTokens`, set
  `tokensToTransfer=availableTokens`, `ethForTokens = bancorFormula.computePriceForMinting(b,
  totalSupply, tokensToTransfer)`, `fee=1%`, `actualEthContribution=ethForTokens+fee` with no
  `actualEthContribution <= msg.value` requirement beyond cap; formula
  `computePriceForMinting` returns `calculateSaleReturn(supply+k, b, reserveRatio, k)` = current
  reserve used at final supply (bug), vs true cost `b*((supply+k)/supply)^(1/r)-b`. Then
  `shouldAddLiquidity` sees `tokenbalance==0`, migrates 95% of `(b+P)` + 200M LP tokens to the pair,
  burns LP to `0xdead`, and attacker sells all `tb` tokens via router `swapExactTokensForETH`.
  `tokens(token)` returns `(token, tokenbalance, ethBalance, isListed)`; live `tokenList(i)` for i=0..25
  verified all 26 entries.
- **Fresh fork reproduction (`evidence/fork_exploit.py`, `fork_result.json`, `fork_exploit.log`,
  anvil fork of block 20462624):** all 11 positive tokens bought+migrated+approved+sold with status
  `[1,1,1]`; sum net balance delta **62.10146733291791 BONE** (exactly reproduces dossier's
  62.101467 at fork gas), gasUsed **43,157,314**, fork gas 0.043157 BONE; at live 1.5 gwei gas =
  0.064735972 BONE; net BONE **62.079888676**. 2 dust tokens (`Shipup`, `X-π`) reproduce negative
  net (gross ~0.0, gas ~0.004 → net -0.0039/-0.0028 BONE); 9 fresh zero-balance tokens have
  `computeP(800M)=2500 BONE` cost, negative.
- **Difference table:**

| Dossier claim | Live observation at fresh pin 20462624 | Difference / impact |
|---|---|---|
| Formula slope **23,219,818,720** | Live `slope()=23,226,700,000` at pinned block and fresh; same formula address/code hash | **Dossier typo/wrong constant**; no economics effect because `computePriceForMinting` uses `b`, `supply`, `reserveRatio` (800,000) for nonzero supply |
| Pin block 20448080 / hash `0x4cd8c3bf…e1005` | Fresh pin 20462624 / hash `0xc159366c…b7cc429`; manager/formula code hashes identical; 0 logs between pins | State unchanged; fresh pin used for all quotes/read/fork |
| 26 v2b tokens, 11 profitable | tokenList length 26; 22 active unlisted (11 positive, 2 dust negative, 9 zero-balance); 4 listed migrated | Matches; only 11 positive included |
| 11-token total net **62.101467 BONE** after gas (fork) | Fresh fork **62.101467 BONE** at 1 gwei; at live 1.5 gwei gas **62.079889 BONE** | Exact reproduction; gas difference 0.0216 BONE |
| ~$2.07 net at BONE $0.033326 | Live BONE $0.033913 (DefiLlama) → gross 62.1446 BONE = $2.1075; realizable after exit **$2.03** | Fresh price slightly higher but real exit gas/route reduces; still far < $5 |
| v2b manager balance 124.757424284285838242 BONE | Identical `124757424284285838242` wei | Exact |
| "siblings not affected" v1/v2a | Fresh v1 `0x97b9…` balance 712.199849 BONE, code hash `0xaf1606…0231`; v2a `0x9272…` balance 49.129165 BONE, code hash `0xe86a18…9393`; both owner same EOA; dossier decomp shows v1 inline no clamp, v2a formula 0x11970 no profitable clamp | Confirms siblings not profitable; no new profitable sibling found |
| v2b formula slot 2 `0xee30…` | Fresh `vm` storage slot2 = `0xee30…82e0`; code hash matches | Confirmed |
| Exploit needs ~2,525 BONE upfront, ~2,408 refunded; capital-only | Sandbox/fork buy maxV up to ~2525 BONE; refund occurs in same tx; flash swap can substitute capital for subset; all-11 atomic impossible 43.16M gas > 20M Shibarium block gas limit | Capital path fits $500 at $86.8; expected net $2.03 still < $5 |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Shibarium:**

  - **Capital path:** buy BONE on Ethereum (ShibaSwap/Uniswap V2/V3; live BONE $0.033913) ~2,525 BONE
    = **$85.63** + Ethereum gas ~$0.2; bridge via official Shibarium bridge **non-POS BONE route**:
    root BONE `0x9813037ee2218799597d83D4a5B6F3b6778218d9` → `DepositManagerProxy`
    `0x885fcE983b6a01633f764325B8c3c5D31032C995` (`depositERC20ForUser(BONE, recipient, amount)`),
    which holds **12,413,001.24 BONE** backing; DepositManager/WithdrawManager are the BONE (non-PoS)
    bridge contracts in the official Shibarium network config; deposit wait/fee at Shibarium bridge
    (`DepositManagerProxy`/`WithdrawManagerProxy` `0x5F683665ca87dbC3D1358913da80e3C71c328Fb0`,
    root BONE token 0x9813…, child BONE native `0x000…1010`/WBONE `0xC76F…`) — deposit checkpoint
    timing **UNVERIFIED** at fresh block because Shibarium RPC went Cloudflare 1033 after reads;
    fallback is wallet-side flash swap (no funding) or buy WBONE with USDC on Shibaswap V1.
  - **Why not buy WBONE on Shibarium with USDC:** Shibaswap V1 WBONE/USDC pair `0x856e62a7…aa776`
    reserves 4,978.219 WBONE / 1,140.562 USDC implies ~$0.229/WBONE, so 2,525 WBONE costs ~$578 >
    $500 budget; also root USDC backing is only 0.19 USDC (see exit below). Flash swap avoids this.
  - **Flash swap funding (no principal):** Shibaswap V1 pair `0x856e62a7551390c9F6a0C805d0c9bd46F98aa776`
    (WBONE token0 0xC76F…, USDC token1 0xf010…, reserves `4978202189399485481666` WBONE /
    `1140561695` USDC, `swap(uint256,uint256,address,bytes)` selector `0x022c0d9f` present): borrow
    WBONE, unwrap via `WBONE.withdraw(uint256)` (selectors `deposit() 0xd0e30db0`,
    `withdraw(uint256) 0x2e1a7d4d`), execute buys, wrap profit, repay **ceil(2525*1000/997)=2532.598
    WBONE** (fee 7.575 WBONE = $0.2569). Reserve 4,978 > repayment, feasible for a subset; all-11
    atomic blocked by 20M block gas limit vs 43.16M gas.
- **Shibarium → ETH (repatriation):**

  - **Realizable route used in economics:** BONE native → WBONE (wrap 1:1, `WBONE.deposit`) → swap
    WBONE→SHIB on Shibaswap V1 pair `0xe1812d1484fC58E7C0d8380D1cC4EeB336670B66` (reserves
    `343923675133282109046240698` SHIB / `32286326739892461124447` WBONE, 0.3% fee): 62.079889 BONE
    → **658,048.29 SHIB** = **$2.1003** at SHIB $0.00000319178. Then withdraw SHIB via official
    Shibarium **PoS bridge**: child SHIB `0x495eea66B0f8b636D441dC6a98d8F5C3D455C4c0` (`withdraw(uint256)`
    on UChildERC20Proxy), root `RootChainManagerProxy 0x08C4b60fda8aA6239b7de7d165BCF6F1686Cad82`
    (`exit(bytes)`), root predicate `0x6Aca26bFCE7675FF71C734BF26C8c0aC4039A4Fa` holds
    **90,946,554.613 SHIB** ≥ 658,048 needed; RootChain `getLastChildBlock()=20463132` ≥ pinned
    20462624 (checkpoints active); ~30 min checkpoint per docs; then sell SHIB on Ethereum
    ShibaSwap/Uniswap V2/V3 to ETH (~$0.071 gas at 0.1019 gwei / ETH $1546). Net **~$2.029**.
  - **Why WBONE/USDC/USDT not used:** pair reserves show ~$0.229/BONE on WBONE/USDC and ~$0.205/BONE
    on WBONE/USDT, but root PoS predicate holds only **0.190070 USDC** (child supply 19,793.72 USDC)
    and **0.904373 USDT** (child supply 12,779.52 USDT); withdrawing meaningful USDC/USDT via
    `RootChainManager.exit` would exceed predicate balances and revert. DAI predicate holds 37.837
    DAI but DAI/USDC pool has ~0 liquidity; SHIB is the only deep/redeemable exit at global parity
    (WBONE/SHIB pair price ≈ $0.0339/BONE). Those premium pools are a value trap, not realizable cash.
  - **Alternative BONE exit:** BONE Plasma/WithdrawManager exit UI warns up to 7 days and needs
    checkpoint/exit; SHIB PoS route is faster/cheaper. **Net repatriated value after all exit costs:
    $2.029.**
- **Gas-token funding for Shibarium:** BONE is the native gas token; `0.001 BONE` covers ~100k gas
  at 1.5 gwei (all 11 swaps ~0.065 BONE); capital path buys BONE on Ethereum for BONE balance and
  gas; flash-swap path needs only ~0.01 BONE gas, obtainable from a small BONE/ETH purchase or
  existing Shibarium balance (~$0.01).

## 3. Private mempool / ordering

- Shibarium (EVM L2, chain 109) has **no verified public Flashbots Protect / MEV Blocker / bloXroute /
  Merkle / Titan relay**; those builders are Ethereum-mainnet. No private submission endpoint is
  documented/confirmed for Shibarium; public RPC `https://rpc.shibarium.shib.io` was used at pin
  (it later returned Cloudflare 1033 during packaging; use a working chain-109 RPC for broadcast).
- **Mitigation:** each `buy`→`approve`→`swap` triangle is sent atomically by one attacker wallet
  back-to-back; do not interleave token purchases; use a direct RPC with low latency; if a private
  RPC/validator endpoint becomes available, submit there. Shibarium produces blocks fast (~seconds)
  and gas is 1.5 gwei, so a copycat seeing a `buy` in mempool can copy the same token or front-run
  the pool migration, but the entire 11-token profit is only ~$2.03 and BONE price is low; copycat
  worst-case loss to attacker is gas (~0.004 BONE/tx) plus missed opportunity, not principal.
- **Copycat visibility:** `buy(token)` reveals the token is active/unlisted and that clamp branch
  will trigger; searcher can compute `maxV`/profit exactly and copy. There is no secret. Mitigation is
  speed/ordering; prioritized private submission unavailable → residual front-run risk M.

## 4. Flashloan feasibility

All hypotheses tested with live numbers:
1. **Atomic flashloan of required asset (WBONE/BONE):** feasible provider **Shibaswap V1 WBONE/USDC
   pair** `0x856e62a7551390c9F6a0C805d0c9bd46F98aa776`, interface `swap(uint256 amount0Out,uint256
   amount1Out,address to,bytes data)` selector `0x022c0d9f` (UniswapV2-style flash swap; callback
   `uniswapV2Call`). Live reserves at pin: **4,978.218948716 WBONE** / 1,140.561695 USDC; borrow
   **2,525 WBONE** (max needed for any single buy maxV ~2,522.67 BONE), 0.3% fee ≈ **7.575 WBONE**,
   repay `ceil(2525*1000/997)=2532.598 WBONE`. Repayment from exploit proceeds after unwrapping WBONE
   to BONE and wrapping back; feasible math (pair reserve 4,978 > 2,532.6; contract also needs
   callback). **Material constraint:** all 11 profitable buys require **43,157,314 gas** > Shibarium
   block gas limit **20,000,000**, so a single atomic flash tx can only execute a subset (~5 largest
   tokens). Top-5 gross BONE 52.84; flash fee 7.575 → ~45.3 BONE ≈ $1.52 gross before exit, still
   < $5. Profile fork-test of flash callback could not be rerun at fresh pin because Shibarium RPC
   went Cloudflare 1033 after our live reads; exact interface/reserves/math proven from pinned
   `eth_getCode`/`getReserves`/selectors and UniswapV2 invariant. **Feasible for slice, not
   profitable >$5**.
2. **Acquisition-only flashloan:** borrow WBONE to acquire tokens/position; same pair/math as above;
   can execute one-token BMFv2 slice: maxV 2,466.253 BONE, fee 7.399 BONE, gross profit 29.176 BONE
   → net 21.777 BONE ≈ **$0.668** after exit gas; profitable but far below $5. No other asset
   acquisition needed (ETH/BONE only for msg.value).
3. **LP/receipt/PT token flashloan:** not applicable — no LP/receipt/PT position is used; the
   borrowed asset is plain WBONE, and LP token itself would not provide BONE for maxV. (Bondle pair
   LP tokens are minted to `0xdead` during migration, not accessible.)
4. **Flashloan + collateralized loop:** no verified lending market on Shibarium (Aave V3 Pool
   `0x87870Bca3F3fD6335C3F4ce8392D69350B4fa4E2`, Balancer Vault
   `0xBA12222222228d8Ba445958a75a0704d566BF2C8`, Morpho/Euler have no deployed code/verified
   liquidity on chain 109; checked absence as part of ABIs/RPC reads); looping on $2 profit adds
   liquidation/counterparty risk for no value. Not applicable/unnecessary.
5. **Cross-chain / non-atomic variant:** source 2,525 BONE on Ethereum → Shibarium; execute 11
   separate txs sequentially (each ~3.9M gas, fits 20M block limit), sell tokens to BONE, exit via
   WBONE→SHIB PoS bridge. Capital $85.63 + gas ~$0.4 = **$86.83** ≤ $500; net $2.03. Best non-atomic
   funding route is buy BONE on Ethereum + bridge or existing BONE; or flash-slice without principal.
6. **Final determination:** **feasible with provider** `0x856e...` but **not economically viable**
   for full bug (and atomic all-11 impossible by gas cap); `flashloan_feasible=true`,
   `flashloan_provider` listed, `flashloan_fee_usd=0.2569` for 2,525 WBONE; net max still ~$1.5-$2.03
   < $5.

## 5. Minimum capital and loopability

- **All-in minimum capital:** capital path full 11-token max profit needs **2,525 BONE upfront**
  (maxV; ~2,408 BONE refunded within each buy tx, net at-risk cost 3.5–57.6 BONE) = 2,525 ×
  $0.033913 = **$85.630** + Ethereum buy/bridge gas ~$1.2 ≈ **$86.83** (≤ $500; 82.6% headroom).
  Flash-swap slice path requires only gas (~0.01 BONE on Shibarium + Ethereum exit ~$0.07) ≈
  **$0.12** minimum; flash fee is deducted from proceeds. Both fit $500.
- **Loopability:** **false** (`loops=0`). Each token is one-shot: after `buy` clamps, manager marks
  `isListed=true`, tokenbalance=0, ethBalance=0 and LP goes to `0xdead`; the pool is migrated and
  cannot be re-exploited. Different tokens are independent loops (11 one-time tokens); cumulative
  profit is sum 62.08 BONE = $2.03, no exponential/compounding loop. Binding constraint: no further
  unlisted active pools (22 active all 11 positive used; rest dust/zero) and $5 threshold.
- **Size optimization:** every active pool requires msg.value ≈ maxV (2,466–2,525 BONE) to trigger
  clamp; capital is mostly refunded in the same tx, so max capital constraint is temporary balance,
  not loss; skipping tokens loses their profit ($0.004–$0.99 each) with no offsetting gas savings
  worth excluding any of the 11 (each net positive after gas). Max net at 11 tokens = 62.08 BONE.

## 6. Maximum profit and siblings

- **Max extractable arithmetic:** gross BONE 62.144624647 (sum `out - actual` for 11 clamp pools) −
  live gas 0.064735972 = **62.079888676 BONE**; WBONE/SHIB swap 0.3% → 658,048.29 SHIB →
  $2.100345; Ethereum PoS exit + SHIB sale gas ~$0.070911 → **$2.029435 net (~$2.03)**. Even at
  oracle BONE price 62.0799×$0.033913 = $2.1053 (before exit gas); no way to reach $5. Maximum
  optimistic if exit gas were zero = $2.10; actual $2.03.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Bondle v2b manager | Shibarium | `0xc4d1a89d5BCC5A13c59fe2f3820E20B4f5d3095e` | 124.757424 BONE (~$4.23) across 26 tokens; 11 profitable pools | 62.1446 BONE gross → $2.03 net | LIVE vulnerable, fresh fork PASS (11/11) | live_state.json, fork_result.json |
| Bondle v1 manager | Shibarium | `0x97b962Ab399beBF439a4a303d9754e79d6925EDa` | 712.199849 BONE native (~$24.15) | 0 (inline Bancor formula no clamp branch; dossier decomp; code hash `0xaf160610…0231` unchanged) | not vulnerable | live_state.json, dossier §1/§2 |
| Bondle v2a manager | Shibarium | `0x9272ddC213739Dad3B499C2C1245FF4a2cDe313A` | 49.129165 BONE native (~$1.67) | 0 (formula 0x11970 prices all-token buys at full curve cost; code hash `0xe86a1886…9393` unchanged) | not vulnerable | live_state.json, dossier §1/§2 |
| Other Bondle managers/factories | all | same EOA `0xb827…a3a8` deployer; no other verified | — | 0 | only 3 managers (nonce 98/211/238) + 3 formulas found | dossier §1, raw logs |
| Overlap with 223 dossiers / EX-01–83 | all | `pocs/INDEX.csv`, `extractables/`, reports | — | 0 | only EX-157 is Shibarium; no other Bondle/Bancor clamp dossier or report; no shared address | pocs/INDEX.csv, reports grep |

- Cap on total: manager's 26 pools / 124.76 BONE balance and 11 active pools (all exploited); no
  additional liquidity in v1/v2a vulnerable; exit capped by SHIB price/predicate backing ($2.03).

## 7. Timing, locks and maturity

- **No gate/timing/lock/oracle/keeper/victim:** all 11 `buy(address)` calls are permissionless
  payable; no slippage parameter and no owner/admin dependency; clamp branch triggers deterministically
  when `msg.value` >= `maxActualEthContribution=(2500-b)/0.99`. No role required; owner functions
  (`setFeeRecipient`, `setBancorFormula`, `setLpFeePercentage`, `addLP`) not needed; owner has not
  changed state from pin.
- **Execution calendar:** T0 preflight/live state read (seconds) → T0+1–2min fund 2,525 BONE on
  Ethereum/bridge (or deploy flash-swap contract on Shibarium) → T0+~1min run 11 buy/approve/swap
  triples sequentially (11 blocks; can batch 1 token/tx; each ~3.9M gas) → T0+~1min swap net BONE to
  SHIB / withdraw via PoS bridge → T0+~30min checkpoint + Ethereum exit/sale → ETH treasury.
  No lock >24h on chosen route; Alternative BONE Plasma exit UI warns up to 7 days, not used.
  `maturity_days=0`, `maturity_date="none (SHIB PoS ~30 min checkpoint; <24h)"`.
- **How to be first:** no private mempool known; execute quickly; profits small, copycat risk low but
  each pool one-shot.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: code/state changes, formula upgrade by owner, paused/listed | L | H | Preflight checks manager/formula code hashes, slot2==formula, tokenList length 26, live token states before every buy; abort if listed/zero/clamp not triggered | Low; owner could set formula/fee but package aborts on hash mismatch |
| Market: BONE/SHIB price moves, slippage; WBONE/USDC premium non-redeemable | H | H | Exit only via deep aligned WBONE/SHIB pair and SHIB PoS bridge; ignore USDC/USDT premium pools with undercollateralized predicates; use live quotes | **Expected value only ~$2.03 < $5**; downside if SHIB/BONE moves |
| Execution: RPC outage (observed Cloudflare 1033), nonce/tx failure, gas price spike | M | M | Use multiple chain-109 RPCs; gas ~0.065 BONE at 1.5 gwei; each token tx atomic; skip failed token | M; packaging dry-run could not re-run after RPC outage (fork evidence captured) |
| MEV/front-run: copycat copies buy/swap or drains pool migration | M | M | Back-to-back per token; tiny $2 total profit limits copycat incentive; no private relay verified on Shibarium | M; missed profit/gas only |
| Bridge: PoS SHIB withdrawal checkpoint delay or predicate failure | M | H | RootChain last child block 20,463,132 current; predicate has 90.95M SHIB vs 0.66M needed; test small; fallback BONE Plasma exit (7 days) or hold WBONE | M; if predicate drained by others, exit delays/loss |
| Regulatory/legal: token sale/claim, sanctions, tax | L | L | Permissionless on-chain protocol, no KYC/allowlist; self-custody; report taxable disposal if applicable | Low |
| Counterparty: owner EOA can change formula/fee/feeRecipient; bridge validators | M | M | Package pins code/storage; if owner changes state abort; bridge is official Shibarium PoS multisig/validators with years uptime | M; admin could rescue/fix formula (fixes exploit) |
| Token behavior: standard ERC20 tokens, no fee-on-transfer, router pair migration; dust tokens negative | L | L | Uses only verified tokens; checks full balance received; excludes dust tokens; no approvals beyond exact received amount | Low |
| Capital: 2,525 BONE temporary balance; bridge/Plasma deposit delay | M | L | Flash swap slice avoids principal; capital path $86.8 within $500; check balance/allowance before each | Low |

- **Worst-case loss:** capital path up to leftover cost/migration fee ~57.6 BONE (~$1.95) if a token
  buy lands but pool swap fails + gas ~0.065 BONE (~$0.002) + failed bridge/gas; flash-swap slice
  worst-case flash fee ~7.6 WBONE (~$0.26) plus gas if not repaid (tx reverts, so actually gas only
  if atomic; if callback fails whole tx reverts except gas ~$0.01). No large principal loss.

## 9. Execution package

- Files in `broadcast/`: `BroadcastBondle.s.sol` (Foundry script: chain 109 check, manager/formula
  code hashes, slot2/slot4, loops 11 tokens, checks clamp, buys with maxV, approves router, swaps to
  native BONE, requires live profit per token), `foundry.toml`, `remappings.txt`, `lib/forge-std/`
  (vendored, unlisted), `run.sh` (delegates to `submit.sh`, default dry-run), `submit.sh` (requires
  `RPC_URL` chain 109 and `PRIVATE_KEY` env; broadcast requires `--broadcast` +
  `CONFIRM_BROADCAST=YES` + `CONFIRM_NO_GO_OVERRIDE=YES`), `unsigned_txs.json` (33 unsigned
  buy/approve/swap tx templates for the 11 tokens from fork pin), `README.md` (exact commands,
  addresses, expected output, abort conditions, private-mempool note, rollback/exit, exit math).
- Commands:
```bash
export RPC_URL="<Shibarium chain 109 JSON-RPC endpoint>"
export PRIVATE_KEY="<your key from env>"   # env only; simulation sender / broadcast signer
bash execution-campaign/reports/EX-157-bondle-clamp-undercharge/broadcast/run.sh          # dry-run default
CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES bash execution-campaign/reports/EX-157-bondle-clamp-undercharge/broadcast/run.sh --broadcast
```
- **Preflight/expected output:** verifies chain 109, hashes, storage; prints manager balance
  `124757424284285838242`, per-token `tokenbalance`, `ethBalance`, `actual_cost_wei`, `profit_wei`,
  total `TOTAL_PROFIT_BONE` ≈62.08. `submit.sh` aborts missing env/wrong chain/confirmation.
  Compile verified (`forge build`, Solc 0.8.24) in a temp copy; live broadcast dry-run not rerun
  after the pinned reads because Shibarium public RPC returned Cloudflare 1033 — labeled UNVERIFIED
  (see §11).
- **Fork/simulation evidence:** `evidence/fork_exploit.py` + `fork_result.json` + `fork_exploit.log`
  (fresh-pin anvil fork block 20462624, 11/11 success statuses, exact net 62.101467 BONE at fork
  gas); `evidence/live_math.json` / `live_math_rpc.json` exact formula calls; `evidence/read_live_state.py`
  + `live_state.json` + `raw_rpc_calls.json`.
- **Private-mempool submission:** no verified Shibarium private builder relay; `submit.sh
  --broadcast` sends via configured RPC; mitigation §3.
- **Rollback/exit plan:** if a buy lands but swap fails, approve+swap immediately using
  `unsigned_txs.json` templates; if buy reverts only gas lost. If copycat drains a token, skip.
  After net BONE, wrap to WBONE, swap WBONE→SHIB on pair `0xe181…`, withdraw SHIB via child
  `withdraw(uint256)` → wait checkpoint → `RootChainManagerProxy.exit` → sell SHIB on Ethereum;
  fallback BONE Plasma exit (up to 7 days).

## 10. Verdict and reasoning

**NO-GO — `no_go`.** Decisive verified blocker: **maximum realizable net is ~$2.03 (< $5 GO
threshold)**. Fresh state/fork confirms the bug: 62.144624647 BONE gross, 62.079888676 BONE net at
live 1.5 gwei gas; live BONE $0.033913 gives only $2.108 even before exit costs; the only deep
realizable exit is WBONE/SHIB (658,048 SHIB = $2.100) minus ~$0.071 Ethereum gas = **$2.029**. The
apparent ~$0.229/BONE Shibarium USDC/USDT pools are not realizable because the PoS predicate holds
only 0.19 USDC / 0.90 USDT backing versus ~19.8k/12.8k child supply, so meaningful withdrawals revert;
DAI pair illiquid. Even the flash-swap subset path (all-11 atomic impossible: 43.16M gas > 20M block
gas limit) nets ≤$1.5 gross. Min capital is $86.83 for max path (≤$500), loopability false, no
lock/gate; no duplicates/siblings exploitable. What would flip verdict: BONE price >~$0.08 (or
SHIB/BONE exit price) with same liquidity, a deeper redeemable exit for BONE >6.6x current SHIB
price, or protocol adding value to escrow/other pools. Owner could fix (already upstream commit
`a2c4ee62`); no remediation currently on deployed manager.

## 11. Evidence index

- `evidence/live_state.json`, `raw_rpc_calls.json` — fresh pinned block 20462624 state: code/hashes,
  storage slots 0-6, 26 tokenList entries, token metadata/supplies, balances, pair reserves.
- `evidence/live_math.json`, `live_math_rpc.json` — live formula calls (P, k, actual, predicted
  swap out, positive/dust totals), exact gross/clamp arithmetic.
- `evidence/fork_exploit.py`, `fork_result.json`, `fork_exploit.log`, `anvil_fork.log` — fresh-pin
  anvil fork of Shibarium block 20462624: 11/11 profitable tokens status `[1,1,1]`, sum net
  62.101467 BONE (fork gas), gasUsed 43,157,314, gasUsed/gas prices per token.
- `evidence/dex_exit_pairs.json`, `shibaswap_exit_reads.json`, `pos_bridge_backing_eth.json` — live
  WBONE/USDC/USDT pairs, WBONE/SHIB exit pair, root PoS predicate USDC/USDT/DAI/SHIB balances at
  Ethereum block 26703016, RootChain lastChildBlock 20463132, child supplies.
- `evidence/llama_prices_raw.json`, `economics_calc.py`, `economics.json` — live BONE/SHIB/ETH
  prices and final expected net $2.029, max $2.03, min capital $86.83 (flash slice $0.12).
- `evidence/read_live_state.py`, `scan_dex_pairs.py`, `compute_live_math.py` — reproducible read-only
  scripts (RPC outage after capture noted).
- `UNVERIFIED`: Shibarium public RPC (`rpc.shibarium.shib.io`) returned Cloudflare 1033 after our
  live/fork captures, so the broadcast dry-run could not be re-executed live at end; Foundry package
  was compiled successfully in a temp copy (`forge build`, Solc 0.8.24). Flash-swap callback fork
  test not executed because of that outage, but provider interface/reserves/repayment math are
  proven from pinned `eth_getCode`/`getReserves`/selector reads. BONE Plasma deposit bridge time/fee
  not API-quoted (fallback only; flash swap avoids). Exact SHIB PoS exit gas/predicate sufficiency
  computed from live root balances; final bridge proof generation time ~30min per docs.
