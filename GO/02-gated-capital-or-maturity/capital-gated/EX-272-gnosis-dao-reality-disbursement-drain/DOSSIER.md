# Gnosis DAO — legacy Safe's enabled RealityModule can be driven by a permissionless bond-oracle question to drain 1.945M GNO from the Disbursement vesting contract

- **Campaign:** `remaining-defi-categories` (Phase 6, Wave 35, Agent 17)
- **Target:** Gnosis DAO (`gnosis-dao`, queue rank 1731, category Chain, track `chain-infra`)
- **Chains:** Ethereum mainnet (value path and module), Gnosis Chain (bridged GNO TokenProxy discovery only)
- **Verdict:** **EXTRACTABLE — MEDIUM** (technical exploit path HIGH; operational success MEDIUM due to 48h counter-bond / monitoring gate)
- **Pinned block:** Ethereum mainnet **26725822** (2026-12-28 02:24:47 UTC, hash `0x3f68bb6bb71db0ad96c7d55d334cb810a45fb9563e3a2dbec8bc3fb93501ae27`)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_35/work/gnosis-dao/poc/test/GnosisReality.t.sol`
- **CI evidence:** GitHub Actions run **52212491097** (job `poc2`, conclusion `success`); artifacts `research/campaigns/remaining-defi-categories/waves/wave_35/work/gnosis-dao/ci-artifacts/run-52212491097/`; log `.../audit-ci-w35-gnosis-dao-poc/ci-output/exploit-poc.log`
- **Full result:** `research/campaigns/remaining-defi-categories/waves/wave_35/results/gnosis-dao.json`

## 1. Deployment / discovery summary

DefiLlama's `/protocol/gnosis-dao` row is a Chain/TVL-zero metadata row whose address field is the L1 GNO token, with a separate treasury adapter (`projects/treasury/gnosis-dao.js`). Full discovery used the DefiLlama adapter, the NOCA treasury dashboard API (`https://gno.now/api/wallets`, asOf `2026-12-27T23:51:34Z`, `partial=false`, `missingWallets=[]`), Ethereum/Gnosis RPC, Etherscan V2 sources and creation data, Gnosis forum GIP-157 / the 19 Nov 2026 incident thread, and the public Grego AI RealityModule disclosure.

**Core addresses (Ethereum mainnet unless stated):**

| Role | Address | Code / notes |
|---|---|---|
| GNO token (L1) | `0x6810e776880C02933D47DB1b9fc05908e5386b96` | 2,599 B, verified `GnosisToken` v0.4.10, fixed supply 10,000,000 GNO |
| GNO on Gnosis Chain | `0x9C58BAcC331c9aa871AFD802DB6379a98e80CEdb` | TokenProxy v0.4.24 (286 B), implementation `0xf8d1677c8a0c961938bf2f9adc3f3cfda759a9d9`, totalSupply 1,440,709.858139301351179117; treasury Safe holds 829,409.6606 GNO on GC |
| Legacy/NOCA `DAO-ETH-OG` Safe | `0x0DA0C3e52C977Ed3cBc641fF02DD271c3ED55aFe` | Safe proxy 170 B, singleton slot `0xd9Db270c1B5E3Bd161E8c8503c55cEABeE709552` (Safe v1.3.0), threshold **3/5**; direct ETH/GNO/COW/LDO/BAL/SAFE/1INCH/WETH/LUSD balances **0** at pin |
| Enabled module | `0x0d70332CEB7F3C94b061cda48327891E3449A9E1` | Zodiac **RealityModuleERC20**, 45 B minimal delegate proxy; implementation `0x6f628f0c3a3ff75c39cf310901f10d79692ed889` (21,702 B) |
| Reality oracle | `0x33aA365A53a4C9bA777fB5F450901a8EEF73F0A9` | `RealityETH_ERC20_v3_0` (17,660 B), GNO-bonded, 18-dec GNO `token()` |
| Configured "arbitrator" | `0x5b7dD1E86623548AF054A4985F7fc8Ccbb554E2c` | Actually another `RealityETH_v3_0` oracle (16,917 B): has oracle-side `notifyOfArbitrationRequest`/`assignWinnerAndSubmitAnswerByArbitrator`, but **no `requestArbitration`/`arbitrate`** — it cannot arbitrate |
| Disbursement vesting | `0xeC83f750adfe0e52A8b0DbA6eeB6be5Ba0beE535` | 2,338 B, verified `Disbursement`; `receiver() = 0x0DA0...`, `wallet() = 0x1`, `token() = GNO`, `startDate() = 1,606,151,715`, `disbursementPeriod() = 252,456,324` |
| Other main Disbursement | `0x604e4557e9020841f4e8eb98148de3d3cdea350c` | 360,411 GNO, receiver `0xAfC2F2D803479A2AF3A72022D54cc0901a0ec0d6` (separate Safe, no modules) |
| Small Disbursement | `0x2b52cc3781a4428ba54f570828d5292b41deee43` | 275 GNO, separate receiver EOA |
| DutchAuction | `0x1d0dcc8d8bcafa8e8502beaeef6cbd49d3affcdc` | 5,006 B, holds 121.110533333333333558 GNO; legacy 2017 contract; no unprivileged drain found |
| DAO-Main treasury Safe | `0x458cD345B4C05e8DF39d0A07220feb4Ec19F5e6f` | Safe v1.4.x proxy 171 B singleton `0xff51a5898e281db6dfc7855790607438df2ca44b`, threshold 3/6, **0 modules**; 421,403.2484 GNO, 62.4M COW, 94.2M SAFE, etc. |

