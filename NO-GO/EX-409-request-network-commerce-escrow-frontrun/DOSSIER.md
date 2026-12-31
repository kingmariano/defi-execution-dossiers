# Request Network — `ERC20CommerceEscrowWrapper` unbound merchant/operator lets any front-runner steal a payer's authorized USDC

**Protocol:** Request Network (`request-network`) — Developer Tools / `services-tools` track (queue/audit rank 3107, wave 63, agent 5)
**Chain:** Base mainnet (chain ID 8453)
**Pinned snapshot:** Base block **76908532** (2026-12-29); source verified on-chain; wrapper has **zero transactions/events** at snapshot (latent/conditional on a payer's signed authorization)

## Addresses

- **Vulnerable wrapper:** `0x9A73b3774183d07d4a2b585B04982F2Ec672B03b` — `ERC20CommerceEscrowWrapper` v0.1.0, solc `v0.8.9+commit.e5eed63a`, 13,681 B, runtime code hash `0x8db288fc56e06a70f3e51ad256769e4447ed261be1ad8ba856d6e31b31dc6c86` (Etherscan verified source matches RequestNetwork repo `packages/smart-contracts/src/contracts/ERC20CommerceEscrowWrapper.sol` sha256 `8eaf8be6c48ed9e9352d3766136fc7df3369be9918fb7aa60bd9c2323a6a4e2f`; source adapted from PR #1649 merged 2025-11-26). Deployed via Base `RequestDeployer` `0xe7e02e5e94d668c5630959e4791b1977f3b74fcc` by operator EOA `0xab93553aa6a889a5f0a890f6123fbda7890d7417` in tx `0x0ee554f7ec46ce052e403530e6b97f963d5e21cf140a325b09b55687b8fe2c73` at block **39363932** (creation salt `0xdbf1df5784b33854423e4abdc239a4b01f1a7263ba16cc91d5fb303f6ac3ea8a`).
- **Immutable dependency:** `commerceEscrow()` = `0xBdEA0D1bcC5966192B070Fdf62aB4EF5b4420cff` — Coinbase `AuthCaptureEscrow` (solc 0.8.28, code hash `0x06c981228c864c5e6e57b57a98092e5b57557839db5a71c20b9435e687ff4b20`, `tokenStoreImplementation=0xEd411C46508C2acf1D387754Df9cc98D0ef80D08`). Predicted TokenStore for wrapper operator = `0x91996e1D6ca09F51039F9Fbe259AC2A418424162` (no code yet, 0 USDC).
- **Immutable dependency:** `erc20FeeProxy()` = `0x1892196E80C4c17ea5100Da765Ab48c1fE2Fb814` — Request Network `ERC20FeeProxy` (solc 0.8.9, code hash `0xfe7593c88edf3d2c4fbdabb513ce5945efdece6fbc2a2cfe733c4599e231d141`).
- **Collector used by PoC:** `0x992476B9Ee81d52a5BdA0622C333938D0Af0aB26` — Coinbase `Permit2PaymentCollector` (solc 0.8.28, code hash `0xcc32a5c21946c75e402b26c4d777c3be6e62e9e5f1332d7c7c8bd83bd7b5ed24`; `collectorType()=0` Payment; `authCaptureEscrow()=0xBdEA...`; `permit2()=0x000000000022D473030F116dDEE9F6B43aC78BA3`). Coinbase README deployment table confirms the Base address.
- **Token:** Base USDC `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913`; canonical Permit2 `0x000000000022D473030F116dDEE9F6B43aC78BA3`.
- **Current target balances at block 76908532:** wrapper USDC `0`, native `0`; TokenStore code empty / 0 USDC; Blockscout `logs` `[]`, `transactions` `[]`, `token-transfers` `[]` — no live users/pending value yet. The finding is a live, unpatched contract vulnerability whose realization requires a victim's signed Permit2 authorization to exist/submit.

## Bug

`ERC20CommerceEscrowWrapper` lets the caller choose `merchant` and `operator` in `authorizePayment`/`chargePayment`, but the payer's Permit2 signature does not bind either field.

1. `_createPaymentInfo(...)` hardcodes `operator: address(this)`, `receiver: address(this)`, `minFeeBps: 0`, `maxFeeBps: 10000`, `feeReceiver: address(0)`, and `salt: keccak256(paymentReference)`. It never includes `params.merchant` or `params.operator` (`ERC20CommerceEscrowWrapper.sol` lines 322-358).
2. `_executeAuthorization` then calls `_storePaymentData(..., params.merchant, params.operator, ...)`, storing **caller-supplied** `merchant` and `operator` in `payments[paymentReference]` (lines 282-294, 362-390).
3. `AuthCaptureEscrow.getHash(PaymentInfo)` hashes only PaymentInfo fields (which exclude wrapper `merchant`/`operator`); `Permit2PaymentCollector._collectTokens` uses `_getHashPayerAgnostic(paymentInfo)` as the Permit2 nonce and `paymentInfo.payer` as owner, with `token = paymentInfo.token`, `amount = paymentInfo.maxAmount`, `deadline = preApprovalExpiry`. The Permit2 signature (`PermitTransferFrom(TokenPermissions(token,maxAmount), spender=collector, nonce=hash, deadline)`) therefore validates for **any** wrapper `merchant`/`operator` as long as `paymentReference` and PaymentInfo fields are identical.
4. Attacker copies the pending payer's signed `AuthParams`/`ChargeParams` (same `paymentReference`, `payer`, `token`, `amount`, `maxAmount`, expiries, `tokenCollector`, `collectorData`) and replaces `merchant` and `operator` (and `feeReceiver` for charge) with the attacker address. Wrapper stores attacker as merchant/operator; escrow collection succeeds because the PaymentInfo hash is unchanged.
5. For `authorizePayment`, attacker is now `onlyOperator` and calls `capturePayment(ref, amount, feeBps, feeReceiver)`; escrow releases wrapper-receiver funds to wrapper, then `capturePayment` sends the full wrapper token balance via `ERC20FeeProxy.transferFromWithReferenceAndFee` to `payment.merchant` = attacker. For `chargePayment`, the single attacker transaction already calls `_transferToMerchant(params.token, params.merchant, ...)` and sends the victim's tokens straight to the attacker. Victim loses `amount`, intended merchant receives nothing.

The same unbound-parameter issue exists for the other Coinbase collectors (`ERC3009PaymentCollector`, `PreApprovalPaymentCollector`, `SpendPermissionPaymentCollector`): each validates only a signature/preapproval over `PaymentInfo` (payer, token, maxAmount, expiries, salt; wrapper operator/receiver fixed to wrapper), while wrapper merchant/operator remain outside that signed struct. The live PoC proves the `Permit2PaymentCollector` path on real Base mainnet contracts.

## Path / trigger

```
Payer (victim) signs Permit2 PermitTransferFrom for wrapper PaymentInfo
  (payer, USDC, maxAmount, expiries, salt=keccak(paymentReference); spender=Permit2PaymentCollector)
Payer broadcasts wrapper.authorizePayment(params) or wrapper.chargePayment(params)   [pending tx]
Attacker observes calldata in mempool / relayer feed / signed payload
Attacker submits wrapper.chargePayment(params') with:
  same paymentReference/payer/token/amount/maxAmount/expiries/tokenCollector/collectorData,
  merchant = attacker, operator = attacker, feeBps = 0, feeReceiver = attacker
  -> wrapper._createPaymentInfo() hashes identically -> Permit2 payment valid
  -> escrow.charge() pulls victim USDC via Permit2 into wrapper's TokenStore -> wrapper receiver
  -> wrapper._transferToMerchant() approves ERC20FeeProxy and transfers entire balance to attacker
(or for authorizePayment: attacker then calls capturePayment as stored operator and receives via ERC20FeeProxy)
Legitimate transaction later reverts PaymentAlreadyExists / PaymentAlreadyCollected; victim funds gone.
```

## Before / after state (PoC at Base block 76908532)

PoC harness `waves/wave_63/work/request-network/poc/test/CommerceEscrowFrontrun.t.sol` (real Base USDC, canonical Permit2, real `Permit2PaymentCollector`, real `AuthCaptureEscrow`, real deployed wrapper):

- **Deterministic charge front-run (100 USDC):** before payer `1,000,000 USDC` (test deal) / attacker `200` USDC units dust / wrapper `0`; after payer `999,999.9 USDC` (`-100e6`), attacker `+100e6` USDC (`+100.000000 USDC`), wrapper `0`, merchant legitimate `0`. `test_exploit_chargeFrontrunSingleTx` PASS (gas 475,708 incl. test overhead; inner `chargePayment` ≈409,446 gas).
- **Deterministic authorize+capture front-run (100 USDC):** `payments[ref].merchant = 0xBAD`, `payments[ref].operator = 0xBAD` (attacker) after attacker `authorizePayment`; attacker `capturePayment` yields attacker `+100e6` USDC, payer `-100e6`; `test_exploit_frontrunAuthorizationAndSweepToAttacker` PASS.
- **Tiny/dust edge (6 wei):** `test_exploit_tinyAmount6Wei` PASS; attacker gain 6 USDC units, victim loss 6 units.
- **Controls:** `test_control_wrongSignatureReverts` PASS (wrong signer Permit2 signature reverts), `test_control_noValidSignatureReverts` PASS (attacker without payer signature reverts), `test_control_legitimateMerchantPathWorks` PASS (legitimate merchant receives 97.5 USDC + 2.5 USDC fee on 100 USDC; same code path works normally when params are not tampered).
- **Fuzz:** `testFuzz_exploitAnyAmountAndFee(uint256 pct, uint16 feeBps)` PASS **1,000 runs**: 100 discrete payer-balance percentages (10,000–1,000,000 USDC) × feeBps 0–10,000; asserts `payerBefore - payerAfter == amount` and `attackerAfter - attackerBefore == amount` (fee split all to attacker as merchant+feeReceiver). Total 7/7 tests PASS in 9.49s; log `evidence/local_poc_fuzz_1000.log`.

## Economics

- **Attacker capital:** 0 (no flash loan, no deposit, no approval); pays only Base L2 gas. Observed Base gas price at block 76908532 ~`5,000,780 wei` (0.005 gwei); inner `chargePayment` ~409,446 gas → L2 execution cost ~`2.05e12 wei` ETH (~$0.006 at $3,000/ETH) plus small L1 data fee; net positive for any victim payment above gas (USDC 6-decimals; dust threshold well below typical payment amounts).
- **Gross extraction:** full victim-authorized `amount` per payment (e.g. 100 USDC authorization → attacker +100.000000 USDC, victim -100.000000 USDC, legitimate merchant 0). One-shot per `paymentReference`; attacker must win the ordering race / obtain signed payload before legitimate tx lands.
- **Gate:** conditional on a victim signing a wrapper Permit2 payment authorization and broadcasting/relaying `authorizePayment`/`chargePayment` while attacker can front-run (public mempool/relayer/API) — the wrapper currently has zero usage/events and zero USDC balance at pinned block 76908532, so no existing victim or locked funds; this is not a current-state extraction, but the first real payment through the live wrapper is stealable. No admin/privileged path used; wrapper has no pause/upgrade/admin (immutable constructor dependencies), so mitigation requires front-end/contracts fix or redeploy/disable integration.

## Risks / notes

- **Ordering race:** attack requires the attacker's substituted tx to be included before the payer's original tx. Base sequencer ordering is centralized/private-friendly (public mempool leakage is not guaranteed); a malicious relayer/API that receives the signed payload can always submit first, and any public broadcaster leaks the Permit2 signature and `paymentReference`. Even when the legitimate tx lands first, attacker's copy reverts (`PaymentAlreadyExists`/`PaymentAlreadyCollected`), so no DoS/value loss beyond gas for attacker.
- **Collector breadth:** Permit2 path proven; ERC3009/PreApproval/SpendPermission collectors bind only PaymentInfo too, so same unbound merchant/operator flaw applies when a payer uses those collectors with this wrapper.
- **Other Request Network deployments:** 245 verified deployment rows / 109 unique addresses across 19 readable chains (Ethereum/Arbitrum/Optimism/Base/Polygon/BSC/Avalanche/Celo/Gnosis/Fantom/Moonbeam/Boba/Core/Mantle/Sonic/zkSync Era/Ronin/Tron/NEAR); no other wrapper instance exists (only Base `0x9A73...`), 245 rows code-verified; Tombchain excluded as dead/unreadable with TVL $0 (all endpoints failed; see `addresses/missing/request-network.md`). The older payment/escrow proxies were not shown to have this unbound-merchant bug.
- **Affected source lines:** `ERC20CommerceEscrowWrapper.sol`:
  - `authorizePayment` / `_executeAuthorization` lines 250-319 (stores caller `params.merchant`/`params.operator`; calls escrow with PaymentInfo that omits them);
  - `_createPaymentInfo` lines 322-358 (`operator: address(this)`, `receiver: address(this)`, `salt = keccak256(paymentReference)`, no merchant/operator);
  - `capturePayment` lines 439-500 (`onlyOperator(paymentReference)` checks stored caller-chosen operator; distributes all wrapper balance to stored merchant via ERC20FeeProxy);
  - `chargePayment` / `_executeCharge` / `_transferToMerchant` lines 569-695 (single-call path: stores attacker merchant, transfers all tokens to merchant).
  - `Permit2PaymentCollector._collectTokens` source (evidence file `etherscan_permit2_collector_source__src_collectors_Permit2PaymentCollector.sol`): nonce = `_getHashPayerAgnostic(paymentInfo)`; no merchant/operator in signed data.
- **Remediation:** bind the payer's authorization to `merchant` and `operator` (e.g., include them in a wrapper EIP-712 struct signed by payer and checked in `authorizePayment`/`chargePayment`, or derive merchant/operator from the signed PaymentInfo/authorized fields; do not trust caller-supplied `params.merchant`/`params.operator` without a payer signature over them; alternatively require `params.operator == msg.sender` and emit/verify payer-signed merchant binding). Redeploy wrapper and have Request Network SDK/API stop pointing users at the old `0x9A73...` address; wrapper is immutable/no admin, so no on-chain patch is possible without migration.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_63/work/request-network/poc
forge test --match-test "test_exploit|test_control|testFuzz" --fuzz-runs 1000 -vv
# optional paid/alternate fork RPC: BASE_POC_RPC=https://... forge test ...
```

Expected: **7/7 tests PASS** (5 deterministic exploit/control + 1 tiny 6-wei exploit + 1,000-run fuzz), log `waves/wave_63/work/request-network/evidence/local_poc_fuzz_1000.log`. The harness reads `BASE_POC_RPC` or `BASE_RPC`, defaults to `https://base-rpc.publicnode.com`, and pins block `76908532`; it uses `vm.deal` only for the victim payer's test USDC balance and executes against deployed Base mainnet bytecode/state. CI policy attempt (`bash ci/ci_heavy.sh ... --job poc-fuzz`) run `52618534464` ended `startup_failure` with 0 jobs/0 artifacts (platform-wide audit-ci startup failure); local fallback ran under `flock /tmp/phase6-heavy-1.lock`. Read-only: no mainnet broadcasts/private keys.

## Evidence paths

- `waves/wave_63/work/request-network/evidence/pinned_state.json`
- `waves/wave_63/work/request-network/evidence/etherscan_wrapper_source.json`, `ERC20CommerceEscrowWrapper.sol`
- `waves/wave_63/work/request-network/evidence/etherscan_authcaptureescrow_source.json`
- `waves/wave_63/work/request-network/evidence/etherscan_permit2_collector_source.json`
- `waves/wave_63/work/request-network/evidence/etherscan_erc20feeproxy_source.json`
- `waves/wave_63/work/request-network/evidence/wrapper_creation_tx.json`
- `waves/wave_63/work/request-network/evidence/base_blockscout_wrapper_logs_snapshot.txt`, `base_blockscout_wrapper_txs_snapshot.txt`
- `waves/wave_63/work/request-network/evidence/local_poc_fuzz_1000.log`
- `waves/wave_63/work/request-network/poc/test/CommerceEscrowFrontrun.t.sol`
