# EX-194 — Crack And Stack — Taiko

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:53:31Z / Taiko Alethia block **15748594** (hash `0xe00bf9c3a23bacd5957ddbb1a1546fc8b17ed99809d86516c3e7229ebe9550af`, chain id 167000)
**Dossier:** `extractables/conditional/EX-194-crack-and-stack-allowlisted-rewards-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is live and fork-reproduced at fresh Taiko block 15748594: `CrackAndStackRewards` (`0x12689b6d…`) `RewardsCrackAndStack` is `onlyAllowed` but trusts every field of caller-supplied `Job[]`/`Reward[]` (no signature, recipient binding, token allowlist, cap, or entitlement), so any allowlisted EOA can send the contract's entire **10 TAIKO + 650,157,696,790 wei ETH** to an arbitrary receiver in one atomic call (fresh fork PASS, 4/4 tests; unallowed caller reverts `"Not authorized to call this function."`). The dossier's "conditional" gate is real: exploitation requires control of one of the owner-allowlisted EOAs; live re-derivation from the full deployer txlist found **55 bulk-allow txs, 108,230 entries, 100,230 unique addresses** (not 15/20,230 as the dossier stated), and **all 100,230 have `eth_getCode=0x` at pin** (full scan, 0 errors) — ordinary EOAs, no permissionless add, no allowlisted contract to route through. Independent of the role gate, the maximum value is only **$0.4565 gross** (10 TAIKO × $0.04555063 = $0.4555 + ETH dust $0.001), net at TAIKO mark after Taiko gas (189,318 × 10,000,000 wei = $0.0029) **$0.4536**; realizable DEX exit into Ritsu WETH/TAIKO yields ~0.000288084 WETH = $0.442565 + ETH dust $0.001 = $0.443564 gross, **$0.440655 net after gas — below $5 before any bridge/funding**. Verdict **NO-GO** on two decisive verified blockers: allowlist role gate (no key) and absolute gross value $0.4565 < $5. Minimum all-in capital ~$0.029 from ETH treasury (gas only; principal 0) or $0.0029 if gas already on Taiko, well under $500; flashloan unnecessary (capital dust).

## 1. Dossier re-derivation against live state

- **Protocol / chain:** Crack And Stack, Taiko Alethia mainnet chain id 167000; fresh pin 15748594 (timestamp 1798142011) vs dossier pin 15716474 (timestamp 1798077693); latest query block 15750296. Taiko-only protocol (DefiLlama chain Taiko).
- **Deployed code:** `CrackAndStackRewards` `0x12689b6ddE632E69fBAA70d066f86aC9fDd33dd1` non-proxy Ownable, code length **5540 bytes**, runtime keccak **`0x573649da24e2db32c758abffdb62dbbaeb0de43ede3f2a1878583c2c2c3df0c2`** (same at 15716474 and 15748594). Verified source (`CrackAndStackRewards` + `AllowableV2`) matches: `onlyAllowed`, `nonReentrant`, loop over caller jobs, `if (!completedJobs[job.topic].get(job.id))` then pays `ETHER` via `Address.sendValue(reward.receiver, reward.amount)`, `ERC20` via `safeTransfer`, `ITEM` mint, `ERC721/1155` transfers, then sets `completedJobs` bit. `onlyAllowed` = `require(allowedAccounts[msg.sender], "Not authorized to call this function.")`; `allowAndDisallowAccount`/`bulkAllowAndDisallowAccount` are `onlyOwner`; owner = deployer EOA `0x199354726C0B781FF04AB8f0Bc9E3632794F1999` (nonce 887; 0 code).
- **Live state at pin 15748594 (`evidence/live_state_raw.json`):** Rewards ETH balance **650,157,696,790 wei**, TAIKO balance **10,000,000,000,000,000,000 wei (10e18)**, `owner()` `0x199354…`, `allowedAccounts(0xe8173A65…)=true`, attacker `0xbEEF`=false, `hasSentReward(777001,777002)=false`. No proxy/implementation, no pause function; codehash matches verified source. All 19 addresses in address map checked: only Rewards holds TAIKO/ETH protocol value; `CrackAndStackFreeGamesRequester` holds 3,629,322,424,015 wei ETH (owner-withdraw only); all other 16 contracts 0 ETH / 0 TAIKO.
- **Fresh fork proof (`evidence/fresh_fork_test.log`):** at block 15748594, `vm.prank(ALLOWED)` call with one job topic 777001/id 777002 and rewards `ERC20(TAIKO, 10e18)` + `ETHER(650157696790)` transfers all to attacker, Rewards→0/0, `hasSentReward=true` (**PASS**); `test_control_unallowed_reverts_fresh` reverts exact reason and leaves balances (**PASS**); `test_control_owner_only_allowlist` attacker `allowAndDisallowAccount` reverts (**PASS**); `test_pinned_state_fresh` asserts balances/allowlist/code size (**PASS**).
- **Allowlist re-derivation:** Etherscan V2 taiko txlist of deployer `0x199354…` = 1034 txs (page1 1000 + page2 34). Txs to Rewards: selector `0x67f47aac`=`bulkAllowAndDisallowAccount(address[],bool)` **55 txs**, all bool=true; decoded entries 108,230, unique addresses **100,230**; full `eth_getCode` batch scan at block 15748594 (500/req via taiko-rpc.publicnode.com) returned `0x` for every one of 100,230 with **0 errors**. 11 sampled allowlisted addresses: `allowed=true`, code len 0, nonce 34–184 (EOAs). No permissionless allowlist add path; owner function reverts for attacker. (Dossier said 15 bulk txs / 20,230 unique — wrong; see table.)
- **Guards:** no pause/upgrade; owner EOA can change allowlist or `withdrawEther/withdrawERC20` (privileged). Full supply of protocol value is in one non-proxy contract.

### Difference table (dossier vs live)

| Item | Dossier claim (pin 15716474) | Live observation (pin 15748594) | Difference |
|---|---|---|---|
| Pin / gas | 15716474; latest 15717382; gasPrice 10,000,000 wei | 15748594 (hash 0xe00bf9c3…, ts 1798142011); baseFee/gasPrice 10,000,000 wei | +32,120 blocks; state same |
| Rewards code | verified source, 5540 B | 5540 B, keccak 0x573649da…df0c2 at both pins | unchanged |
| Rewards balances | 10 TAIKO (10e18) + 650,157,696,790 wei ETH | exact same at fresh pin | unchanged / still live |
| Allowlist txs & size | 15 bulk txs; 20,230 unique EOAs; all code=0 | **55** bulk txs (all allow=true), 108,230 entries, **100,230 unique**; all 100,230 code=0 scanned (0 errors) | dossier undercounted 4.95×; gate unchanged |
| Exploit | 1 job drains 10 TAIKO+ETH | fresh fork PASS exact same call/topic/id; unallowed reverts | reproduced |
| Gas | 189,318 gas → 0.000001893 ETH ≈ $0.00290 | exploit call ~189,318 gas (fresh test wrapper 222,549); gas price 10M wei → 0.000001893–0.000002225 ETH = $0.0029–$0.0034 | negligible |
| Gross value | 10 TAIKO $0.0449769 = $0.44977 + $0.000996 = $0.45077; net $0.4479 | TAIKO $0.04555063 (CoinGecko; DefiLlama $0.045458; pool spot $0.04441): gross **$0.4565**; net after Taiko gas **$0.4536**; exit via Ritsu pool ~$0.4426 + dust $0.001 = $0.4436 | price +1.3%; still far below $5 |
| Exit | not analyzed | Ritsu WETH/TAIKO pool 0.71336 WETH / 24,677.89 TAIKO (~$2,188 TVL); 10 TAIKO → ~0.0002881 WETH (0.3% fee) $0.4426; other Taiko pools exist; CEX tickers exist but minimums uneconomic | DEX exit exists; capped by value |
| Cross-chain | not analyzed | L1 Bridge 0xd602…, L2 0x1670…0001; L1 funding gas ~$0.023; L2→L1 claim ~$0.07–0.15 or relayer; worse than gross | repatriation from L1 treasury costs exceed value |
| Verdict | EXTRACTABLE MEDIUM (conditional role gate) | NO-GO: allowlist EOA gate + gross $0.4565 < $5 | two decisive verified blockers |

## 2. Cross-chain funding and repatriation (ETH treasury)

Full detail in `evidence/bridge_routes.json`.

- **ETH → Taiko (gas token):** Taiko official canonical bridge — L1 Bridge `0xd60247c6848B7Ca29eDdF63AA924E53dB6Ddd8EC`, L1 ERC20Vault `0x996282cA11E5DEb6B5D122CC3B9A1FcAAD4415Ab`, L1 SignalService `0x9e0a24964e5397B566c1ed39258e21aB5E35C77C` (L1 bridge holds 822.613149913115815689 ETH at pin); L2 Bridge `0x1670000000000000000000000000000000000001`, L2 ERC20Vault `0x1670000000000000000000000000000000000002`, L2 SignalService `0x1670000000000000000000000000000000000005`. Send ETH via `Bridge.sendMessage` (or bridge UI). Fee: L1 tx gas estimate 150,000 × 100,610,024 wei = 0.0000150915 ETH ≈ **$0.0232** (actual varies) + optional relayer fee (fee=0 self-relay possible; small fee for automatic relayer) + tiny L2 gas. Time: L1→L2 typically minutes after L1 inclusion + L2 anchor. Minimum: no protocol minimum verified; only ~0.000002 ETH gas needed but fixed L1 gas dominates. Failure modes: L1 gas spike, relayer fee too low/manual processMessage, bridge pause/quota after June 2026 incident, L1 confirmation delay. Fallbacks: CEX withdraw ETH/TAIKO on Taiko via Bybit/Upbit/Bitget (TAIKO listed; network availability/fee/min UNVERIFIED), or use existing Taiko ETH.
- **Taiko → ETH:** Profit ETH dust 0.00000065015769679 ETH and/or TAIKO. Sell 10 TAIKO on Ritsu pool `0x3bebd072…` for WETH (~0.0002881 WETH) then swap/unwrap to ETH; bridge L2→L1 via L2 Bridge `0x1670…0001` sendMessage + L1 processMessage with Merkle proof (docs: proving-window target 4h; measured typical 8–33 min with relayer; relayer claims most; self-claim ~700,000 gas on L1 ≈ 0.00007 ETH ≈ $0.11 at 0.1 gwei, docs cite ~$0.07–0.15) or ERC20Vault `0x1670…0002` solver fast withdrawal for TAIKO to L1 TaikoToken `0x10dea67478c5F8C5E2D90e5E9B26dBe60c54d800` then CEX/DEX (L1 liquidity unverified). **Repatriation/funding fixed costs ($0.02–$0.15) exceed the $0.4565 gross and dwarf $0.4436 exit proceeds**; from an ETH treasury the net is negative/negligible. Even on-Taiko net is $0.4536 < $5.
- **Net repatriated value:** gross $0.4565 at mark → DEX exit $0.4436 → minus Taiko gas $0.0029 = $0.4407 realizable on Taiko; minus L1 funding gas ~$0.023 and L2→L1 claim ~$0.10 → ~$0.32 if bridged, before any CEX minimum/withdrawal fee. Decisive number: gross $0.4565 < $5 alone.

## 3. Private mempool / front-running

Taiko is a based rollup with a **public L2 mempool** via public RPCs and based preconfirmations from currently whitelisted preconfers (Nethermind, Chainbound, Gattaca); docs state users send transactions to the same public RPC/mempool. **No Flashbots Protect, MEV Blocker, bloXroute, Merkle, Titan or sequencer-private endpoint exists for Taiko** (searched docs/known relays; UNVERIFIED if a preconfer offers private orderflow). Mitigation: single atomic tx directly to Rewards (no approvals/multi-step), submit via own/trusted Taiko RPC (`https://rpc.taiko.xyz` etc.), low-profile key, no split. Copycat analysis: calldata is visible in the public mempool; only another allowlisted EOA (100,230 EOAs, all code=0; no allowlisted contract to route through) can replicate the call, and a successful call atomically drains all 10 TAIKO + ETH to its own receiver; our tx would then revert (lose ~$0.003 gas) because Rewards balance is zero (script requires tBal>0). No principal is ever at risk because `msg.value=0` and no approvals. Block proposer/preconfer could censor/delay; forced inclusion on L1 Inbox exists but is slow and irrelevant for $0.45. Resume: atomicity caps worst-case loss at gas.

