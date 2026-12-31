# FlokiFi Locker — unauthenticated `processPayment` drains arbitrary users' live token allowances and pays caller referral share

- **Verdict:** `EXTRACTABLE` — confidence **HIGH**
- **Campaign:** remaining-defi-categories (wave 47, agent 20, queue rank 2338)
- **Track / category:** `prediction-launchpad` / Token Locker
- **Chains:** Binance Smart Chain 56 (primary, live exploit), Base 8453 (same deployed facet runtime, latent)
- **Protocol addresses (BSC):**
  - FlokiFi Locker V3 shared Diamond `0xb8d8701589cE9cecbCEdc8DbDAdff30E987Ee0e8`
  - Vulnerable facet `PaymentModuleFacet` `0xeAcD0F384eFE97BddeB84B267cF44e6bAC6B955C` (runtime 20,634 bytes, keccak `5c32fc6a1c3a79c415edca94c2e2086eec1111e258e7d25e9613703647340835`; identical runtime hash on Base 8453)
  - `PlatformModuleFacet` `0xe03e3357DFc3487f5D1A54cF4aEdc9a8320E61FB`
  - `LockerPaymentModuleFacet` `0xCbE0d313c4fCe01042B1FA35953A949E88f47b99`
  - Locker product id `0xca24942edbff5bd296f8ac7598a3ce2d3800dfe757c5d6b7ff3583a699ed4725` (`keccak256("flokifi.locker")`)
  - Accepted USD token (BSC): USDT `0x55d398326f99059fF775485246999027B3197955` (tokenType USD); accepted ALTCOIN TokenFi `0x4507cEf57C46789eF8d1a19EA45f4216bae2B528`
  - Locker platform treasury `0xE33Ee27a75c31511E7B91fb05e1091dAA626B4D4`, burnToken FLOKI `0xfb5B838b6cfEEdC2873aB27866079AC55363D37E`, `referrerBasisPoints=2500`, `burnBasisPoints=2500`, owner `0xcE6a13955EC32B6B1b7EBe089302b536Ad40aeC3`
  - Services: id 0 ERC20 Token = `50e18` (50 USDT base units, BSC USDT 18 decimals), id 1 ERC721 = `100e18`, id 2 ERC1155 = `100e18`, id 3 Vested = `100e18`.

## Root cause

`PaymentModuleFacet.processPayment(ProcessPaymentInput memory input)` is an **external, role-less** entrypoint exposed on the Diamond (verified source at `work/flokifi-locker/src/bsc_facets/0xeAcD0F384eFE97BddeB84B267cF44e6bAC6B955C/contracts/common/admin/facets/PaymentModuleFacet.sol` lines 128–194):

```solidity
function processPayment(ProcessPaymentInput memory input) external payable override nonReentrant returns (uint256) {
    ...
    IPaymentModule.AcceptedToken memory acceptedToken = ds.acceptedTokenByAddress[input.tokenAddress];
    IPlatformModule.Platform memory platform = IPlatformModule(address(this)).getPlatformById(input.platformId);
    ...
    for (...) { usdPrice += service.usdPrice * input.serviceAmounts[index]; }
    if (input.user == address(this)) return 0;
    if (platform.isDiscountEnabled) {
        uint256 discountBasis = IPricingModule(address(this)).getDiscountPercentageForUser(input.platformId, input.user);
        usdPrice -= (usdPrice * discountBasis) / 10000;
    }
    if (usdPrice == 0) return 0;
    if (acceptedToken.tokenType == USD) {
        IERC20(ds.usdToken).safeTransferFrom(input.user, address(this), usdPrice);   // <-- arbitrary payer
    } else if (ALTCOIN) {
        paymentAmount = _processTokenPayment(acceptedToken, input.user, usdPrice);   // <-- arbitrary payer
    } ...
    (treasuryShare, referrerShare) = _processShare(platform, input.referrer, usdPrice);
}
```

