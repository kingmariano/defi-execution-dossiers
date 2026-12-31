# SoarPLS — unprivileged 200-day plan2 ROI drain of the existing PulseChain pool

**Protocol:** SoarPLS (`slug: soarpls`, queue/audit rank 3425, DefiLlama id 3186).
**Track:** `staking-restaking` / category Staking Pool.
**Chain:** PulseChain (chain id 369).
**Primary contract:** `0xb29201EBB420b28Bb43052Ad58C23F43d6899F51` (unverified runtime bytecode 9,726 bytes, keccak `0xb378d31d2748363354acaf9c6bd66486e89a2080d22c99749ddf35a14fb06707`, compiler metadata solc 0.8.9 / IPFS `QmSjhvvrNi1dLvNH9CCBwDfCC4rVPmXooy8xa4eem4E9v1`).
**Verdict:** **EXTRACTABLE** — confidence **HIGH**.
**Pinned block:** **28,442,445** (2026-12-30T22:32:45Z), PulseChain RPC `https://rpc.pulsechain.com` (also verified identical on `pulsechain-rpc.publicnode.com`). No EX number is assigned here; parent assigns the campaign EX ID.

> **Summary:** SoarPLS is an abandoned 2023 ROI/Ponzi contract holding **35,195.57851171875 PLS** (~$0.15–$0.17) while recording 132,770 PLS nominal deposits. Its deployed plan2 pays **200/10000 = 2% per day for 200 days (400% gross)**; the 10% sustainability tax, 5-day cooldown, 7-day CUTOFF_STEP and checkpoint reset are all bypassable/exploitable by a normal unprivileged user: deposit `X = 12,144.78 PLS` into plan2 with a zero-value referrer account, withdraw every 7 days for 28 withdrawals plus one final withdrawal at day 201 after the plan finish (and after the 5-day cooldown from day 196), and drain the entire pre-existing pool. At block 28,442,445 this yields **31,707.597088546875 PLS gross profit** (`24,833.58595574361 PLS` / ~**$0.1165 net after basefee gas** at PulseScan rate `0.000004692962` USD/PLS; ~$0.1322 at DefiLlama implied rate). The owner/fee receiver take 3,400.5384 PLS of fees from the attacker deposit, leaving 87.443023171875 PLS dust in the contract.

---

## 1. Scope, discovery and lineage