## 4. Flashloan feasibility

Required principal = **0 ETH** (`RewardsCrackAndStack` is called with `msg.value=0`; it pulls nothing from caller; receiver gets EOA-specified rewards). Only cost is Taiko gas: 189,318 gas × 10,000,000 wei = **0.00000189318 ETH ≈ $0.00291** (fresh fork wrapper 222,549 gas = 0.000002225 ETH ≈ $0.0034). Hypotheses tested (summary `evidence/flashloan_evidence.json`):

1. **Atomic flashloan of required asset — UNNECESSARY (capital dust).** Required principal is exactly 0; gas token cannot be flash-borrowed; no acquisition needed. No lender/interface/fee applies.
2. **Acquisition-only flashloan — NOT APPLICABLE.** No token/position acquired; rewards are transferred directly by Rewards to arbitrary receiver in the same call.
3. **LP/receipt/PT token flashloan — NOT APPLICABLE.** No LP, receipt, or PT token is involved in this exploit.
4. **Flashloan + collateralized loop — NOT APPLICABLE.** No collateral/principal; one-shot drain; contract has no repeatable balance (after one call Rewards ETH/TAIKO=0), so loops=0.
5. **Cross-chain / non-atomic variant — NOT APPLICABLE.** Exploit itself is atomic single-tx on Taiko once an allowlisted key signs; gas funding from Ethereum is a separate non-atomic step whose bridge/CEX cost (>$0.02) already exceeds the $0.44 value and is unnecessary if user already holds Taiko ETH.

