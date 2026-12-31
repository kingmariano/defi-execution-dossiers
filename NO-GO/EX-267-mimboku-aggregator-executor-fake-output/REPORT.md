# EX-267 — Mimboku Aggregator — Story

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:07:44Z · block 26307995
**Dossier:** `extractables/executable_now/EX-267-mimboku-aggregator-executor-fake-output.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`MimbokuRouter.swapMultiroutes` still trusts a caller-supplied `routerAddress` and `MimbokuExecutor.executePath` still pays out a caller-fabricated `amountOut` from the executor's own pre-existing balance. At fresh Story block 26307995 the executor holds exactly **9,998 raw USDT = 0.009998 USDT** (6 dp) + **1 wei WIP**, unchanged from the dossier pin. A fresh fork reproduces the unprivileged atomic drain (2-tx deployment+attack, no capital except gas) at block 26308063. Nominal value is **$0.009991**, gas is ~$0.0000094, so even if fully liquid the net is **$0.00998 — 500× below the $5 minimum**. Worse, no liquid exit for this USDT on Story was observable at pin (no Mimboku-integrated V2 pair, GeckoTerminal top pools empty/volume 0, token is not a direct LayerZero OFT), so realizable value is **$0**. **Verdict: NO-GO — dust-level one-shot residue, latent only for future stranded balances.**

## 1. Dossier re-derivation against live state

- **Chain / contracts:** Story mainnet chain id 1514. Router `0x852143a47Ac710a851B5117Cbb927bdcd3744e64`, Executor `0x0fe03B89E33A1d8bebEBe1587Be7D6Da154AAb7f`, old router `0x5d23a4639f8f72A7bF4a33Fd74351cCfFF08C191`, old executor `0xAAb7464f3F058e8F197B2cb5A32da465Accead02`, SwapRouter02 executors `0xa266…a7aA` and `0xC4F1…2F44`, reactor `0xbD0F…6b57`. Fresh block 26307995: hash `0xe7f8f4a0e0780fecec9f864c0aec77cbfeebf7ce612a918d791c5d92a2ee3bfa`, timestamp `1798596464` (`2026-12-30T02:07:44Z`), `eth_gasPrice` = `113,135,711` wei (`0.113135711 gwei`).
- **Bytecode unchanged (fresh pin):** router 12,844 B keccak `0x5ecf1338…c1c086c`; executor 6,595 B `0x020e101c…9942eee`; old router 16,246 B `0xad550267…3740ad3`; old executor 6,218 B `0xc45e0b9e…b0dd57f`; A266 6,183 B `0xf4112971…31cd8e2`; C4F1 6,127 B `0xe86c1014…48740852`; reactor 12,476 B `0x09786b34…5791bae1`; V2 routers and helper all match dossier sizes/hashes (`evidence/codehashes.json`, `evidence/live_state_story.json`).
- **Bug path in deployed code:** `swapMultiroutes(ExactInputParams[])` accepts per-route `routerAddress`; `_routesValidation` only checks token continuity/tokenIn != tokenOut, never whitelists `routerAddress`. Router pulls `amountIn` from `msg.sender` to executor and calls `executor.executePath`; executor approves `tokenIn` to the attacker's `routerAddress` (V3 `exactInputSingle` or V2 `swapExactTokensForTokens`), trusts the returned `amountOut`, and transfers that amount of `tokenOut` from its own balance through `TokenHelper.universalTransfer` to the router, which forwards to the caller's recipient after the 1 bps fee (rounds to 0 on 9,998 raw units: `9998*1/10000 = 0`). No balance-delta check, no caller/role gate, no victim approval.
- **Live state read (raw calls saved):** at block 26307995, `USDT.balanceOf(executor)` = raw `9998` (`0x270e`), `WIP.balanceOf(executor)` = raw `1`; router native and all 10 tracked tokens = 0; old executor/old router/reactor = 0. Roles: router owner `0xb0b00DD5…F99f8`, router executor `0x0fe03B89…AAb7f`, feeReceiver `0xaBd078dA…6A749`, platformFee `1`, paused `false`, isUseCustomFee `false`, customFeeContract zero. A266/C4F1: owner `0xf4828444…E82282`, reactor `0xbD0FaCBF…66b57`, whitelistedCaller `0x3E7fCFba…D7336e0`, weth WIP — all unchanged.
- **Path still reachable / guards:** fresh fork test at block 26308063 (`test_pinned_state_and_roles`, `test_poc_drainExecutorResidue`, `test_unprivileged_admin_and_withdraw_paths_revert`, `test_router_cannot_spend_victim_approval`) passed 4/4: exploit succeeded, executor USDT 9998→0, WIP 1→0, exploit call gas 307,988, deploy gas 1,084,733; all unprivileged admin/withdraw/execute/reactorCallback paths reverted; old executor `executePath` is permissionless (`old_executor_permissionless_ok: 1`) but holds zero balance and cannot pull others' funds. Router/executor are verified source contracts (dossier) and bytecode hashes match; no pause/upgrade observed.
- **Other holders:** A266 holds WIP 27.871833398078550553, USDC.e 1.807390, DRIP 105.195309056640608486, APL 0.010015609770961773; C4F1 holds USDC.e 11.177275, PINKFONG 21,357.592341428330335066, LARRY 122.533439934146734059, LYRA 55.738938383458710689, ARIAIP 0.258160034252389839, APL 0.183059805502354109, MUSIC 0.010045298714195154. All gated; fork tests proved direct attacker withdraw/admin/execute calls revert and balances unchanged. These are not extractable via the Mimboku path.
- **Token metadata:** USDT `0x674843…cbc8`, symbol `USDT`, decimals 6, totalSupply `3,250.014297`; WIP symbol `WIP`, 18 decimals, totalSupply ~583,270.11; USDC.e `USDC.e`, 6 decimals. USDT code 2,227 bytes; no `quoteSend`/`send`/`lzReceive` selectors (not a direct LayerZero OFT).

### Dossier vs live reconciliation

| Claim | Dossier | Live (block 26307995) | Difference / note |
|---|---|---|---|
| Pin | 26224404 (local 26223631/26223726) | 26307995, hash `0xe7f8f4a0…e3bfa`, ts 2026-12-30T02:07:44Z | +83,591 blocks; state identical |
| Executor USDT | 9,998 raw (0.009998) | 9,998 raw (0.009998) | identical |
| Executor WIP | 1 wei | 1 wei | identical |
| Code hashes | 14 contracts listed | all 14 match byte-for-byte keccak/size | unchanged |
| Roles/fees | owner `0xb0b0…`, executor `0x0fe0…`, feeReceiver `0xaBd0…`, fee=1, paused=false, custom=false | identical; A266/C4F1 owner/reactor/whitelistedCaller/weth identical | unchanged |
| Gas price | 100,000,023 wei (0.100 gwei) | 113,135,711 wei (0.113 gwei) | live +13%; still negligible |
| Gross / net | gross $0.009998, net ~$0.00999 | nominal $0.009991 at live USDT $0.999294; gas $0.00000945 at live IP $0.05819 | live peg +-0.07%, gas slightly higher; still dust |
| Exit liquidity | "USDT stable ~$1", net positive | no observable Story DEX pair on Mimboku V2 factory (`getPair(USDT,WIP)=0`, `getPair(USDT,USDC.e)=0`); GeckoTerminal top_pools=[] price null volume 0; token not direct LZ OFT; fixed bridge fee > $0.01 | **dossier overstates realizability**: realizable value ~$0, not $0.01 |
| Fork CI | 8/8 fuzz + 2/2 invariant PASS | fresh 4/4 fork PASS at block 26308063 | reproduced |
| Sibling executors | hold ~$20+ but gated | same balances, fork tests prove unprivileged calls revert | confirmed |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Story:** deBridge DLN (docs.storyprotocol.xyz FAQ and deBridge guide: ETH→IP on chain 1514), Stargate LayerZero V2 (EID 30364; Story `token_messaging=true`, tokens eth/usdc/usdt as OFTs; USDC.e `0xF1815bd50389c46847f0Bda824eC8da914045D14`), Orbiter Finance, and thirdweb Universal Bridge. Minimum/fixed relayer fees are typically well above $0.01. **Live quote attempt:** LI.FI `/v1/quote` returned HTTP 429 rate limit at 02:10Z; no live quote is claimed (**UNVERIFIED**, non-material — nominal residue is $0.01).
- **Story → ETH:** Stargate USDC.e OFT / USDT OFT back to Ethereum/Arbitrum, deBridge Story→Ethereum, or Orbiter. The 0.009998 USDT nominal balance is far below any economic bridge minimum; fixed fees exceed value, so repatriation of this dust alone is uneconomical.
- **Gas-token acquisition:** Bridge IP from ETH via deBridge/Orbiter, or hold a tiny IP reserve. Exploit gas need is ~0.00016 IP (~$0.000009), so any existing Story gas balance suffices; bridging $0.01 just for gas is not economical (use an existing account/funded residue).
- **Fallback:** CEX withdrawal to Story (if supported) or aggregate this dust with future residue/other Story funds before bridging. All routes share bridge-delay/counterparty risks.
- **Net repatriated value:** nominal $0.009991; realizable exit value **$0** at current size (no DEX pool; bridge fixed cost > balance).

## 3. Private mempool / front-running

Story has **no documented Flashbots/MEV-Blocker-style private relay or public mempool protection** comparable to Ethereum; submit directly to your own or a direct Story RPC. The authored `MimbokuDrainer.attack()` executes mock token deployment, fake router deployment, router call, executor payout and forwarding in a **single atomic transaction** (deployment of `MimbokuDrainer` is a separate harmless zero-value tx). A copycat observing the tx would only race you for the same 0.009998 USDT + 1 wei WIP (~$0.01), and cannot steal your gas or any other balance; if it lands first, your attack call reverts/returns zero and loses ~$0.000004 gas. Worst-case loss if front-run = gas only (<$0.00002 including deploy). Do not submit through a third-party public mempool; use a direct RPC and optionally prefix with a small priority fee (Story ordering is priority-fee based).

## 4. Flashloan feasibility

- **1) Atomic flashloan of required asset:** **not needed.** Required capital is gas only: ~1,434,721 gas × 0.113135711 gwei = **0.0001623 IP ≈ $0.00000945** at live IP $0.05819. There is no principal requirement; mock token is self-minted and the fake router is deployed by the attacker. Any flashloan fee is > 0 and would make a zero-capital path strictly worse. No lender on Story was called or assumed (exact lender liquidity **UNVERIFIED/unused**).
- **2) Acquisition-only flashloan:** **not needed.** No token acquisition: `MockTokenB` mints 1e18 to the attacker for free; the executor already holds the only real tokens; `amountIn=1` wei mock per route.
- **3) LP / receipt / PT token flashloan:** **N/A.** No LP position, receipt or PT is involved.
- **4) Flashloan + collateralized loop:** **N/A.** No collateral/borrow loop; one-shot residual drain; gas-only capital under budget.
- **5) Cross-chain / non-atomic variant:** **N/A.** Exploit is a single-chain single-transaction atomic call; cross-chain is only gas funding/repatriation (uneconomic at $0.01).
- **6) Final determination:** **unnecessary (capital is dust).** Exact numbers: required capital = $0.00000945 gas, 0 principal, far below the $500 budget; gross nominal ≤ $0.009991. No flashloan can change the <$5 verdict.

## 5. Minimum capital and loopability

- **All-in minimum:** **$0.00000945** gas only (deploy 1,084,733 + attack 307,988 + 2×21,000 intrinsic = 1,434,721 gas at 113,135,711 wei). No seed, no token purchase, no approval from victim, no lock. Fits $500 by orders of magnitude; not the blocker.
- **Loopability:** **not loopable.** Executor residue is static 9,998 raw USDT + 1 wei WIP from dossier pin 26224404 through 26207995 and fork block 26308063; after attack the balances are zero. There is no visible repeatable inflow/accrual mechanism, and even a hypothetical stream at the same tiny rate would require large new stranded balances (≈500× current) to reach $5. Binding constraint = residue amount; loops = 1; profit per loop = $0 realizable (nominal $0.00999) if residue is topped up; cumulative = one-shot; stop condition = executor empty.

## 6. Maximum profit and siblings

- **Maximum extractable at current state:** nominal gross = `9,998 × $0.999294 / 1e6 + 1 wei WIP` = **$0.00999094**; gas $0.00000945 → nominal net if liquid **$0.00998150**. Realizable exit value checked: Mimboku V2 factory `0x6d3e2f58954bf4e1d0c4ba26a85a1b49b2e244c6` `getPair(USDT,WIP)` and `getPair(USDT,USDC.e)` both return `0x0`; GeckoTerminal Story token `top_pools=[]`, `price_usd=null`, `volume_usd.h24=0`; DexScreener returned only a pair labelled `telos` whose address has no code on Story; USDT token has no `quoteSend`/`send` selectors (not a direct OFT). Therefore **realizable max = $0**; even the best-case liquid gross is <$0.01, 500× under $5. Capped by executor balance; no trade-size optimization exists.
- **Sibling table:**

| Target | Chain | Address | Holdings / liquidity at pin | Est. extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| MimbokuExecutor (target) | Story | `0x0fe03B89…AAb7f` | 0.009998 USDT + 1 wei WIP; no DEX exit | $0 realizable (nominal $0.00999) | LIVE, unprivileged, fork PASS | `live_state_story.json`, `fork_poc_fresh.log` |
| SwapRouter02Executor A266 | Story | `0xa266Cae5…23a7aA` | WIP 27.8718, USDC.e 1.8074, DRIP 105.1953, APL 0.0100 | $0 | owner/reactor/whitelistedCaller gated; fork admin/withdraw/execute revert; unchanged | `live_state_story.json`, fork log |
| SwapRouter02Executor C4F1 | Story | `0xC4F1C194…12F44` | USDC.e 11.1773, PINKFONG 21,357.59, LARRY 122.53, LYRA 55.74, ARIAIP 0.2582, APL 0.1831, MUSIC 0.0100 | $0 | gated; fork reverts; unchanged | same |
| Old executor | Story | `0xAAb7464f…cead02` | 0 | $0 | permissionless `executePath` but empty, cannot pull third-party funds | fork log (`old_executor_permissionless_ok=1`) |
| Old router / Reactor / V2 routers / helper | Story | addresses in `live_state_story.json` | 0 balances | $0 | no path | holdings scan |
| Mimboku on other chains | — | — | DefiLlama lists only "Data Network" (Story); Aeneid testnet excluded | — | no live mainnet sibling | dossier discovery + DefiLlama |

- **Overlap check:** all 416 `pocs/INDEX.csv` rows and existing reports searched: only EX-267 for Mimboku/Story addresses; no duplicate/target overlap. Same class as other aggregator residual sweeps (EX-233 Scrooge, EX-235 Soheil, EX-264 LI.FI, EX-268 NanoPort) but distinct contracts/chains. No overlap with EX-400/401/EX-51 or EX-371/EX-150 families.
- **Caps:** executor balance (dust), no DEX exit, bridge fixed fees, $5 floor.

## 7. Timing, locks and maturity

- No gate/oracle/epoch/victim: `swapMultiroutes` and executor path are callable now by any EOA/contract; mock token/fake router can be deployed permissionlessly. No lock; `maturity_days = 0`. The only timing consideration is front-running/rescue race; execute atomically in one attack tx.
- Fresh pin/date: **T0 = 2026-12-30** (block 26307995) → deploy/attack same day (no wait) → exit: no liquid exit at $0.01; hold/aggregate or bridge only if aggregating → no maturity.
- Ways to shorten/bypass lock: N/A (no lock). If future residual accumulates substantially, repeat; current residue has been static and tiny.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract / hidden guard / upgrade | L | M | Deployed hashes match dossier; fresh fork exploit 4/4 PASS; router paused=false; executor path open | Protocol could upgrade/patch; roles unchanged at pin |
| Market / exit liquidity / peg | H | M | Nominal $0.01; treat realizable $0; do not bridge solely for this dust | No Story DEX pool observed; USDT stablecoin peg risk immaterial at $0.01 |
| Execution / gas / RPC | M | L | Preflight chain id 1514, residue check, direct RPC, simulate before broadcast, atomic attack | Failed tx loses ~$0.00001 gas |
| MEV / front-running / copycat | M | L | Single atomic attack tx; no third-party mempool; direct RPC; value ~$0.01 | Copycat can only steal $0.01; worst-case loss gas |
| Bridge / funding / repatriation | H | L | Do not bridge $0.01 alone; aggregate with larger funds via Stargate/deBridge; live quote UNVERIFIED due 429 | Fixed fee exceeds balance; no economical exit |
| Regulatory / legal | L | L | Permissionless protocol-residue sweep, no KYC/sanctions flow; tiny amount | Jurisdiction may vary |
| Counterparty / admin | M | M | Execute promptly; owner could rescue/upgrade; no approvals needed | Owner/admin can move residue; no rescue at pin |
| Token behavior | M | M | USDT standard 6-dp bridged token; no callback/hook observed; no direct OFT selectors | Bridged-asset contract/bridge risk; exit unavailable at size |
| Oracle failure (unused) | L | L | No oracle in exploit; prices only in reporting | None |

- **Worst-case loss:** deployment+attack gas only, **< $0.00002** (1,434,721 gas at 0.113 gwei ≈ 0.000162 IP; live IP $0.05819 ≈ $0.00000945; even at 10× gas still <$0.0001). No principal, collateral, or lock at risk. If bridging the $0.01 dust, fixed bridge fee loss could exceed 100% of nominal (hence not recommended).

## 9. Execution package

Files under `broadcast/`:

- `src/MimbokuDrainer.sol` — `MockTokenB`, `FakeRouteRouter`, and `MimbokuDrainer.attack(recipient)` implementing both V3 and V2 fake-output branches and forwarding gains.
- `script/Drain.s.sol` — Foundry script reading `PRIVATE_KEY` env, preflight checks (chain 1514, residue >0, sender has IP), `vm.startBroadcast`.
- `run.sh` — default dry-run/simulation without `--broadcast`; checks `EXPECTED_CHAIN_ID=1514`.
- `submit.sh` — requires `CONFIRM_BROADCAST=YES`; checks chain id; runs `forge script ... --broadcast`.
- `unsigned_tx.json` — creation bytecode of `MimbokuDrainer` + `attack(address)` calldata template.
- `foundry.toml`, vendored `lib/forge-std/` (not listed).

Commands (env names only):

```bash
export RPC_URL="https://mainnet.datarpc.io"
export EXPECTED_CHAIN_ID=1514
export PRIVATE_KEY="..."   # local shell only
cd execution-campaign/reports/EX-267-mimboku-aggregator-executor-fake-output/broadcast
./run.sh
CONFIRM_BROADCAST=YES ./submit.sh
```

Expected output: `drained USDT: 9998`, `drained WIP: 1`; executor balances zero. Abort conditions: wrong chain, executor balances already zero, sender has no IP gas, router/executor changed, or attack output zero (paused/changed). Private mempool: none/own direct RPC, atomic tx; see §3. Rollback: if deploy lands but attack fails, contract is inert; call `attack(sender)` manually; no capital locked. Explorer: https://www.storyscan.io/address/0x852143a47Ac710a851B5117Cbb927bdcd3744e64 and https://www.storyscan.io/address/0x0fe03B89E33A1d8bebEBe1587Be7D6Da154AAb7f

## 10. Verdict and reasoning

**NO-GO (category `no_go`, confidence HIGH).** The arbitrary-output trust bug is real, live, unprivileged, code-hash verified and fork-proven at fresh Story block 26307995 (fork test block 26308063), but the executor holds only **0.009998 USDT + 1 wei WIP** nominal ($0.009991), with **no observable liquid DEX exit** on Story and bridge fixed costs exceeding its value (realizable $0). Even ignoring exit costs, net after gas is **$0.00998**, far below the $5 minimum; not loopable/accruing. **What would change the verdict:** executor accumulates stranded balances >$5 (≈500× current, e.g., from failed/partial routes) with a real exit route. Residual caveats for parent: Storyscan API was Cloudflare-blocked so token enumeration used the dossier's 10-token list + native; all fresh balances match; live LI.FI bridge quote was rate-limited (UNVERIFIED non-material); target executor itself has a tiny dust amount, not a material exploit.

## 11. Evidence index

- `evidence/live_state_story.json` — raw JSON-RPC at pin 26307995: block header/hash/timestamp/gas price, code for 14 contracts, holdings/native for router/old router/executor/old executor/A266/C4F1/reactor across 10 tokens, role getters, token metadata (raw responses).
- `evidence/roles_selectors_check.json` — corrected raw role calls (`reactor()`, `whitelistedCaller()`, `weth()`) for A266/C4F1 at live block.
- `evidence/codehashes.json` — sizes and keccak256 of all 14 target/related runtime bytecodes (match dossier).
- `evidence/prices_llama.json` — live DefiLlama prices (USDT, USDC.e, IP via coingecko:story-2, MON) with timestamp.
- `evidence/defillama_story_protocols.json`, `evidence/defillama_story_pools.json` — Story protocol list and yields pools filter (0 Story pools).
- `evidence/bridge_routes_story.json` — documented Story bridge routes plus exit-liquidity checks and UNVERIFIED live quote note.
- `evidence/calculations.json` — exact arithmetic: nominal residue, gas, nominal net, realizable $0, min capital, flashloan hypotheses, loopability.
- `evidence/fork_poc_fresh.log` — fresh fork `MimbokuFinalTest` 4/4 PASS at block 26308063 (drain 9998 USDT + 1 WIP; admin/victim checks revert; old executor permissionless but empty).
- `evidence/broadcast_pkg_fork_test.log` — authored `MimbokuDrainer` package fork test PASS (USDT 9998→0, WIP 1→0).
- **UNVERIFIED (non-material):** live LI.FI/deBridge/Stargate fee quote for Story routes hit HTTP 429 rate limit; Storyscan tokentx enumeration blocked by Cloudflare (10-token list from dossier checked); exact bridge minimum/time not live-quoted. None changes the <$5 NO-GO because nominal max is $0.00999.