**Authority / module sweep.** All 16 NOCA dashboard wallets plus the two additional DefiLlama-listed Safes (`0x849D...`, `0xBc79...`) were checked with `getModulesPaginated(0x1, 20)`. Only the legacy Safe `0x0DA0...` has an enabled module: `0x0d70332CEB7F3C94b061cda48327891E3449A9E1`. All other Safes return an empty module list. `0x604e...` is a Disbursement contract, not a Safe; `0x10e4597...` and `0xcdf50be9...` are Safes on Gnosis Chain (Ethereum code 0). Lineage: GNO deployer `0xbe4e...` created 45 contracts (GNO, DutchAuction, old multisigs/vesting), Disbursement creator `0x12e9...` created 14 identical 2,338 B Disbursement contracts (only `0xeC83...` is tied to the legacy Safe receiver). All code-hash clusters holding target value are accounted for in `addresses/gnosis-dao.json`.

**RealityModuleERC20 live configuration at block 26725822:**
- `owner = avatar = target = 0x0DA0...`
- `oracle = 0x33aA...`; `template = 5`
- `questionTimeout = 172800` (2 days); `questionCooldown = 172800` (2 days); `answerExpiration = 604800` (7 days)
- `questionArbitrator = 0x5b7d...` (misconfigured, see above)
- `minimumBond = 100e18` GNO
- `getModulesPaginated(0x1,20)` on legacy Safe = `[0x0d70332...]`

**Disbursement `0xeC83...` state at block 26725822:**
- GNO balance: **3,852,258.908482403475066048 GNO** (`3852258908482403475066048` wei)
- `withdrawnTokens`: **4,147,743.091517596524933952 GNO** (`4147743091517596524933952`)
- `calcMaxWithdraw()`: **1,945,129.276163491947224899 GNO** (`1945129276163491947224899`)
- At GNO = $66.1626 (DefiLlama coins, 2026-12-28 02:53Z), immediate withdraw capacity is **≈ $128.69M**.

## 2. Root cause (coupled flaws)

### 2.1 Permissionless Safe module driven by a bond oracle, not by Snapshot
`RealityModuleERC20.addProposal(string proposalId, bytes32[] txHashes)` is public with no caller restriction. It asks a Reality.eth question whose only on-chain settlement is the oracle result. Nothing on-chain verifies that `proposalId` is a real Snapshot proposal, that a Snapshot vote passed, or that `txHashes` correspond to that vote. Once a question resolves YES and the 2-day cooldown passes inside the 7-day expiration window, **anyone** can call `executeProposalWithIndex(...)`; the module invokes `target.execTransactionFromModule(to, value, data, operation)` on the Safe (`target = 0x0DA0...`). The Safe's 3/5 signer threshold is bypassed.