**Final determination:** **UNNECESSARY** — capital is dust (0 principal, $0.0029 gas << $500 budget). Flashloan is not the obstacle; the blockers are the allowlisted-EOA role gate and absolute $0.4565 < $5 value.

## 5. Minimum capital and loopability

- Principal: **0 ETH**. Exploit gas: 189,318 × 10,000,000 wei = 1.89318e-6 ETH = **$0.00291** (wrapper measurement 222,549 gas = $0.00342). All-in if funding gas from Ethereum treasury: L1 bridge send gas ~150,000 × 100,610,024 wei = 0.0000150915 ETH ($0.0232) + small relayer fee (~$0.015) + bridge amount ~0.000003 ETH + exploit gas $0.0029 ≈ **$0.029** (calculation `all_in_min_capital_from_eth_treasury_usd` = 0.0291); if gas already held on Taiko, minimum is **$0.0029**. Both far below $500 (no shortfall); the binding constraint is not capital.
- **Loopability: not loopable (loops=0).** One successful call transfers the entire 10 TAIKO + 650,157,696,790 wei ETH; post-state balances are zero; `completedJobs` bit set for chosen topic/id. No second payout exists. Any other job with different topic/id also sees zero contract balance. Binding constraint = finite contract TVL ($0.4565) and allowlist gate. Stop condition: single tx.

