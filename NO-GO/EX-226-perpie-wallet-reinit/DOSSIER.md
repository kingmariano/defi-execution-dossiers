# PerpieWallet unguarded `initialize(address)` + `gasless` refund — unprivileged takeover and ETH drain

**Target:** Perpie (`perpie`, queue rank 1565, Perps Aggregator, wave 32 agent 9)
**Chain:** Arbitrum One (`chain_id 42161`)
**Primary addresses:**
- `PerpieWallet` proxy (live, value-holding): `0x4d2d89b3cd32ca55e133e739b7435886afdc2e93`
- `PerpieWallet` implementation (`latestImplementation`, verified): `0xE162acce45F3f0aEd6Fee337dA6159900dfF5A07`
- `PerpieFactory` (live, created the proxy): `0x656c1A62f0Ef1907560Bcdb59938E08d770cfE06`
- Source repo: `perpie-io/contracts` (commit `002d7ee`, Arbitrum-only broadcast artifacts)
**Pinned block:** `537258500` (`0xb26775dcb4748d0e4c88075355cef171f9c1b701708407d28a9929a12567beb6`, 2026-12-27 21:54:26 UTC)
**Verdict:** EXTRACTABLE / HIGH. Unprivileged caller can re-initialize the deployed PerpieWallet proxy, become `owner()`, and drain its residual ETH via `executeTransactions`; the wallet also refunds the caller's gas through the `gasless` modifier.

## Bug

Deployed `PerpieWallet` (`0xE162...`, verified source) inherits `Ownable, Initializable, GasFluid, Nonces` but its initializer has **no `initializer` modifier**:

```solidity
function initialize(address owner) external gasless {
    _transferOwnership(owner);
}

function executeTransactions(Transaction[] calldata transactions, bytes[] calldata signatures) external gasless {
    if (transactions.length != signatures.length) revert TxnsSigsLenMiss();
    for (uint256 i; i < transactions.length; i++) {
        Transaction memory transaction = transactions[i];
        bytes memory sig = signatures[i];
        if (!isValidSignature(transaction, sig)) revert InvalidSignature();
        (bool success, bytes memory returnData) = address(transaction.to)
            .call{value: transaction.value}(transaction.callData);
        if (!success) revert TransactionFailed(returnData);
    }
}

function isValidSignature(Transaction memory txn, bytes memory sig) internal returns (bool) {
    (address signer,) = ECDSA.tryRecover(
        keccak256(abi.encodePacked(txn.to, txn.callData, txn.value, _useCheckedNonce(txn.nonce))), sig
    );
    return signer == owner();
}
```

Factory `deploy(owner)` creates a `TransparentUpgradeableProxy` with `salt = bytes32(abi.encodePacked(owner))`, upgrades it to `latestImplementation`, calls `initialize(owner)`, and then changes proxy admin to the proxy itself (factory source in `work/perpie/evidence/contracts/Factory.sol`). Because `initialize` has no one-shot guard, any caller can call it again on every deployed wallet and replace `owner`.

The `gasless` modifier (`src/libs/Gas.sol` at the deployed commit) computes the transaction gas cost (L2 gas + calldata + 2,300 + `ArbSys(0x6C).getCurrentTxL1GasFees()`) and transfers it from the contract to `tx.origin`. Therefore the wallet itself pays the attacker's gas for both `initialize` and `executeTransactions`, and the attacker needs no capital beyond an EOA/relayer balance until refund.

## Exploit path (two Arbitrum transactions)

1. Call `PerpieWallet(0x4d2d...).initialize(attacker)` from `attacker` while wallet balance covers the gas refund. Owner becomes `attacker`; `gasless` refunds the caller's gas from the wallet.
2. Sign `Transaction(to=attacker, callData="", value=wallet.balance - buffer, nonce=1)` with the attacker key over `keccak256(abi.encodePacked(to, callData, value, nonce))` (the message format is plain packed encoding, not EIP-712).
3. Call `executeTransactions([tx], [sig])` from `attacker`. `owner()` is attacker, so the signature is valid; the wallet sends `value` to attacker. `gasless` again refunds the caller's gas from the remaining wallet balance.
4. `initialize` remains callable after the drain, so any later caller can repeat the takeover (the wallet is permanently uninitialized/guard-less).

There is no role, whitelist, KYC, owner check, initializer flag, or callable-set restriction on `initialize`.

## Before / after state at the pin (block 537258500)

| Item | Before / at pin | After PoC exploit |
|---|---|---|
| `owner()` | `0xf8De7f08429D091F3FF2E05d7C20fAE2c588E41c` (already overwritten once) | attacker address |
| `nonce()` | `1` | `2` |
| `WALLET.balance` | `497297518491915` wei (0.0004972975 ETH) | `< 50000000000000` wei (kept only as gas-refund buffer) |
| Attacker ETH | before | `+>440000000000000` wei + gasless refund in fork test |
| Initial deploy owner | `0xf240c7b4e79387713Bfed913FCd3f138E5De23B6` at block 128807018 | — |

