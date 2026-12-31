# Megamine — block-field RNG in `GridMining.reset()` allows permissionless settlement grinding (`megamine-rng-grind`)

- **Protocol:** Megamine (MegaETH mainnet, chain id 4326; DefiLlama category `Gamified Mining`, track `nft-gaming`)
- **Target:** `megamine` (queue rank 2069, wave 42 agent 11)
- **Verdict / confidence:** `EXTRACTABLE` / `HIGH`
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01)
- **Chain:** MegaETH mainnet (chain id 4326) only
- **Core addresses (full lineage in `addresses/megamine.json`):**
  - MINE token: `0x16513005E80A20683b3527f977Ff74166F6Bcf73`
  - Treasury: `0x34cDb86Ab4BE37E5C5ED74bBa2c0cAF581c4e872`
  - Staking: `0x572eDDC077b122CBa0D6E314b25153FC988b975F`
  - GridMining (vulnerable): `0x04aa48b2a431a8BB163A00003A37DB7f41209c5d`
  - AutoMiner: `0x00EA3dD7c83cAf3052826e1c8F2b3366a3d86913`
  - Later lineage-sweep contracts (not in frontend bundle): `0x20f7f8B322D0920caAd6DA2EAea715AA5E995289` (operator/owner-only reward vault, 1 wei MINE) and `0x5b17a20e55159eaF32cB067F05196eC20C1A66AD` (operator/owner-only escrow vault, 1,296.4 MINE; 117 direct deposits, 0 outflows; no unprivileged withdrawal path).
  - Deployer/owner/Grid executor: EOA `0xFB54803ECc8Edc4EA9FFe5A788769230b154E716` (owner of Grid/Token/Staking/Treasury/Auto and both vaults). FeeCollector EOA: `0x01ed2e5939bD5Af2567b23151E8354af8716298`.
- **Pinned block:** MegaETH block `35651574` (timestamp `1798448585` = 2026-12-28 09:03:05 UTC)
- **Deployed-code PoC:** `research/campaigns/remaining-defi-categories/waves/wave_42/work/megamine/fuzz/test/Exploit.t.sol` (`test_extract_grindWinningBlock` returns `payout wei: 43652424999999994`)

## Root cause

1. **`GridMining.reset()` settles a finished round synchronously with no external randomness.** The deployed internal logic builds a hash from current block fields and stored round fields:
   - `block.prevrandao` (EVM opcode `DIFFICULTY` at runtime offset `0x2930`),
   - `blockhash(block.number - 1)`,
   - round accounting fields (`totalDeployed`, `winnerBlockTotal`, `minerCount`, etc.), and
   - derives `winningBlock = uint8(keccak256(...) % 25)` (0-based block id, runtime offsets `0x292e`-`0x2a57`).

   There is no VRF request/fulfillment on this path, no commit-reveal, and no external oracle call for the winning block. `setVRFConfig` exists only as a dead view selector in the bytecode; no Chainlink VRF selectors are present in the Grid runtime.

2. **`reset()` is permissionless and has no settlement deadline.** Any address may call it after the round's `endTime`; the round remains unsettled indefinitely, and the contract has no upper bound on when settlement may occur. At the pinned block, round `19346` has been ended since 2026-12-19 11:00:13 UTC (9 days) and is still unresolved; any caller can call `reset()` to roll it and start round `19347`.

3. **The outcome depends on the block in which `reset()` executes, so a caller can conditionally revert unfavorable attempts and settle only a favorable block.** `SettleAttacker.settleIf(roundId, wanted)` calls `grid.reset()`, reads `getRound(roundId).winningBlock`, and reverts unless it equals `wanted`. A reverted attempt atomically restores all Grid state (guard, round resolution, current round id) and leaves the round open for another attempt in a later block. The same round `19345` produces `winningBlock = 23` at block `34880941` and `winningBlock = 10` at block `34880942` (both real MegaETH block fields replayed in `Rng.t.sol`), proving the outcome changes with block fields. On MegaETH the `mixHash`/prevrandao field was identical (`0xfd58...`) across blocks `34880939`-`34880944` (`0x905c...` across `35651570`-`35651574`) while the parent hash changed every block; because parent hash for block N is known after block N-1, the next-block outcome is computable off-chain and favorable blocks can be selected with minimal/zero failed attempts.