### 2.2 Delimiter injection in `buildQuestion`
Verified implementation source (`RealityModuleERC20`, 21,702 B, Etherscan verified; sha256 `3b1c6628...`):

```solidity
function buildQuestion(string memory proposalId, bytes32[] memory txHashes)
    public pure returns (string memory)
{
    string memory txsHash = bytes32ToAsciiString(keccak256(abi.encodePacked(txHashes)));
    return string(abi.encodePacked(proposalId, bytes3(0xe2909f), txsHash));
}
```

`proposalId` is arbitrary user input and is never checked for the 3-byte delimiter `0xe2909f` (UTF-8 U+241F). A crafted `proposalId = <legit-snapshot-id> + "\u241f" + <legitTxsHash>` yields a question string split by the standard Reality.eth front-end into **three** fields:

1. legit Snapshot proposal id,
2. legit transaction-hash array hash (shown by the two-placeholder template),
3. the **actual malicious txsHash** (silently discarded by `vsprintf` because the template consumes only two `%s` placeholders).

The module still recomputes the real question hash from the full raw string, so `executeProposalWithIndex` matches its stored `questionIds[questionHash]` and executes the attacker's transactions while the UI displays a legitimate-looking proposal. This was publicly disclosed by Grego AI on 2026-03-09 ("Gnosis Safe Drain via Spoofed Question Rendering", Critical); the acknowledged change was a **Reality.eth front-end safeguard** (commits `ef61240a...`, `bebe309d...`), **not** an on-chain fix. The on-chain implementation at pin remains unpatched.

### 2.3 Broken arbitrator
The module's `questionArbitrator` is `0x5b7dD1E86623548AF054A4985F7fc8Ccbb554E2c`, which is a second `RealityETH_v3_0` deployment, not an arbitration contract. It exposes the oracle-side callbacks (`notifyOfArbitrationRequest`, `assignWinnerAndSubmitAnswerByArbitrator`) but no user-callable `requestArbitration`/`arbitrate`. Disputed answers therefore cannot be submitted to neutral arbitration; the question resolves by bond escalation and timeout only. Anyone can submit an answer at `minimumBond = 100 GNO`; a different answer requires doubling the bond (200/400/800 GNO). If no higher bond arrives within `questionTimeout` (48h), the current answer finalizes.

### 2.4 Live receiver role without any target asset move
GIP-157 (Snapshot vote closed 2026-11-24) proposed moving legacy-Safe assets to `0x458c...`; direct ERC-20/ETH balances of `0x0DA0...` are already 0 at pin, but the legacy Safe remains `receiver()` of Disbursement `0xeC83...`, which still holds 3.85M GNO and permits a 1.945M GNO withdrawal now. The module is still enabled and the Safe still owns the receiver role.

## 3. Attack path and mechanics (fork block 26725822)

1. **Prepare malicious call.** `withdraw(attacker, maxW)` where `maxW = calcMaxWithdraw() = 1,945,129.276163491947224899 GNO`. `txHashes = [module.getTransactionHash(Disbursement, 0, withdrawCalldata, 0, 0)]`.
2. **Craft spoofed proposal id.** `spoofedProposalId = "gnosis-dao-legit-snapshot-proposal" + "\u241f" + hex(keccak256(abi.encodePacked(legitTxHashes)))`, then `buildQuestion(spoofedProposalId, maliciousTxs)` returns three fields:
   - field 0: `gnosis-dao-legit-snapshot-proposal`
   - field 1: `4879336e14fdef013596422d8bb71172fbd9e9fde1fadb02e212515a68206262` (legit txs hash)
   - field 2 (actual executable hash, hidden by the 2-placeholder UI): `a051df521de0fa0c3e3d5f10371ea3ad5254a9cf9eb7db66656293d137ed2352`
