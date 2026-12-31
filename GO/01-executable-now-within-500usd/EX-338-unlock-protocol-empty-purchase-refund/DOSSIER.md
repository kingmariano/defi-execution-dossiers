# Unlock Protocol — Empty-array `purchase()` gas-refund drain (PublicLock V14/V15)

**Campaign:** remaining-defi-categories · **Wave/agent:** 45/25 · **Category/track:** Payments / `payments-fintech`
**Verdict:** `EXTRACTABLE` · **Confidence:** HIGH · **No EX number assigned** (parent assigns EX IDs)
**Primary chain:** Gnosis (chain id 100) · **Pinned block:** 50,000,000 (`0xabbdc4f910fd403a7d2ec237c1946dd6cf05157f03bed313b377171d77d6faa8`, timestamp 1798353300, gasLimit 17,000,000)

## 1. Target and deployed address set

Unlock Protocol is a non-custodial membership/subscription protocol. The core `Unlock` contract is the factory; each `createLock` call deploys a `PublicLock` proxy whose EIP-1967 implementation is recorded in `Unlock.publicLockImpls(version)`. `PublicLock` handles key purchases, extensions, transfers, sharing, cancellations and optional gas refunds.

Complete 13-chain discovery is in `addresses/unlock-protocol.json`; evidence is in `research/campaigns/remaining-defi-categories/waves/wave_45/work/unlock-protocol/evidence/` (`pinned_state.json`, `lineage.json`). Summary:

- 13 chains covered: Ethereum, Optimism, BSC, Gnosis, Polygon, Base, Arbitrum, Celo, Avalanche, Linea, Polygon zkEVM, ZKsync Era, Scroll.
- 13 current Unlock proxies + per-chain Unlock implementations, `publicLockImpls` versions 9–15, previous deployments on Ethereum/BSC/Gnosis/Polygon.
- Two mainnet deployer EOAs (`0x81a662...`: 114 txs / 25 creations; `0x33ab07...`: 334 txs / 23 creations) enumerated by Etherscan V2 txlist and clustered by runtime code hash; per-chain creators identified where explorer API allowed (Polygon `0xe5cd62...`, Linea `0x246a13...`, Arbitrum/Celo `0x81a662...`).
- 37,952 locks indexed on 11 Unlock subgraph chains (24,597 v14, 4,131 v13, 1,615 v15, 3,832 v12, etc.; Polygon zkEVM and ZKsync Era are not subgraph-indexed). Per-chain counts and sample lock proxy code hashes are in `lineage.json`.
- **Base is compromised** (2026-12-01 governance incident, DefiLlama hacks: ~$19,196 reported loss; malicious proposal granted attacker `0xbFb24cC7fF41b42C371f42e299bFa7Ba0394Bc18` ownership of ProxyAdmins; Base Unlock owner is now the attacker and the proxy implementation is attacker-replaced `0xa57b46433ba584e15d22b1352572cfd0e192206d`, code hash `0x25150c...`, 1719B). Base is excluded from the primary finding; treat Base locks as compromised.

### Primary affected live lock (Gnosis block 50,000,000)

| Field | Value |
|---|---|
| Lock proxy | `0x3448aA0B400d7BBbbc42B8be7063c46592C4aa19` |
| Name / symbol | `TBS DAO Pass` / `TBS PASS` |
| Proxy runtime | 2,188B, keccak `0x8b3d2eb09dbcf4d80c6afc06ba1a187bbe688683bfb60ab2f5d9f1f75e508e2f` |
| EIP-1967 implementation | `0xEAD6D1877452383AB5F74C689B6C3d0538FD3008` (PublicLock V14, 24,331B, keccak `0xcb81169c850c520b2dd83ec9785d090c416ff8002aac5448e0f8b93b1fdb5d0f`) |
| Proxy admin | `0x2f1d0bdfe94a672f8fd74c91cc4d9392081b307a` (owner = Unlock Gnosis `0x1bc53f4303c711cc693F6Ec3477B83703DcB317f`) |
| Lock owner | `0xc2fB4B3EA53E10c88D193E709A81C4dc7aEC902e` |
| Unlock Gnosis | `0x1bc53f4303c711cc693F6Ec3477B83703DcB317f` (unlockVersion 14, publicLockLatestVersion 15, owner 0xF5C28...3534, impl 0xed95...) |
| Payment token | `0xa555d5344f6fb6c65da19e403cb4c1ec4a1a5ee3` = Breadchain Stablecoin `BREAD` (18 decimals) |
| `keyPrice` | `100 * 10^18` BREAD |
| `gasRefundValue` | `1 * 10^18` BREAD |
| `publicLockVersion` / `schemaVersion` | 14 / 14 |
| `expirationDuration` | 31,536,000s |
| `totalSupply` (keys) | 4 |
| `maxNumberOfKeys` | `type(uint256).max` |
| Lock BREAD balance **before** (pin) | **98,000,000,000,000,000,000 raw = 98 BREAD** |
| Attacker BREAD balance before | 0 |
| BREAD price (DefiLlama at audit) | `$0.9999991184488779` |