4. **Winner-take-all payout makes grinding profitable.** In the PoC the attacker owns one previously empty block (`block 0`) with the minimum deploy and another participant deposits on the other 24 blocks. When `winningBlock == attackerBlock`, the attacker is the sole miner on the winning block and receives the round pool minus protocol fees, not merely a pro-rata share of their own stake. With a 0.05 ETH counterparty deposit, the attacker receives `0.043652425 ETH` for a `0.0000025 ETH` stake.

## Live state at pinned block 35651574

| Quantity | Value at pinned block |
|---|---:|
| `GridMining.currentRoundId()` | `19346` |
| Round `19346` start / end | `1797677953` / `1797678013` (2026-12-19 10:59:13 / 11:00:13 UTC) |
| Round `19346` totalDeployed / resolved | `0` / `false` |
| `gameStarted()` | `true` |
| GridMining ETH balance (`balance`) | `16,984,821,130,505,064` wei = `0.016984821130505064` ETH |
| GridMining MINE balance | `2,165.862610210107960788` MINE |
| `totalUnclaimed()` (MINE reward ledger) | `1,796.729984919317102365` |
| `beanpotPool()` | `0.3` MINE (`300,000,000,000,000,000` wei) |
| `accRoastingPerUnclaimed()` | `305,991,174,527,426,984` |
| MINE `totalSupply` / `totalMinted` / `MAX_SUPPLY` | `55,802.579900431621316164` / `55,967` / `3,000,000` MINE |
| Staking `totalStaked` / MINE balance | `1,545.032861201748667047` / `1,661.609092126847437912` MINE |
| Treasury `vaultedETH` / `buybackThreshold` | `0.004` ETH / `0.05` ETH |
| AutoMiner ETH balance / `accumulatedFees()` | `1.10170000000000075` ETH / `1.1017` ETH (executor owed; 0 active users) |
| RewardVault `0x20f7` / EscrowVault `0x5b17` | `1` wei MINE / `1,296.4` MINE; both owner/operator `0xFB54` only |

- Round `19346` is empty and ended; calling `reset()` at this state rolls it and starts round `19347` (PoC lines 63-67).
- GridMining's last observed activity is 2026-12-19 (Blockscout transaction page; player `0x2490...`); the game has been idle for 9 days at the pinned block. The contract is live and can be restarted by anyone; the exploit is available for any future round that receives counterparty deposits.

## Bug path in the deployed code (PoC)

`ExploitTest.test_extract_grindWinningBlock` at MegaETH block `35651574`:

1. `GRID.reset()` on ended empty round `19346` starts round `19347`; `currentRoundId = 19346 + 1`.
2. Attacker contract `SettleAttacker` is funded with `MIN_DEPLOY() = 2,500,000,000,000` wei and calls `GRID.deploy([0])` on empty block 0.
3. Victim (`0xBEEF`) deploys `0.05 ETH` across the remaining 24 blocks (`[1..24]`).
4. Warp past `endTime`; attacker calls `SettleAttacker.settleIf(19347, 0)`.
5. `settleIf` calls `GRID.reset()`, reads round `19347`'s resulting `winningBlock`, and reverts unless it is `0`. The test loops candidate block entropy values (`vm.prevrandao(salt)` for `salt = 1..200`) exactly as would occur across successive blocks; each unfavorable call rolls back atomically, leaving round `19347` unresolved and `currentRoundId` unchanged.
6. On the favorable entropy value, `reset()` completes, sets `winningBlock = 0`, marks round settled, and advances `currentRoundId` to `19348`.
7. `SettleAttacker.claimETH()` calls `GRID.claimETH()`, which checkpoints the attacker's settled round and transfers the ETH reward.

Observed PoC output (`CI run 52280722024`, job `poc2`):

```
attacker stake wei: 2500000000000
payout wei: 43652424999999994
```

Supporting tests in `Rng.t.sol` (fork at block 34880941):
- `test_block41_outcome23`: `reset()` settles real round `19345` with `winningBlock = 23`, seed `36339542601900636211215813930791964099434307273899126073467938541736155890047`, `miners > 0`, and advances to round `19346`.
- `test_block42_replayOutcome10`: at real block `34880942` (parent hash `0x2d22...`, prevrandao `0xfd58...`), the same round settles with `winningBlock = 10`, seed `40079641130380597235861915286234462429411310348061608241433828409153026337488`.
- `test_conditionalRevertGrind`: asking for `10` at block `34880941` reverts atomically with round `19345` still unsettled; the same call at block `34880942` succeeds and advances the round. This is the exact conditional-revert primitive used by the extractor.

