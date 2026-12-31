# templ.fun — permissionless membership Sybil governance capture (Democracy Templ treasury drain)

- **Slug:** `templ.fun` (queue rank 1098, category SoFi, track `payments-fintech`)
- **Chain:** Base (8453)
- **Pinned block:** 74295000 (Base); latest verification also checked around 74307447
- **Confidence:** HIGH — live Succeeded proposal + deterministic fork PoC; economics positive before gas
- **Status:** EXTRACTABLE (no EX number assigned here; parent assigns from EX-01)

## Protocol / affected contracts

Templs created by `Factory` `0x2CD526D05a7192D4BE246A9493cB1111807D58Bb` (current Factory, 19 templs, same verified source as `github.com/templ-fun/protocol` HEAD).

The affected templ is **Sproto Studio** (`sproto-studio`), a **Democracy** templ with on-chain treasury value:

| Role | Address |
|---|---|
| Templ | `0xFF031AbA4aCEa7ad14cF963194AaB3E9b77415F5` |
| Treasury | `0x43b39Ab02AB44ff48Fcd5946aD564c1f469089Bd` |
| MemberPool | `0x98A1F6eB5AE951bc2DC62e127157e109A59267c7` |
| Governance (Democracy) | `0xFc2D3D067196E9D743cF06AA8898fa7d66CfF3d8` |
| Access token | BITCOIN `0x2a06A17CBC6d0032Cac2c6696DA90f29D39a1a29` (8 decimals) |
| Existing attacker (proposer/member #2/#3 payer) | `0xCe700A0D5D4D423fcC1e7BE8faDd9025edFE45e3` |
| Attacker's second member (payer = first address) | `0xF244a60dA95aEff9CDe3CB2dAD77875fD2Cccb52` |
| Priest (member #1) | `0x468324beEfD8e7dF44EFfe17F29cb28Bb4caf56E` |

At block 74295000: `memberCount = 3`, `entryFee = 101 BITCOIN` (base 100 BITCOIN, exponential ~0.5%/join), `proposalFeeBps = 2500` (25% of entryFee), `approvalThresholdBps = 5100` (51% of FOR/(FOR+AGAINST)), `quorumBps = 1000` (10% of all members), `votingPeriod = 259200` (3 days), `executionDelay = 86400` (1 day), `immediateExecutionBps = 10000` (100% immediate). Treasury holds **402.6 BITCOIN** (`40,260,000,000` units, ~$3.13 at DexScreener/DefiLlama price $0.00777053), MemberPool holds **20.05 BITCOIN** (`2,005,000,000` units).

## Bug

`Templ.join(recipient, referral)` is permissionless: anyone can buy membership for any address by paying `entryFee`; `Democracy` grants every member exactly one vote (`Governance._canVote` = `TEMPL.isMember(account)`), and `Governance._propose` auto-votes the proposer FOR. Governance thresholds are percentages of votes cast/eligible members, not of independent humans or stake, so an attacker can acquire a voting majority by buying several memberships with fresh addresses. Governance proposals can call arbitrary targets, including `Treasury.execute(token,0,transfer(attacker,amount))`, and anyone can execute a Succeeded proposal after the voting period/delay.

The missing restriction is Sybil resistance: `join` has no identity/allowlist/cap, and membership is cheap relative to the Treasury because the treasury slice (70% in Sproto Studio) of each purchased membership returns to the same Treasury the attacker then drains. Existing members must out-vote the attacker during the 3-day window; once the attacker owns more than half the snapshotted members, their FOR votes pass regardless of all existing members voting AGAINST.

## Path (two proofs)

### A. Live in-the-wild exploit already Succeeded (no private key needed to verify)

At block 74295000, `Governance.getProposal(2)` / `state(2)` on `0xFc2D...`:

- proposal 2 Succeeded (state enum 2), proposer `0xCe700A0D...`, `forVotes=2`, `againstVotes=0`, snapshotMemberCount=3, createdAt 1797565786.
- The attacker paid for two memberships: block 71877045 `MemberJoined(member=0xCe700..., payer=0xCe700..., fee=100 BITCOIN)` and block 71877049 `MemberJoined(member=0xF244..., payer=0xCe700..., fee=100.5 BITCOIN)`. Both addresses voted FOR proposal 2 at blocks 71877054 and 71877062. The priest 0x4683 did not vote.
- Proposal 2 targets `Treasury.execute(BITCOIN,0,BITCOIN.transfer(0xCe700..., 37,735,000,000))` — **377.35 BITCOIN** to the attacker. At latest pin block (74295000) `state(2)==2`; fork simulation of `execute(2)` from an arbitrary address succeeds and moves 377.35 BITCOIN from `0x43b39...` to `0xCe700...`, leaving 25.25 BITCOIN. The proposal has been executable for ~1.6 days at the latest block timestamp 1798051865 (createdAt 1797565786 + 3d voting + 1d delay).
- Cost/profit of this live attacker: 200.5 BITCOIN entry fees (100 + 100.5), plus gas; receives 377.35 BITCOIN and any claimable MemberPool share (attacker addresses are members); net **+176.85 BITCOIN (~$1.37)** before gas, and it also holds the remaining 25.25 BITCOIN treasury only if another proposal passes.

### B. Fresh attacker can deterministically buy majority and drain current Treasury

With three existing members, a fresh attacker funds/acquires four memberships from the market (DEX pair has 1,008,622 BITCOIN at pin). Four joins cost `101.0 + 101.5 + 102.01 + 102.52 = 407.03 BITCOIN`; the same transactions add 70% (`284.921 BITCOIN`) to the Treasury. Treasury becomes `402.6 + 284.921 = 687.521 BITCOIN`. The attacker proposes `Treasury.execute(BITCOIN,0,transfer(a1, 713.2785 BITCOIN))`; the 25.7575 BITCOIN proposal fee (`103.03 * 25%`) is transferred into Treasury at proposal creation, making Treasury exactly 713.2785 BITCOIN. Four attacker addresses vote FOR (proposer auto-vote + 3 votes); existing 3 vote AGAINST — 4 FOR > 3 AGAINST; quorum = 7/7 = 100% >= 10%; approval = FOR/(FOR+AGAINST) = 4/7 = 57.1% >= 51%. After 3 days voting + 1 day delay, `execute(pid)` succeeds and transfers all 713.2785 BITCOIN to `a1`.

Measured in fork test `test_fresh_attacker_sybil_majority_drains_treasury()` (before/after balances in BITCOIN base units):
- attacker starting BITCOIN (4 addresses): `200,000,000,000` units (2,000 BITCOIN)
- attacker ending BITCOIN: `228,049,100,000` units (2,280.491 BITCOIN)
- **net profit: +28,049,100,000 units = +280.491 BITCOIN ≈ +$2.18** (at $0.00777053/BITCOIN); gas on Base is negligible (~$0.01), and attacker additionally accrues MemberPool rewards from joins 5–7.
- Treasury final: 0 (drainable 71,327,850,000 units = 713.2785 BITCOIN; proposal fee 2,575,750,000 units = 25.7575 BITCOIN).

Note: the public live proposal 2 creates a timing race — `0xCe700` (or anyone) can execute it first and send 377.35 BITCOIN to `0xCe700`, after which fresh attack economics worsen. Trigger for path B: no execution of proposal 2 before the attacker's proposal executes (in a fork at pin, ignoring proposal 2, path B succeeds deterministically; in real time, proposal 2 has already passed and is executable).

## Before / after state

| Field | Before exploit (pin 74295000) | After fresh exploit (fork proof) |
|---|---:|---:|
| `Templ.memberCount()` | 3 | 7 |
| `Templ.entryFee()` | 101.00000000 BITCOIN | 103.03000000 BITCOIN |
| `Treasury BITCOIN balance` | 402.60000000 BITCOIN | 0 |
| attacker 4-address BITCOIN total | 2,000.00000000 (funded) | 2,280.49100000 |
| attacker net | 0 | **+280.49100000 BITCOIN (+$2.18)** |
| proposal id 2 (live) | Succeeded (state 2), 377.35 BITCOIN to `0xCe700` | executable by anyone; fork proof executes and attacker receives 377.35 BITCOIN |

## Economics

- Fresh Sybil on `sproto-studio`: gross fees paid 407.03 BITCOIN; recovered via Treasury 284.921 BITCOIN + proposal-fee 25.7575 BITCOIN; direct entry cost net of recoveries ≈ 122.109 BITCOIN; Treasury pre-existing 402.6 BITCOIN drained; net **~280.49 BITCOIN (~$2.18)**; attacker also gets MemberPool claim share (~6.29 BITCOIN) after token approvals/claims. Gas on Base minimal; before gas positive.
- Live attacker path: paid 200.5 BITCOIN, gets 377.35 BITCOIN -> **+176.85 BITCOIN (~$1.37)**.
- No flash loan necessary: attacker funds BITCOIN from the Uniswap pair / market; capital requirement ~$3.4 (432.8 BITCOIN), not a blocker. If existing 3 members vote AGAINST, 4 fresh memberships still win; if they buy extra memberships to defend, cost escalates but not attacker-controlled.

## PoC / reproduction

- Foundry project: `research/campaigns/remaining-defi-categories/waves/wave_22/work/templ.fun/fuzz/`
- Test file: `test/TemplGovernanceExploit.t.sol`
- Command: `forge test --fork-url https://mainnet.base.org --fork-block-number 74295000 -vv --match-path test/TemplGovernanceExploit.t.sol`
- Result: **2 passed**:
  - `test_live_succeeded_proposal_2_transfers_377_35_BITCOIN()`: calls `IGovernance(GOV).execute(2)` from `0xBEEF`; asserts Treasury -37,735,000,000, `0xCe700...` +37,735,000,000, state -> Executed (3).
  - `test_fresh_attacker_sybil_majority_drains_treasury()`: funds 4 fresh addresses with BITCOIN (model: transfer from Uniswap V3 BITCOIN/USDC pair `0xE966fBC4694f91D7798139775E319C0592169466` at pin; pair holds 1,008,622 BITCOIN), 4 joins, propose Treasury transfer, 4 FOR votes, 3 existing members AGAINST, warp 4 days +1s, execute; asserts Treasury 0 and attacker total balance > initial; emitted `Numbers(start=200000000000, end=228049100000, net=28049100000, treasuryStart=40260000000, drainable=71327850000, fee=2575750000)`.

## Risks / caveats

- This is a governance/economic flaw rather than a memory/arithmetic bug; the protocol explicitly gives governance arbitrary call power and auto-votes the proposer. The missing defense is Sybil-proof one-person-one-vote (membership is open and multiple addresses are purchaseable) combined with weak quorum/approval thresholds chosen for `sproto-studio` (10% quorum, 51% approval of votes cast). The live `sproto-studio` proposal 2 confirms the path is already in use by an unprivileged actor.
- `Templ`/`MemberPool`/`Treasury` source matches deployed bytecode (Etherscan-verified; same as public repo HEAD); no proxy or upgrade. Other current templs: `ctf` and `genesis` use Council (only council votes; `genesis` joins paused); `the-dollar-democracy` is Democracy but Treasury 0.00085275 WETH < cost of 4 memberships, so only conditional 1-member apathy attack (~+$0.22 if no existing member votes); `templ-of-sandwich` and `bone-marrow` are Council. `FactoryHolders` templ join is paused.
- Actual execution of proposal 2 is outside our read-only scope; we only simulated it on a local fork.