## 2. Bug

`PublicLock` V14 `purchase(uint256[],address[],address[],address[],bytes[])` (`PublicLockV14.sol` lines 4489–4572; V15 `purchase(PurchaseArgs[])` lines 4664–4726) checks array lengths and max supply, loops over `_recipients`, then unconditionally executes:

```solidity
// transfer the ERC20 tokens
_transferValue(msg.sender, totalPriceToPay);
// pay protocol
_payProtocol(totalPriceToPay);
// refund gas
_refundGas();
```

There is **no check that `_recipients.length > 0`** and no check that a purchase actually happened. With empty arrays, `totalPriceToPay = 0`, the key loop does not run, and `_transferValue(msg.sender, 0)` performs a `transferFrom(msg.sender, lock, 0)` (succeeds with zero balance/allowance on BREAD). `_payProtocol(0)` moves nothing. `_refundGas()` then runs:

```solidity
function _refundGas() internal {
    if (_gasRefundValue != 0) {
        _transfer(tokenAddress, payable(msg.sender), _gasRefundValue);
        emit GasRefunded(msg.sender, _gasRefundValue, tokenAddress);
    }
}
```

So every empty-array `purchase([],[],[],[],[])` pays `_gasRefundValue` from the lock's own token balance to `msg.sender` without requiring a key purchase, payment, approval or role. Repeated calls drain the lock's entire `_gasRefundValue`-eligible token balance. The same logic is present in V15 (`_refundGas` at `PublicLockV15.sol` line 4900; empty `PurchaseArgs[]` skips the loop and reaches `_refundGas()` after zero transfers). V13/V14 witnesses on other chains are consistent with the same family.

## 3. Exact before/after state and economics

`work/unlock-protocol/test/UnlockPoC.t.sol` forks Gnosis at block 50,000,000 and, from an unprivileged contract `UnlockPoC` (no BREAD, no approval, no lock role), executes 98 empty `purchase([],[],[],[],[])` calls in one transaction.

| Step | Lock BREAD balance | Attacker BREAD balance | Notes |
|---|---:|---:|---|
| Before (block 50,000,000) | `98,000,000,000,000,000,000` (98 BREAD) | `0` | `balanceOf(lock)=98e18`, `gasRefundValue=1e18`, `keyPrice=100e18`, totalSupply=4 |
| Call 1 | `97e18` | `1e18` | empty arrays; `transferFrom(...,0)` succeeds; `_refundGas` pays 1 BREAD |
| Call 98 | `0` | `98e18` | lock drained |
| Call 99 | reverts | `98e18` | transfer of 1 BREAD from empty lock fails; test asserts revert |

- **Gross gain:** 98 BREAD = **$97.9999136** at the DefiLlama BREAD price above.
- **Cost:** only gas. At the pin, block gasLimit is 17,000,000; the Foundry PoC consumed **12,297,244 gas** for the entire test (98 calls + assertions + 99th-call revert), under the block limit. Gnosis baseFee at pin is 15 wei and observed gas price 25 wei; even at a conservative 1 gwei, 12.3M gas costs 0.0123 xDAI (~$0.012), so **net ≈ $97.99**. No flash loan, capital lockup, bridging or BREAD purchase is required.
- **PoC CI result:** `forge test --fork-url https://rpc.gnosischain.com --fork-block-number 50000000 --match-test testExploitEmptyPurchaseDrainsGasRefund -vvv` — **PASS** in GitHub Actions CI run **52317554663** (`work/unlock-protocol/ci-artifacts/run-52317554663/audit-ci-w45-unlock-protocol-poc/ci-run-poc.log`). Test asserts lock version/schema 14, `gasRefundValue == 1e18`, token BREAD, lock balance 98e18 before, balance 0 and attacker +98e18 after 98 calls, and revert on 99th call.

### Other live gas-refund candidates (scan context, latest state)

Scanned all locks for non-zero `gasRefundValue` (`unlock_gasrefund_candidates.json`); primary is chosen for ease/profit:

| Chain | Lock | Token | Balance | gasRefundValue per call | Calls to drain | Notes |
|---|---|---|---:|---:|---:|---|
| Gnosis | `0x3448...aa19` TBS DAO Pass | BREAD (v14) | 98 BREAD | 1 BREAD | 98 | **Primary; live at pin; $98** |
| Arbitrum | `0x26d164...738b` Yearly Meal Deal | USDC (v14) | 978.1189 USDC | 0.0011 USDC (1100 raw) | 889,199 | Positive but ~889k calls / high gas; low per-call value |
| Arbitrum | `0x1342b1...0a2a` Monthly Meal Deal | USDC (v13) | 367.2896 USDC | 0.0001 USDC (100 raw) | 3,672,896 | impractical call count |
| BSC | `0x64221c...9a31` Rea | APRIL (v13) | 139.5 APRIL | 10 APRIL | 13 | Token has no DefiLlama price/liquidity evidence; treat unpriced/unrealizable |
| BSC | `0x9e57b4...0ff8` Tall | APRIL (v13) | 73 APRIL | 1 APRIL | 73 | same unpriced APRIL token |
| Base | `0x030e67...a0d5` my onchain subscription base | USDC (v14) | 3.94 USDC | 0.01 USDC | 394 | **Excluded**: Base Unlock governance compromised; treat Base locks compromised |

