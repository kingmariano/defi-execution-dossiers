# EX-42 — Arrowfarm (spcx-usdg) — Robinhood Chain (chain id 4663)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH (on the blocking gate) · **State checked at:** 2026-12-22T01:09:28Z
(Robinhood Chain pin **143741906**, hash
`0x192beb05dfbb2c339dd623a71e27be82093398b349c05cd9c1268be094d2b11c`, timestamp
1797901768; base fee 20,000,000 wei)
**Dossier:** `extractables/conditional/EX-42-arrowfarm-jit-fee-capture.md` ·
**Broadcast package:** `broadcast/`

## 0. TL;DR

- The Arrowfarm `spcx-usdg` vault JIT fee-capture is **live in code and economics**, but
  the trigger is **privileged keeper-only**. At fresh pin 143741906:
  `StrategyPassiveManagerUniswap.harvest(uint256)` reverts for a random caller with
  `NotAuthorized()` (`0xea8e4eb5`); only `StrategyFactory.rebalancers` (keeper
  `0xa7B4877C8cD7B90382EE56796d9a588D3c998cb9`) can harvest. `lastHarvest` is still
  `1796340899` (2026-12-03T23:34:59Z) — **18.07 days stale** at pin. Depositing into the
  vault does **not** trigger harvest (`lastHarvest` unchanged, `lockedProfit` stays `0,0`).
- Fresh fork at pin **143741906**: 350 USDG buys 2.286846446387294368 SPCX, deposit mints
  351,692,215 shares = **14.46%** of post-deposit supply. In the fork test a modeled keeper
  harvest (`vm.prank(KEEPER)` — not attacker-callable) locks 1.343345649539072142 SPCX +
  178.643718 USDG; after 3,601 s unlock, `withdrawAll` + SPCX sale nets **+$54.520900 USDG**
  (gross before attacker gas; ~$54.41 after gas; ~$54.26 after Relay bridge to Ethereum).
- **Expected net now = $0.** Entering now and exiting before a harvest loses **-$1.029535**
  (plus gas) in the fresh fork test; holding waits indefinitely on the keeper with ~$350 of
  SPCX/USDG price exposure and possible JIT dilution by competing depositors. No
  permissionless way to manufacture the trigger was found (tested random harvest revert,
  factory ACL, vault deposit path, `StrategyFactory.keeper`).
- **NO-GO reason:** privileged keeper dependency with no guarantee of action; dossier's
  conditional label is correct but no permissionless trigger exists, and `harvest` is the
  only source of profit. Minimum capital for the conditional trade is ~$350.25 (<$500), and
  the conditional max is ~$54.26, but it cannot be executed now.

## 1. Dossier re-derivation against live state

- **Protocol / chain / addresses:** Arrowfarm Liquidity Manager / Farm-Leverage, Robinhood
  Chain chain id **4663**, native gas ETH. Target vault `spcx-usdg`
  **`0x71B146Ab3824683e0e928d114CCe9CF95BF6CD5f`** (ArrowVaultConcLiq), strategy BeaconProxy
  `0x0D86129112Bc7F6193240b668B527Fa520119530`, implementation
  `0x0B9e902336E3636307879B66Fd5E5F4AEeB50028`, Uniswap V3 pool
  `0xc61284332117c3FB23A2A56cceFFD07F7aF60029` (SPCX/USDG fee 500), SPCX
  `0x4a0E65A3EcceC6dBe60AE065F2e7bb85Fae35eEa` (18 dp), USDG
  `0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168` (6 dp); StrategyFactory
  `0xd626504db63FBe10Ea98a99f52717c5315e9eD46`, owner Safe
  `0xfa1A467D00d6763d3441f18A4abC6A0E1fb10ff2`, keeper/rebalancer
  `0xa7B4877C8cD7B90382EE56796d9a588D3c998cb9`.
- **Code hashes unchanged** vs dossier pin 143431531 (`evidence/deployed_code_hashes.json`):
  - Vault 13,261 bytes, keccak
    `0x490705fe2af134526d2a08f804c534e11eff8ac2ea4f48aa0e7defb339e462fd` (same at old/fresh).
  - Strategy BeaconProxy 283 bytes, keccak
    `0x9e139ba5d2ce32d103b190f3ae2dc5645f7dd5e0f547e96a41b95a6a693dad82`.
  - Strategy implementation 24,131 bytes, keccak
    `0x8c0d3139bb9592d132ec74b819c685269caaef16681be22e3fa82d682d17be66`.
  - Pool 22,142 bytes, keccak
    `0x542a51d81e044d5f0656b30bd86242fef55d60807b81e3a218ae126df770fbbf`;
    StrategyFactory 6,695 bytes, keccak
    `0x22a47e429faa85e4654694854818770dcf6847edd11cd5408412ee30b06633cb`.
  - Source for the newer implementation is unverified/IPFS-gated per dossier; behavior is
    proven on the deployed bytecode at pin. **UNVERIFIED**: local source↔bytecode recompile
    for the unverified implementation.