- DefiLlama `/protocol/soarpls` (id 3186): category Staking Pool, chain Pulse, `address: null`, module `soarpulse/index.js`, url empty, twitter null, `deadUrl: true`, listedAt 1688325459 (2023-07-02), description “simple ROI game with 3 different plans…deposit PLS into the smart contract which yields a return based on the flight plan choosen”. TVL history is tiny (peak ~$11), current `currentChainTvls.Pulse = 0.18743` USD for `35,195.57851 PLS`.
- Historical adapter `DefiLlama-Adapters/projects/soarpulse/index.js` commit `3c7a6f3b670a4313326fe5aff30be1a24f0d8e37` (PR #6691): `const contract = "0xb29201EBB420b28Bb43052Ad58C23F43d6899F51"; sumTokensExport({ owner: contract, tokens: [nullAddress] })`. Removed/refactored in `ca9a0728f51b0c8c78e5f85703e17c70b0e87a81` (2026-06-22).
- PulseScan API v2 (`api.scan.pulsechain.com/api/v2/addresses/...`) + PulseChain RPCs: target created by EOA **`0x1Ea19EEF3d343BdD41295Fa51cEde4afDEA91769`** in tx `0x2c327c59d7a4620b273cc0801d29dc67f2d9ead97ebdcf5c2e7e8e2f56ea12da` block 17315391 (2023-05-20T21:51:15Z). Deployer nonce 8, 9 txlist entries, **3 direct CREATEs, no factory**:
  1. `0x9A5bdEc6230796Ef6757A68e8753A2a28fCd1E0e` — **byte-identical dead clone** except 31 bytes inside IPFS metadata suffix (pre-metadata 9,673 bytes identical; same 9,726-byte logic, same owner/feeReceiver/params); balance **0**, `totalInvested 0`, only its creation tx; **not value-holding**.
  2. `0xb29201EBB420b28Bb43052Ad58C23F43d6899F51` — **target**, balance **35,195.57851171875 PLS**.
  3. `0x00361383eA1D79ddeb9339f1cB4E8B75aa385a6b` — auxiliary 2,760-byte contract (selectors `owner()`, `transferOwnership`, `renounceOwnership`, `getAll`, `getAllTokens`, `bda70b64(address,bytes)`), balance 0, 0 PLS value, only 1 wei M32 spam dust; not SoarPLS family (codehash `0xfb759856b314b0309951ef70630357de9a755ec78ba9e54b8e182611e8c993d9`).
- Owner/admin storage slot16 = `0x1Ea19EEF3d343BdD41295Fa51cEde4afDEA91769`; fee receiver slot17 = `0x9Db7e2BFe12AB0aa5F967dc32c5e8896e7Dc7739`.
- Source/ABI recovery: contract is **unverified** (PulseScan v2 returns bytecode only; `is_verified=false`; Sourcify v2 chain 369 `match=null`; Etherscan V2 does not support chain 369). Metadata IPFS gateways returned 429/403/521/Cloudflare challenge on 2026-12-30. Bytecode decompiled with heimdall-rs 0.9.2 and panoramix; all 57 selectors resolved via openchain/4byte; state/logs/txs fetched from PulseScan; public build-like template family (BSC UPMiner ROI miner) used only as cross-check. All relevant constants, storage layout, plan data and real tx histories were read on-chain at pinned block 28,442,445.
- No official docs/site/X/GitHub found (GitHub code search only DefiLlama adapter forks; websearch only DefiLlama page; Wayback/Jina blocked 429). No missing chain/family; full details in `addresses/soarpls.json` and `work/soarpls/recon/`.

## 2. Deployed logic (recovered)

Relevant state/params at block 28,442,445 (all 18-decimal PLS units, `PERCENTS_DIVIDER = 10000`, `TIME_STEP = 86400`):

| Parameter | Value | Meaning |
|---|---:|---|
| `PROJECT_FEE` (slot0) | 1000 | 10% of invest to owner slot16 |
| `INVEST_FEE` (slot1) | 1800 | 18% of invest to fee receiver slot17 |
| `REFERRAL_PERCENT` (slot2) | 200 | 2% of invest credited to referrer |
| `SUSTAINABILITY_TAX` (slot3) | 1000 | 10% deducted from each withdrawal |
| `CUTOFF_STEP` (slot4) | 604800 s | 7 days accrual cap, reset to now+7d on withdraw |
| `WITHDRAW_COOLDOWN` (slot5) | 432000 s | 5-day min between withdrawals |
| `MAX_WITHDRAW` (slot6) | 100000000000000000000000000000 wei | ~1e11 PLS, non-binding |
| `plans.length` | 3 | plan0 90d/150 bps/day, plan1 150d/175 bps/day, plan2 **200d/200 bps/day** |
| `totalInvested` (slot11) | 132770000000000000000000 | 132,770 PLS nominal deposits |
| `totalInvestorCount` (slot13) | 10 | |
| `contract balance` | 35195578511718750000000 | 35,195.57851171875 PLS |
| `startTime` (slot18) | 1684619475 | 2023-05-20 (long past) |

Function behaviour (selectors confirmed on-chain; decompiled):

- `invest(address referrer, uint8 plan)` payable: requires timestamp > startTime, `plan < 3`, plan active. **No minimum/maximum/wallet-limit check in deployed code** (planInfo min/max words exist but are never used by invest), so `msg.value = 0` succeeds. Pays 10% `PROJECT_FEE` to slot16 and 18% `INVEST_FEE` to slot17 via `transfer` (2300 gas). If caller has no referrer and `referrer` has `deposits.length > 0` and `referrer != caller`, sets caller.referrer; credits referrer `bonus += msg.value*2%`, `totalBonus +=`, `totalRefBonus +=`. If caller has no deposits, sets `checkpoint[plan] = now`, `cutoff = now + 604800`. Pushes `Deposit{plan(uint8), amount, start=now}` (3 storage slots), increments `totalInvested`, `totalInvestorCount`, plan stats.
- `withdraw()`: computes `totalAmount = getUserDividends(msg.sender)` over all deposits (each: `share = amount*percent/10000`, accrues `share*(to-from)/86400` where `from=max(start, checkpoint[plan])`, `to=min(finish=start+plans[plan].time*86400, endPoint=min(now, cutoff))`, only while `checkpoint[plan] < finish`); adds `bonus` (referral/unpaid remainder), zeros `bonus`; requires totalAmount > 0; if `totalAmount > address(this).balance`, pays balance and stores remainder in `bonus`/totalBonus; loops all 3 plans requiring `checkpoint[i] + 432000 <= now` and resets all `checkpoint[i]=now`; caps `MAX_WITHDRAW`; deducts `totalAmount*1000/10000` tax; sets `cutoff = now + 604800`, `withdrawn += totalAmount`; `payable(msg.sender).transfer(totalAmount)`; emits Withdrawn.
- `getUserDividends(address,int8)`, view getters, `sendTokens()` payable empty no-op, and 16 admin functions (`SET_*`, `ADD_PLAN*_BONUS`, `CHANGE_OWNERSHIP`, `SET_PLAN_ACTIVE`, `getAll`, `getAllTokens(address)`) all require `msg.sender == slot16` owner and revert for attacker. No proxy/initializer/upgrade/pause/delegatecall/selfdestruct.

## 3. Bug / extraction mechanism

This is **insolvency-by-design extraction** of an unprivileged external actor from the existing pool:

1. **Zero-value deposit creates a referrer** (`invest(address(0),0)` with `msg.value=0`) because there is no min-invest check. This sets `deposits.length=1`, making the account eligible to earn the 2% referral bonus from a second attacker account (and sets `checkpoint[0]=t0, cutoff=t0+7d`).
2. **Plan2's 200 bps/day over 200 days = 400% gross** (360% after 10% withdrawal tax) far exceeds the 28% upfront invest fee. The nominal liability is unbacked: `totalInvested = 132,770 PLS` vs `address(this).balance = 35,195.58 PLS`.
3. **Cooldown vs cutoff asymmetry:** `WITHDRAW_COOLDOWN=5d < CUTOFF_STEP=7d`. Calling `withdraw` every 7 days both (a) satisfies cooldown and (b) resets `checkpoint=now` and `cutoff=now+7d`, extending accrual continuously to the 200-day finish. (A single 7-day cycle loses money: 1000 PLS deposit → 126 PLS net; the exploit needs the full 200-day plan duration.)
4. **Attacker deposits X=12,144.78 PLS plan2 with referrer A**, then withdraws 28 times every 7 days (days 7..196) plus final withdrawal at day 201 (after finish at day 200 and 5-day cooldown from day196; accrual capped at finish gives the last 4 days). Pool pays out 43,852.38 PLS total to attacker accounts including referral, emptying the pre-existing pool to dust.

No privileged role, signature, oracle, flash loan, reentrancy, rounding or arithmetic trick is used. The contract's own `getAll()`/admin controls remain owner-only and are not used.

## 4. Before/after state and economics (PoC measured)

Test `test_exploit_drain_pool_200d` at fork block 28,442,445 (`X = 12,144.78 PLS`):

| Item | Value (wei) | PLS |
|---|---:|---:|
| Contract balance before | 35195578511718750000000 | 35,195.57851171875 |
| Attacker B deposit X | 12144780000000000000000 | 12,144.78 |
| Owner PROJECT_FEE (10% of X) | 1214478000000000000000 | 1,214.478 |
| Fee receiver INVEST_FEE (18% of X) | 2186060400000000000000 | 2,186.0604 |
| Referral bonus gross (2% of X) to A | 242895600000000000000 | 242.8956 |
| Contract after deposit | 43939820111718750000000 | 43,939.82011171875 |
| A referral withdrawn (90% net) | 218606040000000000000 | 218.60604 |
| B cumulative withdrawn (28×7-day + day201) | 43633771048546875000000 | 43,633.771048546875 |
| Contract balance after | 87443023171875000000 | 87.443023171875 |
| Attacker A final | 219606040000000000000 | 219.60604 |
| Attacker B final (incl 1 PLS seed) | 43634771048546875000000 | 43,634.771048546875 |
| **Attackers gross profit** | **31707597088546875000000** | **31,707.597088546875** |
| Simulated gas units | — | 3,567,349 gas |
| Pinned block basefee | 1926924204164848 wei/gas | — |
| Gas cost at basefee | 6874011132803266347952 | 6,874.011132803266 |
| **Net after gas** | **24833585955743608652048** | **24,833.58595574361** |

USD conversion at PulseScan exchange_rate `0.000004692962085767837` USD/PLS (address API at pin): gross **$0.14880**, gas **$0.03226**, net **+$0.11654**. At DefiLlama implied `0.18743/35195.57851 = 0.000005325385` USD/PLS: net **+$0.13225**. Conservative allowance for intrinsic 21k gas per 31 txs + priority fee (up to ~2× basefee) gives gas ~$0.04 and net ~**$0.09–$0.11**; still positive.

Capital/timing gate: X=12,144.78 PLS (~$0.057–$0.065) locked at entry; 28% fee immediately paid; 5-day cooldown, 7-day cutoff; 29 withdrawal txs over 201 days; no flash loan/oracle/governance needed. **Risk:** owner EOA `0x1Ea19...` still holds `CHANGE_OWNERSHIP`, all setters, `getAll()` (can drain entire balance at any moment), and `getAllTokens()`; fee receiver is fixed EOA `0x9Db7...`. Owner has been inactive since 2023, but the exploit assumes owner does not rug/reset during the 201-day extraction. Pool value is tiny ($0.15–$0.17), so USD net is small (~$0.10–$0.13) and 200-day maturity may be uninteresting for a real attacker; verdict is based on the deployed code/economic path being unprivileged and net-positive after gas, consistent with prior-campaign miner/ROI insolvency EX findings.

## 5. PoC and reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_69/work/soarpls/fuzz/test/SoarPlsAudit.t.sol`
- Foundry config: `.../work/soarpls/fuzz/foundry.toml` (`pulsechain = "https://rpc.pulsechain.com"`, solc 0.8.20, forge-std in `lib/forge-std/src`).
- Run from `work/soarpls/fuzz`:
  - `forge test --match-test test_exploit_drain_pool_200d -vv` (passes; prints all state deltas above)
  - `forge test -vv` (6 tests pass: pinned state/plan data, admin paths revert, single-cycle negative roundtrip, exploit, zero-value/cooldown edges, 1000-run fuzz math)
- Logs/artifacts:
  - `work/soarpls/evidence/local-full-test-locked.log` (full 6-test pass, exploit log values)
  - `work/soarpls/evidence/local-forge-initial.log`, `local-fuzz.log`
  - `work/soarpls/recon/` (DefiLlama, PulseScan API, bytecode, decompilation, web search)
- CI: `bash ci/ci_heavy.sh --wave 69 --slug soarpls --job poc` → run `52856009858` `startup_failure`; retry `poc-retry1` → run `52856068547` `startup_failure` (repo-wide GitHub Actions startup_failure on 2026-12-30, no job/artifacts). Local short fork test (<10 s) used as fallback; see result JSON.
- Result: `waves/wave_69/results/soarpls.json`; address set/lineage: `addresses/soarpls.json`.