## 4. Path / PoC / reproduction

1. Use any address (no BREAD, no approval, no key, no role). From a contract or EOA, call the lock proxy with empty arrays:
   `purchase(new uint256[](0), new address[](0), new address[](0), new address[](0), new bytes[](0))`.
2. Each call executes `_transferValue(msg.sender, 0)` (BREAD `transferFrom(...,0)` succeeds), skips key creation, and pays `_gasRefundValue = 1e18` BREAD to `msg.sender`.
3. Repeat 98 times (fits in one block at pin: 12,297,244 gas < 17,000,000 limit), or split across transactions. The 99th call reverts because the lock cannot transfer BREAD it no longer holds.
4. Transfer/sell BREAD if liquidity exists (BREAD is a Gnosis stablecoin; price source DefiLlama $0.9999991184; exit liquidity is the main realization risk to note, not a blocker to the on-chain proof).

**PoC path:** `research/campaigns/remaining-defi-categories/waves/wave_45/work/unlock-protocol/test/UnlockPoC.t.sol`
**CI command/log:** `work/unlock-protocol/ci-artifacts/run-52317554663/audit-ci-w45-unlock-protocol-poc/ci-run-poc.log` (run 52317554663, SUCCESS).
**Open item (non-blocking):** current live state beyond block 50,000,000 could change if the lock owner withdraws BREAD or changes `gasRefundValue`; exploit is valid at the pinned block and requires no privileged role.

## 5. Secondary finding — non-expiring lock `shareKey` + full-price `cancelAndRefund` amplification

Code-level secondary issue in the same `PublicLock` family (V13/V14/V15; not used for the primary PoC):

- `getCancelAndRefundValue()` returns the **entire `keyPrice`** whenever `expirationDuration == type(uint).max` (`PublicLockV14.sol` line 4815), regardless of remaining time.
- `shareKey(address _to, uint _tokenIdFrom, _timeShared)` (line 4934) is callable by the key owner/manager. For a non-expiring key, `timeRemaining = keyExpirationTimestampFor(uint).max - block.timestamp` is huge; sharing a small `_timeShared` deducts time from the source key and creates a new key for `_to` without requiring payment. The source key remains valid (expiration is `type(uint).max` minus a small delta).
- Each newly created key can then be passed to `cancelAndRefund(tokenId)` by its owner/manager; `_cancelAndRefund` transfers `refund = keyPrice` from the lock's token balance to the key owner (`PublicLockV14.sol` lines 4753–4795). Repeating `shareKey` → `cancelAndRefund` mints an unlimited number of full-price refund claims from one non-expiring key (while `maxNumberOfKeys > totalSupply` and lock balance lasts), draining the lock's token balance.

Attack requires a valid source key (owned or managed by attacker) and a non-expiring lock with balance >= `keyPrice` and room below `maxNumberOfKeys`. Scanned non-expiring locks with live balances (`unlock_maxdur_locks.json` / `unlock_candidates_evaluated.json`) include small-value candidates; top non-Base example: Arbitrum USDC lock `0x93c92e0c14a856cd727670d553c70ade471ca0d4` ("The DAO of DAOs", v14) with 500,000 raw USDC = **0.50 USDC** and 1 key; other candidates are sub-$0.50 or native dust (Polygon, Avalanche). Base candidates excluded due compromise. Because the amounts are small and the source-key prerequisite adds friction, treat this as a secondary finding/potential extra EX rather than the primary proof; recommend a dedicated fork PoC before assigning an ID.

## 6. Risks / caveats

- Exit liquidity for BREAD: DefiLlama reports ~$1.00, but on-chain DEX depth may be thin; the exploit is still a concrete on-chain token transfer of $98 face value.
- The owner can withdraw/change `gasRefundValue` or drain the lock before execution; exploit is time-sensitive and valid at pinned block 50,000,000.
- Base chain is compromised by the 2026-12-01 governance attack and must not be used for execution or counted as a reliable target.
- V15 locks share the same empty-purchase `_refundGas` path; locks that set `gasRefundValue = 0` are not affected. Full list of live non-zero gasRefundValue locks is in `unlock_gasrefund_candidates.json`.
- The primary exploit does not require any privileged role; it only relies on the public `purchase` entrypoint and the live lock's token balance.
