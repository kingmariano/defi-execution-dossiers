# Cozy V2 — UMA trigger permissionless YES + CozyRouter completeWithdraw hijack

**Protocol:** Cozy V2 (Cozy Finance protection markets; Insurance track)
**Chain:** Optimism (OP Mainnet, chain id 10)
**Queue rank:** 722 (wave 15 agent 11)
**Verdict:** EXTRACTABLE / HIGH (conditional at pinned block 161204130)
**Campaign EX ID:** not assigned by agent (parent assigns from EX-01)

## Contracts (full set in `addresses/cozy-v2.json`)

- 12 protection-market Sets (EIP-1167 clones of implementation `0x17aff89bf88b4eb56a1bcb256ff49fa1910e8410`, code size 24,280, runtime hash `e6b16b24a1d22ae7…`, unchanged at blocks 140421917, 156364034, 161204130):
  - `0x17705474203f7ff7ba8a940c433ab43d1f58e249` (main Set, USDC.e, 7 markets; holds 4,168.126922 USDC.e at pin)
  - `0x426713c9e9522bd840b8506bc14a3fe761a5fbd8` (USDC.e, 1 market; 1,150.675622 USDC.e)
  - `0x09947441e3f379ed98cdede84c6e38d77bb73c84` (USDC.e, 2 markets; 50.000000 USDC.e)
  - `0xcd1889f7deb404d489678fb9c243b41ca1321d40` (USDC.e, 1 market; 0.502501 USDC.e)
  - `0xbbf3a80c2ec900d877c13302f4407df08aeffd28` (stataOptUSDC, 20 markets; 24.897443 stataOptUSDC)
  - plus empty/paused sets `0xc1b6…`, `0xbf3c…`, `0x4da7…`, `0xfe5a…`, `0xeaf0…`, `0xfb8b…`, `0x1a68…`
- Factory `0xdebe19b57e8b7eb6ea6ebea67b12153e011e6447`; Manager `0x7edfad1b566657a236c8422ba6997536bc647a29`; PToken factory `0x20433c2fb6cd1c9472147452183b32c3c746989e`; PToken impl `0xbfc907920a9d9e11a356727f43b6c56ae2774add`; Backstop `0xcb4c5190017cb106803d6d5225e21a06231b11ff`.
- Current CozyRouter `0x562460d8cfb40ada3ea91d8cf98eaf25d53d53d8` (16,910 bytes, runtime hash `7f1e5470bf202125…`, identical at blocks 140421917, 156364034, 161204130). Connector `0xEABD74ee7399b38d63069039BbD9F1c2fcC8EB88`.
- 31 unique protection triggers (from the 48 markets), including 4 UMATrigger instances (8,754 bytes, runtime hash `8bebc883d881711d…`): `0xacd105feea362d5c27caaba0b45f53d91b92de27`, `0xb634bf771915f1a22f26498098620f19340c06b0`, `0xeaadbc9edeb1f398ae603227a7eb508ef7e39392`, `0xeb6613fac35fed17c276e3fe45d67da67685f1ef`. Verified source of `0xeb6613…` is `UMATrigger.sol` (Etherscan V2, solc 0.8.16, 51,673 chars). The other 27 triggers are other trigger families (20 at 8,754 B hash `7bec4978…`, 7 at 3,919 B).

## Bug 1 (primary, Sep-2026): UMATrigger treats any unchallenged UMA YES proposal as a real covered event and rewards CPT bought after the proposal

`UMATrigger._submitRequestToOracle()` asks UMA `OptimisticOracleV2.requestPrice` for a `YES_OR_NO_QUERY`, sets event-based, bond, custom liveness (432,000 s on the affected markets) and callbacks. `OptimisticOracleV2.proposePrice` is **permissionless**: any address can propose `1e18` (YES) by posting the bond. `UMATrigger.priceProposed()` only checks:

- `msg.sender == oracle`, timestamp/ancillary/identifier match, and
- `_umaRequest.proposedPrice == AFFIRMATIVE_ANSWER`.