3. **Ask the question.** `RealityModuleERC20.addProposal(spoofedProposalId, maliciousTxs)` is called permissionlessly. It creates the question on the live oracle; `questionIds[questionHash] = expectedQuestionId`, and the oracle returns the same id. In the fork PoC the question id is `0x934371dac520401814058378fece40a04baf12b09ea932c353c2648193fdfa86`.
4. **Self-answer YES.** Attacker approves GNO to the oracle and calls `submitAnswerERC20(questionId, bytes32(uint256(1)), 0, 100e18)` with exactly the 100 GNO minimum bond. No Snapshot check exists on-chain. The oracle sets `best_answer = 1`, `finalize_ts = block.timestamp + 172800`.
5. **Wait out timeout + cooldown.** Warp to `finalize_ts + 1` (question finalized YES), then to `finalize_ts + 172800 + 1` (within the 7-day `answerExpiration` window; PoC checks 4 days total).
6. **Execute.** Call `executeProposalWithIndex(spoofedProposalId, maliciousTxs, Disbursement, 0, withdrawCalldata, 0, 0)`. Module verifies question hash, `oracle.resultFor(questionId)==1`, `getBond >= 100e18`, cooldown/expiration and previous-execution flags, marks the tx executed, then calls `Safe.execTransactionFromModule(...)`. The Safe calls `Disbursement.withdraw(attacker, maxW)`; `msg.sender` is the Safe, so `isReceiver` passes.
7. **Result.** `GNO.transfer(attacker, 1,945,129.276163491947224899 GNO)` succeeds. `withdrawnTokens` increases by `maxW`. The Safe's direct GNO balance stays 0.

In the fork PoC, no oracle mocks are used: the real `RealityETH_ERC20_v3_0` is asked/answered/finalized, and the real `Disbursement` transfers GNO. Only block.timestamp is warped on the fork.

## 4. Before/after state (fork at block 26725822)

| Quantity | Before | After exploit |
|---|---:|---:|
| Disbursement `0xeC83` GNO balance | 3,852,258.908482403475066048 | 1,907,129.632318911527841149 |
| Disbursement `withdrawnTokens` | 4,147,743.091517596524933952 | 6,092,872.367681088472158851 |
| Disbursement `calcMaxWithdraw()` | 1,945,129.276163491947224899 | 0 (then vests again with time) |
| Attacker GNO balance delta | 0 | **+1,945,129.276163491947224899 GNO** |
| Safe `0x0DA0` direct GNO | 0 | 0 |
| Oracle bond locked (attacker) | 0 | 100 GNO (minimum; at risk only if counter-answered) |
| Legacy Safe enabled modules | `[0x0d70332...]` | unchanged |

## 5. Economics

- Gross extraction at pin: **1,945,129.276163491947224899 GNO × $66.1625583494181 ≈ $128,694,729.23**.
- Attacker capital at risk: **100 GNO ≈ $6,616.26** (minimum Reality.eth answer bond; can be claimed back if the YES answer stands; lost if a higher counter-bond wins). Gas on the fork: **1,038,757 gas** for the whole path (at 20 gwei ≈ 0.0208 ETH ≈ tens of dollars).
- Gate/cost if challenged: any counter-answer must at least double the bond: 200 GNO (Invalid), then 400 GNO (No), then 800 GNO, etc. The configured "arbitrator" cannot arbitrate, so a bond escalation ends only when one side stops. The attacker's bond is at risk; a defender's capital is also at risk if the attacker outbids. In the real Nov 17 2026 incident on this exact module, the attacker self-answered YES with 100 GNO, a whitehat answered Invalid with 200 GNO, and a third party answered NO with 400 GNO; the question finalized NO. The attacker lost the 100 GNO bond and the defender earned 292.5 GNO.
- Because a counter-answer is permissionless and monitored, the attack is an economic/oracle race rather than a guaranteed riskless drain; that is why confidence is MEDIUM rather than HIGH. The attacker can repeat with a fresh proposalId; the defender must keep answering every 48h window. The limit on the first call is `calcMaxWithdraw()` (1.945M GNO now); additional vesting unlocks later (balance 3.85M total).

## 6. Why this is a real on-chain vulnerability, not just a front-end bug