## Before / after state (PoC round 19347)

| Field | Before settlement attempt (after deposits) | After favorable `settleIf` + `claimETH` |
|---|---:|---:|
| `currentRoundId` | `19347` | `19348` |
| Round 19347 settled | `false` | `true` |
| Round 19347 `winningBlock` | `0` (unset until settled) | `0` (attacker's block) |
| Attacker ETH balance | `0` (contract spent its `2.5e12` wei stake) | `43,652,424,999,999,994` wei (after claim) |
| Victim ETH balance | `0` (deployed `0.05 ETH`) | `0` |
| GridMining balance | includes victim `0.05 ETH` deposit | reduced by attacker payout; protocol/beanpot retained `6,347,575,000,000,006` wei of the pool |
| Attacker net | — | **`+43,649,924,999,999,994` wei** (`payout - 2.5e12` stake) |

## Economics

- Attacker principal at risk: `2,500,000,000,000` wei = `0.0000025` ETH (the minimum per-block deploy).
- Attacker payout for a `0.05 ETH` opponent round: `43,652,424,999,999,994` wei = `0.043652425` ETH.
- Net attacker gain: `0.043652425 - 0.0000025 = 0.043649925` ETH. At the pinned-day DefiLlama ETH reference price `$1,532.40`, that is **≈ $66.89 per 0.05 ETH victim pool**.
- Victim loss: `0.05 ETH`; `0.006347575 ETH` of the victim deposit remains as protocol fees/beanpot/residual in Grid (not paid to attacker).
- Gas on MegaETH is negligible at observed gas prices (~`1e6` wei/gas; even 1,000,000 gas is ~`1e12` wei = `0.000001` ETH), so expected failed conditional-revert attempts (~25 blocks for a 1-in-25 block hit; fewer if attacker stakes on several empty blocks) do not erase the profit.
- With victim deposits spread over all 25 blocks (e.g. `0.002 ETH` per block), the attacker still receives a positive share of the winning pool for a `0.0000025 ETH` stake; if the attacker finds an empty or low-weight block before the round ends, the share approaches the full pool. The attack is positive-EV whenever any non-trivial opponent deposit exists on blocks where the attacker is the only/lowest other miner.

**Gate:** The attacker needs a live/restarted round and counterparty deposits, and must settle before a competing caller settles unfavorably. At the pinned block round `19346` is empty and the game has been idle since 2026-12-19; `reset()` is permissionless so the attacker can create round `19347` immediately, then wait for/induce a victim deposit (or deploy near the end of a round whose deposits are already visible). If no other participant ever deposits, there is no value to extract — the exploit's trigger is the first counterparty deposit into a restarted round.

## Risks / limitations

- **Settlement race / timing:** `reset()` is public; a competing settler could resolve the round with an unfavorable `winningBlock` before the attacker's favorable attempt lands. The attacker can mitigate by calling immediately after `endTime`, submitting conditional-revert transactions every block, or using private ordering on MegaETH. The bug does not require admin/sequencer privileges; failed attempts are simply gas costs.
- **Visible block inputs / private ordering:** An ordinary caller cannot choose `block.prevrandao` within a block, but can submit the conditional call for successive blocks (achieves the same selective settlement; the PoC's salt loop models candidate blocks). On MegaETH the `mixHash` field was constant over observed block ranges (`0xfd58...` at 34880939-34880944 and `0x905c...` at 35651570-35651574), and only the parent hash changes each block, so the next-block outcome is computable as soon as the parent is known. If the attacker is a block producer/sequencer or can use private bundles, selection is exact; even without that, repeated public attempts have positive expected value at MegaETH gas costs.
- **Current liveness:** The game has no active deposits at the pinned block (round `19346` is empty/ended). This is an economic-liveness gate, not a missing exploit step: the deployed bytecode has the flaw and the PoC executes against the pinned state once a round with opponent deposits is started.
- **Admin controls:** Owner EOA `0xFB54` controls admin setters (`setTreasury`, `setBeanpotAccumulation`, `setFeeCollector`, `setMaxMinersForSingleWinner`, `setAutoMiner`, `setVRFConfig`, `startFirstRound`), `emergencyResetVRF`, and ownership; those are admin-only and not part of this finding. Grid has no pause function in its ABI. The fix must change the RNG/settlement mechanism.

## Suggested fixes

1. Replace block-field-derived `winningBlock` with a verifiable randomness source (Chainlink VRF or a commit-reveal beacon) whose request is made for the round and whose fulfillment cannot be predicted or selectively reverted by the caller.
2. Add a bounded settlement window and/or commit to the winning block using a value that is fixed before the round opens; never derive the outcome from fields available only at the settlement transaction's block.
3. Bind each round to a single random request/fulfillment with a non-replayable request id, and require `fulfillRandomness` to come only from the configured VRF/source (not a synchronous `reset()` path).
4. Optionally force settlement earlier via a permissionless timeout with a trusted keeper or two-step random request where the settlement call is not conditional on outcome.

## PoC / CI evidence

- Deterministic+support tests: `research/campaigns/remaining-defi-categories/waves/wave_42/work/megamine/fuzz/test/Exploit.t.sol`, `Rng.t.sol`.
- Pinned state / fuzz / authority tests: `.../fuzz/test/MegamineAudit.t.sol`.
- CI run: **52280722024** (`ci/ci_heavy.sh --wave 42 --slug megamine --job poc2 --timeout 30`), conclusion **success**; log:
  `research/campaigns/remaining-defi-categories/waves/wave_42/work/megamine/ci-artifacts/run-52280722024/audit-ci-w42-megamine-poc2/ci-output/megamine-poc-fuzz.log`.
- 6/6 tests passed: 1 deterministic extraction, 3 real-block RNG tests, 1 pinned state check, 1 `testFuzz_*` with **1,000 runs** (no attacker gain in random low-level calls). The tests fork MegaETH at block `35651574` and call the deployed contract addresses directly (no model substitution).

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_42/work/megamine/fuzz
MEGAETH_RPC=https://mainnet.megaeth.com/rpc forge test \
  --match-test "test_pinned_state_reconciliation|test_extract_grindWinningBlock|test_block41_outcome23|test_block42_replayOutcome10|test_conditionalRevertGrind|testFuzz_lowLevelCallsNoAttackerGain" \
  -vv
```

Expected: `payout wei: 43652424999999994`; `testFuzz_lowLevelCallsNoAttackerGain` runs 1,000 cases; 6 tests passed.

## Falsifier

A call to `GridMining.reset()` on the real MegaETH deployed contract at block `34880941` and block `34880942` that yields the same `winningBlock` for round `19345` (contradicting the observed `23` vs `10`), **or** a deployed-code fork at block `35651574` where after the attacker deploys the minimum on an empty block and a counterparty deposits `0.05 ETH` on other blocks, a conditional `reset()` cannot be made to settle to the attacker's block and pay the attacker `> 2.5e12 + 0.04 ETH`, **or** code evidence that `reset()` uses an external/unpredictable randomness call and rejects settlement after a block-dependent conditional revert. The tests above show the opposite.

## Skills used

- **nemesis-auditor:** iterative Feynman/State loop over GridMining round lifecycle, `reset()` settlement state machine, RNG inputs, and payout accounting; separated the real block-field conditional-settlement flaw from unrelated treasury/staking behavior.
- **state-inconsistency-auditor:** traced coupled state (`currentRoundId` ↔ round `winningBlock`/`resolved` ↔ user pending ETH ↔ Grid balance) across `reset()`, failed conditional revert, successful settlement, and `claimETH()`; confirmed atomic rollback on failed attempt and exact payout delta.
- **feynman-auditor:** questioned whether block entropy is attacker-controlled, whether failed attempts leave partial state, and whether exploitation is economically gated; verified via real-block outcome replay and conditional-revert tests that no attacker-supplied randomness is needed because the attacker can select among blocks by reverting unfavorable settlements.

## Lineage note

Full deployer sweep (`addresses/megamine.json`) found **7** direct contract creations by `0xFB54803ECc8Edc4EA9FFe5A788769230b154E716`, not just the five frontend-referenced core contracts: `0x20f7...` (RewardVault-like) and `0x5b17...` (EscrowVault-like) are later operator/owner-only contracts. `0x5b17` holds `1,296.4 MINE` and only the owner can `withdraw`, while its operator-only functions pull/settle tokens and are unreachable by an unprivileged actor. No factory contracts or other value-bearing family were found.
