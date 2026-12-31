# Lens Protocol — Permissionless sweep of native GHO from LensNativePaymentHelper (`refundNative` / `transferNative`)

- **Target:** `lens-protocol` · **Name:** Lens Protocol · **Category:** SoFi · **Track:** `payments-fintech`
- **Queue/audit rank:** 2210 · **Wave / agent:** 45 / 6
- **Chain:** Lens Chain mainnet (chainId **232**, native gas token **GHO**; RPC `https://rpc.lens.xyz`)
- **Pinned block:** **6619141** (`0x650005`)
- **Vulnerable contract:** `LensNativePaymentHelper` proxy `0x1cCf0A481e3824E271C4b89a79E00c838D4A465B`, implementation `0xf14155b9F77E2302A8a849038B94891F98909C7b` (verified source on explorer.lens.xyz, zkVM-0.8.28-1.0.2). Proxy admin `0xaAFa8246dE0ae0e7b81125db325e9B39BED43B49` (EOA); no initializer/access control on the value functions.
- **Also deployed/verified context:** Polygon v2 Lens core (`LensHub` proxy `0xdb46d1dc155634fbc732f92e853b10b288ad5a1d` -> impl `0x176c2a1c54E8b028eeEC14bF0a059E354408FF47`, etc.) was fully mapped and audited alongside Lens Chain v3; no unprivileged value path found there (PermissionlessCreator 89,312 MATIC is owner-only; Treasury Safe 3/6; Governance Safe 2/5; v3 TokenDistributor 198 wei dust owner/signer-gated). This dossier covers the positive Lens Chain v3 finding.

## Bug

`LensNativePaymentHelper` is the protocol's pooled native-GHO payment conduit used by all v3 `RuleBased*` primitives and rules via `PayableUsingNativePaymentHelper.usingNativePaymentHelper` (primitives forward `msg.value` into the helper at the start of a call; rules then pay treasury/referrals/recipients from that pooled balance via `LensRulePaymentHandler._sendToken` -> `LENS_NATIVE_PAYMENT_HELPER.transferNative(recipient, amount)`). The contract holds one contract-wide native balance with **no per-transaction/per-payer accounting** and exposes two external functions with **no caller restriction and a caller-chosen recipient**:

```solidity
function transferNative(address to, uint256 amount) external {
    require(amount <= address(this).balance, Errors.NotEnoughBalance());
    _transferNative(to, amount);
}

function refundNative(address to) external {
    uint256 amount = address(this).balance;
    if (amount > 0) {
        _transferNative(to, amount);
    }
}

function _transferNative(address to, uint256 amount) internal {
    (bool callSucceeded,) = to.call{value: amount}("");
    require(callSucceeded, Errors.FailedToTransferNative());
}
```

`transferNative` has no `onlyPrimitive`/`onlyRule`/`onlyOwner` check, no `msg.sender` binding and no reentrancy guard. `refundNative` takes an arbitrary `to` and sweeps the **entire** helper balance to it; it does not bind the refund to the payer or to the current transaction. The helper is designed to be transiently funded inside one transaction and for the payer to reclaim leftovers via a `multicall([..., refundNative(msg.sender)])`, but any native balance left between transactions (overpayments, failed/skipped refund calls, direct transfers to the `receive()` function, or any residual) is claimable by the first arbitrary caller. A recipient callback during a payment can also re-enter and sweep remaining pooled funds.

**Why the audit missed it:** Lens v3's Pashov reviews (Jan–Feb 2025) covered Core/Actions/Extensions/Rules; `LensNativePaymentHelper.sol` is not in the reviewed scope and has no finding addressing `refundNative`/`transferNative` authorization (grep of audit text: 0 hits). Deployed verified source matches the public `lens-protocol/lens-v3` source (only SPDX header differs), and addressBook records `implBytecodeHash 0x0100004de0da6148331eb239c0d9d93abcec5e55e16f5e90c088dc3a24a9cf2d`.

## Path / trigger

1. Any unprivileged externally owned or contract caller invokes `LensNativePaymentHelper` at `0x1cCf0A481e3824E271C4b89a79E00c838D4A465B` on Lens Chain:
   - `refundNative(attackerControlledExistingAddress)` — transfers the whole native GHO balance to that address; or
   - `transferNative(attackerControlledExistingAddress, address(helper).balance)` — transfers any amount ≤ balance.
2. No role, signature, allowlist, initializer, KYC, stake, flash loan, oracle or timing gate is required.
3. The helper's `_transferNative` low-level call sends native GHO (ZKsync native token at `0x800A`) to the recipient; `FailedToTransferNative()` only requires the recipient account to exist/accept native (on Lens Chain native transfer to a non-existent empty account fails; an attacker's existing wallet/contract works — observed `0x1111...` succeeds while fresh `0xbeef` fails with `FailedToTransferNative`, so the attacker uses an existing payout address).
4. Because the balance is pooled, the same function can be used during another user's transaction when it holds their forwarded `msg.value` (front-running/back-running any unfinalized refund; or re-entering from a recipient callback to sweep residual allocated amounts before later recipients/rules are paid).

## Before / after state at pinned block 6619141

