# EX-100 — Payy — Ethereum Mainnet

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T21:03:35Z / block **26702791** (hash `0xde619f0fdbe7b64355df35c9ec85567434ec667f7874e113124c8ea7cb101c03`)
**Dossier:** `extractables/conditional/EX-100-payy-zk-verifier-burn-proof.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **The verifier soundness bug is real and still deployed**: proxy `0x367C1eAF14AA06b78ce76bd0243297de79d85270` maps key `0x0701c58c...` to verifier `0x14DACD534ddc676601B27f41Eb541a7951524a2F` (23,661 B, codehash `0xda23a6ab...`, messages_length 1000) with impl `0x7d8837b547F4FEa0053571CB149e845FC58e9B2D` (`RollupV1`, codehash `0x4d0ae128...`), both unchanged from the Sep-24-2026 exploit that paid attacker `0xAa4985...` **1,918,792.198148 USDC direct** (1,918,793.198148 gross).
- **But there is no unprivileged execution path now.** `verifyRollup` has `onlyProver` (`require(provers[msg.sender] == 1, "You are not a prover")`) and a validator signature gate (`validatorSets[0]=[0x41582701CB3117680687Df80bD5a2ca971bDA964]`, quorum 1). Live `eth_call` from `0x...bEEF` reverts **"You are not a prover"**. Only prover `0x5343B904Bf837Befb2f5A256B0CD5fbF30503D38` (EOA, no code) is authorized; no `RollupVerified`, `VerifierAdded/Removed`, `ProverAdded/Removed`, or `Upgraded` log exists after block 26,046,439; last proxy log is block 26,058,633 (2 MintAdded).
- **Live value at pin:** bridge USDC balance **710.762302 USDC** (raw 710,762,302) is frozen to unprivileged callers. **Realizable value now = $0; expected net now = $0; max extractable now = $0.**
- **Decisive blocker:** privileged `onlyProver` role + validator signature; off-chain prover/validator service is offline/paused since the exploit. The historical exploit was submitted by the authorized prover EOA (not a key compromise) accepting a forged burn proof; resuming the prover service or a prover accepting an attacker proof is an operational, non-permissionless precondition we cannot force.
- **Verdict:** NO-GO (`no_go`). What would flip it: Payy resumes batch settlement / prover accepts an attacker-supplied forged proof while the old verifier remains enabled (conditional 710.762302 USDC), or a permissionless path appears via upgrade/new deployment. Escalating this with Payy's team as a live verifier soundness bug is the right action, not execution.

## 1. Dossier re-derivation against live state

- **Chain:** Ethereum mainnet (chain id 1), fresh pin block **26702791** (ts **1798146215** = 2026-12-24T21:03:35Z). Dossier pin 26,693,702 (2026-12-23).
- **Addresses & live code hashes at fresh pin** (`evidence/raw_state_calls_pin_26702791.json`):
  - Proxy `0x367C1eAF14AA06b78ce76bd0243297de79d85270`: 806 B, keccak `0x8568655fd9a85715edcfd5cc750e5c80aab3c5e1215677003f56f2d85cc4b8da`; EIP-1967 impl slot `0x360894...bbc` = `0x7d8837b547F4FEa0053571CB149e845FC58e9B2D`; admin slot `0xb53127...103` = `0xfe455bacaf1968f1ae6a322b8ffbe56840e2f590`; admin `owner()` = Safe `0x230Dfb03F078B0d5E705F4624fCC915f3126B40f`.
  - Impl `0x7d8837b547F4FEa0053571CB149e845FC58e9B2D`: 12,734 B, keccak `0x4d0ae128df2dcaae123f8802479fc3c4fcd4563b4caedb1ac14759f165323b73` (verified Etherscan V2 `contracts/rollup3/RollupV1.sol`, solc 0.8.20, optimizer 200; source saved `evidence/RollupV1_source.sol`).
  - Verifier `0x14DACD534ddc676601B27f41Eb541a7951524a2F`: 23,661 B, keccak `0xda23a6ab8bd6575b7f8f06a10e7da972890b2bc19b833044fdfbef1bcc2ca6fb`; deployed block 25,101,626 (before exploit).
  - Safe `0x230Dfb03F078B0d5E705F4624fCC915f3126B40f`: `getThreshold()=2`, 4 owners (no timelock).
  - USDC `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48`, 6 decimals.
- **Live state reads:**
  - `version()` = **2**; `blockHeight()` = **33,216,759**; `currentRootHash()` = `0x0a02e932ec73cc74a38dc6437e1bc19c81cf7e88906f6553e0a8f4a500797a02`; `owner()` = Safe; `zkVerifierKeys(0)` = `0x0701c58c...`; `getZkVerifier(key)` = (`0x14DACD...`, **1000**); `getZkVerifier(old key 0x122d2ac7...)` reverts "ZK verifier does not exist".
  - `USDC.balanceOf(proxy)` = **710,762,302** raw = **710.762302 USDC**.
  - `getValidatorSets(0)` decodes to 1 validator set with validFrom 0 and validator array `[0x41582701CB3117680687Df80bD5a2ca971bDA964]` (quorum `1*2/3+1 = 1`).
  - `provers` is a private mapping (no getter); gate proven by direct `verifyRollup` eth_call from unprivileged `0x...bEEF` returning revert **"You are not a prover"** (`evidence/gate_revert_proof.json`, `gate_cast_revert.log`).
- **Bug path in deployed source:** `verifyRollup` -> `verifyRootHash(oldRoot)`; empty `verifyCommitHash(commitHash)`; `verifyValidatorSignatures`; `verifyAllMessages` -> `verifyBurn`: `burn_addr = bytes32ToAddress(publicInputs[i+4])`, `executeBurn(tokens[note_kind], burn_addr, hash, value, false)` -> raw USDC transfer from bridge balance; then `zkVerifiers[key].verifier.verify(aggrProof, publicInputs)` must return true. The deployed pre-fix verifier accepted invalid burn proofs in the Sep-24-2026 exploit; `verifyCommitHash` is a placeholder and adds no check. Access: `verifyRollup` is `onlyProver`; owner-only `addProver`/`addZkVerifier`/`setRoot`/`setValidators`; `substituteBurn` is `onlyBurnSubstitutor` (reverted from attacker); `mint` pulls caller USDC; `mintWithAuthorization` requires victim EIP-712 authorization. No other function moves bridge USDC to an arbitrary caller.
- **Historical exploit verified live:** two txs from prover EOA `0x5343...` to proxy: block 26,044,909 `0xf43abdac...` paid **1,828,589.378132 USDC** to attacker; block 26,046,439 `0xda88fb92...` paid **90,202.820016 USDC** to attacker; direct total **1,918,792.198148 USDC** (`evidence/exploit_tx_summary.json`, receipts saved). 12 and 22 Burned events respectively in proxy logs.
- **No activity since:** Etherscan `getLogs` on proxy from block 26,030,000 to latest returned 636 logs: 435 `Burned`, 90 `MintAdded`, 14 `RollupVerified`, 97 unknown topic `0x948ecd82...`; **last `RollupVerified` block is 26,046,439**; after it only 16 `Burned` + 2 `MintAdded` (max Burned block 26,047,221; MintAdded blocks 26,058,629/33); **last proxy log block 26,058,633**; zero `VerifierAdded/Removed`, `ProverAdded/Removed`, `Upgraded`, `AdminChanged`, `OwnershipTransferred` after exploit (`evidence/logs_summary.json`).

| Dossier claim | Live observation at 26702791 | Difference |
|---|---|---|
| USDC 710.762302 at 26,693,702 | 710,762,302 raw at 26,702,791 | unchanged |
| blockHeight 33,216,759; root 0x0a02...; version 2 | same | none |
| impl hash 0x4d0ae128...; verifier hash 0xda23a6ab...; length 1000 | same | none |
| owner Safe 2/4; admin 0xfe455... | threshold 2, 4 owners; admin owner Safe | none |
| last RollupVerified 26,046,439; zero proxy logs 26.5M..26,693,702 | max RollupVerified 26,046,439; last proxy log 26,058,633 (before 26.5M) | consistent; dossier slightly understated last log range |
| 16 Burned + 2 MintAdded after exploit | 16 Burned + 2 MintAdded after 26,046,439 | exact |
| old ETH test bridge 1.083428 USDC; Polygon 14 rollups 608.299222 USDC | 1,083,428 raw; 14/35 nonzero total 608.299222 USDC at Polygon block 99,627,451 | exact |
| historical exploit 1,918,792.198148 direct / 1,918,793.198148 gross | same from receipts, 12+22 Burned events | exact |
| dossier said prover service offline conditional on resumption | no new logs; unprivileged eth_call reverts "You are not a prover"; prover EOA no code/no recent txs | confirmed offline gate; resumption unobservable |
| dossier "fresh forged-proof PoC would rebuild Barretenberg/Noir prover" | not rebuilt; historical accepted proof is known-positive; bytecode unchanged at pin | UNVERIFIED fresh proof construction |

- **Still reachable?** The verifier bug is still deployed, but the **path from an unprivileged attacker is NOT reachable**: `verifyRollup` cannot be called by any address other than `provers[msg.sender]==1`; adding a prover requires Safe 2/4 (no timelock) and we lack keys; validator signature required. The bridge is dormant (no settlement since Sep-24-2026).

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Ethereum mainnet is the treasury chain**: no bridge is required to fund or repatriate gas/profit. Gas is native ETH; optional ETH funding from treasury is already on-chain. Profit (if any) is Ethereum USDC `0xA0b86991...` directly paid from the bridge contract within `verifyRollup`.
- **Hypothetical profit exit on Ethereum:** keep USDC (canonical) or swap USDC→WETH/ETH via Uniswap V3 USDC/WETH 0.05% pool `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` (~0.05% + ~$0.03 gas at 0.1045 gwei); no bridge, no wrapped-asset risk. **Realizable now = $0 because no unprivileged call path exists.**
- **Gas-token acquisition:** native ETH already on Ethereum; no AVAX/gas-token purchase or bridge. Attempting a reverted `verifyRollup` costs ~30k gas ≈ **$0.0048** at current 0.1045 gwei, ETH/USD $1536.88 (`0x5f4eC3...` Chainlink ETH/USD = 153,688,422,286 / 1e8 at block 26,702,756); no value can be extracted.
- **Legacy chains (not usable):** old Ethereum test bridge `0x883ff65e...` holds 1.083428 USDC; 35 Polygon legacy rollup proxies, 14 hold total 608.299222 USDC (fresh Polygon block 99,627,451); their owners are deployer EOA `0x6B96...` / 1-of-1 Safes and same onlyProver/owner trust boundary; no economic unprivileged repatriation path.

## 3. Private mempool / front-running

- **Ethereum mainnet private route:** Flashbots Protect `REDACTED` (fast mode optional) or MEV Blocker `https://rpc.mevblocker.io`; submit with `eth_sendRawTransaction` via `forge script ... --rpc-url "$PRIVATE_RPC_URL" --broadcast` (or `eth_sendPrivateTransaction` to `https://relay.flashbots.net`). Never public mempool.
- **However:** only the authorized prover EOA `0x5343...` can submit `verifyRollup`; an attacker tx from any other address reverts in `onlyProver` before any proof logic. The actual Sep-24 exploit used the normal off-chain Payy prover/withdrawal service to relay a forged proof, not a mempool tx from the attacker. That service is offline; submitting a forged proof to it would be an off-chain operational action, out of scope for unprivileged execution and unverified.
- **Copycat/front-run:** while paused, no attacker transaction can land value; if the prover service resumes, any competing valid/invalid proof could be relayed by the single prover EOA, so attacker cannot secure ordering. Worst-case loss is attempt gas only.