and `_processShare` (lines 330–346) pays `referrerShare = paymentAmount * platform.referrerBasisPoints / 10000` directly to caller-chosen `input.referrer`, while sending the remainder to platform treasury (burn share is swapped/burned). There is **no check that `msg.sender == input.user`**, no signature/authorisation, and no role/processor guard. The intended internal caller `LockerPaymentModuleFacet.processPaymentForLocker` is guarded (`require(msg.sender == address(this))`), but it calls `IPaymentModule(address(this)).processPayment(...)` on the same Diamond, and `processPayment` itself remains callable directly with arbitrary `input.user`, `input.referrer`, `input.services`, `input.serviceAmounts`, and `input.tokenAddress`.

The legacy V2 `PaymentModuleV1` on Ethereum had `onlyRole(PAYMENT_ADMIN_ROLE)` on `processPayment` (line 95 of `work/flokifi-locker/src/payment_module/contracts/locker/payment/PaymentModuleV1.sol`), so this is a V3 access-control regression. `LockerPaymentModuleFacet` (BSC `0xCbE0...`, same code on Base) has the internal call at lines 181–201.

Any attacker can therefore:
1. Choose an existing victim `input.user` who has a live ERC20 approval to the Diamond (normal protocol usage requires approving the Diamond for USDT fees or locked tokens; users may approve max or have a pending approval).
2. Choose `input.tokenAddress = USDT` (accepted USD) or TokenFi (accepted ALTCOIN). `input.platformId = Locker` (or another platform with nonzero `referrerBasisPoints`).
3. Set `input.referrer = attacker`, `input.services=[0]`, `input.serviceAmounts=[k]` so the discounted `usdPrice` fits within the victim's allowance.
4. Call `processPayment` directly. Diamond pulls `usdPrice` from the victim via `safeTransferFrom` and immediately sends 25% (`referrerBasisPoints=2500`) to the attacker; 25% is burned/swapped to FLOKI and 50% goes to the platform treasury.

## Live exploit PoC (BSC mainnet fork at block 142014970)

- **Test:** `research/campaigns/remaining-defi-categories/waves/wave_47/work/flokifi-locker/poc/test/ProcessPaymentPoC.t.sol` → `test_exploit_processPayment()`
- **CI run:** GitHub Actions run `52335571152` (job `poc`, success), artifact `research/campaigns/remaining-defi-categories/waves/wave_47/work/flokifi-locker/ci-artifacts/run-52335571152/`, log `.../ci-output/poc.log`. Fork block recorded in log: **142014970**; gas **813,612**.
- **Victim:** `0x6c7B74f1A4433f37b4605Ef43Fd0765F8b91a0f4`, an actual BSC payer with live USDT allowance `4,999,986,000,000,000,000,000` to the Diamond and a 9,999 bps (99.99%) discount NFT balance.
- **Attacker:** `0x00000000000000000000000000000000000A11cE` (permissionless `processPayment` caller/referrer).
- **Fork setup:** the victim's live allowance is untouched on-chain (queried at fork); because the victim's current USDT balance on mainnet is only `322,622,444,928,701` wei, the PoC transfers 5,000 USDT to the victim from existing BSC holder `0x0E09FaBB73Bd3Ade0a17ECC321fD13a19e81cE82` (a normal `USDT.transfer`, no protocol state modification) so the live allowance can be exercised end-to-end.
- **Call:** `processPayment({platformId: Locker, services:[0], serviceAmounts:[999997], referrer: attacker, user: victim, tokenAddress: USDT})`.
  - Gross service price = `999,997 × 50e18 = 49,999,850e18`; discount 9,999 bps → charged `4,999,985e18` (4,999.985 USDT) ≤ victim allowance.
- **Result (from CI log):**
  - `victim_before = 5,000,000,322,622,444,928,701`; `victim_after = 15,322,622,444,928,701`; **victim_loss = 4,999,985,000,000,000,000,000 wei = 4,999.985 USDT**
  - `attacker_before = 0`; `attacker_after = 1,249,996,250,000,000,000,000 wei` = **1,249.99625 USDT** = exactly 25% referral share
  - `allowance_after = 1,000,000,000,000,000` wei (remaining residual allowance)
  - payment id advanced 439→440; event `PaymentProcessed` emitted; burn share 1,249.99625 USDT swapped to FLOKI at burn address; treasury share 2,499.9925 USDT to `0xE33E...`.