- **Exact bug path (re-derived from dossier + deployed fork behavior):**
  - Vault shares are priced off `balances()`; unharvested strategy `fees0/fees1` are excluded
    from `balances()` until harvest. `depositFee = 20` bps (0.2%).
  - `strategy.harvest(uint256 minNative)` is restricted by `StrategyFactory.rebalancers`
    modifier/ACL (the dossier's `harvest` auth path; verified in fork: random caller reverts
    `NotAuthorized()` selector `0xea8e4eb5`; keeper call succeeds only when pranked). On
    harvest it claims accrued pool fees (`fees0/fees1`), takes the Arrow/protocol fee
    (observed 9%; exact post-deposit fee values 1,476,204,010,482,496,859 SPCX +
    196,311,777 USDG became locked 1,343,345,649,539,072,142 SPCX + 178,643,718 USDG =
    exactly 91% in LP locked profit), sets `totalLocked/lockedProfit`, then linearly unlocks
    over `DURATION = 1 hours` (`lockedProfit()` -> 0,0 after `vm.warp(+3601)`).
  - A depositor who enters **before** a harvest owns shares during that 1h unlock and
    captures a pro-rata share of the 91% locked fees. With pending fees ~$407 vs vault net
    assets ~$2,063 (`fee/TVL ≈ 19.7%`) and deposit fee 0.2%, a 350 USDG deposit gets 14.46%
    share and captures ~$55.6 gross of the locked stream, netting +$54.52 in the fork after
    the 0.2% deposit fee, both 0.05% pool swap fees and price impact. The wealth transfer is
    from pre-existing LPs; it is not an oracle manipulation (tick moves only 1 tick, isCalm
    stays true; pool maxTickDeviation 10).
- **Live state at pin 143741906** (`evidence/live_state_pin.json`, `siblings_pin_143741906.json`,
  `pinned_block_robinhood_143741906.json`, `fork_poc_and_controls.log`):
  - `vault.totalSupply()` = `2,078,998,530` (unchanged from dossier).
  - Vault `balances()` = `95,433,205,030,488,574` SPCX wei (0.095433205030488574) +
    `2,048,319,414` USDG raw (2048.319414) => ~$2,062.95 at SPCX $153.32. Dossier pin had
    `272,955,884,676,803,472` SPCX + `2,021,249,004` USDG => ~$2,062.81 at SPCX $152.26;
    total value unchanged, composition shifted as SPCX/USDG tick moved -226082 -> ~-225996
    (+~0.86% SPCX). Latest pool snapshot (`pool_state_latest_snapshot.json`) at block
    143752764 shows tick -225981, liquidity 494,478,711,820,036,745, reserves 3,456.417 SPCX
    + 608,364.809 USDG.
  - `strategy.fees0()` = `1,424,516,335,406,607,818` wei (1.424516335406607818 SPCX,
    $218.41 at $153.32); `fees1()` = `188,586,344` raw USDG ($188.586344) => **$407.00 pending**
    — identical raw values to dossier.
  - `lastHarvest()` = `1,796,340,899` (2026-12-03T23:34:59Z) — unchanged from dossier, stale
    18.07 days at pin; `lockedProfit()` = `(0, 0)` (old stale `totalLocked0/1` 54.440e15 /
    7.437956e6 remain on storage but unlocked >1h; no effect on balances).
  - `depositFee()` = `20` bps; `isCalm()` = true; `maxTickDeviation()` = 10; pool fee 500.
  - `StrategyFactory.keeper()` = `0xa7B4877C8cD7B90382EE56796d9a588D3c998cb9`;
    `rebalancers(keeper)` = true; `rebalancers(random)` = false;
    `StrategyFactory.owner()` = `0xfa1A467D00d6763d3441f18A4abC6A0E1fb10ff2`.
- **Difference table: dossier claim vs live observation**