## 6. Maximum profit and siblings

- **Optimized size:** only one possible size — drain 100% of Rewards: 10 TAIKO + 650,157,696,790 wei ETH. Gross at fresh prices: 10 × $0.04555063 = $0.4555063; ETH dust = 6.5015769679e-7 ETH × $1536.23515743 = $0.0009988; total **$0.4565051**. Net after Taiko gas **$0.4535967** (at $0.0029084 gas). DEX-exit value: selling 10 TAIKO into Ritsu pool with 24,677.885 TAIKO / 0.713358 WETH at 0.3% fee yields `floor(10e18*997*713357559774806513/(24677885102889162435083*1000+10e18*997)) = 288,083,952,263,738 wei WETH` = 0.000288084 WETH = $0.442565 at ETH $1536.235, plus ETH dust $0.000999 = **$0.443564 gross exit**; after gas $0.440655. Even at 0% fee pool quote is $0.444076. **Maximum possible gross is $0.4565 — 10.9× below the $5 threshold**, so no optimization can make this GO.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| CrackAndStackRewards | Taiko | `0x12689b6ddE632E69fBAA70d066f86aC9fDd33dd1` | 10 TAIKO + 650,157,696,790 wei ETH | $0.4565 gross / $0.4536 net | **live bug, sole value holder; gated EOA allowlist** | fork PASS; live reads |
| CrackAndStackFreeGamesRequester | Taiko | `0x009c32f03d6eea4f6da9dd3f8ec7dc85824ae0e6` | 3,629,322,424,015 wei ETH (3.63e-6 ETH ≈ $0.0056) | $0 | onlyOwner withdraw; public function forwards msg.value only | live balance read |
| Other 16 core contracts (BountySender V1/V2/V3, Items, ItemsShop(V2), Airdrop(V2), Friends, ReferralSender, 3 Dispensers, Extra/FreeGames requesters, SuperFreeGameRequester) | Taiko | addresses in dossier/address map | 0 ETH, 0 TAIKO, 0 ERC1155 items | $0 | no unprivileged value path; no factory/other chains | live balance scan of all 19 deployments |
| BountySender V1/V2/V3 arbitrary-call model | Taiko | `0x2c30…`, `0xdd5b…`, `0xD8F7…` | 0 | $0 currently | same onlyAllowed pattern but empty; no additional extraction | live balances 0 |
| Other-chain deployment / siblings | — | none | — | $0 | Taiko-only (18 direct CREATEs, 18 codehashes, no factory) | dossier address map + DefiLlama |