- **Before:** `LensNativePaymentHelper` balance = `30000000000000000` wei native GHO (**0.03 GHO**). Attacker payout address balance = 0 (fresh control address `0x1111111111111111111111111111111111111111` used for simulation).
- **After (simulated, read-only):** helper balance = `0`; attacker payout address += `30000000000000000` wei (**+0.03 GHO**); no other protocol state changes.
- **Trace proof:** `debug_traceCall` with `from=0x000000000000000000000000000000000000bEEF`, `to=0x1cCf...`, calldata `refundNative(0x1111...)` at block 6619141 contains internal call `0x1ccf0a481e3824e271c4b89a79e00c838d4a465b -> 0x1111111111111111111111111111111111111111 value=30000000000000000 wei`; `eth_call` returns `0x`; over-balance `transferNative(..., 30000000000000001)` reverts with `NotEnoughBalance()` (`0xad3a8b9e`).
- **Deployed-code fuzz (Foundry-zksync 0.1.10 fork of `https://rpc.lens.xyz` at block 6619141):**
  - `test_sweep_deployed_helper()` PASS — helper balance exactly `30,000,000,000,000,000` wei, `refundNative` drains to 0 and credits payout.
  - `testFuzz_refundNative_anyCaller(address)` — **1,000 runs PASS**; any non-zero caller drains full 0.03 GHO to arbitrary payout.
  - `testFuzz_transferNative_anyAmount(address,uint128)` — **1,000 runs PASS**; any caller can transfer any amount ≤ pooled balance to arbitrary payout; > balance reverts and moves nothing.
  - Total 2,000 fuzz runs + deterministic PoC against the deployed proxy/implementation state at pinned block.

## Economics

- Gross extraction at pin: **0.03 GHO** = `30,000,000,000,000,000` wei × $0.999149/GHO (DefiLlama `coingecko:gho`, 2026-12-28) ≈ **$0.029974**.
- Gas: `eth_estimateGas` for `refundNative` from an existing sender = **194,202 gas**; `eth_gasPrice` = **2,771,321,408 wei** (2.77 gwei) → gas fee upper estimate **538,196,160,076,416 wei = 0.000538 GHO** (≈ $0.000538; Lens Chain may add small L1 pubdata component, well below 0.03 GHO).
- Net profit at pin: ≈ **0.029462 GHO ≈ $0.0294** (positive after gas), capital lockup **0**, no flash fee/slippage/bridging/timing gate. The theft is not merely the pinned dust: the same public function is a standing sweep of any future overpayment/refund residual/forced native held by the helper; the trigger is any positive balance, and the attack is a single transaction from any existing account.

## PoC and evidence paths

- Python read-only PoC: `research/campaigns/remaining-defi-categories/waves/wave_45/work/lens-protocol/evidence/poc_refund_native.py`
- PoC output: `research/campaigns/remaining-defi-categories/waves/wave_45/work/lens-protocol/evidence/poc_refund_native_output.json`
- Foundry-zksync fork harness: `research/campaigns/remaining-defi-categories/waves/wave_45/work/lens-protocol/fuzz/test/LensV3HelperFork.t.sol` (`foundry.toml` same dir)
- Fuzz log: `research/campaigns/remaining-defi-categories/waves/wave_45/work/lens-protocol/evidence/lens_v3_fuzz.log`
- Verified deployed helper source (explorer.lens.xyz): `research/campaigns/remaining-defi-categories/waves/wave_45/work/lens-protocol/recon/helper-explorer-source.sol` (identical to repo source except SPDX header)
- Full address/lineage: `addresses/lens-protocol.json`, `work/lens-protocol/recon/`, result `waves/wave_45/results/lens-protocol.json`.

## Risks / caveats

- Present materiality at pinned block is small (0.03 GHO); severity is Low for immediate value, but the authorization flaw is real and permissionless and can capture larger transient/future balances (user overpayments left in helper, direct sends, reentrant recipient capturing other recipients/rules allocations). The finding is reported as EXTRACTABLE with confidence HIGH because the deployed code path and value movement are proven; the parent assigns any EX number.
- The recipient must be an existing/accepting account on Lens Chain (verified with `0x1111...`; fresh absent account reverts `FailedToTransferNative`), which is trivially satisfied by any attacker-controlled existing wallet or deployed contract.
- Lens v3 admin/proxy admin/treasury roles are EOA `0xaAFa...` (treasury, 595.761962802365075435 GHO balance) and rules/actions owner EOA `0xf129...`; these are privileged/off-chain trust assumptions, not unprivileged extraction paths, and are recorded separately. Polygon v2 values (PermissionlessCreator 89,312 MATIC owner-only Safe 2/5; Treasury Safe 3/6 196.609 MATIC + 18,479.945 WMATIC etc.) are not unprivileged-extractable.
- **Recommended fix:** enforce per-payer/per-tx refund accounting and restrict `transferNative` to registered primitives/rules (or route refund only to `msg.sender` of the original primitive call / use a transient `usingNativePaymentHelper` return refund to `msg.sender`); add a reentrancy guard around native sends and a pull-based/accounted refund rather than a public `refundNative(address)` sweep.