It does **not** verify that the covered event actually happened and does not snapshot CPT/protection holders. `priceSettled`/`runProgrammaticCheck()` then flips the trigger and all attached Sets to `TRIGGERED`. An unprivileged actor buys CPT protection at the normal small premium in the same transaction as the fraudulent YES proposal (while the market is still ACTIVE), waits out liveness unchallenged, settles, and redeems CPT at full protected notional from the Set reserve.

**Historical exploit (public, on-chain):**
- TX1 `0x53b454a3f552c5498994f74ae8737faa60123cac274bdd3b0383ccb226b3f2cb` block 156,364,035 (2026-09-02): attacker `0x003FE7359A4E03C85Ac2f521eC699ED84C7c5ccB` buys CPT in markets and submits fraudulent YES proposals.
- TX2 `0x8761164b8947a0690b57896a8e7370dd69fe8e9137ce61e0b21ff08581a2ce60` block 156,580,507 (2026-09-07): settles and claims; reported loss ~163,326 USDC.e (~$170k gross; ~160,776–163,326 USDC.e net of ~2.6k premium), drained from Main Set `0x1770…` and Rabbithole Set.
- **Fork reproduction (deployed code, known-positive control):** `work/cozy-v2/fuzz/test/CozyUmaHistorical.t.sol` at block 156,364,034, fork at block 156,364,034, warps 432,001 s, settles and drains the Set: Set reserve before `162,312.703663` USDC.e, after `4,164.615196` USDC.e, drained `158,148.088467` USDC.e; attacker net profit (net of 10,000 seed) `165,718.768963` USDC.e (PASS).

## Bug 2 (Aug-2025): CozyRouter `completeWithdraw` / `unwrapWrappedAssetViaConnectorForWithdraw` missing caller and receiver binding

CozyRouter's `aggregate(bytes[])` performs `address(this).delegatecall(calls_[i])`. `completeWithdraw(ISet set_, uint64 id_)` calls `set_.completeRedeem(id_)` without verifying that `msg.sender` is the redemption requester, and `unwrapWrappedAssetViaConnectorForWithdraw(IConnector connector_, address receiver_)` unwraps whatever wrapped asset sits in the connector and sends it to the caller-supplied `receiver_`. Any user who queues a redemption through the router (stored `receiver` = connector) can have that redemption completed by anyone else and unwrapped to the attacker's address. This same selector pattern (`0xf327b313` completeWithdraw, `0x9450cbec` unwrapWrappedAssetViaConnectorForWithdraw, `0x01b069c8` aggregate) is present in all four deployed CozyRouter generations (`0x562460d8…`, `0x724ba9b5…`, `0x0aae8c2a…`, `0xba4cb5a7…`).

**Historical exploit:** TX `0x71e72cae2149920bc89ae3287edf8c7e65d454d7fd5e24b590c1b4ea36c0a517` block 140,421,918 (2025-08-29): victim had queued redemption id 6 on Set `0xbbf3a80c…` with receiver = connector `0xEABD74…`; attacker `0xce196f0a4f0c08e152ae66ecbc06675f44f68e66` called Router `aggregate` with completeWithdraw(set, 6) + unwrapWrappedAssetViaConnectorForWithdraw(connector, attacker), draining 377,084.260866 stataOptUSDC → 427,606.138519 USDC.e.

**Fork reproduction (deployed code, known-positive control):** `work/cozy-v2/fuzz/test/CozyRouterHistorical.t.sol` at block 140,421,917: arbitrary caller receives `427,606.138519` USDC.e and Set loses `377,084.260866` stataOptUSDC (PASS).

## Current on-chain state at pinned block 161,204,130