Caps: contract balances (10 TAIKO + ETH dust), Ritsu pool exit depth for 10 TAIKO (~$0.44), allowlist EOA gate. Duplicate/overlap: `pocs/INDEX.csv`, `extractables/`, and prior reports grep found EX-194 only for Crack & Stack/CrackAndStack; EX-207 is 1delta on Taiko (different protocol/address; no overlap); no prior EX-01..EX-83 report mentions Crack & Stack.

## 7. Timing, locks and maturity

- **Gate:** `onlyAllowed` requires `allowedAccounts[msg.sender]==true`. Allowlist membership is set only by owner (`0x199354…`) via `allowAndDisallowAccount`/`bulkAllowAndDisallowAccount`; no unprivileged path to grant it (fork test: attacker call reverts; owner-only). No time/oracle/keeper gate; no locks/maturity once caller is allowlisted — single atomic transaction.
- **Next event?** None. Contract state static (balances unchanged since dossier pin, no pause). Cannot manufacture allowlist membership: all 100,230 allowlisted addresses are EOAs with code=0; no allowlisted public contract/callback; cannot deploy code at an existing EOA address without its key (CREATE2 preimage 160-bit infeasible; all sampled nonces 34–184, EIP-7702 needs key). No buyer/CEX workaround changes caller requirement. Calendar: T0 2026-12-24T19:53Z pin → single tx if and only if controlling an allowlisted EOA (we hold none) → immediate ETH/TAIKO receipt → optional Ritsu/CEX exit (≪$5) → optional bridgeback (costs > value). Maturity days = 0.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: code upgraded/changed or hidden guard | L | M | Preflight checks chain 167000, codehash 0x573649da…, 5540 B; constructor/script asserts same; fork proof | Non-proxy immutable contract; owner can only withdraw/allowlist |
| Role gate: signer not owner-allowlisted (decisive) | H | H | Package aborts with clear message; no permissionless add; owner-only add reverts; all 100,230 allowlisted are EOAs | We hold no allowlisted key => **not executable by us now** |
| Market/exit: TAIKO price/liquidity falls; only 10 TAIKO | M | L | Ritsu pool ~$2,188 TVL easily absorbs 10 TAIKO (~0.000288 WETH, $0.443); other pools/CEX exist; gross already <$5 | Value cannot reach $5; price drop reduces further |
| Execution: gas spike/revert/nonce/RPC failure | L | L | Taiko gas 0.01 gwei; single tx 189,318 gas = $0.0029; preflight checks balances/codehash; retry on RPC failure | Loss only gas (~$0.003) |
| MEV/front-run: public Taiko mempool; copycat allowlisted EOA steals drain | M | M | No private relay exists on Taiko; atomic single tx; loss capped at gas if copycat wins; no principal/approvals at risk | Copycat with allowlisted key can beat tx; residual gas loss only |
| Bridge/cross-chain: L1 funding gas ~$0.023 + L2→L1 claim ~$0.07–0.15; proof delays/quota | M | M | Compute costs vs $0.4565 gross: net negative from treasury; avoid bridging, use existing Taiko gas; bridge contracts verified live balances | Funding/repatriation destroys small edge; funds can delay |
| Regulatory/legal: unauthorised drain; token/sanctions | M | M | NO-GO, do not execute; lawful jurisdiction; self-custody; not legal advice | Execution may violate ToS/law; protocol could dispute |
| Counterparty/admin: owner EOA can withdraw/allowlist/patch | M | M | Preflight reads owner/balances; non-proxy; owner inactivity irrelevant to us | Owner can drain first (state changed) or pause? no pause function |
| Token behaviour: TAIKO ERC20 standard 18 dp | L | L | Live symbol/decimals/balanceOf read; fork transfer works; no fee/rebase observed | Standard ERC20; transfer to receiver verified |
| Worst-case loss: gas only (0 principal) | L | L | Single tx, no approvals, msg.value=0; failure reverts leaving Rewards untouched | At most ~0.000002 ETH gas (~$0.003), or ~$0.03 if bridged gas to Taiko; no principal loss |

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/foundry.toml`, `broadcast/script/CrackStack.s.sol`, `broadcast/submit.sh`, `broadcast/run.sh`, `broadcast/unsigned_tx.json`.
- Exact commands:
  - `RPC_URL=https://rpc.taiko.xyz ./broadcast/run.sh --preflight` (read-only; checks chain 167000, codehash, balances, owner).
  - `RPC_URL=<taiko-rpc> PRIVATE_KEY=<env-only-allowlisted> ./broadcast/run.sh --dry-run` (forge simulation without `--broadcast`; ordinary keys abort `signer is NOT in allowlist`, expected NO-GO).
  - `RPC_URL=<trusted-taiko-rpc> PRIVATE_KEY=<env-only-allowlisted> CONFIRM_BROADCAST=YES_EX194 CONFIRM_NO_GO_OVERRIDE=YES ./broadcast/run.sh --broadcast` (diagnostic replay only).
