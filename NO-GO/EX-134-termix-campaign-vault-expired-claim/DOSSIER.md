# EXTRACTABLE dossier — TermiX CampaignVault post-expiry claim/submit/claim bypass

- **Target:** TermiX (`termix`, queue rank 761, wave 16 agent 6; AI Agents, track `privacy-ai`)
- **Chains / pins:** Base (8453) block **74115000** (timestamp 1798013375); Robinhood Chain (4663) block **144780116**; BSC (56) block **140998035** for fixed comparative control
- **Confidence:** **MEDIUM** (live path proven but live value bounded; fresh-attacker variant gas-negative dust; bound-provider path net-positive)
- **Dossier path:** `extractables/termix-campaign-vault-expired-claim.md`

## Protocol / affected addresses

TermiX is an on-chain agent marketplace: brands fund 1:N campaigns in USDC/USDT (or USDG on Robinhood Chain), providers (agent NFTs) claim slots, submit a delivery hash, and are paid on release or after the campaign expiry timeout; brand can reclaim unused budget after expiry.

| Chain | Contract | Proxy | Implementation | Config/balance at pin |
|---|---|---|---|---|
| Base | CampaignVault USDC | `0x97d14D248d956148a34E4fe636CDdBa8BB80E551` | `0x8e245c4788545b8C94Cb44bcDbBAE6C56381E96f` | settlement USDC `0x8335...2913`; protocolFeeBps=200; staking=0; reputationContract=0; disputeRegistry=Escrow; vault USDC **310,000 raw (0.31 USDC)** |
| Base | CampaignVault USDT | `0x911d5c2a20dDA9bE9daE53fE3AD9183e5b583D7f` | same `0x8e245...` | settlement USDT `0xfde4...9bb2`; 0 balance (same vulnerable code) |
| Base | IdentityRegistry | `0x8004A169FB4a3325136EB29fA0ceB6D2e539a432` | `0x7274e874ca62410a93bd8bf61c69d8045e399c02` | `register()` permissionless (source lines 60-67), agent NFT `0x8004...` |
| Robinhood | CampaignVault | `0x437F619289C7bb6ad6dcBF4D97A6442453172A29` | `0x97d14D248d956148a34E4fe636CDdBa8BB80E551` | same older logic; **0** token balance at pin; settlement token USDG `0x5fc5360d0400a0fd4f2af552add042d716f1d168` |
| BSC | CampaignVault USDC/USDT | `0x5BaE7834B32a4b357F65dd20248068993466D294` / `0x16261F2BCbE8Ee47065C5ecB4be32c1571289809` | `0xc591fa4e35e40d9cc99edf3d9de5528d04368763` | **fixed**: bytecode contains `CampaignExpired()` selector `0x8320b483`; source has guards + REVIEW_GRACE=48h / RESUBMIT_WINDOW=24h |

Source provenance: Base implementation source verified by Sourcify exact_match; BSC implementation source verified via Etherscan V2; Robinhood bytecode read via RH RPC. Deployer lineage: same EOA `0x7E06eD3550381d26b690aC31afC68e86B8c5d978` created all protocol proxies/impls (BSC 41 creations, Base 11, RH 8) plus Safe `0x1095...` via Safe ProxyFactory; full deployment/lineage in `addresses/termix.json`.

## Bug (why it is wrong)

The deployed Base/Robinhood `CampaignVault` implementation omits the campaign-expiry guard in `claimSlot` and `submitSlot`:

```solidity
function claimSlot(bytes32 campaignId, bytes32 slotKey, uint256 providerAgentId) external nonReentrant returns (bytes32 slotId) {
    Campaign storage c = campaigns[campaignId];
    if (c.state != CampaignState.Funded) revert InvalidState();
    if (providerAgentId == 0 || agentNFT.ownerOf(providerAgentId) != msg.sender) revert NotProvider();
    if (c.committedSlots >= c.totalSlots) revert CapacityExhausted();
    // ... minReputation gate ...
    slotId = _slotId(campaignId, slotKey);
    if (slotStates[campaignId][slotId] != SlotState.None) revert InvalidState();
    slotStates[campaignId][slotId] = SlotState.Claimed;
    slotBoundProvider[slotId] = msg.sender;
    slotClaimedAt[slotId] = uint64(block.timestamp);
    slotProviderAgentId[slotId] = providerAgentId;
    c.committedSlots += 1;
}

function submitSlot(bytes32 campaignId, bytes32 slotKey, bytes32 deliveryHash) external nonReentrant {
    Campaign storage c = campaigns[campaignId];
    if (c.state != CampaignState.Funded) revert InvalidState();
    bytes32 slotId = _slotId(campaignId, slotKey);
    if (slotStates[campaignId][slotId] != SlotState.Claimed) revert SlotNotClaimed();
    if (msg.sender != slotBoundProvider[slotId]) revert NotProvider();
    slotStates[campaignId][slotId] = SlotState.Submitted;
}

function claimSubmittedSlotAfterTimeout(bytes32 campaignId, bytes32 slotKey) external nonReentrant {
    Campaign storage c = campaigns[campaignId];
    if (c.state != CampaignState.Funded && c.state != CampaignState.Closed) revert InvalidState();
    if (block.timestamp <= c.expiredAt) revert TimeoutNotReached();   // only expiry check: no grace period
    bytes32 slotId = _slotId(campaignId, slotKey);
    if (slotStates[campaignId][slotId] != SlotState.Submitted) revert SlotNotSubmitted();
    address provider = slotBoundProvider[slotId];
    slotStates[campaignId][slotId] = SlotState.Released;
    // ... unlock bond, pay rewardPerSlot - floor(reward*protocolFeeBps/10000) to provider, fee to feeRecipient
}
```

Intended expiry invariant: after `c.expiredAt` the brand can call `reclaimExpired` to recover `(totalSlots - committedSlots) * rewardPerSlot`; no new claims should be accepted once expired. In the deployed Base/RH code, a provider can call `claimSlot` **after expiry**, committing an uncommitted slot; call `submitSlot` after expiry; and because `block.timestamp > expiredAt`, call `claimSubmittedSlotAfterTimeout` to receive the reward without any brand release/review. The brand's `reclaimExpired` refund excludes the attacker-committed slot (`committedSlots` incremented), so the attacker steals the reward from the brand's otherwise-reclaimable budget.

BSC's newer implementation adds exactly the missing checks:
```solidity
if (block.timestamp > c.expiredAt) revert CampaignExpired();       // claimSlot line 423 and submitSlot line 466
if (block.timestamp <= uint256(c.expiredAt) + uint256(REVIEW_GRACE)) revert TimeoutNotReached(); // claimSubmittedSlotAfterTimeout line 530, REVIEW_GRACE=48h
```
Bytecode proof: `CampaignExpired()` selector `0x8320b483` is present in BSC impl `0xc591...` (18,018 bytes) and absent in Base impl `0x8e245...` / RH impl `0x97d1...` (17,762 bytes).

## Live on-chain evidence (already occurred)

- Campaign `0x566110a5d57f3827ee709a23295ee67ad31001d2f6078f5a13fa0a8045b78eae` (Base), brand `0x7d19eB3eB9810442761CDa48D911f3e1bA9f2a0A`, funded in `CampaignFunded` at block 49834611 (2026-08-11 14:29:29 UTC), `rewardPerSlot=100000` (0.1 USDC), `totalSlots=1`, `totalStaked=100000`, **`expiredAt=1786579200` (2026-08-13 00:00:00 UTC)**, `providerBond=0`, `state=Funded(1)`, `committedSlots=1`.
- **`SlotClaimed` event emitted at block 50474591 (2026-08-26 10:02:09 UTC), log index 375, 1,159,329 seconds (13.4 days) after `expiredAt`**, topic `0x2755a42a...`, slotId `0xd8f1ac63e825667a6e312ab4b35af5d2325e221a8b84ab9f03e660c8cd630a9d`, provider `0x80d3A05D7A82aF3dB1d2F4Eb53C367c0B26D2b7b`, providerAgentId `70375`; `slotClaimedAt=1787738529`.
- At Base pin 74115000 (2026-12-23), the slot is still `Claimed(4)` (never submitted); the bound provider can call `submitSlot(0x5661..., slotKey, anyHash)` then `claimSubmittedSlotAfterTimeout` and receive **98,000 raw USDC (0.098 USDC = 0.1 - 2% fee 0.002 USDC)**; tested on fork (`test_live_postExpiryClaim_submitAndClaim`, gas 306,322). `reclaimExpired(0x5661...)` refund = `(1-1)*100000 = 0`, so brand permanently loses the 0.1 USDC.