- All 12 Sets `setState = 1` (**PAUSED**). `deposit` and `purchase` revert with custom selector `0xbaf3f0f7` (SetPaused); `previewPurchase` reverts `0x25062e25`/InvalidUtilization on tested markets. So no new CPT can be minted by direct Set purchase while paused.
- Residual pooled value: 9 USDC.e sets total `5,369.305045 USDC.e` and 3 stataOptUSDC sets total `24.897443 stataOptUSDC` (~$5.394k).
- 48 markets: 42 ACTIVE, 6 TRIGGERED (Set `0x1770…` markets 0 & 5; Set `0x1a68…` markets 0 & 4; Set `0x4267…` market 0; Set `0xfb8b…` market 0); no FROZEN. UMATrigger instances remain at code hash `8bebc883…` unchanged.
- Pending redemption scan (ids 0..239 all Sets, plus targeted checks): only Set `0x1770…` has 9 pending redemptions (ids 11,18,43,56,59,63,70,81,87) and every one has `receiver == owner` (EOA), not a connector. `completeRedeem` of e.g. id 11 succeeds permissionlessly but pays the stored owner EOA (`58,375` raw at current rate); `Router.aggregate(completeWithdraw + unwrap)` pays attacker 0. No connector-receiver pending redemption exists at pin, but the immutable Router bug remains for any future Router-routed redemption.
- Pausing is owner-only; Sets are owner-controlled Safes/EOAs (`0xb471…` for main, etc.). The UMA bug is therefore **conditional** on the owner unpausing Sets (or on a currently ACTIVE market being reachable via another entry path) and on waiting out the 5-day liveness; the Router bug is **conditional** on a victim queuing a redemption through the router/connector. Both are real, code-level unprivileged bugs in live immutable contracts; historical forks prove both at deployed code; the current pinned state gate is honestly recorded.

## Economics

- UMA path (when purchasable): premium paid ≈1.3–1.4% of notional; payout = 100% of CPT notional from Set reserve; liveness wait 432,000 s and UMA bond (~2,000 USDC bond/fee per proposal on affected markets) are recoverable/returned after settlement; net historically ~$160k for ~2.6k premium on ~163k drained. At current residual ~$5.4k, upside is bounded by residual Set cash if unpaused.
- Router path (when a victim uses Router to redeem): 100% of the victim's pending redemption unwrapped to attacker; historical loss 427,606 USDC.e for zero cost. At current pin no victim connector queue exists; a future redemption through Router is the gate.

## PoC files and reproduction

- `work/cozy-v2/fuzz/test/CozyCurrent.t.sol`: current pin 161204130 — paused `purchase`/`deposit` revert; `completeRedeem(11)` permissionless sends only to stored owner; `Router.aggregate(completeWithdraw(11)+unwrap)` gives attacker 0; fuzz `testFuzz_completeRedeemNeverPaysCaller` 16 runs PASS (256 runs hit Infura 429; limited recorded).
- `work/cozy-v2/fuzz/test/CozyRouterHistorical.t.sol`: block 140421917, 1 deterministic test PASS (427,606.138519 USDC.e to arbitrary caller).
- `work/cozy-v2/fuzz/test/CozyUmaHistorical.t.sol`: block 156364034, 1 deterministic test PASS (158,148.088467 USDC.e drained from Set `0x1770…`; attacker net +165,718.768963 USDC.e).
- Run: `cd work/cozy-v2/fuzz && OP_RPC=<Optimism archive URL> forge test --match-contract CozyCurrentTest -vv` (and `CozyRouterHistoricalTest`, `CozyUmaHistoricalTest`); historical tests require archive RPC (Infura `optimism-mainnet` worked; public `mainnet.optimism.io` for current-state only).
- `fuzzing`: Foundry 1.10.1, historical deterministic exploitations + current-state 16-run fuzz; no model-only fuzz; deployed runtime hashes confirmed identical across exploit/current blocks (`0x562460` 7f1e5470…, `0x17aff` e6b16b24…, UMATrigger 8bebc883… at 8754 B; verified source `0xeb6613…`).

## Risks / caveats

- Cozy Set source is unverified on Blockscout/Etherscan/Sourcify; runtime bytecode hash is unchanged across all exploit blocks and current pin, and both exploits were reproduced against deployed fork state, so the finding does not rely on decompiled source.
- Current Sets are paused; no unprivileged purchase path exists at pin, and no connector-receiver pending redemption exists. If the parent needs an immediately executable-at-pin EX, classify this as `conditional` (requires Set unpause or a new Router-routed redemption); the code is already deployed and immutable. Historical on-chain exploits are already settled.
- UMA bond/liveness could change only via owner action; Router code cannot be patched in place; all four router generations remain live.
