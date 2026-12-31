# EX-221 — Haiku — Base/Arbitrum/Ethereum/Polygon

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T21:22:00Z / Base block 74778088 (primary), Arbitrum 536394467, Ethereum 26702723, Polygon 99626930
**Dossier:** `extractables/conditional/EX-221-haiku-legacy-router-lm-extraction.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Finding A (approvalSigner gate) is live and fork-proven**, but there is nothing valuable to take: at Base block 74778088 the CoW-shared Agent `0x07DE…` holds **42 raw USDC = $0.000042** and the Across-shared Agent `0x1b36…` holds **1 raw USDC = $0.000001**. Fork tests at block 74778088 PASS: CoW `delegatecallMulticall` drains 42 raw USDC (112,334 gas) and Across `handleV3AcrossMessage` drains 1 raw USDC (124,306 gas). Net after Base gas/L1 fee (`$0.001043` CoW, `$0.001155` Across) is **−$0.001001** for the CoW path — dust below gas. Dossier-listed EOA `0x0aD6…2D2F` is **not** an approvalSigner (mapping false live and at dossier pin; no Agent; direct call reverts).
- **Finding B (legacy UniswapV3LiquidityManager zero-slippage) is conditional on a victim transaction**; legacy positions total **$19.2608** at fresh pins (Arbitrum 0x580a 24 NFTs $18.216; Arbitrum 0xfb00 2 NFTs $0.309; Base 0xfb00 1 NFT $0.736); removeLiquidity is key-owner gated (`keyToOwner`), addLiquidity pulls from caller; attacker cannot manufacture a victim. Fixed manager 0x210b holds $712.55 but is not legacy-vulnerable. Conditional 1% victim slippage bound ≈ $0.19, << $5.
- **Fee bypass** saves 0.20% of one's own swap; with Aave 5 bps + minimum DEX 5 bps net ≤10 bps → $5 net needs $5,000 volume (10× $500 budget); $500 yields ≤$1 gross / ≤$0.75 net. Not protocol extraction. Flashloan liquidity is ample (Aave Base 18,706 WETH / 24.1M USDC; Arbitrum 14,860 WETH / 19.4M USDC; Balancer too) but economically impossible to net $5.
- **Expected net now = −$0.0010** (unconditional dust path) / **max current gross = $0.000043**; **NO-GO**. Flashloan unnecessary (0 principal; gas only). Not loopable; no maturity. Bridge/repatriation of $0.000043 impossible (Across `AMOUNT_TOO_LOW`; Base bridge L1 claim gas > dust).

## 1. Dossier re-derivation against live state

- **Contracts at fresh pins (`evidence/rpc_state.json`):** Main Router v1 `0x24aC999FF132B32c5b3956973b6213B0d07eB2C7` = 18,828 B on Base (block 74778088, hash `0x9d91d72dcf8048416d5b8c39341385a4ac1ee7962c84ac0d17ab66e84d7dd90f`), Arbitrum (536394467, `0x7ee484…8459`), Ethereum (26702723, `0x32a375…1957`), BSC (141284800, `0x178b29…a243`), Sonic (84580922, `0x65ea85…a1ba`, owner `0x6a86…5fcf`), Berachain (30565592, `0xbaa4d7…1241`), Optimism (161273563), Avalanche (104006308), Gnosis (49959385). Polygon Router is `0x2d1f05273292378A8CE938628dA7D8bDbCA4D9FF` (18,828 B, `0x18d608…a97d`); `0x24aC` has no code on Polygon. `feeRate=20` bps everywhere; `currentUser=address(1)` (unpaused); owner/pauser `0x6b5a…7d62` on Base/Arb/Eth/Poly/BSC/Bera; `agentImplementation=0x6da1e29a5fce3fe796027dbdc9e46780471313f2`.
- **Exact bug path:** `source_Router.sol` lines 255-263: `executeWithApproval(funds, logics, tokensReturn)` requires only `approvalSigners[msg.sender]`, sets `currentUser=msg.sender` via `whenReady`, calls `_executeWithApproval(msg.sender, ...)`; no signature and comment “No fee charges for this execution.” `AgentImplementation.executeWithApproval` (`source_AgentImplementation.sol` lines 94-103, 205-320) is router-only, pulls `funds` from `currentUser` (effectively approvalSigner), executes arbitrary `Logic` calls from the Agent, and executes `token.transfer(attacker,balance)` from the Agent's own balance. Live `approvalSigners`: Base/Arbitrum CoW `0xeeee…60eE`=true and Across `0x924a…a569`=true; BSC/Sonic/Berachain CoW=true; Ethereum/Polygon/Optimism/Avalanche/Gnosis all false. CoW `delegatecallMulticall` is permissionless (regular-call multicall as CoW router); Across `handleV3AcrossMessage` is external nonReentrant with no caller check and calls `attemptCalls` as itself.
- **Live state reads:** Base CoW Agent `0x07DE…` USDC=42 raw; Base Across Agent `0x1b36…` USDC=1 raw; both native 0 and all other dossier/common tokens 0. Base Router holds 1 wei WETH (`rescue` onlyOwner; not drainable by executeWithApproval). Arbitrum CoW Agent `0x07DE…` holds 100 raw ACHIVX (6 decimals = 0.0001 ACHIVX) at supplemental block 536396771; DexScreener returns no pairs → $0 exit; CoW ERC20Router holds 1 raw ARB-ETH-C (no value) and all other checked tokens 0; Across Agent on Arbitrum not yet created (`agents(across)=0`), creating on demand yields zero funds. All BSC/Sonic/Bera/Ethereum/Polygon/OP/Avax/Gnosis Agents/signers 0 known tokens/native at pins. Berachain Router holds 19 spam airdrop tokens (symbols www.base1.cfd etc., no DEX pairs → $0; Router onlyOwner rescue).
- **LM positions live at fresh LM pins Base 74782007 / Arbitrum 536397015 (`evidence/lm_positions_valuations.json`):** Arbitrum legacy 0x580a 24 NFTs $18.2159, legacy 0xfb00 2 NFTs $0.3092, fixed 0x210b 3 NFTs $0.9976; Base legacy 0xfb00 1 NFT $0.7357, fixed 0x210b 8 NFTs $711.5512; other chains 0. Legacy source `evidence/source_UniswapV3LiquidityManager_legacy.sol` hardcodes `amount0Min=0, amount1Min=0, deadline=block.timestamp`; `removeLiquidity` requires `msg.sender==keyToOwner[uniqueKey]`; `addLiquidity` pulls tokens from `msg.sender`. Fixed `0x210b` adds amountMin/deadline args, scoped keys, nftToKey, nonReentrant.
- **Fork proof (`evidence/haiku_fork_test.log` at Base 74778088, 3/3 PASS):** CoW path drains 42 raw USDC from Agent 0x07DE, Across path drains 1 raw USDC from Agent 0x1b36; negative controls: direct attacker `executeWithApproval` reverts; EOA 0x0aD6 mapping false and call reverts; legacy Base 0xfb00 `removeLiquidity(0)` reverts (holder locked); newer Router 0x1905 call via CoW reverts; router holds 1 wei WETH.
- **Dossier vs live differences:**

| Claim | Dossier | Live fresh observation | Reconciliation |
|---|---|---|---|
| Base approval signers | EOA `0x0aD6…2D2F` listed as approval signer (event-based) alongside CoW/Across | At dossier pin 74540188 AND fresh pin 74778088: `approvalSigners(0x0aD6)=false`, `agents(0x0aD6)=0`; direct call reverts | Dossier mis-labeled event/EOA; only CoW and Across usable |
| Agent balances | CoW agent 42 wei USDC + few 1-wei airdrops; Across 1 wei USDC; Arbitrum agent 100 micro-ACHIVX | CoW agent 42 **raw** USDC = 0.000042 USDC ($0.000042); Across 1 raw USDC ($0.000001); Arbitrum 100 raw ACHIVX (6 decimals) no DEX pair $0; common tokens zero | Confirmed dust (dossier “42 wei” actually 42 units = $0.000042); no valuable token found |
| Finding A economics | “concrete live value is fee bypass (0.20% of any swap value routed through public approvalSigner, e.g. $2,000 on $1M trade)” | Fee bypass saves 20 bps of caller's own swap volume; with Aave 5 bps + DEX ≥5 bps net ≤10 bps; $5 net needs ≥$5,000 volume; $500 budget yields ≤$1 gross / $0.75 net; no protocol funds transferred | Dossier called fee saving “value” but not attacker profit; under $5 within budget; dust path negative after gas |
| LM values | ~$18.25 (Arb 0x580a), ~$0.31 (Arb 0xfb00), ~$0.74 (Base 0xfb00), fixed Base ~$721.33, Arb ~$1 | $18.2159, $0.3092, $0.7357; fixed Base $711.55, Arb $0.9976; counts 24/2/1/8/3 unchanged | Matches within price moves; legacy total $19.2608; conditional on victim |
| LM trigger | addLiquidity permissionless; existing holder removeLiquidity sandwiched | addLiquidity is caller-funded; remove requires keyOwner; attacker cannot manufacture victim; fixed 0x210b not vulnerable | Conditional not permissionless-manufacturable; no GO |
| Fix/newer routers | 0x9bd4/0x1905 19,180B fixed; old 0x68bb public execute self-only | Fresh code sizes confirmed Base/Arb/BSC/Bera/OP/Avax; 0x1905 rejects old executeWithApproval path in fork | Confirmed |
| Verdict | EXTRACTABLE MEDIUM conditional | Unconditional dust net −$0.001; conditional LM $19.26 victim-gated; fee bypass <$5 | **NO-GO** |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Base:** Across 0.001 ETH quote fee 1,967,432,567,555 wei = 0.000001967 ETH ($0.00303), fill 2s; 0.0002 ETH returns `AMOUNT_TOO_LOW`. Base official L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` / OptimismPortal `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` fallback: deposit L1 gas ~$0.2–$1, plus L2 execution ~$0.001; minimum practically > dust. ETH is Base gas token.
- **Base → ETH:** Across 1 USDC quote fee 20,560 micro-USDC ($0.02056), fill 7s; actual $0.033 dust quote returns HTTP 400 `AMOUNT_TOO_LOW`. Official bridge withdrawal requires L1 claim tx gas (~$0.5–$2) >> $0.000043 dust. CEX deposit/withdraw fixed fee > $0.01. **Net repatriated value of dust = $0 (negative if any bridge is attempted).**
- **ETH → Arbitrum / Arbitrum → ETH:** Across 0.001 ETH quote fee 4,548,018,419,623 wei (0.000004548 ETH ≈ $0.00703), fill 2s; Arbitrum→ETH 0.001 ETH quote fee 14,876,174,603,093 wei (0.000014876 ETH ≈ $0.0230), fill 6s; 1 USDC Arb→ETH fee 20,560 micro-USDC. ACHIVX has no DEX pair (DexScreener []) so no exit even locally.
- **Fallback routes:** Stargate/LayerZero, Relay, CEX all have fixed fees > $0.02, orders of magnitude above $0.000043; no gas-token funding is economic for dust. If a material Agent balance appears later, use Across/Stargate + official bridge, quote live; current value $0.
- Net repatriated value after all bridge/swap costs: **$0** (all dust paths net negative).