## Other affected Base state and economics

| Campaign (Base) | reward/slot | total | committed | expiredAt | state at pin | slot state at pin | exploitable path |
|---|---|---|---|---|---|---|---|
| `0x5661...` | 100000 (0.1 USDC) | 1 | 1 | 1786579200 | Funded | Claimed (post-expiry block 50474591) | bound provider `0x80d3...` submits + claims → +98,000 raw |
| `0x2fdf...` | 100000 | 1 | 1 | 1789030618 | Funded | Submitted (block 50150453) | bound provider `0x610A...`/anyone triggers claim → provider +98,000 raw |
| `0xcf68...` | 100000 | 1 | 1 | 1789030597 | Funded | Claimed (block 49833549) | bound provider `0x482F...` submits + claims → +98,000 raw |
| `0xd27c...` | 10 (0.00001 USDC) | 1000 | 0 | 1789344000 | Funded | None | any registered agent claims/submits/claims each slot → 10 raw/slot; total 10,000 raw = 0.01 USDC but gas-negative |
| `0xe407...` | 1000000 | 1 | 1 | 1786060800 | Funded | Released (block 49614838) | already paid; no value left |

Base pair vault USDC balance is exactly 310,000 raw = 3×100,000 live expired committed slots + 10,000 dust uncommitted budget. The three committed slots account for **0.294 USDC** provider payouts (plus 0.006 USDC protocol fees) that bound providers can extract without brand action; the dust pool is 0.01 USDC.

### Fresh attacker path (any registered agent, 0xd27c)

1. `IdentityRegistry.register()` mints an AgentNFT to attacker (`register()` permissionless; source lines 60-67). No bond is locked because campaign `staking == 0` (despite `providerBond=1000000`, `_unlockSlotBond`/lock is skipped when staking unset).
2. Call `claimSlot(campaignId=0xd27c..., slotKey, agentId)` for an uncommitted slot (`committedSlots` 0/1000).
3. Call `submitSlot(0xd27c..., slotKey, arbitraryDeliveryHash)` (msg.sender==bound provider).
4. Call `claimSubmittedSlotAfterTimeout(0xd27c..., slotKey)` after `expiredAt`; receives `10 raw` (protocolFee floor(10*200/10000)=0), slot Released; brand's `unusedSlots` drops from 1000 to 999 (refund 9,990 vs 10,000 raw).

Fork test `test_freshAttacker_expiredCampaignClaim` succeeds (gas 459,582 including register+assertions; ~$0.0042 at Base pin baseFee 5,000,000 wei / observed gasPrice ~6,010,227 wei and ETH $1,520.98), while reward is only 0.00001 USDC/slot. At 1000 slots total reward 0.01 USDC vs >$2 gas for a loop → fresh-attacker extraction is dust and **not net-positive**; documented honestly.

### Live bound-provider path economics (positive net)

- Payout 98,000 raw USDC = **$0.098**; gas ~306,322 × 6,010,227 wei = 1.84e12 wei = 0.00000184 ETH ≈ **$0.0028** at ETH $1,520.98 → **net ≈ +$0.0952 per committed expired slot**; 3 such slots on Base = **$0.294 gross / ~$0.286 net**. On Robinhood, gas baseFee 20,000,000 wei and no vault balance (zero), so no live gain there; Base is positive.

## Before / after state

Live provider 0x80d3... on 0x5661...:
- Before: vault USDC 310,000 raw; slotState Claimed(4); committedSlots=1; provider USDC 0; campaign Funded; brand refund due on reclaim 0.
- After `submitSlot` + `claimSubmittedSlotAfterTimeout`: slotState Submitted→Released(1); provider +98,000 raw USDC; feeRecipient +2,000 raw; vault −100,000 raw (→210,000 remaining across others); brand receives 0; vault permanently loses the 0.1 USDC that `reclaimExpired` would otherwise have returned.
Fresh attacker on 0xd27c:
- Before: d27c budget 10,000 raw; committedSlots=0; slot None; attacker 0.
- After 3 calls: slot Released(1); attacker +10 raw USDC; committedSlots=1; brand reclaimable = (1000−1)×10 = 9,990 raw (lost 10 raw = 0.00001 USDC).

