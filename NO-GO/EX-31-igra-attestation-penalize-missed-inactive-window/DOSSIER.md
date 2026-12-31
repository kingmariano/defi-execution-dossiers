# Igra Attestation — permissionless `penalizeMissed` drains a victim attester while it was PendingExit / PendingActivation

- **Campaign / target:** remaining-defi-categories, `igra-attestation` (queue rank 413, Staking Pool, track `staking-restaking`), wave 9 agent 7.
- **Chain / protocol:** Igra mainnet, chainId `38833` (EVM, native gas token iKAS, IGRA ERC20).
- **Core addresses:**
  - Attestation Diamond (EIP-2535): `0xc24Df70E408739aeF6bF594fd41db4632dF49188` (owner = Governance `0xB3300fcC2F3EF3DeCdF8B1f710c21666f33Cbf18`)
  - Active facets: Challenger `0x3aF8676BAC6b37382848c7b0e9443e67B625C65D`, Attester `0xc6efAe9962238d2059eb75Aa157EDA985Ef22257`, Staking `0xf0102Db2106183541aA0e5325E5B80e8E078D404`, Config `0x50eFC828fE0D03e4fc1A9077AFF1A7A5a1b5679e`
  - IGRA token `0x093d77d397F8acCbaee0820345E9E700B1233cD1`
  - L2 Oracle `0x7c8edd6eB8959cCcDA63D7A3e956Bb9C00BaD67c`
  - StakeRewardsController / IKAS Fee pool not directly involved in this path (reward is sent from Diamond IGRA principal balance).
- **Bug class:** STK-04 / STK-07 / U-03 / U-11 — unprivileged challenger entry does not validate attester lifecycle status at the challenged window, allowing penalty extraction from an attester that could not legally attest while PendingExit/PendingActivation.

## Bug

`Challenger.penalizeMissed(address attester, uint32 l2BlockNumber, uint64 nextWindowDaaScore, uint32 daaScoreDelta)` (facet `0x3aF8676B...`, function in `vuln/sections/staking-restaking.md` row 13/matrix) checks:

1. `_isActiveAttester(attester)` **at the current block** only;
2. `l2BlockNumber.requireWithinPenaltyWindow()` (age 257..512 blocks);
3. penalty cooldown (`2700` blocks per attester);
4. window/ISC/selection via `_verifyBlockAtWindowStart` and `Selection.isSelected(nextWindowIsc, attester)`;
5. `_isAttested(attester, l2BlockNumber) == false`.

It never checks that the attester was **Active at `l2BlockNumber`** (or at any time in the penalty window). PendingActivation and PendingExit attesters are not eligible/able to attest. `requestExit()`/`_setPendingExit` set status PendingExit; `cancelExitRequest()` or `increaseStake` by the attester restores Active; `activate()` (or first attest) changes PendingActivation to Active. Once Active again, an unprivileged challenger can submit a penalty for any selected missed window in the previous 256..512 blocks during which the victim was PendingActivation/PendingExit.

`_applyPenalty` computes `amount = stakedAmount * 1 / 11520`, caps at effective stake, calls `_increasePenalty(attester, amount)`, and sends `reward = amount * 1 / 2` in IGRA from the Diamond's token balance (`IGRA_TOKEN.sendIgraOrRevert(challenger, reward)`). Thus the challenger receives 50% of the victim's penalty; the other 50% remains in the Diamond as a bonus to other attesters. The challenger path is completely permissionless (no role/whitelist/stake).

## Path (historical fork proof)

- Pinned historical fork: **Igra block `23686749`**.
- Victim: `0x80a65c76689e863814830a83657d5cd890c5e814`.
  - At block `23686747`: `getAttesterState(victim) = (registrationBlock 14099212, exitCooldownStartBlock 23653573, status 3 = PendingExit)`.
  - At block `23686748`: `getAttesterState(victim) = (14099212, 0, status 1 = Active)` (cancelPendingExit/increaseStake).
  - At block `23686749`: `stakedAmount = 13,346,949.741138332577956675 IGRA`, `effectiveStake = 13,284,215.796169768883442884 IGRA`, existing `penalties = 62,733.944968563694513791 IGRA`, `slashes = 0`.
- Selected missed window in victim's PendingExit span (penalty range at block `23686749` is l2BlockNumber `23686237..23686492`):
  - `l2BlockNumber = 23686253`
  - `nextWindowIsc = 0xcc9bdf3973566e88d9520ba996756e19e6123929e9e7f05f4f9484cb5c621a87`
  - `nextWindowDaaScore = 612863044`, `daaScoreDelta = 8`
  - `Selection.isSelected(nextWindowIsc, victim)` hash = `0xfa1fb65b802f88bdedd32dd7af972a5cdef608a226d8c5cd61aa27e27a1abcdd` > threshold `0xf800...0000` → true.
  - `L2Oracle.daaToTimestamp(612863036) = 1796706013`; `blockNumberAt(1796706013) = 23686253`; `iscAt(daaToTimestamp(612863044)) = 0xcc9b...`; `verifyCurrentToNextWindow(23686253, nextWindowIsc, 612863044, 8) = true`.
  - Victim bitmap anchor at block `23686747..23686749` = `23653028` (tracked range ends `23653539`), so `isAttested(victim, 23686253) = false` and `penalizeMissed` accepts.
