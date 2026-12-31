# Source / bytecode hashes and live code path (EX-31)

## Pinned code (Igra block 24820595)
- Diamond proxy `0xc24Df70E408739aeF6bF594fd41db4632dF49188`: 268 bytes,
  keccak256 runtime `0xe693686fbced3d2dafa10ea42e9c16ac344c77cf00ebb89705b5cc64d304a49e`
  (same at dossier pin 24779823).
- Challenger facet `0x3aF8676BAC6b37382848c7b0e9443e67B625C65D`: 13,117 bytes,
  keccak256 runtime `0x1f8ec26839e7663ad450e06580465b3936e1f1a58847eb87d37503c15ac81c97`
  (same at dossier pin 24779823; source verified on Blockscout:
  `https://explorer.igralabs.com/address/0x3aF8676BAC6b37382848c7b0e9443e67B625C65D`).
- Active facet set at both 24779823 and 24820595: 7 facets, including
  DiamondCut `0xd9e4236573665c02b22f8361964bf4f149c3bdea`, DiamondLoupe `0xd611c8aa633dda5daec36d70655f497377822e02`,
  Ownership `0x0b6448dc1d48db654ddea86519eaecb95cb33ce9`, Staking `0xf0102db2106183541aa0e5325e5b80e8e078d404`,
  Config `0x50efc828fe0d03e4fc1a9077aff1a7a5a1b5679e`, Attester `0xc6efae9962238d2059eb75aa157eda985ef22257`,
  Challenger `0x3af8676bac6b37382848c7b0e9443e67b625c65d`.
- IGRA token `0x093d77d397F8acCbaee0820345E9E700B1233cD1`: 10,568 bytes,
  keccak256 runtime `0x296180d96b94bc5503391b1e92248e983506cc2f771edc79ca3ffe632bfad902`.

## Missing check (verified source, Challenger.sol)
```solidity
function penalizeMissed(address attester, uint32 l2BlockNumber, uint64 nextWindowDaaScore, uint32 daaScoreDelta)
    external
    afterValidationStart
{
    // Validate attester state - only active attesters can be penalized for missed attestations
    if (!_isActiveAttester(attester)) revert AttesterNotActive();   // current block only

    l2BlockNumber.requireWithinPenaltyWindow();                     // age 257..512 blocks
    _enforcePenaltyCooldown(attester);                              // 2700 blocks per attester

    bytes32 nextWindowIsc = _verifyBlockAtWindowStart(l2BlockNumber, nextWindowDaaScore, daaScoreDelta);
    if (!nextWindowIsc.isSelected(attester)) revert AttesterNotSelected();

    if (_isAttested(attester, l2BlockNumber)) revert AttesterAlreadyAttested();

    _recordPenaltyTimestamp(attester);
    (uint256 amount, uint256 reward) = _applyPenalty(attester, msg.sender, PenaltyReason.MissedAttestation);
    emit Penalized(attester, msg.sender, amount, reward, PenaltyReason.MissedAttestation);
}
```
No historical-status check exists: the code only checks current `status == Active` (Staking/AttesterLifecycle
`_isActiveAttester` reads `attesterState[attester].status == AttesterStatus.Active`).
`_applyPenalty` computes `amount = floor(metrics.stakedAmount * 1 / 11520)` (capped at effective stake),
records `_increasePenalty`, and pays `reward = floor(amount * 1 / 2)` in IGRA from the Diamond.

## Why the trigger is not permissionlessly manufacturable
From verified `Staking.sol`:
- `activate() external whenCanActivate(msg.sender)` — only the pending attester can activate itself.
- `requestExit() external ...` — operates on `msg.sender` only.
- `cancelExitRequest() external inExitCooldown(msg.sender) meetsMinEffectiveStake(msg.sender)` — msg.sender only.
- `increaseStake(address attester, uint96 stakeAmount)` has explicit guard:
  `if (msg.sender == attester && _isPendingExitAttester(attester)) { _cancelPendingExit(attester); ... }`
  A third party adding stake does NOT change the victim's status (comment: “prevents griefing where third
  parties cancel exits by adding 1 wei”).
- `register(address attester, uint96 stakeAmount)` can register a new address, but the stake is pulled from
  msg.sender; self-registering/self-penalizing costs 50% of the self-penalty (reward is half penalty) and is
  net negative, plus 7200-block activation delay.

## Live reverts confirming the gate
At block 24820595, from `0x...ABcD`:
- `penalizeMissed(historical victim, 23686253, 612863044, 8)` -> `0xdedf0736` `PenaltyWindowExpired()`.
- `penalizeMissed(PendingExit attester, 24820000, 1, 1)` -> `0x4a717dae` `AttesterNotActive()`.
- `cancelExitRequest()` -> `0xf9fb990b` `NoExitPending()`.
- `activate()` -> `0xf57f3760` `ActivationDelayNotPassed()`.