## 4. Flashloan feasibility

Every hypothesis tested (`evidence/flashloan_analysis.json`):
1. **Atomic flashloan of required asset:** zero principal needed (gas only; bridge pays USDC from its own balance inside `verifyRootHash`/`verifyBurn`). No flashloan can change `provers[msg.sender]` or forge the validator signature; **impossible to bypass onlyProver**. A loan of ETH/USDC adds fee and reverts at `onlyProver`.
2. **Acquisition-only flashloan:** not applicable — no token/position to acquire (USDC is already in bridge; payout is raw transfer).
3. **LP/receipt/PT token flashloan:** not applicable — no LP/receipt/PT token; bridge holds raw USDC.
4. **Flashloan + collateralized loop:** not applicable — no collateral/loop; privileged gate independent of capital.
5. **Cross-chain / non-atomic variant:** no permissionless variant; old Ethereum test bridge and Polygon legacy rollups are separate dormant deployments with owner/prover gates; no unprivileged cross-chain path.
6. **Final:** **impossible** (privileged `onlyProver` + validator gate); `flashloan_feasible=false`, provider "none (zero principal; gate not capital-related)", `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum to attempt:** no principal required. One unprivileged `verifyRollup` call reverts at `onlyProver` using ~30k gas ≈ **$0.0048** at Ethereum gas price 0.1045 gwei & ETH $1536.88. No capital fits/enables the path because the gate is authorization, not funding. `min_capital_usd = 0.0048` (attempt gas; realizable extraction $0).
- **Loopability:** **not loopable** (`loopable=false`, `loops=0`). Zero successful executions; while paused no profit per loop; if prover resumed, a single forged batch could pay up to 710.762302 USDC (one-shot until bridge drained), but that is conditional and not attacker-controlled.
- **Carry/opportunity:** none; no capital lock; no position. Worst-case loss = gas of attempted call (~$0.005) or zero if no attempt.

## 6. Maximum profit and siblings

- **Optimized size:** unconstrained by liquidity (bridge holds 710.762302 USDC), but **unreachable by unprivileged caller**; realizable maximum now **$0**. Conditional gross if prover/validator service resumed and accepted an attacker-forged burn proof: up to **710.762302 USDC** minus Ethereum gas (~$0.5–2 estimated for a 1,000-message proof tx) ≈ **$708–710**; conditional on an off-chain service we do not control.
- **Sibling table** (`evidence/sibling_checks.json`, `polygon_legacy_balances_pin_99627451.json`):

| Target | Chain | Address | Liquidity / USDC | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| Payy current rollup proxy | Ethereum | `0x367C1eAF14AA06b78ce76bd0243297de79d85270` | **710.762302 USDC** | $0 now (conditional 710.76 if prover resumes) | live; onlyProver gate reverts; verifier unchanged |
| Payy old Ethereum test rollup | Ethereum | `0x883ff65e5ac46fc2c25a4e4ea901bf7e7f6c1705` | 1.083428 USDC | $0 now | dormant; impl `0x89b1...` same code; owner EOA `0x6B96...`; verifier `0x69b820...` |
| Payy legacy Polygon rollups (35 proxies, 14 hold USDC) | Polygon | e.g. `0xa3ccbe...36d4` 248.435045; `0x094ff5...2650` 172.75; `0xc67bf8...d6b2` 81.5; others in evidence | **608.299222 USDC** total | $0 now | fresh Polygon block 99,627,451; older impl/verifier versions; deployer EOA/1-of-1 Safe owners; dormant |
| Other Payy chains | all | DefiLlama/repo | none | $0 | only Ethereum + Polygon claimed/found |
| Duplicate check | all 223 dossiers + EX-01..83 | — | only EX-100 mentions Payy | — | no duplicate/prior report |

- **Cap:** bridge USDC balance $710.762302 (current) and $608.299222 (legacy Polygon 14/35) + $1.083428 (old ETH); none reachable by unprivileged actor.

## 7. Timing, locks and maturity

- **Gate:** `verifyRollup` privileged call from `provers[msg.sender]==1` (prover EOA `0x5343...`) plus validator signature from `0x4158...`. There is **no permissionless trigger, no epoch/round schedule we can force, no maturity date**. Off-chain prover service has emitted no `RollupVerified` since block 26,046,439 (2026-09-24 exploit).
- **No on-chain lock/bypass:** no unlock timer, no pending governance proposal, no timelock on owner Safe (2/4 threshold; owner can call `removeZkVerifier`, `addProver`, or upgrade proxy at any time, but we lack Safe keys). Cannot force victim/prover/owner action.
- **Calendar:** none (no dated execution path). If Payy publicly resumes settlement/prover service while old verifier `0x14DACD...` remains enabled, re-check codehash/verifier mapping and monitor `RollupVerified`; only then would the conditional proof-submission path exist (still requires off-chain acceptance/prover cooperation).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: onlyProver gate blocks every unprivileged caller ("You are not a prover") | H | H | None permissionless; cannot spoof msg.sender; prover key not compromised/owned | Principal 710.762302 USDC frozen to us |
| Smart contract: verifier soundness bug may be patched/verifier removed/upgraded by Safe 2/4 (no timelock) | M | H | Monitor codehash/verifier mapping before any conditional action; do not rely on long-term exploit | Conditional path can close |
| Smart contract: validator signature gate (quorum 1) requires validator `0x4158...` | H | H | No access; cannot forge secp256k1 signature | Blocks even prover-level submissions if validator offline |
| Smart contract: proof construction failure / Barretenberg/Noir pre-fix prover unavailable | H | H | Historical exploit proof is known-positive only; fresh proof toolchain not rebuilt | Conditional feasibility unverified fresh |
| Market: USDC depeg or DEX exit cost on 710.76 USDC | L | M | USDC canonical on Ethereum; swap via deep Uni V3 0.05% if ever paid | None now ($0) |
| Execution: RPC/key handling/nonce; calling verifyRollup burns gas and reverts | H | L | Do not send; dry-run only; keys from env if ever testing | ~$0.005 small |
| MEV/front-running: prover service copies/prioritizes competing proof; attacker cannot order | M | H | Not executable; private mempool irrelevant because sender must be prover | Attacker cannot capture value |
| Bridge: Ethereum bridge USDC custody/relayer/proof service offline; legacy Polygon bridge counterparty | H | H | No bridge transfer needed on Ethereum; legacy Polygon has own trust boundary | Frozen funds |
| Regulatory/legal: OFAC/sanctions, theft/exploit liability, KYC/AML on Payy users, securities characterization | M | H | Do not execute; report vulnerability to Payy/security contact; legal review | Do not proceed |
| Counterparty: Safe 2/4 keys, prover EOA `0x5343...`, validator EOA `0x4158...`, Payy team operational decision | H | H | No control; monitor owner/prover/validator events | Unprivileged cannot act |
| Token/asset: USDC blacklist/freeze of attacker address or bridge | L | M | N/A now; canonical USDC on Ethereum retains blacklist risk | $0 now |

- **Worst-case loss:** **$0** if not attempted; ~$0.005 gas if an unprivileged `verifyRollup` call is attempted and reverts; **no principal at risk**. Conditional gross if prover resumes/accepts proof: up to $710.762302; conditional worst-case loss if proof accepted but transfer reverts (e.g., USDC blacklist) = gas only.
- **Risk-adjusted:** not executable; NO-GO is based on verified authorization blocker, not economics (economics of 710.76 USDC would otherwise be attractive; historical loss 1.919M proves value).

## 9. Execution package

- `broadcast/script/EX100Payy.s.sol` — `EX100Payy` script + `PayyProbeHarness`: no-dependency Foundry script; `DRY_RUN=1` reads live state, probes `verifyRollup` from a non-prover contract, asserts revert **"You are not a prover"**, emits `LiveState` and `ProbeResult`; broadcast mode intentionally **reverts NO-GO** before any key/broadcast (no executable transaction exists).
- `broadcast/run.sh` — preflight chain id 1, codehashes of proxy/impl/verifier/admin/Safe, EIP-1967 impl/admin slot checks, USDC balance 710,762,302, version=2, blockHeight=33,216,759, owner=Safe, Safe threshold=2, `getZkVerifier` = `0x14DACD...`, dry-run probe; `--broadcast` requires explicit env confirmation and **aborts without sending** (NO-GO blocker).
- `broadcast/submit.sh` — wrapper `run.sh --broadcast` (refuses; no broadcast).
- `broadcast/foundry.toml`, `broadcast/unsigned_txs.json` (unsigned reverting gate-probe example only), `broadcast/calldata.txt`, `broadcast/README.md`.

Exact commands (from `broadcast/`):
```bash
export RPC_URL="<Ethereum RPC>"; ./run.sh --dry-run
# expected: preflight passes; forge script emits LiveState(...) and ProbeResult(false,"You are not a prover") / reverts asserted;
# dry-run completes as NO-GO reproduction. Do NOT use --broadcast; it aborts with NO-GO even with confirmations.
```
- **Preflight/abort conditions:** chain id !=1; any codehash mismatch; EIP-1967 slot mismatch; balance !=710,762,302; version !=2; blockHeight !=33,216,759; root changed; owner !=Safe; threshold !=2; `getZkVerifier` !=(`0x14DACD...`,1000); gate probe not "You are not a prover"; PRIVATE_KEY set in dry-run (abort).
- **Expected output:** `LiveState(2, 33216759, 0x0a02..., 0x230Dfb..., 0x0701c5..., 0x14DACD..., 1000, 710762302)`; probe revert "You are not a prover"; exit status 0 only in dry-run.
- **Private mempool:** if ever a valid prover-side tx existed, submit via Flashbots Protect `REDACTED` / `eth_sendPrivateTransaction`; no mempool route exists for an unprivileged attacker.
- **Rollback/exit plan:** no transaction is sent; no funds moved. If funds were ever deposited into bridge via permissionless `mint`, they become bridge USDC (proof-only withdrawal) — do NOT mint; no exit available without prover. Monitor owner/verifier events and resumption; escalate vulnerability privately.

## 10. Verdict and reasoning

- **NO-GO / `no_go`**, confidence **HIGH**. Single decisive blocking fact: `RollupV1.verifyRollup` is **onlyProver** (`require(provers[msg.sender]==1, "You are not a prover")`) and requires validator signature; no permissionless path exists to trigger the verifier bug. Live proof from unprivileged caller reverts "You are not a prover"; prover service offline/paused since block 26,046,439; bridge holds 710.762302 USDC frozen to us.
- **Not a false positive:** verifier soundness bug is real and confirmed by the Sep-24-2026 exploit (1,918,792.198148 USDC direct paid via same proxy/impl/verifier; code hashes unchanged at fresh pin) and dossier's root cause. Verdict is NO-GO **because the only on-chain entry is privileged/off-chain-prover gated**, which we cannot manufacture; requires victim/prover action.
- **What would change verdict:** Payy resumes batch settlement/prover service **and** accepts an attacker-supplied forged burn proof while verifier `0x14DACD...` remains enabled (then conditional category; 710.762302 USDC gross); or Safe upgrades/replaces code introducing a permissionless path (not observed; upgrade is owner-only). If prover resumes, first re-verify no `VerifierRemoved`/upgrade and the same verifier key mapping.
- **Residual caveats parent must know:** (1) realizable value now $0 despite 710.762302 USDC at risk; (2) historical exploit proof not rebuilt fresh; (3) legacy Polygon/old ETH bridge USDC (609.38265) also inaccessible; (4) report vulnerability to Payy responsibly; do not attempt on-chain calls beyond dry-run.

## 11. Evidence index

- `evidence/raw_state_calls_pin_26702791.json` — raw eth_call/code reads at fresh pin (proxy/impl/verifier/admin/Safe/USDC, EIP-1967 slots, state, revert probes).
- `evidence/gate_revert_proof.json` — exact verifyRollup calldata and raw revert response "You are not a prover"; `evidence/gate_cast_revert.log` cast output; `evidence/gate_probe_dryrun.log` forge dry-run result.
- `evidence/RollupV1_source.sol` — verified source (onlyProver, verifyBurn, verifyCommitHash placeholder, owner functions).
- `evidence/exploit_txs_pin_26702791.json` + `evidence/exploit_tx_summary.json` — historical exploit tx receipts and attacker USDC transfer sums (1,918,792.198148 direct).
- `evidence/logs_after_26030000.json` + `evidence/logs_summary.json` — 636 proxy logs, counts, last RollupVerified 26,046,439, last log 26,058,633, no admin/upgrade events after exploit.
- `evidence/polygon_legacy_balances_pin_99627451.json` — 35 Polygon legacy proxies, 14 nonzero, total 608.299222 USDC.
- `evidence/calculations.json`, `evidence/flashloan_analysis.json`, `evidence/sibling_checks.json`, `evidence/negative_controls.json` — exact numbers, flashloan hypotheses, siblings, negative controls.
- `evidence/source_notes.md`, `evidence/unverified.md` — source notes and UNVERIFIED blockers (prover resumption, fresh proof toolchain, historical bytecode re-read).
