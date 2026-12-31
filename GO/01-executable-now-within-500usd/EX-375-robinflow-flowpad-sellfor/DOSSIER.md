# EXTRACTABLE — RobinFlow / FlowPad synthetic factory `sellFor` missing sender check drains approved holders

## Protocol / chain
- **Protocol:** RobinFlow (Token Locker; queue rank 2480) in linked FlowPad family
- **Chain:** Robinhood Chain (chain ID 4663)
- **Pinned block:** 148650000 (`0x8dc3810`) — hash `0x4a465da5d15a30ea2333c9639a45f4d9773a5f36bf60decfe132aab417876331`, timestamp 1798495915
- **Vulnerability class:** missing `from == msg.sender` authorization in public bonding-curve sell function (arbitrary `transferFrom` with victim allowance)

## Addresses
| Role | Address |
|---|---|
| RobinFlow deployer | `0xbFd1DFfd499AE78a0Ba30115DbBf97435ce0F502` |
| FlowPad helper (created by deployer nonce 98; helper nonce 3 -> factory) | `0xF766C34065b8D6cfC42ee5e6Fe6Fe414a9Ed68CE` |
| Vulnerable FlowPad synthetic factory | `0x7807df63d4f31410aE420fD117b805d43CBe3262` |
| Factory code | size 21728 B, runtime hash `0x7404ff3be79ecaa6b64633fd4cee044c5346d851552a86b2d686ce69dbdc4786` |
| FlowPad v4 fixed-pattern router (contrast) | `0x458B9aD63f1B96A2CCc6a2f0c715cD326352Eac8` (source has `if (from != msg.sender) revert NotOwner()`) |
| FlowPad migrator (helper nonce 2) | `0xfc9b31C92Af3ec5313a56154AA88828129A23DdF` |
| FlowPad v4 launcher/hook family | `0xcA3E46E17E752E49173eE0371A426179a88Cd335` (19 launches) / `0xF875403666f14F8206537b4d028462a726367034` (2 launches) / `0xfc05747994fe39b0D22D1f559D5F4092f934e98f` (0) + hooks |
| Core RobinFlow (negative direct paths) | V1 `0x3068bF...b3caE`, V2 `0x5aa0A7...fBe5`, V3 `0xCc9126...C397`, staking `0x8354db...9305`, airdrops `0xaBbc0b...1afBce`, TCG `0xD96183...480dD` |

The FlowPad factory is in RobinFlow deployer/helper lineage: RobinFlow deployer created helper `0xF766...` at nonce 98; helper nonce 3 created `0x7807...`. Helper getters confirm `factory()=0x7807...`, `hook()=0x3b0e...`, `migrator()=0xfc9b...`. At the pinned block the factory has **20 live synthetic launch tokens** and **135,900,328,829,281,181 wei ETH**.

## Bug
FlowPad factory selector `0x2025a490` is:

```solidity
sellFor(address token, uint256 amount, uint256 minOut, uint256 deadline, address from, address to)
```

The factory checks deadline, `to != 0`, and non-zero amount, but **does not check `from == msg.sender`**. It pulls `amount` of `token` from arbitrary `from` using `token.transferFrom(from, factory, amount)`, executes the bonding-curve sell, and sends the resulting ETH to arbitrary `to`.

The v4 FlowPad router implements the same function with the missing guard:

```solidity
if (from != msg.sender) revert NotOwner();
```

That demonstrates the exact fixed pattern and why the synthetic v3 factory is vulnerable.

## Attack path
1. Any approved holder (`0x1F380...`, `0xB2C5...`, `0x583e...` proven) has granted the factory a max ERC-20 allowance so the factory can sell their tokens.
2. Attacker calls `0x7807...::sellFor(token, holderBalance, 0, type(uint256).max, victimHolder, attackerEOA)`.
3. Factory calls `token.transferFrom(victimHolder, factory, holderBalance)` using the victim's allowance and sells the tokens on the curve.
4. Curve sale proceeds in ETH are sent to `to` = attacker EOA. Victim loses tokens and attacker receives ETH.
5. No owner/role/signature is required; callable by any EOA/contract in one transaction.