## 3. Private mempool / front-running

- **Base:** No traditional public mempool; OP-stack sequencer ordering via `https://mainnet.base.org`. Flashbots Protect supports Ethereum mainnet/Sepolia/Holesky only, not Base. bloXroute BackRunMe/Protect supports Base with paid account (`BLXROUTE_BASE_RPC_URL`, `BLXROUTE_AUTH`); command: `cast send --private-key "$PRIVATE_KEY" --rpc-url "$PRIVATE_RPC_URL" 0xeeee…60eE "delegatecallMulticall(address[],bytes[],uint256[],address)" "[0x24aC…]" "<inner>" "[0]" "<attacker>"`. If no paid private endpoint, direct sequencer submission is atomic; no public pending-tx mempool leak.
- **Arbitrum/Ethereum/Polygon:** Ethereum mainnet Flashbots Protect (`rpc.flashbots.net (public Flashbots Protect endpoint)`) or MEV Blocker; Arbitrum has Timeboost/sequencer ordering (no classic public mempool for many RPCs; bloXroute protect available); Polygon Private Mempool/bloXroute as EX-220. No relevant value on these chains.
- **Copycat analysis:** Any attacker can replay the same public CoW `delegatecallMulticall` with their own attacker address and take the 42 raw USDC before you; loss capped at $0.000042 (far below gas). For Across handler, `handleV3AcrossMessage` can be called by anyone but only drains handler's own token balance (0 at pin); its `attemptCalls` executes Router path; copycat cap same $0.000001. For LM, no pending tx to front-run unless a victim submits add/removeLiquidity; attacker would need victim ordering and cannot manufacture. Fixed manager/new routers unaffected.