- Expected output: `Drained(receiver, taikoAmount=10000000000000000000, ethAmount=650157696790, topic=777001, id=777002)`, Rewards balances →0/0, `hasSentReward=true`; net after gas $0.4536; DEX exit value ~$0.4436. Always sub-$5.
- Abort conditions: wrong chain id; codehash/code size changed; signer not allowlisted (allowedAccounts=false); `hasSentReward(777001,777002)=true`; Rewards TAIKO >10e18 or ETH >650157696790 (state drift/dossier mismatch); zero balances; missing env gates; transfer not received or residual >0.
- Simulation/fork evidence: `evidence/fresh_fork_test.sol`, `evidence/fresh_fork_test.log` (4/4 PASS at 15748594), `evidence/broadcast_preflight.log`.
- Private-mempool submission: no private relay on Taiko; submit to a trusted/own Taiko RPC single atomic tx; no `--slow` split needed; see README.
- Rollback/exit plan: single tx; any revert leaves Rewards unchanged, loss only gas. On success, ETH + TAIKO are in signer EOA; exit TAIKO by swapping on Ritsu pool or transferring to CEX (check min/fee; likely uneconomic at 10 TAIKO). No locked position to withdraw.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Two independent decisive verified blockers: (1) **Role gate:** `RewardsCrackAndStack` is `onlyAllowed`; live allowlist has 100,230 unique addresses (55 bulk txs, all allow=true), every one `eth_getCode=0x` at block 15748594, and allowlist add is owner-only (attacker call reverts). We control none; no permissionless trigger/manufacture exists; no allowlisted contract to route through. (2) **Absolute economics:** max realizable gross value is **$0.4565** (10 TAIKO at $0.04555063 = $0.4555 + 650,157,696,790 wei ETH = $0.001) — **< $5 before any gas/exit/bridge**, so no execution at this state can meet the GO threshold; net after Taiko gas **$0.4536**, DEX exit **$0.4436**, and funding/repatriation from ETH treasury costs ~$0.02–0.15 (gross becomes ~$0.32 or negative). Minimum capital is dust (~$0.029 from treasury or $0.0029 on Taiko), flashloan unnecessary (principal 0). What would flip: if Rewards held >~$5.5/10 tokens worth (~$5+ after costs) **and** a permissionless/allowlisted-key path became available (e.g., attacker legitimately holds an allowlisted key) — neither is true now. Dossier error corrected: allowlist is 100,230 unique across 55 bulk txs (not 20,230/15), and "EXTRACTABLE" overstates campaign viability because threshold is $5.