## Before / after state (deployed-code fork at block 148650000)
- Factory ETH before: `135,900,328,829,281,181` wei
- Factory ETH after: `128,709,648,069,258,586` wei
- **Attacker ETH gain: `7,190,680,760,022,595` wei** = `0.007190680760022595` ETH
- Per-token proven victim deltas:

| Token | Holder | Tokens sold | Attacker ETH gain (wei) |
|---|---|---:|---:|
| `0x22D2E5...7e7` (FLOWKY) | `0x1F380E...8a55` | 145,056,117,751,061,116,870,414 | 215,622,000,000,000 |
| `0x244986...B65` (CHIMPOW) | `0xB2C523...fA1` | 4,817,184,276,454,186,448,639,629 | 6,858,393,388,960,207 |
| `0x933539...43` (FLOW) | `0x583eF0...B70` | 82,297,455,126,173,399,222,972 | 116,665,371,062,388 |

All three victims had max `uint256` allowance to the factory and exact numbers reconcile: sum of gains `7,190,680,760,022,595` = factory ETH decrease.

## Economics
- WETH/USD from the deployed FlowPad oracle `0x6b296D...` at pin: `1,560.41009621` USD.
- Gross gain: `0.007190680760022595 ETH * 1560.41009621` = **~11.2204 USD**.
- Gas: PoC used 322,697 gas; Robinhood base fee at pin `20,014,000 wei` (0.020014 gwei) => `6,458,457,758,000 wei` = `0.000006458457758 ETH` ≈ **$0.0101**.
- Net: **~$11.21** at pin, positive. Exploit is deterministic and can be repeated for every approved holder; factory still holds `128,709,648,069,258,586 wei` after the three-victim PoC and 20 live launch tokens remain. A 17/20-token holder scan found two max-approved holders in the saved scan plus the third proven individually; more holders may be affected.

## PoC
- Test: `research/campaigns/remaining-defi-categories/waves/wave_50/work/robinflow/fuzz/test/SellFor.t.sol`
- Function: `test_sellFor_unauthorized_from_drainsApprovedHolders()`
- Local log: `research/campaigns/remaining-defi-categories/waves/wave_50/work/robinflow/ci-output/local-poc.log`
- Result: PASS at block 148650000; attacker `0x...1234` gains `7,190,680,760,022,595 wei`; factory ETH `135,900,328,829,281,181 -> 128,709,648,069,258,586`; full balances moved from 3 holders.

```bash
forge test --root research/campaigns/remaining-defi-categories/waves/wave_50/work/robinflow/fuzz   --fork-url "$ROBINHOOD_ARCHIVE_RPC" --fork-block-number 148650000   --match-test test_sellFor_unauthorized_from_drainsApprovedHolders -vv
```

GitHub Actions dispatch via `ci/ci_heavy.sh` failed HTTP 403 API rate limit for the shared token; the PoC was executed locally against deployed code at pinned block using archive state. No mainnet transaction or private key was used.

## Risks / remediation
- **Affected:** any holder of any of the 20 FlowPad synthetic launches on factory `0x7807...` that has granted a non-zero ERC-20 allowance to the factory (common max-approval pattern when selling via the UI). Until revoked, those holder balances can be sold by anyone and ETH proceeds sent to attacker.
- **Immediate mitigation:** holders revoke/set allowance to `0x7807...` to zero; factory/front-end should pause launches/deprecate synthetic factory.
- **Code fix:** add `if (from != msg.sender) revert NotOwner();` (and ideally permit/signature support for delegated sells) as in v4 `FlowPadCurveRouter.sellFor`; or never rely on standing allowance to a shared factory and pull tokens from msg.sender only.
- **Scope note:** exploit is in the FlowPad synthetic v3 factory in RobinFlow deployer/helper lineage, not the core RobinFlow streaming/staking/airdrop/TCG contracts and not the v4 FlowPadCurveRouter (which has the guard). Core RobinFlow direct paths were checked and are negative.