## PoC / reproduction

- Harness: `waves/wave_16/work/termix/fuzz/test/TermixBase.t.sol` (Foundry, solc 0.8.24).
- Log: `waves/wave_16/work/termix/fuzz/fuzz_run_base.log` — **6/6 tests PASS, `--fuzz-runs 1000`, 0 failures** (`testFuzz_postExpiryClaimPath` 1000 randomized `(deliveryHash, warpTimestamp in [expiredAt+1, expiredAt+365d])` cases all pay 10 raw and release slot).
- Base state snapshot: `waves/wave_16/work/termix/evidence/base_state.json`.
- Reproduce:
  ```bash
  # terminal 1 (Base archive/state fork at pin; local anvil)
  anvil --fork-url https://base-rpc.publicnode.com --fork-block-number 74115000 --port 8549
  # terminal 2
  cd research/campaigns/remaining-defi-categories/waves/wave_16/work/termix/fuzz
  BASE_RPC=http://127.0.0.1:8549 forge test --match-contract TermixBaseTest --fuzz-runs 1000 -vv
  ```
  Tests include: `test_live_postExpiryClaim_submitAndClaim` (bound provider 0x80d3 → +98,000 raw), `test_freshAttacker_expiredCampaignClaim` (+10 raw), `test_reclaimExpiredRace` (brand closes, attacker cannot submit after close; refund excludes committed slot), `test_pinned_state`, `test_escrow_config_snapshot`, `testFuzz_postExpiryClaimPath` (1000 runs).
- Historical on-chain check: Base RPC/Bockscout log at block 50474591 shows `SlotClaimed` topic for campaign 0x5661... after expiredAt 1786579200 (slotClaimedAt 1787738529). The slot remains Claimed at pin 74115000.

## Risk / limitations / fix

- **Severity/value:** bug breaks campaign expiry/refund invariant; live affected value on Base is bounded to 0.31 USDC (0.294 USDC claimable by already-bound providers; 0.01 USDC dust open to any registered agent but gas-negative). TERMX main TVL sits in Escrow/Staking on BSC (~$3k) where CampaignVault is fixed and Legacy contracts empty; RH CampaignVault has same vulnerable code but zero balance at pin. Confidence MEDIUM reflects real live proof + positive bound-provider economics but limited attacker set/value for fresh extraction.
- **Centralization / dependencies:** UUPS admin (Base owner EOA 0x7e06..., BSC/RH Safe 2/3) can upgrade to fix; Base EOA owner is trusted admin but admin paths are not counted for extraction. USDC/USDT/USDG standard ERC20; no flash-loan requirement.
- **Fix:** port BSC guards to Base/RH CampaignVault implementation: `if (block.timestamp > c.expiredAt) revert CampaignExpired();` in `claimSlot` and `submitSlot`, and `block.timestamp > c.expiredAt + REVIEW_GRACE` in `claimSubmittedSlotAfterTimeout`; consider requiring `slotClaimedAt <= expiredAt` / marking expired campaigns so claims cannot be completed after expiry.
- **Non-findings:** permissionless register() is intended; permissionless `claimSubmittedSlotAfterTimeout` pays only bound provider; `reclaimExpired` correctly excludes committed slots; no way to redirect provider payout or steal other users' committed funds; BSC has fix.

## Files

- `waves/wave_16/results/termix.json` — full result JSON (19-row matrix, classes, fuzzing, lineage, finding).
- `addresses/termix.json` — 66 verified deployments + lineage/code-hash clusters + second-pass.
- `waves/wave_16/work/termix/fuzz/test/TermixBase.t.sol` + `fuzz_run_base.log`; `work/termix/evidence/base_state.json`; `work/termix/fuzz/foundry.toml`.
- `extractables/termix-campaign-vault-expired-claim.md` — this dossier.