**Prior on-chain exploitation already happened (proof of real-world reachability):**
- Wallet created by `PerpieFactory.deploy(0xf240...)` in tx `0x4cf3d19945075bfa39389a769255bb3c59ea5e325ede96445bef12bd23a0eadb` at block `128807018` (`getWallet(0xf240...) = 0x4D2D89B3Cd32CA55E133e739b7435886afDc2e93`), funded `0.005 ETH` by tx `0x5e77c192a26862cf5d58dcf87a2baf3c2d93ddb15871f81390a795c18c62cd78` at block `128806898`.
- At block `536040057` (2026-12-23), address `0xf8De7f08429D091F3FF2E05d7C20fAE2c588E41c` called `initialize(0xf8De...)` in tx `0x3f7faed4c5cc838e43f5a83b2503fc78622405487907909c90f1eb7323ae2a9d`; the receipt logs `OwnershipTransferred(0xf240c7b4..., 0xf8De7f08...)` and an internal call refunding `838215031045` wei to `tx.origin`.
- At block `536040568`, the same address called `executeTransactions` in tx `0xb8cb4d0cf4f609b9057cd63682177fb4129edd00a66b549d7901a666c8756d4a`, transferring `4476768300000000` wei to itself and receiving `1864266477040` wei gasless refund. The wallet has `497297518491915` wei remaining and `initialize` still returns success at the pin (`eth_call` `initialize(address)` → `0x`).

## Economics

- Residual wallet ETH at pin: `497,297,518,491,915` wei = `0.0004972975 ETH`. Using Arbitrum Chainlink ETH/USD `0x639Fe6ab55C921f74e7fac1ee960c0b6293ba612` at block `537258500` (answer `158,287,000,000 / 1e8 = $1,582.87`), residual value ≈ **$0.787**.
- Historical exploit already took `0.0044767683 ETH` (~$7.09) + gasless refunds (`0.000000838 ETH` + `0.000001864 ETH`), so the bug is empirically profitable.
- Net economics for a fresh attacker: the wallet pays the gas refund through `gasless` (`weiSpent` includes intrinsic gas, 2,300 transfer gas, and L1 gas via `getCurrentTxL1GasFees`), so the attacker's out-of-pocket gas is recovered from the wallet; the attacker sends themselves almost all remaining ETH (leaving a small buffer for the final refund), net positive ≈ `0.00044`–`0.00049 ETH` (~$0.70–0.79). No flash loan, bridging, capital lockup, or oracle manipulation is needed.
- Only one PerpieWallet proxy exists (`factory.deploy` was called once); `PerpieFactory` can create more unguarded proxies for any `owner` if its `latestImplementation` remains `0xE162...`, so the flaw affects every proxy created by the live factory. The other live Perpie contracts (`FeesManager` proxy `0xac7B...`, fee modules, callback handler) are not affected by this bug and hold only FeeManager-controlled funds.

## PoC and reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_32/work/perpie/fuzz/test/PerpieFork.t.sol`
- Exploit test: `test_exploit_perpieWallet_reinitialize_and_drain` — forks Arbitrum One at block `537258500`, etches the L1-gas precompile `0x6C` to return zero (documented local model change; real on-chain refunds shown above), calls `initialize(attacker)`, signs and submits `executeTransactions`, asserts owner takeover, nonce increment, >`440000000000000` wei gain to attacker, and that `initialize` can still be called again.
- Deployed-code fuzz / controls (CI run `52178373834`, GitHub Actions, log at `waves/wave_32/work/perpie/ci-artifacts/run-52178373834/audit-ci-w32-perpie-fuzz/ci-run-fuzz.log`): 9/9 tests pass; 5 `testFuzz_*` tests × 1,000 runs = 5,000 runs (FeesManager, fee modules, wallet `executeTransactions` random-signature rejection, callback, factory); `test_deployed_state_at_pin`, `test_feesManager_initialize_reverts`, `test_exploit_perpieWallet_reinitialize_and_drain`, `test_knownPositive_controls` pass. Known-positive mocks (public `withdrawAll` and unguarded `initialize`+`sweep`) drain 0.5/0.25 ETH, proving the assertions detect extraction.
- Reproduce locally (read-only, fork only): `cd research/campaigns/remaining-defi-categories/waves/wave_32/work/perpie/fuzz && forge test --match-test test_exploit_perpieWallet_reinitialize_and_drain -vvv`.

## Risks / caveats

- The wallet already lost its owner role to an earlier unauthorized caller (`0xf8De...`, not the deploy-time owner `0xf240...`); the residual `0.000497 ETH` is still unprivileged-extractable because `initialize` remains unguarded, and future `factory.deploy` wallets inherit the same flaw.
- `PerpieWallet.initialize` is `external gasless`; calling it on a zero-balance proxy reverts in the gasless refund (`weiSpent > address(this).balance`), so the residual value / funded state is what makes the exploit directly realizable today. Sending a small amount first would make any zero-balance proxy exploitable too.
- `PerpieWallet` is an abandoned/legacy Perpie wallet (users later used third-party Biconomy smart accounts with Perpie fee modules); this is still an official deployed Perpie family contract from the live repo/factory and holds value at the pinned block.
- The `FeesManager` proxy and fee modules were audited/fuzzed separately and did not show an unprivileged value path; their findings are in the wave 32 result and evidence.

## Fix

Add OpenZeppelin `initializer` to `PerpieWallet.initialize` (and `_disableInitializers()` in the implementation constructor), or remove the permissionless `gasless` refund path from `initialize`/gate it to the factory/owner. Migrate or drain the existing proxy under controlled upgrade (proxy admin is currently the proxy itself; the owner at pin is the unauthorized takeover address, so incident handling is required).
