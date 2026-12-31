# Axis — `StakedUSDx.cancelRedeemRequest` stale-share cancellation dilutes depositors during pending redemptions (unprivileged EXTRACTABLE, conditional)

- **Protocol:** Axis (V2 Ethereum) — `StakedUSDx` (sUSDx) async ERC-7540-style vault
- **Slug / queue:** `axis` · audit_rank/queue_rank 75 · wave 2 agent 13 · track `basis-options`
- **Verdict:** **EXTRACTABLE** · **Confidence MEDIUM** (mechanism fork-proven on deployed bytecode; triggered by a third-party deposit while a redeem request is pending; low/medium economic severity, no direct vault-reserve drain)
- **Chains:** Ethereum mainnet chain id 1 · **Pinned block 26675420** (timestamp 1797815867); legacy Plasma V1 mapped separately (tiny, not affected)
- **Dossier path:** `extractables/axis-stale-share-cancel.md` (no EX number assigned)
- **PoC / harness:** `research/campaigns/remaining-defi-categories/waves/wave_2/work/axis/fuzz/test/AxisForkAudit.t.sol`; log `work/axis/fuzz/fuzz_1000.log`

## Live addresses and pinned state (Ethereum block 26675420)

| Role | Address | Pinned value |
|---|---|---|
| USDx proxy / impl | `0xa1fA7777974312f7d801A8880714a218F76233f8` / `0x7c4Ba7477F180b0370338F722C3717B3fbFDA1C6` | totalSupply 46,596,294.728849023007020026e18 |
| StakedUSDx proxy / impl | `0xEB892628D1E58BC475A6dCB7F5dBC4F591632AA4` / `0x1D8191c20c06c5628f1a977bc6D6aFe7dD541cf2` | totalSupply 34,173,383.072365938353833537e18; totalAssets 36,343,117.414790249682625858e18; exchangeRate 1.063491938677234782e18; assetBalance = requiredAssets 40,275,827.128095009730926216e18; solvent true |
| Vault liabilities | same | pendingRedeemAssets 3,317,233.252316998056642885e18; claimableRedeemAssets 598,712.329905338952770241e18; unvestedRewards 16,764.131082423038887232e18; rewardRate 127,441,244,620,986,428/s; periodFinish 1797947411 |
| Controls | same | cooldown 604800s; request/claim/service/cancel paused=false; depositPaused=false; maxRequestShares 0; DEFAULT_ADMIN/REWARD_MANAGER/PAUSER/RESTRICTION/REDEMPTION_SERVICER all Safe `0xdeB538917b1C1AE6B81550a6C42A66d818cc6d6D` (3/5) |
| Upgrades | ProxyAdmin `0x50606Ecc0c9DC5c6b3BF25ffBdd8433730FC46ea`; Timelock `0xd6BB04711E41aa41b9130Ad41eE6884755914c0b` | proxy upgrade delay 172800s; Safe admin not behind timelock (per docs) |

## Bug

`StakedUSDx.cancelRedeemRequest(requestId, controller)` (implementation `0x1D8191...`, lines ~474–510) restores a pending redemption by adding the *original* `state.assetsReserved` back to `_accountedAssets` and calling `_restoreCancelledShares(state.owner, sharesReturned)` without calling `_checkpointRewards()` or converting at the current exchange rate.

`requestRedeem` burns shares at the then-current rate and subtracts `assetsReserved` from `_accountedAssets`, reducing total supply while rewards continue to vest. `_currentAccountedAssets()` (used by `_convertToShares`/`exchangeRate`) includes vested rewards during the pending period, so the price per share rises above the pre-request rate over the reduced supply. Any third-party deposit during this window mints shares at the elevated rate (fewer shares than baseline). When the requester later calls `cancelRedeemRequest`, the vault re-mints the old share count and re-adds the stale asset amount without a checkpoint; total assets are unchanged, total supply jumps by the restored stale shares, the exchange rate falls, and the new depositor is diluted in favour of the canceller and all other pre-existing sUSDx holders.

The state coupling is: `_accountedAssets` / `_pendingRedeemAssets` / `_redeemRequests[controller].pendingShares` ↔ `totalSupply` ↔ `_vestedRewards` / `_lastUpdated`. `cancelRedeemRequest` mutates the first pair and totalSupply but omits the reward checkpoint, leaving the exchange rate inconsistent with the restored share count.

## Fork-executed path (deployed code, block 26675420)

Test `test_exploit_staleShareCancelDilutesVictim` in `work/axis/fuzz/test/AxisForkAudit.t.sol` runs two scenarios from the same snapshot using the real StakedUSDx proxy:

1. **Setup:** attacker gets/holds 3,000,000 USDx; victim 12,000,000 USDx (fork `vm.store` (ERC-7201 balance slot) is test-only capital funding; no privileged state changed).
2. **Baseline (no request):** attacker deposits 3,000,000 USDx → 2,820,895.853457415875397124 sUSDx; 1 day passes (rewards vest 11,010.923535253229 USDx); victim deposits 12,000,000 USDx → 11280426.370860620410394185 sUSDx. At this point attacker value = 3000839.607351331587155216 USDx; victim value = 11999999.999999999999999999 USDx.
3. **Exploit:** attacker deposits 3,000,000 USDx → 2,820,895.853457415875397124 sUSDx; calls `requestRedeem(shares, attacker, attacker)` → burns shares, reserves 2,999,999.999999999999999999 USDx, requestId pending; 1 day passes (11,010.923535253229 USDx rewards vest over reduced supply); victim deposits 12,000,000 USDx → 11280165.846696239757263166 sUSDx (**260.524164380653131019 fewer shares** than baseline); attacker calls `cancelRedeemRequest(requestId, attacker)` → original 2,820,895.853457415875397124 shares re-minted and 2,999,999.999999999999999999 USDx restored.
4. **Measured result on deployed code:** attacker value 3000855.802073711710943911 USDx vs 3000839.607351331587155216 baseline → **+16.194722 USDx gain**; victim value 11999787.616378632952789095 USDx vs 11999999.999999999999999999 baseline → **-212.383621 USDx loss**; remaining pre-existing holders gain the rest (~196.188899 USDx); totalAssets unchanged (no protocol reserve creation). Measured values are from `work/axis/fuzz/fuzz_1000.log`.

Control: `testFuzz_depositRequestCancelRoundTrip` (1,000 runs, amounts 1e18–5e24) shows deposit → request → immediate cancel returns exactly the original shares and zero value gain when no third-party deposit/vesting distortion occurs; `test_donationDoesNotInflateSharePrice` shows direct USDx donation does not alter totalAssets/exchangeRate. `VulnerableMockVault` known-positive control reproduces the same stale-cancel gain/loss and fires the detector.

## Economics and gate

- **Gate (conditional):** unprivileged caller needs (a) sUSDx capital (attacker in PoC 3,000,000 USDx; can be larger), (b) an open pending redeem request before reward vesting/deposit, (c) a third-party deposit during the pending window. If no third-party deposit occurs, cancelling returns the caller to the no-request baseline (no theft); if the request is serviced before cancel (after 7-day cooldown and only by REDEMPTION_SERVICER Safe), cancel is no longer possible.
- **Magnitude:** victim loss ≈ victim deposit × vested reward / total assets scaled by share supply; attacker captures share fraction s/S of that. Current unvested rewards max 16,764.1311 USDx (≈3.0 bps of $40.28M required assets). For the 12M victim deposit and 3M attacker share (8.25%), attacker net = +20.29 USDx; a 20M attacker stake (~58% of supply) captures ~58% of the loss (~$143 USDx on a 12M deposit). No direct drain of the $40.28M vault reserve; extraction is bounded by third-party deposits during the pending window and reward funding. After gas (~100–200k gas, ~$1–10) the path is positive net for sufficiently large deposits/share.
- **Repeatability:** attacker can cancel and repeat; while pending, reserved assets do not earn the linear reward share, but cancel restores shares and claims; risk is limited to timing/service race and lack of a victim deposit.
- **Confidence MEDIUM:** exact deployed-code path and fork delta are proven; the trigger requires third-party deposit timing and the per-event extraction is a small fraction of deposits, so it is a conditional depositor-dilution vulnerability rather than an unconditional vault drain.

## Related code note (not an EX)

`_restoreClaimIndexForServicedRequest` (lines ~995–1015) resets the claim index only if `requestIds[index-1] >= requestId`; `redistributeRedeemRequest` (RESTRICTION_ROLE) can make `_controllerRequests` non-monotonic, potentially leaving a serviced request unreachable until another claim resets the index. This is liveness-only under a privileged compliance prerequisite, not unprivileged value extraction, and is recorded as a secondary note in the result JSON.

## Risks / caveats

- Requires third-party deposit while request pending; no PoC against a real victim transaction at mainnet historical block (fork sequence is a deterministic constructed deposit using the deployed code, as in standard fork PoCs).
- Attacker must hold/hold-acquire USDx and sUSDx; capital can stay in sUSDx (earns yield) but is locked from exit while request pending until cancel; no flash-loan single-tx path because the victim deposit must occur between request and cancel across time/blocks.
- Reward vesting could be paused/stopped (`pauseRewardFunding` PAUSER Safe; unvested 16,764 currently); if paused, the distortion v=0 and the attack yields zero.
- `cancelRedeemRequest` is callable only by controller/operator, and full restriction blocks cancel; attacker must be unrestricted.

## Reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_2/work/axis/fuzz/test/AxisForkAudit.t.sol` (Foundry project with `foundry.toml`, `lib/forge-std` symlink).
- Command: `cd research/campaigns/remaining-defi-categories/waves/wave_2/work/axis/fuzz && forge test --fork-url <archive-rpc> --fork-block-number 26675420 --fuzz-runs 1000 -vv`
- Evidence log: `work/axis/fuzz/fuzz_1000.log`; pinned state: `work/axis/recon/pinned_state.json`; authority/lineage: `addresses/axis.json`.
- Result JSON: `research/campaigns/remaining-defi-categories/waves/wave_2/results/axis.json`.