| Item | Dossier said (pin 143431531) | Fresh live observation (pin 143741906) | Difference |
|---|---|---|---|
| Vault codehash / size | `0x490705...62fd`, 13,261 bytes | identical | none |
| Strategy proxy/impl codehash | `0x9e139...ad82` / `0x8c0d31...7be66` | identical | none |
| `fees0/fees1` | 1,424,516,335,406,607,818 SPCX / 188,586,344 USDG | exact same raw values | none; still unharvested |
| `lastHarvest` | 1,796,340,899 (~17.7 d stale at old pin) | 1,796,340,899 (**18.07 d** stale at fresh pin) | same; keeper still inactive |
| `totalSupply` | 2,078,998,530 | 2,078,998,530 | none |
| Vault `balances()` | 0.272955884676803472 SPCX + 2021.249004 USDG | 0.095433205030488574 SPCX + 2048.319414 USDG | composition shifted with tick +~0.86%; total value ~$2,063 same |
| `totalLocked0/1` before harvest | dossier table said 0/0 | stale storage 54,440,024,354,069,060 / 7,437,956 exists; `lockedProfit()` = 0,0 | immaterial: lock fully elapsed; no effect on balances |
| PoC net | +$54.244634 (350 USDG, 2.301088896 SPCX, 351,723,075 shares) | +**$54.520900** (2.286846446387294368 SPCX, 351,692,215 shares, 1446 bps) | +$0.2763 due fresh SPCX price/state; same mechanism |
| Early exit before harvest | ~-$1.27 | **-$1.029535** raw USDG (plus gas) | slightly smaller loss due price move; still negative |
| Gate / trigger | keeper-only harvest, lastHarvest 17.7d stale | identical: random harvest reverts `0xea8e4eb5`, keeper true; deposit does not harvest | confirmed; no permissionless trigger found |
| Sibling `ramses-usdg-pltr` | secondary net ~+$2.78 | fees0 1,650,887 USDG raw ($1.650887) + fees1 8,836,533,621,537,697 PLTR raw; lastHarvest 0; dust TVL | smaller than primary, same keeper gate; not material |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Ethereum → Robinhood Chain gas ETH:** Robinhood native gas token is **ETH**. Relay intent
  quote 0.01 ETH -> **0.009979762436672441 ETH** (`evidence/relay_eth_to_robinhood_0.01eth.json`,
  requestId `0x179790144721d6aa42799abdfcc04753ea1a69833eb311ed10a6ac544f32f758`), fill ~1 s,
  total impact -$0.029929 (-0.20%), L1 gas 0.000005098631581248 ETH (~$0.008). Fallback:
  canonical Arbitrum bridge (Robinhood Chain docs: trustless L1↔L2 deposit via Delayed Inbox
  ~10 min, withdrawal ~7-day challenge + L1 claim).
- **Ethereum USDG → Robinhood USDG (350 USDG principal):** Relay quote input 350 USDG
  (Ethereum `0xe343167631d89B6Ffc58B88d6b7fB0228795491D`) -> **349.907243 USDG** on Robinhood
  (`0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168`), fill ~1 s, total impact **-$0.114095
  (-0.03%)**, L1 gas 0.000012632526684992 ETH (~$0.019), relayer fee 0.092757 USDG
  (`evidence/relay_usdg_eth_to_robinhood_350.json`, requestId
  `0x17979014511f4073eed78d8579093acab1adf49dd8d2aaea1d69c7c1e69fac38`). Fallback:
  canonical Arbitrum bridge (USDG bridged ERC20, ~10 min) then swap on Robinhood pool, or
  LayerZero OFT/Stargate/CCIP partners documented by Robinhood Chain; USDG is an OFT per
  docs.
- **Robinhood USDG → Ethereum ETH (profit):** Relay quote input 54.589477 USDG ->
  **0.036798017800546175 ETH** on Ethereum, fill ~4 s, total impact **-$0.152238 (-0.28%)**,
  origin gas 0.0000022603240296 ETH (~$0.0033), relayer fee 0.079807 USDG
  (`evidence/relay_usdg_robinhood_to_eth_54.59.json`, requestId
  `0x17979014152366de6a0d995d9ac9275dfba802905661146b507ba5e98435ffd4`). Scaling to
  54.5209 USDG -> ~$54.37 before execution gas, ~$54.26 net. Fallback: canonical
  Robinhood/Arbitrum withdrawal ~7-day challenge + L1 claim gas (slow, gas cost but still
  small relative to $54); Relay/Across/CCIP/Stargate fast routes; or hold USDG on Robinhood.
- **Net repatriated value after bridge/swap costs (conditional on keeper harvest):**
  ~$54.26 after $0.108 execution gas and ~$0.152 bridge impact. At current state the vault
  cannot be harvested by the attacker, so expected now = $0; early exit loses $1.03+ gas.

## 3. Private mempool / front-running

- **Robinhood Chain (EVM L2, Arbitrum Orbit):** operates a sequencer feed/RPC; there is
  **no public pending-transaction mempool** like Ethereum L1. Transactions go directly to the
  sequencer RPC `https://rpc.mainnet.chain.robinhood.com` (or another provider/own node);
  ordering is by sequencer, optionally via Priority Gas Auctions (PGA tips) per Robinhood /
  Arbitrum docs. No Flashbots Protect / MEV Blocker / private bundle endpoint is documented
  for Robinhood Chain; `BROADCAST_RPC_URL` defaults to the direct sequencer. The sequencer and
  RPC provider still see the transaction before inclusion; that is unavoidable and mitigated
  by using one direct sequencer route and setting slippage floors (`MIN_SPCX_OUT` /
  `MIN_USDG_OUT`, defaults 0 only for simulation).