## 4. Flashloan feasibility

- **Hypothesis 1 — atomic flashloan of required asset:** Direct drain requires **zero principal** (only gas; 112,334 gas × 6 gwei = 0.000000674 ETH + L1 sample 819,856,836 wei = $0.00000127 → $0.001043). No flashloan needed; flashloan cannot fund gas. If hypothetically borrowing required USDC 43 raw, Aave V3 Base Pool `0xA238…d1c5` USDC aToken `0x4e65…0ab` holds 24,105,011.72 USDC; Balancer Vault 52,255.24 USDC (fee 0); premium 5 bps → fee on $0.000043 = $2.15e-9. For fee bypass: providers verified liquid (Base Aave WETH aToken 18,706.55 WETH / USDC 24.1M; Balancer 21.19 WETH / 52,255 USDC; Arbitrum Aave WETH 14,860.36 / USDC 19.41M; Balancer 107.24 WETH / 7,037 USDC; Aave premium 5 bps both). Repayment math: borrow $V → repay 1.0005V; swap one leg fee ≥5 bps → net saving vs 20 bps fee = ≤10 bps before slippage/gas; need V ≥ $5,000 for $5 net (Aave+5 bps DEX) or ≥$3,333 own-capital + 5 bps DEX. Budget $500 gives ≤$1 gross / $0.75 net. **Feasible in liquidity, unnecessary/economically impossible to net $5 within $500 budget.**
- **Hypothesis 2 — acquisition-only flashloan:** Direct drain needs no token acquisition (tokens already in Agents); fee bypass acquisition via flashloan costs 5 bps and requires a swap; $5,000 min volume > $500 budget; net negative after slippage/bridge.
- **Hypothesis 3 — LP/receipt/PT token flashloan:** Legacy LM mints ERC-721 Uniswap V3 position NFTs held by the manager; not fungible/flashloanable; withdrawal keyed to `keyToOwner[uniqueKey]`; no LP/receipt/PT token exists. Fixed manager positions also NFTs; not applicable.
- **Hypothesis 4 — flashloan + collateralized loop:** No lending/borrow/collateral loop; protocol TVL dust; no positive carry; looping pays DEX fee/slippage each round; not applicable.
- **Hypothesis 5 — cross-chain / non-atomic variant:** Legacy LM sandwich is non-atomic across a victim's separate add/remove tx; victim cannot be manufactured (addLiquidity spends attacker's own tokens; remove is keyOwner-gated). Flashloan could fund sandwich only if a victim tx appears in mempool/order; with legacy TVL $19.26, max 1% victim slippage ≈ $0.19 before gas/flashloan fee (Aave 5 bps on price-moving size + swap fees), below $5; sandwich size for 1% move in deep pools (e.g. WETH/USDC) costs far more in fee than $0.19. Cross-chain block sync not applicable. No current non-atomic profit.
- **Final determination: unnecessary for dust drain (zero principal; gas only); flashloan feasible in liquidity but economically impossible to reach $5 (fee-bypass min $5,000; LM victim-gated).**