- **Economics:** attacker profit 1,249.99625 USDT on BSC against gas 813,612 (≈ $0.04–0.08 at typical BSC gas prices) with zero capital outlay. Net positive by >$1,200 per drained victim allowance; repeatable per victim allowance.
- **Reproduction (CI command):**
  ```
  bash ci/ci_heavy.sh --wave 47 --slug flokifi-locker --job poc --timeout 20 \
    --command 'cd poc && mkdir -p ../ci-output && forge test --fork-url https://bsc-dataseed.binance.org -vvv | tee ../ci-output/poc.log'
  ```
  (Local quick run: `cd work/flokifi-locker/poc && forge test --fork-url https://bsc-dataseed.binance.org -vvv --use 0.8.26`.)

## Live allowance evidence and impact beyond the PoC

A full scan of `getPaymentById(1..439)` at BSC block ~142,012,112 decoded 439 payments by 126 unique payer addresses. Querying USDT and TokenFi allowances to the Diamond for all 126 payers found **31 addresses with positive live allowances** (e.g. victim `0x6c7B...` 4,999.986 USDT allowance; `0x6c7b74...`; `0x0b39...` 4,999.8 USDT; `0x0752...` 200 USDT; `0xa1ce...` 50 USDT; `0x8bf3...` unlimited TokenFi allowance; etc.). Most allowances are large residual approvals from prior fee payments, while current balances are largely depleted (victim 0.000322 USDT at audit time), which is why the PoC tops the victim up from an existing holder to demonstrate full value transfer. The standing allowance means:
- Any USDT/TokenFi arriving at one of the 31 addresses is immediately drainable up to its allowance (attacker can monitor and sweep next block).
- Every new user who approves the Diamond for a USDT fee or a USDT deposit in the normal flow creates a newly exploitable allowance; an attacker can front-run the user's own `createVault` call after `approve` and consume the approval via `processPayment`, taking 25% of the approve amount and leaving the user's lock failing.
- On Base 8453 the same facet runtime (`PaymentModuleFacet` code hash `5c32fc6a...` identical to BSC) is deployed in the same Diamond with accepted USDC (`0x8335...`), Locker platform `referrerBasisPoints=2500`, burnBasisPoints=2500; a scan of 47 Base payments/18 payers found no current lingering USDC allowances, but the unguarded code path is identical and becomes exploitable whenever any approval exists (e.g., pending or max approval). Streaming/TokenFi ALTCOIN path also applies to accepted token approvals.

## Suggested fix

- Restrict `processPayment` so it cannot be called directly by arbitrary external actors: either move the logic to an internal library/function called only by an authorized processor facet with `msg.sender == address(this)` (mirroring `processPaymentForLocker`'s guard), or add a `PAYMENT_PROCESSOR_ROLE` / `msg.sender == address(this)` gate.
- Additionally validate `input.user` is authenticated for the charge (when relayer/internal calls are legitimately needed, bind `input.user` and `input.referrer` via an internal-only call or a signed/approved intent; never trust caller-supplied `referrer` alongside arbitrary `user`).
- Revoke/deprecate any lingering approvals is a user-side mitigation; protocol-side fix must remove the direct external entrypoint.

## Risks / limitations

- The exploit requires the victim to have granted an ERC20 allowance to the Diamond. This is the protocol's normal fee/deposit flow; 31 live allowances exist on BSC and a fresh approval is front-runnable.
- Current liquid balances behind most lingering BSC allowances are small after prior usage; the demonstrated 4,999.985 USDT extraction relies on funding the victim with USDT from an existing holder on the fork (documented model change of victim balance, not protocol state). The live allowance is real mainnet state.
- Attacker's share is capped at platform `referrerBasisPoints` (2,500 bps = 25% on Locker platform; other configured platforms max 2,500 bps); remaining 75% goes to FLOKI burn (25%) and treasury (50%). Even so, attacker gain is 25% of victim loss with negligible gas.
- Admin/owner roles (`0xcE6a...` / `DEFAULT_ADMIN` / platform owner) are privileged and not claimed as attacker path.
- Legacy V2 `PaymentModuleV1` is role-gated and not affected; the finding is V3 Diamond `PaymentModuleFacet` (BSC and Base).