- **Copycat/front-run analysis:** the deposit is a public vault deposit + public Uniswap swap;
  a competing JIT bot can also deposit before the same keeper harvest and dilute the
  attacker's share, and a searcher cannot steal the attacker's deposit shares (they belong to
  `msg.sender`). The exit `withdrawAll` pays the caller's own shares to the caller; a searcher
  cannot redirect the payout. The decisive race/front-run risk is not a classic sandwich but
  **dilution/ordering around an external keeper harvest that the attacker cannot see or
  trigger** (no keeper tx in public mempool; attacker only learns after the fact). No private
  route can make the keeper harvest happen sooner. This supports NO-GO.
- **Non-EVM:** N/A (EVM Orbit L2).

## 4. Flashloan feasibility

- **Hypothesis tested:** atomic flashloan of 350 USDG or SPCX to deposit just before keeper
  harvest.
- **Result: impossible/not useful as an atomic flashloan.** Profit requires holding vault
  shares across an external keeper harvest and then **3,601 seconds** (>1h) for
  `lockedProfit` to unlock; an atomic flashloan cannot remain outstanding for an indefinite
  keeper wait + 1h, and the harvest trigger is privileged. Even if a keeper happened to
  harvest in the same block, the 1h linear unlock is non-atomic; flashloan repayment would be
  due before unlock, so the attacker would have to repay from other funds and hold share
  exposure. Fee math: Aave V3 USDG flash premium ~0.05% on 350 USDG ≈ $0.175 + wrapper gas;
  Balancer 0% still requires callback/contract and can't solve non-atomic hold. Not
  feasible for a true flashloan; own capital (~$350) is needed for a non-atomic deposit.
- **Variants:** acquisition-only flashloan (could buy SPCX, but cannot hold 1h atomically);
  LP/receipt token flashloan (no LP receipt token required; vault shares themselves are
  minted by deposit); collateralized loop (not applicable; no lending market for these vault
  shares documented, and 1h exposure); cross-chain atomic (not possible across L1/L2 with
  keeper timing). Best non-atomic funding: own 350 USDG + 0.01 ETH gas bridged to Robinhood;
  all-in ~$350.25, fits $500.
- **Verdict:** **not feasible / non-atomic** (`flashloan_feasible=false`, fee $0).

## 5. Minimum capital and loopability