- The delimiter injection is an off-chain **display** flaw, but the underlying execution authority is entirely on-chain: `addProposal` and `executeProposalWithIndex` are permissionless, the module accepts arbitrary `proposalId`, and the only on-chain check is the bond oracle. Even if the front-end safeguard prevents delimiter display spoofing, an attacker can submit a plainly named fake proposal and self-answer YES (the Nov 17 2026 incident did exactly that). The absence of a Snapshot check is on-chain.
- The configured arbitrator is objectively misconfigured: `0x5b7d...` has no arbitration entrypoint, so the protocol's intended dispute mechanism is broken.
- The legacy Safe still has the module enabled and Disbursement `0xeC83` still has the receiver role and 1.945M GNO withdrawable today. GIP-157's snapshot vote passed but on-chain state at pin shows the GNO vesting claim was not removed/moved.
- The trust chain is: `attacker question -> 100 GNO bond -> 48h timeout -> module -> Safe.execTransactionFromModule -> Disbursement.withdraw -> GNO`. Every step was executed against deployed bytecode in CI.

## 7. Mitigations / what would stop it

1. **Immediate:** disable/remove module `0x0d70332...` from legacy Safe `0x0DA0...` (requires 3/5 owners), and/or change Disbursement `0xeC83.receiver()` / sweep via Safe.
2. **Contract-level fix:** reject `proposalId` containing `0xe2909f` in `addProposalWithNonce`; better, require the module to verify a Snapshot/off-chain vote proof or a Safe-owner-approved transaction list.
3. **Arbitrator:** configure a real arbitration contract that implements `requestArbitration`/`arbitrate`; the current `0x5b7d...` is a RealityETH oracle, not an arbitrator.
4. **Monitoring:** alert on `ProposalQuestionCreated` events and answer/challenge hostile questions during the 48h window; note the event's `proposalId` is indexed as a hash, so raw-string monitoring is needed to catch delimiter injection.

## 8. Reproduction

Local (from workspace):

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_35/work/gnosis-dao/poc
forge test --fork-url https://ethereum-rpc.publicnode.com --fork-block-number 26725822 \
  --match-test test_exploit_state_and_real_oracle_path -vv
```

CI (as executed in run 52212491097):

```bash
bash ci/ci_heavy.sh --wave 35 --slug gnosis-dao --job poc2 --timeout 30 \
  --command 'set -o pipefail; mkdir -p ci-output && cd poc && \
    forge test --fork-url "https://ethereum-rpc.publicnode.com" --fork-block-number 26725822 \
      --match-test "test_exploit_state_and_real_oracle_path" -vv 2>&1 | tee ../ci-output/exploit-poc.log && \
    forge test --fork-url "https://ethereum-rpc.publicnode.com" --fork-block-number 26725822 \
      --match-test "testFuzz_buildQuestionDelimiterInjection" -vv 2>&1 | tee ../ci-output/buildquestion-fuzz.log'
```

Expected key log lines:

```
disbursement_GNO_balance: 3852258908482403475066048
disbursement_calcMaxWithdraw: 1945129276163491947224899
gnosis-dao-legit-snapshot-proposal
4879336e14fdef013596422d8bb71172fbd9e9fde1fadb02e212515a68206262
a051df521de0fa0c3e3d5f10371ea3ad5254a9cf9eb7db66656293d137ed2352
questionId: 0x934371dac520401814058378fece40a04baf12b09ea932c353c2648193fdfa86
attacker_GNO_delta: 1945129276163491947224899
```

## 9. Risks and caveats

- **Counter-bond / monitoring gate:** A higher bond submitted before `finalize_ts` and not subsequently outbid becomes the final answer and defeats the YES. In Nov 2026 this happened at 400 GNO NO. Success requires the 48h window to pass without a higher counter-answer (or the attacker winning an escalation). The attacker can retry; the defender must watch every proposal.
- **Front-end mitigation:** Reality.eth deployed a safeguard for delimiter rendering in March 2026; the hidden-hash display spoof may be blocked in the official dapp. However, the on-chain flaw is unchanged, other front-ends/raw readers can still misparse, and a plain fake `proposalId` (without delimiter) still passes all on-chain checks (as tried on 2026-11-17).
- **No EX number:** the parent assigns this campaign's EX IDs; this dossier intentionally does not assign one.
- **Known issue:** the Grego report publicly disclosed the delimiter injection. The Nov 2026 incident publicly demonstrated the permissionless proposal path. This dossier documents that the live on-chain state at block 26725822 still supports the full extraction path with real contracts and quantifies the live value at risk.