- Call from unprivileged attacker `0x000000000000000000000000000000000000aBcD`:
  ```
  AttestationDiamond.penalizeMissed(
      0x80a65c76689e863814830a83657d5cd890c5e814,
      23686253,
      612863044,
      8
  )
  ```
  `eth_call` at block `23686749` returns success (`0x`).
- Before/after state:
  - Attacker IGRA: `0 → 579.294693625795684807 IGRA` (+579,294,693,625,795,684,807 wei) = `floor(penalty/2)`.
  - Victim `penalties`: `62,733.944968563694513791 → 63,892.534355815286105405 IGRA` (+`1,158.589387251591369614 IGRA` = `floor(13,346,949.741138332577956675 / 11520)`).
  - Victim effective stake decreases by `1,158.589387251591369614 IGRA`.
  - Diamond IGRA balance decreases by `579.294693625795684807 IGRA` (paid from staked principal; slashes/penalties reduce liability by the full 1,158.58, so Diamond remains backed: `balance = totalEffectiveStake` after update).
- Control: at fork block `23686747` (before cancellation, status PendingExit), the same call reverts `AttesterNotActive`, confirming the gate only tests current status.

## Economics

- IGRA price at evidence time: `~$0.0009407` (DefiLlama coins / CoinGecko `igra`, 2026-12-21). Native gas coin iKAS explorer `coin_price` `~$0.0211`.
- Challenger reward at historical pin: **579.2947 IGRA ≈ $0.545**.
- Transaction cost: `penalizeMissed` as an EOA call ≈ 120k–180k gas at Igra gasPrice 1e12 wei/gas ≈ 0.12–0.18 iKAS ≈ **$0.0025–$0.0038**.
- Net attacker profit: **≈ $0.54 per victim** (positive), no capital required beyond gas; reward is paid in the same tx. Profit scales linearly with victim `stakedAmount / 23040`.
- Gate / trigger: attacker must call `penalizeMissed` while the victim is currently `Active` and an l2BlockNumber in `[block.number-512, block.number-257]` is a window where the victim was selected and did not attest, yet the victim was PendingActivation/PendingExit during that window. The last `AttesterTreeUpdated(...Active)` transition on live chain was at block `23686748`; no activation/cancel transition occurred in the scanned live window `24770000..24779823`, so immediate extraction requires waiting for the next attester activation or exit cancellation. Each victim is rate-limited to one penalty per 2700-block cooldown; 8 selected windows existed in the historical 512-block span, so one penalty is readily available per victim transition.
- If the victim later attests the same old window before the 512-block boundary (as it did after the fork block), the penalty already applied is not reversed; the victim is still out 1,158.59 IGRA and the challenger keeps 579.29 IGRA.

## Risks / limitations

- High confidence in the code-path and historical fork execution; live exploitation is timing-gated on the next Active transition (new attester activation or PendingExit cancellation) and selection window; expected reward is modest unless the victim is a large-stake attester (reward = `stakedAmount / 23040` in IGRA; a 100M IGRA attester yields ~4,340 IGRA ≈ $4.08).
- No admin/governance role needed; no signature needed; does not require victim cooperation after transition.
- The victim can reduce exposure by never canceling PendingExit (or by using an attester whose bitmap anchor covers the pending window? No—an attester that was PendingActivation cannot attest; an old active attester with a moving bitmap cannot be penalized for windows it actually attested, so only lifecycle-inactive periods are exposed). Governance could patch by requiring the attester to have been Active for the challenged window (e.g., store activation/cancel timestamps or check status history/registration block), or restrict penalty claims to continuously-active attesters.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_9/work/igra-attestation/fuzz/`
  - `test/Igra.t.sol::test_penalizeMissed_inactive_window_extracts_reward` (historical fork `23686749`; asserts attacker balance delta = 579294693625795684807, victim penalty delta = 1158589387251591369614, Diamond balance delta = -reward).
  - `test/Igra.t.sol::test_penalizeMissed_reverts_while_victim_pendingExit` (fork `23686747` control).
  - `test/Igra.t.sol::test_pinned_state_and_authority`, `test_fuzz_unprivileged_surface_no_profit`, invariant `invariant_igra_accounting_and_no_profit` for current pin `24779823`.
- Evidence: `work/igra-attestation/evidence/poc_penalize_missed.txt`, `work/igra-attestation/evidence/igra_evidence.txt`, `waves/wave_9/work/igra-attestation/fuzz/`.
- Repro command:
  ```
  cd work/igra-attestation/fuzz
  IGRA_RPC_URL=https://rpc.igralabs.com:8545 forge test --match-test test_penalizeMissed_inactive_window_extracts_reward -vv
  ```
- No EX number assigned here (parent assigns from EX-01).