- **All-in minimum capital:**
  - Principal: **350 USDG** (`USDG_AMOUNT=350000000` raw; fork optimal size relative to
    pending fee stream/vault TVL; dossier's $18.4k theoretical optimum is far above $500 and
    the pool tick/calm band/manual acquisition limits larger sizes anyway).
  - Acquisition: USDG bridge total impact $0.114 + L1 gas $0.019 (Relay 350 USDG quote) ≈
    $0.133.
  - Robinhood execution gas: 3,617,205 gas * 20.13M wei = 0.00007281 ETH ≈ **$0.108**
    (conservative; includes keeper harvest gas attacker won't pay; attacker 4 txs ~< $0.10).
  - Optional 0.01 ETH gas top-up via Relay: input $14.79, output 0.009979762 ETH, impact
    $0.0299, mostly remains unspent in wallet (peak working balance ~$365).
  - All-in consumed/capital requirement **≈ $350.25** (principal $350 + $0.133 bridge +
    $0.108 gas). **Fits $500** (headroom ~$149.75).
- **Loopability: NO.** The JIT capture is one-shot per keeper harvest; there is no
  permissionless harvest to repeat, and the attacker cannot manufacture a second fee stream.
  If a keeper eventually harvests, the attacker exits once; a new deposit for a future
  harvest requires a new external keeper harvest (unbounded wait). Number of loops under
  attacker control = **0**. Binding constraint: keeper-only trigger + 1h unlock; stop
  condition: exit after `lockedProfit()==(0,0)` following an observed harvest, or abort/exit
  early if no keeper action occurs (loss ~$1.03 + gas).

## 6. Maximum profit and siblings

- **Optimized size / max extractable at current state:** at current pending fees and TVL, a
  350 USDG deposit gives 14.46% share and gross net +$54.520900 (fork proof). The theoretical
  JIT model (`D* = sqrt(F*V/c) - V` with V≈$2,063, F≈$370, c=0.002) gives ~$18k size /
  ~$327 gross, but: (a) acquiring >~$3.5k SPCX in the same pool moves tick >10 and fails
  `isCalm`; (b) capital >$500; (c) still gated by keeper. Max under $500 budget ~350 USDG
  deposit => **+$54.5209 gross / +$54.41 on RH after gas / +$54.26 net repatriated**,
  **conditional on keeper harvest**. At current state no profit is executable now ($0);
  early exit is -$1.03.
- **Sibling table (all 37 Arrowfarm vault/strategy pairs queried at pin 143741906;
  `evidence/siblings_pin_143741906.json`):**

| Target | Chain | Address | TVL / live balances at pin | Pending fees at pin | Estimated extractable (if keeper harvests) | Status / evidence |
|---|---|---|---|---|---|---|
| `spcx-usdg` (primary) | Robinhood 4663 | vault `0x71B146Ab3824683e0e928d114CCe9CF95BF6CD5f` | 0.095433 SPCX + 2,048.319414 USDG (~$2,063) | 1.424516335 SPCX ($218.41) + 188.586344 USDG = **$407.00** | **+$54.52 gross / $54.26 net repatriated** (fork at pin); 14.46% share with 350 USDG | live, keeper-only `harvest`; fork-proven |
| `arrowfarm-usdg` | Robinhood 4663 | `0x03063fCB6DaC22F0D8468F55E4c9EC41669661a0` | 3,113.4327 ARROWFARM + 13,314.762713 USDG (token0 ARROWFARM unpriced) | 11.850361646951099536 ARROWFARM + 25.439359 USDG | Small (<$5 approx; token0 illiquid/unpriced; USDG fees $25.44; lower fee/TVL than primary) | same keeper-only harvest; lastHarvest 1796336669 |
| `weth-usdg` | Robinhood 4663 | `0xAD63337A24C388c06c6bE12FfE5a206260dEE7a6` | 0.049152 WETH (~$73) + 0 USDG | 0.001223921558 WETH ($1.82) + 2.694799 USDG = $4.51 | <$1 approx (deposit fee 0.2% vs $4.51 fees/TVL; tiny) | keeper-only; lastHarvest 1790561097 |
| `mcd-usdg` | Robinhood 4663 | `0x669E2E00630Fe5618812363fB0c7cbC547818B36` | 0.083219 MCD + 79.640719 USDG | 0.008581284960 MCD + 2.416891 USDG | dust (<$1; MCD unpriced, lastHarvest=0) | keeper-only; no harvest since launch |
| `tsla-usdg` | Robinhood 4663 | `0x11f5d344B64CC31351Cdb92fbEE1395DFC8d20B9` | 0.259083 TSLA + 68.330078 USDG | 0.004196862174 TSLA + 1.587676 USDG | dust (<$1; TSLA unpriced, lastHarvest stale 1794317758) | keeper-only |
| `ramses-usdg-pltr` | Robinhood 4663 | `0x7A6499D9da0AB86e17B16Daa0C4Cc75D1cD32C79` | 1.650887 USDG + 0.029996764 PLTR (tiny TVL) | 1.650887 USDG + 8.836533621537697e15 wei PLTR (~0.008836 PLTR) | ~$1–3 approx conditional; lastHarvest=0 | keeper-only; dossier secondary net ~+$2.78 at different state; smaller than primary |
| `fables-ai-usdg` | Robinhood 4663 | `0x83ccd6eD0cC3C9D293cDa7B03762544650306a57` | 0 AI + 38.529882 USDG | 73.407775411793200315 AI + 1.351599 USDG | tiny/illiquid (AI token unpriced) | keeper-only |
| Other 30 vaults (incl. `fables-*`, `ramses-*`, `googl-usdg`, `gme-usdg`, `usdg-nvda`, `velo-*`, `usdgSteakhouse`) | Robinhood 4663 | see `siblings_pin_143741906.json` | mostly dust/0 or small | 0/dust pending fees or unpriced stock-token dust (e.g. `gme-usdg` 0.048 GME + 1.20 USDG; `fables-pons` 1.395 PONS + 0.088 USDG) | $0 / dust; `usdgSteakhouse` ERC4626 has no strategy fees0/fees1 getter | all strategy harvest restricted to keeper; no comparable value |
| `usdgSteakhouse` (erc4626-morpho, not CL JIT) | Robinhood 4663 | `0x914E4d506C9E6A2Ccb54AB59302ecf4771617305` | totalSupply 15,426,132,202,324,673,247,405 shares; not a strategy fee vault | n/a | $0 for this bug | not applicable |

- **What caps the total:** keeper-only trigger (the decisive cap = zero executable now);
  pending fees $407 and vault TVL $2,063 cap conditional profit at ~$54; SPCX/USDG pool
  depth and 10-tick calm band cap larger deposits; 1h unlock and competing JIT deposits
  reduce share. No other vault has larger pending fees; no permissionless sibling found.

## 7. Timing, locks and maturity

- **Gate:** `StrategyFactory.rebalancers` (keeper `0xa7B...`) calling
  `strategy.harvest(uint256 minNative)`. Next occurrence: **unknown/unscheduled**; last
  harvest was 2026-12-03T23:34:59Z, **18.07 days** before pin; no public schedule/keeper bot
  activity on-chain. Attacker cannot call harvest (`NotAuthorized 0xea8e4eb5`), cannot
  manufacture it through vault deposit/withdraw, SwapRouter, or staking; no permissionless
  trigger found. `StrategyFactory.rebalancers` can only be changed by owner Safe
  `0xfa1A...`, a privileged role not held.
- **Locks > 24 h:** the post-harvest linear unlock is only **3,600 s (1h)**, not >24h; but
  the gate wait is indefinite (>24h in practice, already 18 days). If a harvest occurs:
  `maturity_days` for the profit stream = **1/24 = 0.0417 days**; `maturity_date` is
  conditional (`T+1h after next unscheduled keeper harvest`), no calendar date exists.
- **Ways to shorten/bypass:** no secondary market or transferable receipt for the vault
  shares documented; shares are ERC-20 transferable, so a holder could sell shares on a
  secondary market if one exists (none found), but buyer would still need keeper harvest;
  smaller slices reduce exposure but same gate; borrowing against shares not found. Nothing
  removes the keeper dependency.
- **Dated execution calendar:**
  - T0 now (2026-12-22T01:09Z pin; state stale 18.07d): deposit 350 USDG -> SPCX -> vault.
    Attacker holds shares; `lastHarvest` unchanged; no fees claimable.
  - **Gate: unknown date G** — keeper calls `harvest(uint256)`. Before G, exit loses $1.03
    + gas; after G, fees lock and `lockedProfit` decays linearly to 0 over 1h.
  - G + 3,601 s: earliest `withdrawAll` after full unlock; sell SPCX -> USDG (realized
    gross +$54.52 gross before gas). If keeper never calls, this date never arrives; attacker
    may exit anytime at -$1.03+ and get principal back minus fees/price move.
  - G + ~3,601 s + few seconds: Relay USDG→ETH (~4 s) to Ethereum; net ~$54.26 conditional.
  - **Gate cannot be manufactured:** wait is uneconomic/uncertain as an executable strategy
    (expected net now $0); dossier's low confidence correctly flagged keeper timing.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: unverified newer strategy source/hidden bug; upgrade via beacon/admin | L | H | Vault/strategy/impl codehash checks at preflight; fork-verify exact deployed behavior at pin; monitor beacon upgrades | source unverified (UNVERIFIED); governance/upgrade could change logic; preflight abort |
| Smart contract: oracle/calm band manipulation (`maxTickDeviation=10`, 120s TWAP) | L | M | Fork test moves tick only 1 tick; isCalm stays true; no oracle manipulation attempted; deposit/exit gated by calm | larger buys >~$3.5k move tick >10 and fail; small 350 USDG safe |
| Smart contract: vault solvency/accounting or ERC4626/staking path bug | L | H | Fresh fork preview/deposit/withdraw/harvest matches; totalSupply/balances reconcile; only uses documented functions | unverified strategy internals; fork proof at pin only |
| Market: SPCX price/IL exposure during indefinite keeper wait | H | M | Small size; can exit anytime before harvest at -$1.03; hedge SPCX if desired | ~$350 notional exposed to SPCX/USDG move for days/weeks; could exceed $54 conditional profit; blocks GO |
| Market: pool liquidity/slippage on exit (SPCX/USDG fee 500; thin ~$608k USDG + 3,456 SPCX latest) | L | L | 350 USDG size moves tick ~1; fork swap output measured; use MIN_SPCX_OUT/MIN_USDG_OUT | pool state can move; contract/script catches failed swap; token remains in wallet |
| Execution: gas/RPC/nonce/key handling; wrong chain | L | L | chain-id 4663 preflight; codehash/state checks; env-only key; dry-run; low gas (~$0.11) | failed tx costs gas only; key handling is user-side |
| MEV/front-running: competing JIT depositors dilute share; no public mempool but sequencer sees tx | M | H (relative to conditional $54) | Private/sequencer direct submission; cannot hide intent from vault observer; tiny pool; single-stage tx; size limited | Another bot can deposit just before keeper harvest and take share; attacker cannot predict keeper; no private-mempool protection exists for this |
| Keeper/privileged gate: keeper never harvests or delays (18.07d stale), harvest restricted | **H** | **H** | None available — no permissionless trigger; monitor `lastHarvest`/mempool nonexistent; exit early only at -$1.03 | **Decisive NO-GO blocker**; principal/IL exposure indefinite |
| Bridge: Relay USDG/ETH route failure, rate-limit, price/fee change; canonical 7-day + L1 claim gas | M | M | Live Relay quotes, fallback canonical Arbitrum bridge (7d) or hold USDG on Robinhood; small amount keeps absolute fee low | if routes fail, value held on Robinhood; L1 claim gas/7d delay; still conditional on keeper |
| Counterparty: vault owner/keeper/admin (Safe) pause/upgrade/change fee/rebalancer | L | H | Preflight checks; no deposit if state changed; monitor; exit principal if needed | admin can change rules; attacker cannot influence keeper |
| Regulatory/legal: tokenized stock SPCX/USDG issuer restrictions, securities/AML, jurisdiction | L | M | Permissionless on-chain self-custody; no KYC in path; small size; no reliance on CEX | tokenized stock may carry transfer restrictions/regulatory risk; no legal opinion; not needed for NO-GO |
| Token behavior: USDG/SIPC transfer controls (paused/isBlocked seen in token proxy traces) | L | M | Fork test succeeded; preflight balances; script checks receipt; no blacklist addresses used | central issuer could block address; standard token risk |

- **Worst-case loss including gas/bridge:** if the attacker deposits 350 USDG and the keeper
  never harvests, then exits immediately: ~**-$1.03** + gas ~$0.11 + bridge impact $0.13 ≈
  **-$1.27** (dossier's ~$1.27 matches). If SPCX price falls materially while holding for an
  indefinite keeper wait, loss scales with ~$350 notional (e.g. -10% = -$35, -50% = -$175),
  which can exceed the conditional $54 profit. Worst-case without price move ~-$1.3; with
  adverse move up to portion/all of $350 principal. Conditional upside ~+$54.26. Asymmetric
  and gated.

## 9. Execution package

- **Files** (`broadcast/`): `README.md`, `foundry.toml`, `run.sh`, `submit.sh`,
  `script/ArrowfarmJit.s.sol`, `test/ArrowfarmForkVerification.t.sol`,
  `src/TickMath.sol`, `unsigned_tx.json`, `calldata.json`, vendored `lib/forge-std/`.
  `evidence/` has pin header, live state, sibling scan, code hashes, fork log, dry-run log,
  prices, Relay quotes, calculations, UNVERIFIED.
- **Exact commands:** see `broadcast/README.md`:
  ```bash
  cd broadcast
  export RPC_URL="https://rpc.mainnet.chain.robinhood.com"
  export SENDER="<your-address>"
  ./run.sh --dry-run                      # STAGE=deposit default; local cheat-funded simulation
  # pinned fork proof + controls (uses archive/recent RPC; set PIN_BLOCK=143741906)
  forge test --match-contract ArrowfarmForkVerificationTest -vv
  # NOT RECOMMENDED broadcast (NO-GO; double acknowledgement required):
  export PRIVATE_KEY="<env-only>"
  CONFIRM_BROADCAST=YES ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_KEEPER_GATE STAGE=deposit ./submit.sh --broadcast
  # after an observed keeper harvest + >1h: STAGE=exit ./submit.sh --broadcast
  ```
- **Preflight checks / expected output:** chain id 4663; vault codehash
  `0x490705...62fd`; strategy codehash `0x9e139...ad82`; `vault.strategy()==STRAT`;
  `depositFee()==20`; `fees0/fees1>0`; SwapRouter02 code present; sender USDG (deposit) or
  shares (exit). Dry-run at block 143748077 logs `USDG_in 350000000`, `SPCX_out
  2280196942118836552`, `preview_shares 351687096`, `shares_after_deposit 351687096`.
  Fork at pin 143741906 logs `net USDG raw profit: 54520900` (gross +$54.5209) and error
  control `0xea8e4eb5` for random harvest.
- **Abort conditions:** wrong chain id; codehash mismatch; zero pending fees; missing
  SENDER (dry-run); missing CONFIRM_BROADCAST/ACKNOWLEDGE_NO_GO/PRIVATE_KEY (broadcast);
  `STAGE` not deposit/exit; zero USDG/share balance; swap output zero; preview shares zero.
- **Simulation/fork evidence:** `evidence/fork_poc_and_controls.log` (3 tests PASS:
  fresh JIT + keeper prank harvest + wait/exit; random harvest revert control; deposit no
  harvest/early exit negative control), `evidence/broadcast_dryrun.log`.
- **Private-mempool/order route:** Robinhood Chain has no public mempool / no Flashbots-style
  private endpoint; direct sequencer RPC `https://rpc.mainnet.chain.robinhood.com` (default
  `BROADCAST_RPC_URL`), optional PGA tip if needed. No attacker-triggerable harvest exists;
  competing JIT deposits are unavoidable dilution. Use single tx per stage + slippage floors
  (`MIN_SPCX_OUT`/`MIN_USDG_OUT`).
- **Rollback / exit plan:** if deposit lands and keeper never harvests, call `STAGE=exit` to
  withdrawAll + sell SPCX, recovering principal minus ~$1.03 fees/price impact; if keeper
  harvest occurs, wait until `lockedProfit()==(0,0)` (>=3601s after harvest) then exit; if a
  second harvest relocks fees, wait again. If a swap fails, tokens remain in sender wallet;
  sell manually later. If deposit tx reverts, gas only lost; USDG remains.

## 10. Verdict and reasoning

**NO-GO (`no_go`, confidence HIGH).** The economics are real **conditional on a keeper
harvest**:
- Fresh fork pin **143741906** proves: deposit 350 USDG -> 2.286846446387294368 SPCX,
  351,692,215 shares (14.46%); keeper harvest locks 1.343345649539072142 SPCX + 178.643718
  USDG; after 3,601s withdraw+sell yields final USDG 25,054.520900 vs 25,000 ->
  **+$54.520900 gross**; attacker gas ~$0.108; Relay bridge impact ~$0.152 -> **~$54.26 net
  repatriated**; all-in capital **$350.25** fits $500.
- **Decisive blocker:** `harvest(uint256)` is restricted to `StrategyFactory.rebalancers`
  (only keeper `0xa7B...` confirmed true; random reverts `0xea8e4eb5`); `lastHarvest` is
  18.07 days stale; deposit does not harvest; no permissionless method to trigger. Entering
  now and exiting before harvest nets **-$1.029535** plus gas; holding has ~$350 exposure and
  unbounded wait. Per the campaign brief, a finding requiring a privileged role we do not
  have / a keeper who will not act is **NO-GO**. It is not `triggerable_conditional` because
  we did not find a permissionless way to manufacture the trigger. It is not `maturity_gated`
  because there is no scheduled gate/maturity date—only an unscheduled privileged event.
- **What would change the verdict:** observed keeper harvest tx (or proof of a permissionless
  harvest/force path via a new role/contract), or a new public trigger that calls harvest
  without privilege; then re-run preflight immediately after harvest (before +1h unlock) and
  the conditional +$54.26 could be booked (still below $5? no, $54 > $5, but only if
  permissionless trigger exists; with keeper-only and no trigger, expected now $0). Also
  larger pending fees/TVL or lower deposit fee could raise conditional profit but never
  removes the gate.
- **Residual caveats parent must know:** unverified newer strategy source (fork-proven
  behavior); exact pin state pruned on public RPC but log/snapshot evidence saved; sibling
  token0 prices partially unpriced; dry-run logs at block 143748077, pinned fork at 143741906.

## 11. Evidence index

| File | Contents |
|---|---|
| `evidence/pinned_block_robinhood_143741906.json` | raw Robinhood block header at pin 143741906, hash `0x192beb...d2b11c`, timestamp 1797901768 = 2026-12-22T01:09:28Z |
| `evidence/live_state_pin.json` | key vault/strategy state at pin (balances, fees, lockedProfit, lastHarvest, depositFee, maxDev, isCalm) |
| `evidence/siblings_pin_143741906.json` | all 37 Arrowfarm vault/strategy states at pin + factory owner/keeper/rebalancers ACL |
| `evidence/deployed_code_hashes.json` | vault/strategy/impl/pool/factory keccak and sizes, unchanged vs dossier |
| `evidence/fork_poc_and_controls.log` | `forge test` at pin 143741906: 3 PASS (fresh JIT + keeper harvest + 3601s exit net +$54.520900; random harvest revert `0xea8e4eb5`; deposit no-harvest + early exit -$1.029535) |
| `evidence/broadcast_dryrun.log` | `run.sh --dry-run` at block 143748077: preflight, router swap 350 USDG -> 2.280196942118836552 SPCX, preview deposit 351,687,096 shares |
| `evidence/calculations.json` / `calculations.md` | full arithmetic: fees $407, locked $384.60, gross $54.5209, gas $0.108, net RH $54.41, net repatriated $54.26, early exit -$1.0295, capital $350.25 |
| `evidence/pool_state_latest_snapshot.json` | pool slot0/liquidity/reserves latest block 143752764 (public pruned pin storage) |
| `evidence/prices_defillama.json` | DefiLlama/Gecko prices: SPCX $153.32, USDG $1.000034, ETH $1487.504 |
| `evidence/relay_eth_to_robinhood_0.01eth.json` | raw Relay quote 0.01 ETH -> 0.009979762 ETH on Robinhood |
| `evidence/relay_usdg_eth_to_robinhood_350.json` | raw Relay quote 350 USDG -> 349.907243 USDG on Robinhood, impact $0.114 |
| `evidence/relay_usdg_robinhood_to_eth_54.59.json` | raw Relay quote 54.589477 USDG -> 0.036798018 ETH, impact -$0.152 |
| `evidence/UNVERIFIED.md` | exact unverified items/blockers |

**UNVERIFIED blockers (exact):**
1. **Keeper harvest timing/liveness** — privileged `StrategyFactory.rebalancers`-only trigger;
   no schedule/promise keeper acts; cannot trigger permissionlessly (decisive).
2. **Unverified newer strategy/vault implementation source** — IPFS metadata inaccessible;
   local compile-match not possible; deployed behavior fork-proven at pin.
3. **Exact pinned storage re-query** — public RPC pruned historical state after capture;
   pinned fork log and pin-time sibling snapshot saved; reproduce with archive RPC.
4. **Relay cross-chain quotes not executed** — raw live API quotes saved, no funds moved;
   actual fill may vary.
5. **Secondary sibling token0 prices** — several stock/meme tokens unpriced; estimated
   extractable for those is approximate/dust, all keeper-gated.
6. **Harvest fee/lock math from fork observation** — observed 91% locked and 1h+ unlock;
   source config not independently re-fetched live.
7. **Gas estimate** — conservative 3,617,205 gas includes keeper tx; actual attacker gas
   lower.