## 11. Evidence index

- `evidence/block_pin_raw.json`, `evidence/live_state_raw.json` — raw block 15748594 header; chain/gas; code/keccak/code len for Rewards and all 19 deployments; ETH/TAIKO balances for all; owner/allowlist calls; TAIKO metadata; Ritsu pool balances; L1/L2 bridge code/balances; 11 allowlisted sample statuses.
- `evidence/allowlist_verification.json` — 55 bulk tx hashes/blocks/counts, 108,230 entries, 100,230 unique, full code scan (0 with code, 0 errors), dossier discrepancy, samples.
- `evidence/fresh_fork_test.sol` + `evidence/fresh_fork_test.log` — 4/4 PASS fresh fork at 15748594 (state, exploit drain, unallowed revert, owner-only allowlist revert).
- `evidence/calculations.json` — exact gross/net/gas/exit/capital arithmetic.
- `evidence/exit_liquidity.json` — Ritsu pool state + 10 TAIKO quote, other Taiko pools, CEX tickers.
- `evidence/flashloan_evidence.json` — hypotheses 1–5, determination unnecessary (capital dust, principal 0).
- `evidence/bridge_routes.json` — official bridge addresses/fees/times/failure modes, CEX fallback, net repatriation.
- `evidence/mempool.json` — Taiko public mempool/based preconf docs, no private relay, mitigation/copycat analysis.
- `evidence/siblings.json` — 19-deployment TVL/balance scan, unique value holder, overlap check.
- `evidence/source_excerpts.md` — deployed CrackAndStackRewards/AllowableV2 source excerpt.
- `evidence/dossier_reconciliation.json` — dossier-vs-live table.
- `evidence/broadcast_preflight.log` — live preflight output (no URL/key).
- UNVERIFIED items: exact CEX withdrawal minimums/fees for 10 TAIKO and whether any preconfer offers private orderflow (not needed for verdict); L1 TAIKO DEX liquidity (not needed, gross already <$5). No decisive blocker is unverified.