## 5. Minimum capital and loopability

- All-in minimum capital: direct drain principal $0; gas CoW path $0.001043 (112,334 gas + L1); Across path $0.001155 (124,306 gas + L1). If funding from ETH treasury, ETH→Base Across fee $0.00303 + 0.001 ETH min deposit ($1.54 upfront; mostly recoverable) → consumed ~$0.0041; all-in consumed capital **$0.0041**, upfront ≈$1.54 — both far below $500. No shortfall.
- Loopability: **not loopable**. Agent dust is a fixed balance; each tx costs more than value; no reward/epoch/accrual; fee bypass is self-trade discount with negative net per loop after DEX fees/slippage. `loops=0`. Binding constraint: dust balance vs gas; stop condition immediate (don't execute). If a new token/airdrop lands in an Agent, re-evaluate; not a loop.

## 6. Maximum profit and siblings

- **Current-state maximum:** Base CoW Agent 42 raw USDC + Across Agent 1 raw USDC = 43 raw = **$0.000043** gross; after gas net **−$0.001001** (CoW only) / −$0.002155 (both paths). Arbitrum ACHIVX 100 raw (0.0001 token) has no DexScreener pair → $0. All other checked balances 0; Base Router 1 wei WETH non-drainable (owner rescue); Berachain Router spam tokens $0. **Max current net = $0** (gross $0.000043).
- **Conditional legacy LM:** $19.2608 TVL across 27 legacy positions (Arbitrum 26, Base 1) + fixed $712.55 not vulnerable. Max theoretical victim slippage bounded by 100% of victim position but realistically <1% (~$0.19); requires victim tx and exact pool price manipulation; attacker cannot manufacture; expected value now $0.
- **Fee bypass:** $0.20% × volume; max $1.00 gross for $500 own-volume; net $0.75 at minimum 5 bps DEX; requires $5,000 volume for $5 net with Aave/5 bps; no protocol funds transferred; not attacker profit.
- **Sibling table (live fresh pins; full `evidence/siblings.json`, `evidence/rpc_state.json`):**

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status/evidence |
|---|---|---|---|---|---|
| Router v1 approvalSigner gate | Base | `0x24aC…B2C7` | Agents dust 43 raw USDC; router 1 wei WETH | $0.000043 gross / −$0.001 net | LIVE fork-proven at 74778088; signers CoW+Across |
| Router v1 | Arbitrum | `0x24aC…B2C7` | Agent 100 raw ACHIVX (no pair), CoW 1 raw ARB-ETH-C; signers CoW+Across | $0 | LIVE; 536394467/536396771 |
| Router v1 | Ethereum/Polygon/OP/Avax/Gnosis | `0x24aC…` / poly `0x2d1f…D9FF` | no approvalSigners; 0 balances | $0 | LIVE; pins 26702723/99626930/161273563/104006308/49959385 |
| Router v1 | BSC/Sonic/Berachain | `0x24aC…` | CoW only; Agent zero known tokens, Bera router spam $0 | $0 | LIVE; pins 141284800/84580922/30565592 |
| Newer Router fixed | Base/Arb/BSC/Bera/OP/Avax/Gnosis | `0x9bd4…1df5`, `0x1905…fa80` | 19,180 B; no old approvalSigner gate | $0 | fixed; fork 0x1905 raw call reverts |
| Legacy Router variants | Base/Arb/Bera | `0x68bb…`, `0x615f…`, `0xead1…`, `0x7784…` | 18,292–18,624 B; no signer funds observed | $0 | deployed; not on active gate |
| Legacy LM zero-slippage | Arbitrum | `0x580a…f224` | 24 NFTs $18.2159 | conditional victim ≤$0.19 realistically | LIVE; keyOwner-gated; source verified |
| Legacy LM zero-slippage | Arbitrum | `0xfb00…70c2` | 2 NFTs $0.3092 | conditional tiny | LIVE; source +0xfb00 tick helper |
| Legacy LM zero-slippage | Base | `0xfb00…70c2` | 1 NFT $0.7357 | conditional tiny | LIVE; keyOwner-gated |
| Other legacy LM | Arb | `0x9076…`, `0x836b…`, `0xdc04…` | 0 positions | $0 | live code 9,080/9,059/9,840B |
| Fixed LM (not legacy bug) | Arbitrum/Base | `0x210b…cad8` | Arb $0.9976 (3), Base $711.55 (8) | $0 | fixed amountMin/deadline + nonReentrant |
| LayerZeroReceiver | 7 chains | `0x8dC3…c081e` | native 0; dossier tokens 0 | $0 | code 10,053B; no unprivileged path |

- Duplicate/overlap check: `pocs/INDEX.csv` 224 rows; only EX-220/EX-221 match; 221 prior report folders scanned — no report mentions Haiku/hashes; all 223 extractables searched — only EX-220/221 mention these protocols; no overlap; earlier campaign repo not present locally.

## 7. Timing, locks and maturity

- No gate/maturity for Finding A; it is permissionless right now. Best execution window is only if an Agent receives material tokens (watch Transfer logs to Agents) — current balances static dust. For Finding B, trigger is a holder calling `removeLiquidity` or any user calling legacy `addLiquidity` (permissionless but caller-funded, no victim value); attacker cannot manufacture victim tx; next event unknown/not guaranteed. Locks: legacy LM positions are in manager, withdrawal keyed to `keyToOwner[uniqueKey]`; no lock >24h for attacker; `maturity_days=0`; no maturity date. Dated calendar: T0 verify config/balances (done) → wait for external transfer/victim (no scheduled date) → if ever, execute; currently do nothing.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Router/LM upgrade, pause, owner rescue, signer removal | L | H | Preflight codehash/owner/pauser/currentUser/approvalSigners/agents; abort on change; fork test at pin | Low; currentUser=1 unpaused, owner Safe not malicious now |
| Smart contract: CoW/Across public router changes or blocks delegatecallMulticall/handleV3AcrossMessage | L | M | Re-verify CoW/Across codehashes + function behavior; direct call test on fork before broadcast | Low |
| Smart contract: legacy LM `removeLiquidity` keyOwner check; fixed manager not vulnerable | H (for attempt) | M | Do not target keyOwner positions; no bypass exists in deployed source; abort any holder-gated path | High risk of revert; no profit |
| Market: USDC/ACHIVX dust depeg/no exit; ACHIVX no DEX pair at pin | H | L | Treat ACHIVX as $0; only USDC dust $0.000043; verify DexScreener pairs live | Value already dust; no loss beyond gas |
| Execution: gas/L1 fee > dust; key/nonce/RPC failure | H | M | Do not broadcast; dry-run guard; script uses dummy key unless CONFIRM_BROADCAST=YES; use Base private RPC if ever | Net negative −$0.001; abort |
| MEV/front-running: copycat replays public CoW/Across call and takes 42 raw USDC first | M | L | Base sequencer/no public mempool or bloXroute Protect; value $0.000042; no approvals | Loss ≤ $0.000043 |
| Bridge/cross-chain: Across `AMOUNT_TOO_LOW` for dust, official bridge L1 claim gas, Ethereum→Base minimum | H | H | No bridge for dust; if value appears later use quoted bridge with fee < value | Decisive no-go blocker for current dust |
| Regulatory/legal: KYC/sanctions/tax if selling or transferring tokens; fee bypass circumvention of aggregator fee | L | M | On-chain only; no CEX; legal review before any business use of fee bypass | Low for dust |
| Counterparty/admin: owner Safe/pauser can pause/upgrade/rescue; CoW/Across governance upgrades; Agent implementation immutable but Router upgradeable via owner | L | H | Monitor owner/pauser/codehashes; limit exposure; abort if changed | Low now; centralized owner can block |
| Token behavior: non-standard/1-wei airdrops/honeypot tokens in Agents | M | L | Checked dossier-listed + common tokens; any unknown token not sold/assumed $0; test transfer on fork | Medium unknown dust only |

- **Worst-case loss including gas/bridge:** Direct drain attempt costs ~$0.001043 gas and returns $0.000042 → loss ~$0.0010; if funding via Across from ETH treasury, bridge fee $0.00303 + gas + possible failed bridge/recovery ~$0.004–$1.54 (if 0.001 ETH deposit stuck/slow) vs $0.000043 gross. LM sandwich needs flashloan/trading capital and can lose swap fees/slippage if victim doesn't act or moves against; worst case material if attacker size large. No risk of principal loss if not executed. Risk-adjusted EV negative; NO-GO.

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/script/HaikuDrain.s.sol` (Foundry script with `vm.startBroadcast`, reads `PRIVATE_KEY` only when `CONFIRM_BROADCAST=YES`, dummy key otherwise, preflights Base chain 8453 / Router code / CoW approvalSigner / Agent / USDC balance), `broadcast/unsigned_txs.json` (Base CoW delegatecallMulticall tx template, 42 raw USDC to placeholder; replace attacker placeholder), `broadcast/foundry.toml`, `broadcast/remappings.txt`, vendored `broadcast/lib/forge-std/`.
- Commands:
  ```bash
  cd execution-campaign/reports/EX-221-haiku-legacy-router-lm-extraction/broadcast
  export RPC_URL="<Base RPC>"
  ./run.sh      # dry-run simulation; no key, no broadcast
  # NOT recommended: CONFIRM_BROADCAST=YES PRIVATE_KEY=... ./submit.sh --broadcast
  ```
- Preflight/expected output: `chainid 8453`, attacker, `agent USDC balance (raw) 42`, forge simulation complete; dry-run log `evidence/broadcast_dryrun.log`. Abort if chain ≠8453, Router code missing, approvalSigners(CoW) false, agent mismatch, USDC balance 0/changed, paused `currentUser != 1`, or owner/pauser changed; submit.sh aborts unless CONFIRM_BROADCAST=YES and chain 8453. Across alternative path documented in README/test (drains 1 raw USDC; no value). Public/private mempool: Base has no public mempool; direct sequencer RPC or bloXroute BackRunMe/Protect (`BLXROUTE_BASE_RPC_URL`); Flashbots Protect not Base.
- Rollback/exit: transfer one-way, no approvals/state to undo; if tx reverts nothing changes; re-read before any retry. Exit dust impossible economically (Across `AMOUNT_TOO_LOW`, official L1 claim gas > dust); leave untouched. Legacy LM positions not touched (holder-gated). No secrets in files; no broadcast/sign/transfer performed.

## 10. Verdict and reasoning

- **NO-GO (category `no_go`).** Decisive verified blockers: (1) unconditional approvalSigner drain is $0.00004299 gross, net **−$0.001001** after gas/L1 fee — below $5 and below gas; (2) legacy LM $19.2608 is holder/user-triggered, cannot be manufactured, and 1% victim slippage bound ≈$0.19; (3) fee bypass is self-trade fee saving ≤$1 on $500 budget / needs $5,000+ volume for $5 net, not protocol extraction; (4) dust cannot be repatriated (Across `AMOUNT_TOO_LOW`; Base bridge L1 claim gas > value); flashloan liquidity exists but cannot change economics.
- What would change verdict: a material token balance/airdrop to an approvalSigner Agent on Base/Arbitrum/BSC/Sonic/Berachain (or valid approvalSigner EOA if owner adds/uses one) > gas + $5, combined with a profitable exit/bridge; or a live victim transaction large enough for LM sandwich and ability to front-run. None exists now.

## 11. Evidence index

- `evidence/rpc_state.json` — fresh pinned raw RPC batch (10 chains, pins Base 74778088, Arb 536394467, Eth 26702723, Poly 99626930, BSC 141284800, Sonic 84580922, Bera 30565592, OP 161273563, Avax 104006308, Gnosis 49959385): router code/config, approvalSigners, agents, token balances, router variants, LM counts.
- `evidence/arbitrum_supplemental.json` — Arbitrum agent/CoW/Across token balances at 536396771 (100 raw ACHIVX etc.), token metadata.
- `evidence/lm_positions_valuations.json` — all 38 LM NFT positions decoded at Base 74782007 / Arb 536397015 with pool slot0 and USD valuation ($18.216/$0.309/$0.736 legacy; fixed $712.55).
- `evidence/finance_flashloan_bridge.json` — Aave/Balancer Base+Arb liquidity/premium, Base GasPriceOracle L1 fee, Across quotes (Base/Arb/Polygon).
- `evidence/historical_dossier_pin.json`, `evidence/router_logs_dossier_to_fresh.json`, `evidence/etherscan_tokentx.json`, `evidence/tokentx_extra_balances.json`, `evidence/achivx_market.json` — dossier pin mapping reconciliation, router logs (Base/Sonic/Bera/Avax/Gnosis 0 logs; other archive errors recorded), token transfer enumeration (Arb/Eth/Poly/Bera) and current token balances.
- `evidence/calculations.json`, `evidence/calculations.md` — exact gas/net math, fee-bypass math, flashloan/repatriation arithmetic.
- `evidence/haiku_fork_test.sol` / `.log`, `evidence/broadcast_dryrun.log` — fresh fork tests 3/3 PASS at Base 74778088 + negative controls and dry-run output.
- `evidence/source_Router.sol`, `source_AgentImplementation.sol`, `source_UniswapV3LiquidityManager_legacy.sol`, `source_notes.md`, `siblings.json`, `duplicates_check.json`, `unverified.md`.
- UNVERIFIED: dossier-pin mapping on Arbitrum (archive unavailable; live checked); exhaustive unknown Base Agent token list (Blockscout PRO/Etherscan V2 Base gated; dossier inventory + known tokens verified; any unknown is dust); historical logs on Eth/Poly/BSC/Arb from old pin (archive-gated; live state checked); LZR token balances beyond native. None changes conclusive no-go.
