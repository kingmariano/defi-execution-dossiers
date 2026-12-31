# EX-414 — Step App — Avalanche C-Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T06:14:58Z (Avalanche C-Chain block 104,430,302, hash `0x8ae29f8e230192263a90e024f8e9edab4bb853ba1f06081a09e33290d4a11471`)
**Dossier:** `extractables/executable_now/EX-414-step-app-uninitialized-lootbox-impl.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is real and still live at block 104,430,302: the Step App Lootbox implementation `0x3760aDa83600ee9D3A59F92F0362EBD9116e3236` is uninitialized (slot 0 = 0, no roles), holds **11,505.673 FITFI**, and anyone can call `initialize(address(0))` then `withdraw(FITFI, balance)`. A fresh 6-test fork suite at the pinned block passes, including an atomic single-tx drainer. **However, the realizable value is not the dossier's $7.27 headline.** The deepest live Avalanche pool (Pangolin FITFI/WAVAX, 65,347,994 FITFI / 10.2701 WAVAX, ~$118 TVL) quotes only **0.001802496 WAVAX = $0.01005** for the entire balance; a zero-slippage upper bound across all pools with ≥$1 TVL is **$0.01928**. Gas is **$0.02312** (direct two-call, 207,351 gas) to **$0.02991** (atomic deployer, 268,187 gas) at `eth_gasPrice` 20,000,000,150 wei and AVAX $5.576 — **net is negative (-$0.0131 to -$0.0199)**. The dossier's CoinGecko `$0.000632` mark is not tradable: CoinGecko search returns no coin, DefiLlama has no price, and Bybit/Bithumb/KuCoin/HTX/DigiFinex delisted FITFI in 2026. **Expected net now = $0; maximum net = $0. NO-GO.** No transaction was signed, broadcast, or moved.

## 1. Dossier re-derivation against live state

- Protocol: Step App (FITFI move-to-earn token; Step App services shut down 2026-08-21). Chain: Avalanche C-Chain, chain id **43114**.
- Implementation: `0x3760aDa83600ee9D3A59F92F0362EBD9116e3236`, live runtime **9,206 bytes**, codehash `0x2dafb932c56901e861c01078e122672041786f743993e6a3ed2788fa00017954` (matches dossier). Selectors include `initialize(address)` `0xc4d66de8` and `withdraw(address,uint256)` `0xf3fef3a3` (plus AccessControl/ERC1155 selectors). Unverified source (Snowtrace/V2 API returns empty name/source); behavior proven on deployed bytecode.
- Live state at pin 104,430,302 (`evidence/raw_avax_state_pin.json`):
  - `eth_getStorageAt(impl, 0)` = `0x00…00` (**uninitialized**); slot `0xfb` = 0; `lootbox()` = `0x0`.
  - `getCode` length = 9,206 B; `keccak256(code)` = codehash above.
  - `balanceOf(FITFI, impl)` = `11,505,673,000,000,000,000,000` wei = **11,505.673 FITFI**.
  - `hasRole(DEFAULT_ADMIN_ROLE, attacker)` = false; `hasRole(DEFAULT_ADMIN_ROLE, 0xEF94…)` = false.
  - `eth_call initialize(address(0))` from `0x…bEEF` at the pinned block succeeds (`0x`); `eth_call withdraw(FITFI,1)` before initialize reverts; proxy `0x2Df7…` `initialize` reverts `Initializable: contract is already initialized`.
  - `eth_gasPrice` = `0x4a817c896` = 20,000,000,150 wei; FITFI totalSupply 4.6e27 (4.6B); implementation other-token balances (USDC, USDT, WAVAX, USDC.e, USDT.e, WETH.e, DAI.e, JOE, PNG, sAVAX) are all 0.
- Fresh fork proof at block 104,430,302 (`evidence/forge_fresh_fork.log`, env `AVAX_RPC`, `PINNED_BLOCK=104430302`): **6/6 PASS** — `test_uninitialized_impl_drain` (gas 207,351; attacker gain 11,505.673 FITFI), `test_atomic_deployer_drains` (gas 268,187; `LootboxDrainer` constructor drains in one tx), `test_negative_withdraw_before_init_reverts`, `test_negative_proxy_reinit_reverts`, `test_old_impl_uninitialized_but_empty`, `testFuzz_withdraw_up_to_balance` (256 runs). Dry-run script (`evidence/broadcast_dryrun.log`) logs `attacker FITFI gain = 11505673000000000000000`, `impl FITFI remaining = 0`, forge estimated total gas 279,883.
- What changed since dossier: state is unchanged for the impl (same slot0, roles, balance). The old implementation `0xfBd1128389a49FED21d49D8c21d2c8c25E8044bd` is **also uninitialized** (slot 0 = 0, `initialize(address(0))` eth_call succeeds) but has zero FITFI/token balances and no `withdraw(address,uint256)` selector. Inventory balances at pin match dossier (proxy 495,300 FITFI; ProxyAdmin 6,077.738524 FITFI; distributors sum ~22,905 FITFI; staking proxy 53.311879 USDC + 0 FITFI; FITFI token contract 854,985.055981 FITFI). Step Network DNS is NXDOMAIN.

Difference table:

| Claim | Dossier | Live at block 104,430,302 | Difference / reconciliation |
|---|---|---|---|
| Implementation codehash / size | `0x2daf…79954`, 9,206 B | same codehash, 9,206 B | confirmed |
| Impl slot 0 / roles | 0 / none | 0 / none | confirmed uninitialized |
| Impl FITFI balance | 11,505.673 | 11,505.673 | confirmed |
| Old impl 0xfbd112… | described as old impl (not called uninitialized) | **also uninitialized** (init eth_call succeeds) but 0 balance & no withdraw(address,uint256) | dossier omission; no value |
| CoinGecko FITFI price / gross | $0.000632 → $7.2716 | CoinGecko search=[]; `/coins/step-app-fitfi` = coin not found; simple-price cached $0.000632 but no tickers/markets; on-chain DEX price ~$8.7e-7 (deepest pool) | **dossier headline overstated realizable value by ~723×**; $7.27 not cash |
| DefiLlama mcap/price | ~$0.00123 → ~$14.15 | `coins.llama.fi` returns no FITFI price | stale/unverifiable; not a market |
| Deepest pool exit | ~$113 Pangolin, last $8.66e-7; "main path sell on BSC/DEX or bridge/OTC" | DexScreener 1 pair $113.23; 10 GeckoTerminal pools total $193.48; Pangolin quote for 11,505.673 FITFI = 0.001802496 WAVAX = **$0.01005** | exit ~$0.01, not $7.27; BSC route unreachable (below) |
| BSC bridge / BSC DEX exit | "FITFI also bridged to BSC 0x7588…; main path sell on BSC/DEX" | ChainPort FITFI pools hold **0 FITFI** on both chains (`0x118cbd…` Avalanche, `0xe4bb…` BSC); ChainPort page says pool private + shutdown notice Dec 1 2026; Multichain legacy routers have no Avalanche deployment at minter addresses; BSC wrapper supply 19,949,684 | **no live Avalanche→BSC bridge / BSC exit**; claim wrong |
| Staking/proxy/authorities | owner-only/privileged | `withdrawTokens`/`withdraw` from attacker from `0xbeef` revert; 0x0be6 paused=true; proxy initialized | confirmed not unprivileged |
| Deployment tx block 92,795,168 | dossier tx `0xb072…` | receipt unavailable from public node (archive timeout) | UNVERIFIED provenance only; codehash/live state proven |
| Step Network chain 1234 | dead | `getent hosts rpc.step.network` NXDOMAIN, curl resolve timeout | confirmed dead |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Avalanche funding (gas token AVAX):** deBridge DLN chain 1→43114 native ETH, live quote (`evidence/bridge_routes.json`):
  - 0.0002 ETH requested (`prependOperatingExpenses=true`) → actual srcIn **0.000269073520806995 ETH ($0.42475)** → **0.05567789618401672 AVAX ($0.31022)**. Enough for >10× the $0.0299 atomic gas.
  - 0.001 ETH requested → srcIn 0.001056223679179922 ETH ($1.66469) → 0.278605952627385228 AVAX ($1.55377).
  - Fallbacks: Relay/LI.FI, 1Click (NEAR Intents), CEX withdrawal to Avalanche C-Chain (KYC), or an already-held AVAX balance ($0.0299 operational minimum).
- **Avalanche → ETH repatriation of proceeds:** deBridge DLN 43114→1 native AVAX: 0.01 AVAX requested → srcIn 0.115969123006209816 AVAX ($0.64675) → **0.000036503095233083 ETH ($0.05753)**; fixed operating cost >> the $0.01005 gross. Fallbacks: Relay/LI.FI, CEX deposit (KYC). There is no economically viable repatriation for a $0.01 gross; net repatriated value ≤ $0.
- **BSC route (where the only indexed multi-thousand-dollar FITFI pool sits):** ChainPort native-token bridge is shut down (Dec 1 2026 last day), pool is private/reserved-wallet-limited, and **both ChainPort pool contracts hold 0 FITFI live** (`0x118cbd7a4769846ad4928598d1f805a509cc8c0d` Avalanche and `0xe4bb1a781ff979e4da5fe98686c5fcac64c8d425` BSC). Multichain `AnyswapV6ERC20` BSC wrapper 0x7588… has minters `0xABd3…` (AnyswapV4Router) and `0x92C0…` (AnyswapV6Router), neither deployed on Avalanche; no live Avalanche→BSC lock/burn path exists. BSC PancakeSwap Infinity pool indexed $6,554.86 at $0.00179 is therefore **unreachable** from the Avalanche FITFI balance. Net repatriated value from the BSC side = $0.
- **Gas-token acquisition:** native AVAX delivered directly by deBridge / DEX swap WAVAX or CEX withdrawal; fallback deBridge 0.0002 ETH (~$0.425) or existing AVAX.
- **Net repatriated value after all bridge/swap costs:** $0 (gross $0.01005 is below even one-way gas $0.0231-$0.0299; impossible to reach $5). Avalanche C-Chain is its own L1 (no separate L1 data fee); carry/opportunity cost = 0 (immediate one-shot); flashloan fee = 0; token acquisition = 0 (attacker receives FITFI from the impl); exit DEX quote above includes Pangolin pool slippage/fees.

## 3. Private mempool / front-running

- Avalanche C-Chain **has no canonical public pending-transaction mempool and no Flashbots Protect/MEV Blocker-style private relay** (those are Ethereum mainnet). Transactions enter a validator queue with first-come-first-served ordering (no gas-price priority auction) and are gossiped between validators; MEV is a latency race rather than a public-mempool sandwich race.
- Mitigation/submission: use the atomic single-tx `LootboxDrainer` deployment (initialize + withdraw + forward in constructor) and submit directly to a low-latency/proximate validator RPC via `AVAX_RPC_URL` (e.g. `./run.sh --broadcast` with a private/direct RPC; do not split into two public txs and do not use public explorers).
- Copycat analysis: anyone observing `initialize(address(0))` in gossip can call it first and take `DEFAULT_ADMIN_ROLE`; first caller wins (one-shot). The entire value is ~$0.010 and gas is $0.023–$0.030, so a rational copycat has negative EV. Worst-case loss to the user is gas only; the role/balance cannot be double-claimed after an atomic deployer tx. There is no way to manufacture privacy beyond direct validator/RPC submission; value is below the economic threshold anyway.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (FITFI / WAVAX):** Not required and not useful. The call sequence borrows **0 tokens**: `initialize(address(0))` + `withdraw(FITFI, balance)` needs only native AVAX gas. Exact capital: 0 token principal + 0.004147 AVAX direct ($0.02312) or 0.005364 AVAX atomic deployer ($0.02991); gas cannot be flash-borrowed because the tx fee must be paid in native AVAX by the sender. No provider liquidity or repayment path is involved; flashloaning FITFI/WAVAX would add a fee and repayment obligation with no benefit and cannot fix the $0.010 exit.
2. **Acquisition-only flashloan:** N/A — the attacker acquires no token/position to trigger the bug; the implementation already holds FITFI and grants the role on `initialize`.
3. **LP/receipt/PT token flashloan:** N/A — no LP/receipt/PT token exists in the path; no token is required to call `initialize`/`withdraw`.
4. **Flashloan + collateralized loop:** N/A — no collateral/debt position and the implementation balance is one-shot (first caller drains, then balance 0; cannot be refilled permissionlessly); no loop can amplify $0.010.
5. **Cross-chain / non-atomic variant:** N/A — the exploit is atomic in one tx. BSC-side liquidity is unreachable (no bridge; ChainPort shut down/empty), so no cross-chain variant exists.
6. **Final determination:** **unnecessary / not applicable** — token principal is 0 and working capital is gas dust $0.0231–$0.0299 (or $0.42475 all-in from ETH treasury via deBridge). Flashloan fee $0; `flashloan_feasible=false`. The binding constraint is exit liquidity/economics, not flashloan availability.

## 5. Minimum capital and loopability

- **All-in minimum capital:** 
  - Direct two-call path: 207,351 gas × 20,000,000,150 wei = 0.004147020 AVAX = **$0.02312** (if AVAX held).
  - Atomic deployer path: 268,187 gas = 0.005363740 AVAX = **$0.02991** (forge dry-run estimate 279,883 gas / 0.005598 AVAX = $0.03121 at base fee; 0.011293 AVAX = $0.06297 at 40.35 gwei max fee).
  - From ETH treasury: deBridge 0.0002 ETH requested → srcIn **0.0002690735 ETH ($0.42475)** → 0.055678 AVAX ($0.31022), enough for all paths; leftover AVAX remains wallet capital.
  - **Fits $500 budget** with ~1,180× room; but the net is negative because gross exit $0.01005 < gas $0.023–$0.030.
- **Loopability:** **No.** One-shot implementation balance; after the first successful `initialize`+`withdraw` slot 0 = 1 and FITFI balance = 0; no function or external flow refills it permissionlessly. No stream/epoch/farm. Loops = 1 maximum; per-loop gross $0.01005 (or $0.01928 zero-slippage upper bound across liquid pools), net negative; stop condition = slot 0 becomes 1 or balance 0. There is no cumulative path to ≥$5 at any time; time does not increase the balance (no time-accruing mechanism).

## 6. Maximum profit and siblings

- **Optimized size / live exit arithmetic:** selling the full 11,505.673 FITFI into the deepest pool (Pangolin pair `0x1bB665942381FB2E67c4dCCb04E6CfE7f130E93C`, reserves 65,347,994.6695 FITFI / 10.2701213023275 WAVAX) via router `0xE54Ca86531e17Ef3616d22Ca28b0D458b6C89106` returns **1,802,495,811,659,845 wei WAVAX = 0.001802495812 WAVAX** (`getAmountsOut` via Pangolin router at pin). WAVAX≈AVAX=$5.576 → **$0.0100507**. 
- Other pools (GeckoTerminal, 10 pools, total reserve $193.48): best price in any pool with ≥$1 TVL is $1.675417e-6/FITFI (Uniswap v4 88%-fee pool with $2.89 TVL); zero-slippage upper bound = 11,505.673 × $1.675417e-6 = **$0.0192768**. A dust pool with $0.000601 TVL shows $0.000111052/FITFI, marking the balance at $1.27773, but it cannot absorb even $0.001 (total reserve $0.0006) and is unexecutable. No route yields ≥$5.
- **Maximum extractable net = $0** (gross max liquid upper bound $0.01928 < gas $0.02312 direct / $0.02991 atomic; actual deepest-pool net = -$0.01307 to -$0.01986).

Sibling table:

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status / evidence |
|---|---|---|---:|---:|---|
| This finding — Lootbox impl | Avalanche | `0x3760aDa8…3236` | 11,505.673 FITFI; DEX exit $0.01005 | $0.01005 gross, net negative | LIVE uninitialized; `initialize`+`withdraw` fork-proven at 104,430,302; `evidence/forge_fresh_fork.log` |
| Old Lootbox impl | Avalanche | `0xfBd1128389a49FED21d49D8c21d2c8c25E8044bd` | 0 FITFI/tokens | $0 | ALSO uninitialized (slot0=0, init eth_call succeeds) but no `withdraw(address,uint256)`; zero balances; `raw_inventory_balances_pin.json` |
| Lootbox proxy | Avalanche | `0x2Df7ac4F161c948960A1eECCc6aB51562200b2bf` | 495,300 FITFI | $0 unprivileged | initialized slot0=1; admin ProxyAdmin `0x68b2…`; init reverts; withdraw role-gated |
| ProxyAdmin | Avalanche | `0x68b2dFC494362AAE300F2C401019205d8960226b` | 6,077.738524 FITFI | $0 | owner `0xEF94…`; no token sweep; `raw_inventory_balances_pin.json` |
| 10 StepApp MerkleDistributors | Avalanche | `0xce3688…`, `0x3990…`, `0xffab…`, `0x250a…`, `0x52af…`, `0x43ae…`, `0xbf0d…`, `0xb287…`, `0xb0ff…`, `0x0be6…` | ~22,905 FITFI | $0 unprivileged | owner-only `withdrawTokens` (attacker eth_call reverts; 0x0be6 paused=true) |
| StepAppStaking proxy / impl | Avalanche | `0x66f163…` / `0x881c20…` | 53.311879 USDC, 0 FITFI; stFITFI insolvent | $0 unprivileged | owner-only withdraw (attacker reverts Ownable); privileged insolvency excluded |
| FITFI token contract itself | Avalanche | `0x714f020C…D1888` | 854,985.055981 FITFI stuck | $0 | ERC20 tokens sent to token contract; no sweep function |
| BSC bridged FITFI / ChainPort / Multichain | BSC | wrapper `0x7588DF…`; ChainPort pools `0x118cbd…`/`0xe4bb…`; minters `0xABd3…`/`0x92C0…` | wrapper supply 19.949M FITFI; Infinity pool indexed $6,554.86; ChainPort pools 0 FITFI | $0 reachable | ChainPort shut down 2026-12-01, private, pools 0 FITFI; no Avalanche deployment at Multichain routers; BSC liquidity unreachable |
| Step Network chain 1234 | Step Network | `rpc.step.network`, `stepscan.io` | dead | $0 | DNS NXDOMAIN / resolve timeout; DefiLlama TVL $0 |
| Duplicate/overlap check | all | 416 `pocs/INDEX.csv` + all execution-campaign reports | n/a | n/a | Only EX-414 covers Step App Lootbox; EX-415 is unrelated Step Finance Solana; known overlaps EX-400/401 vs EX-51 and EX-371 vs EX-150 do not involve Step App. `siblings_overlap.json` |

## 7. Timing, locks and maturity

- No lock, epoch, oracle, reward, or keeper. The gate is simply **first caller of `initialize(address(0))` on an uninitialized implementation**; it is permissionless and available immediately at any block while slot 0 = 0.
- Best execution window: immediate after preflight; first-caller-wins. There is no way to be "first" except atomic private/direct submission; there is no scheduled event to wait for. No maturity date; `maturity_days=0`; `maturity_date` = N/A (immediate one-shot).
- Dated execution calendar (if economics ever flip): **T0 = 2026-12-30T06:14:58Z** preflight + fork/dry-run checks at pin 104,430,302; **T0+0s** confirm slot0=0 and codehash; **T0+~1s** submit atomic `LootboxDrainer` tx via AVAX_RPC_URL; **T0+~2s** tx confirms, FITFI in attacker EOA, impl slot0=1/balance=0; **exit:** attempt DEX sell — currently aborts because $0.01005 gross < gas/negative, so no economic exit; no future maturity can change the one-shot balance (unless a new market/exit appears).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: impl already initialized/front-run, codehash changed, slot0 != 0 or balance 0 | M | H | Script requires chainid 43114, code size 9206, codehash `0x2daf…`, slot0=0, lootbox()=0, balance>0; abort otherwise; atomic drainer | If copycat lands first, path permanently dead; gas lost |
| Market / exit liquidity: FITFI only $0.01005 quote vs $0.023–$0.030 gas, CEX delisted, CoinGecko/DefiLlama marks not tradable | **H** | **H** | **NO-GO**: do not broadcast; use live DEX quote not oracle; only reconsider if a verifiable >$5 exit/liquidity appears | Realizable value near zero; holding FITFI risks total illiquidity |
| Execution: wrong chain/RPC, publicnode rate limit/timeout, nonce/gas/key handling, failed tx | M | L | chain-id + gas preflight, env-only keys, dry-run default, direct RPC, bounded gas; atomic tx reverts cleanly | Wasted gas ≤$0.03 per attempt; no key leakage |
| MEV / front-run / ordering: Avalanche FCFS validator queue + gossip; copycat calls initialize first | M | H | Single atomic LootboxDrainer tx to direct/low-latency RPC; no public split; preflight abort if initialized; low value limits attacker incentive | Copycat can still win gossip race; loss limited to gas |
| Bridge: deBridge/LI.FI outage/quote slippage; ETH→AVAX min $0.425; AVAX→ETH fixed cost > gross | H | M | Fetch fresh quotes; fallback CEX/Relay; do not bridge for <$5; keep AVAX funding leftover | Bridge loses ~$0.11 on 0.0002 ETH round-trip funding; net negative |
| Regulatory / legal: exploiting abandoned/delisted token contract, sanctions/AML, tax | L | M | Read-only default; user legal review before broadcast; permissionless on-chain call; no KYC on-chain; NO-GO recommended | Jurisdictional risk if broadcast |
| Counterparty / admin: Step App owner 0xEF94 / ProxyAdmin 0x68b2 could initialize impl themselves or front-run; team abandoned | L–M | H | Monitor slot0/roles/balance; submit quickly/privately; no privileged dependency in path | Owner/copycat can take balance at any time; value small |
| Token behavior: FITFI standard ERC20 (18 dec, no fee/rebase/blacklist) but illiquid/delisted | H | H | Verified token balance/decimals; sell quote on-chain; no oracle mark counted | Illiquidity makes tokens effectively worthless at size |

- **Worst-case loss:** gas only — 0.004147 AVAX ($0.0231) direct or 0.005364 AVAX ($0.0299) atomic deployer (up to 0.011293 AVAX/$0.063 at max-fee estimate); if ETH funding used, 0.000269 ETH ($0.4248) bridged into AVAX, most of which remains as ~0.0557 AVAX wallet balance (net bridge cost ~$0.115). No principal, leverage, or locked funds; if attack succeeds and FITFI cannot be sold above gas, holding 11,505.673 FITFI is worth ~$0.01 on-chain, not $7.27.

## 9. Execution package

- `broadcast/README.md` — full instructions, addresses, env names, expected output, abort conditions, explorer links, private-mempool route, rollback/exit plan.
- `broadcast/script/StepAppExploit.s.sol` — Foundry script + atomic `LootboxDrainer`; guarded by env `CONFIRM_BROADCAST`; reads `PRIVATE_KEY` only from env in broadcast mode; dry-run logs simulated gain.
- `broadcast/test/StepAppExploit.t.sol` — 6 fork tests at pinned block including negative controls/fuzz.
- `broadcast/run.sh` / `broadcast/submit.sh` — dry-run default; broadcast refuses unless `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` set; chain-id check 43114.
- `broadcast/unsigned_txs.json` — reference unsigned two-step calldata (`0xc4d66de8…`, `0xf3fef3a3…`) and atomic alternative metadata.
- `broadcast/foundry.toml`, `broadcast/remappings.txt`, vendored `broadcast/lib/forge-std/` (unlisted).

Exact commands:

```bash
cd execution-campaign/reports/EX-414-step-app-uninitialized-lootbox-impl/broadcast
export AVAX_RPC_URL=https://avalanche-c-chain-rpc.publicnode.com
./run.sh --dry-run
AVAX_RPC=$AVAX_RPC_URL PINNED_BLOCK=104430302 forge test -vv --fuzz-runs 256
# Broadcast only if explicitly deciding after reading this NO-GO report:
# export PRIVATE_KEY from secret store; export CONFIRM_BROADCAST=YES
# ./run.sh --broadcast    (or ./submit.sh)
```

- Preflight checks enforced by script: chain id 43114; code size 9206/codehash; slot0=0; `lootbox()==0`; balance >0; constructor checks role + full withdraw + transfer.
- Expected dry-run output: `impl FITFI balance 11505673000000000000000`, `attacker FITFI gain 11505673000000000000000`, `impl FITFI remaining 0`, estimated gas 279,883.
- Simulation/fork evidence: `evidence/forge_fresh_fork.log`, `evidence/broadcast_dryrun.log`, `evidence/raw_avax_state_pin.json`.
- Private-mempool submission command: C-Chain has no private relay; use `AVAX_RPC_URL=<direct/low-latency Avalanche RPC>` with `./run.sh --broadcast` (atomic single tx). No public mempool split.
- Rollback/exit: atomic constructor reverts all state if any step fails (loss gas only); if front-run, preflight aborts and path is dead; if legacy two calls used and step2 fails, role holder can still call withdraw; exit DEX is currently uneconomic (NO-GO) — do not sell below gas.

## 10. Verdict and reasoning

**NO-GO (category `no_go`, confidence HIGH).** The uninitialized implementation bug is live and reproducible at block 104,430,302 (6/6 fork tests, 11,505.673 FITFI), but the decisive verified blocker is **economics/exit liquidity**: the deepest live pool returns $0.0100507 for the entire balance, and even a zero-slippage upper bound across all pools with ≥$1 TVL is $0.01928 — both below the $0.02312 direct / $0.02991 atomic gas cost at live gas price and AVAX $5.576. The dossier's $7.27/$14.15 headlines rely on CoinGecko/DefiLlama marks with no observable market (CoinGecko search empty/coin not found, all major CEX delisted in 2026; BSC liquidity is stranded behind a shut-down/empty ChainPort bridge). **Expected net now = $0; max net = $0.**

What would flip the verdict: a verifiable >$5 exit/realizable market for 11,505.673 FITFI after all costs (new DEX/CEX listing with depth, or verified bridge to a liquid BSC pool plus active bridge), or a materially larger balance at the uninitialized impl/another uninitialized value-bearing implementation; also a much lower gas environment cannot alone make $0.01 exceed $5. Until then, do not broadcast. Residual caveats: deployment tx block 92,795,168 receipt is UNVERIFIED due public archive timeout (live codehash/state fully proven); old impl uninitialized but empty; Step Network dead.

## 11. Evidence index

- `evidence/raw_avax_state_pin.json` — pinned block header (104,430,302, hash `0x8ae29f8e…`, timestamp 2026-12-30T06:14:58Z), gas price, code/codehash, slot0, roles, all-core eth_calls, FITFI balances/supply, Pangolin reserves/getAmountsOut, sibling owner/paused/withdrawTokens calls, impl other-token balances.
- `evidence/raw_inventory_balances_pin.json` — all 35 Step App Avalanche inventory addresses: code size, slot0, `initialize(address(0))` eth_call result, ETH wei, 11-token balances at pin.
- `evidence/impl_runtime_code.hex` — raw implementation runtime bytecode (9,206 bytes) fetched at pin.
- `evidence/forge_fresh_fork.log` — 6/6 fork tests at block 104,430,302 (drain, atomic drainer, negative controls, fuzz).
- `evidence/broadcast_dryrun.log` — `forge script` dry-run simulation log.
- `evidence/exit_liquidity.json` — DexScreener/GeckoTerminal raw responses, 10 pools, Pangolin reserve/quote, BSC ChainPort pool balances/live state, realizable upper bounds.
- `evidence/prices.json` — DefiLlama AVAX price ($5.576 at timestamp) / CoinGecko / DefiLlama FITFI (absent).
- `evidence/bridge_routes.json` — deBridge DLN ETH→AVAX / AVAX→ETH quotes (raw), ChainPort pool on-chain balances 0, shutdown/private notes, fallbacks.
- `evidence/calculations.json` — full arithmetic: gross/upper bound, gas at 207,351/268,187/279,883 gas units, net negative, min capital, conclusion.
- `evidence/negative_controls.json` — raw negative-control call results.
- `evidence/siblings_overlap.json` — uninitialized/initializable address scan, value-bearing inventory holders, sibling table, overlap check, Step Network DNS.
- `evidence/collect_avax_state.py` — read-only collector script used for pin reads.
- `UNVERIFIED`: deployment tx receipt/block 92,795,168 from dossier (archive RPC timeout; not material — live codehash/state verified); exact full source of unverified implementation (behavior proven by deployed-bytecode fork tests and selector scan); exhaustive unknown spam-token scan beyond 11 checked tokens (all major tokens 0).
