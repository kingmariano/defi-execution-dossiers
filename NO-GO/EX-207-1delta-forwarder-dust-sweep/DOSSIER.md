# 1delta — Permissionless CallForwarder `deltaForwardCompose` Sweeps Stranded Balances (EXTRACTABLE, HIGH)

- Protocol: 1delta (DEX Aggregator / margin-trading composer; this finding is in the legacy/current CallForwarder helper family, not the immutable composer logic itself)
- Chains: **Taiko Alethia (chain id 167000, pin block 15,720,602)** and **Mantle (chain id 5000, pin block 104,977,816)**; same old forwarder pattern exists on 29 chains, new forwarder on all 46 readable chains.
- Contracts:
  - Legacy CallForwarder `0xfCa1154C643C32638AEe9a43eeE7f377f515c801` — 4,237-byte runtime, keccak `fe64aeac99c67c4a5d15d96c532f93df0d20c39430c615dbb07dc672269294f4` (same runtime hash on all chains where present; deployed via Create2 factory `0x16c4c980...` per Etherscan source/creation `0xfca1154...` block 23,181,676 on Ethereum). Only public selector is `deltaForwardCompose(bytes)` = `0x6a0c90ff`.
  - Current CallForwarder `0xfCa11b85ac641f1ba215259566d579A45519e506` — 6,548-byte runtime, keccak `7cd800da1ec94661d428ac03b57f25e6f089083b50e7babe22b58a0e774d401e`; also exposes permissionless `deltaForwardCompose(bytes)` (0x6a0c90ff).
- Address set / lineage: `addresses/1delta.json` (316 verified rows: 46 readable EVM chains × composer proxy/impl/admin/forwarder/lite, 7-chain legacy Gen2 diamond family, 1delta-X Rootstock beta contracts, Fuel `one_delta_orders`); `waves/wave_29/work/1delta/evidence/{chain_contract_scan_final.json,legacy_scan.json,multichain_recent_token_balances.json,eth_recent_token_balances.json}`. Both forwarders belong to the same deployer family (`0x999999833d965c275a2c102a4ebf222ca938546f` / CREATE2 factory `0x16c4dc0f662e2becec91fc5e7aeec6a25684698a`); the old forwarder is still deployed on 29 chains, the new one on all 46 readable chains. No approvals are needed.

## Bug

`CallForwarder.deltaForwardCompose(bytes)` has **no access control** (it is intentionally a stateless forwarding helper) and executes the 1delta compose command stream with `callerAddress = msg.sender`. Operation `0x40` (`TRANSFERS`) → transfer op `0x01` (`SWEEP`) calls `AssetTransfers._sweep(currentOffset)` which, with `underlying = address(0)` (native) or any ERC20 address, `config = 0`, `amount = 0`, reads `selfbalance()` / `token.balanceOf(address(this))` and accepts any caller-supplied `receiver`. Thus any EOA/contract can sweep the entire native and ERC20 balance of the forwarder to itself in one call. The contract is documented as holding “no funds and no approvals between transactions” and is not supposed to be an approve target, but in practice users have transferred tokens to it (failed swaps/refunds/dust), and those balances are live.

The exact call data is assembled as repeated 59-byte ops:

```
[0x40][0x01][asset (20 bytes)][receiver (20 bytes)][config=0x00][amount uint128=0]
```

wrapped in `abi.encodeWithSelector(0x6a0c90ff, payload)` (i.e. `deltaForwardCompose(bytes)`). For native use `asset = 0x000...000`; for ERC20 use its address; receiver is the attacker address. No owner signature, flash loan, capital, or protocol role is required (only gas).

The same SWEEP primitive exists on the composer `deltaCompose(bytes)` (`0x17d73091`) as well; at the Ethereum pin the composer held only 1 HEX (`100000000` base units) plus four spam “ERC20” tokens, whose gas cost exceeds their value (see non-realizable note below). The positive-net path is the forwarder balances on Taiko/Mantle.

## Path (unprivileged, PoC)

1. From an arbitrary attacker EOA `0x000000000000000000000000000000000000bEEF`, build the payload with one `SWEEP` op per held asset and receiver = attacker.
2. Call `0xfCa1154C643C32638AEe9a43eeE7f377f515c801.deltaForwardCompose(payload)` on Taiko (sweeps USDC, WETH, M-BTC) and on Mantle (old forwarder sweeps MNT native + USDT; new forwarder sweeps WETH, cmETH, sUSDe).
3. Tokens/native land directly in the attacker EOA; no approval/transferFrom path or callback is involved. The same `eth_call` succeeds at the pinned blocks, and the Foundry fork test `work/1delta/fuzz/test/DustSweep.t.sol` executes the real call and asserts exact balance deltas (`test_TaikoOldForwarderDustSweep`, `test_MantleOldAndNewForwarderDustSweep`).

## Before / after state (pinned blocks; wei/base units)

### Taiko Alethia block 15,720,602 — old forwarder `0xfCa1154...c801`
| Asset | Token address | Balance before (base units) | Human amount | Balance after (forwarder) | Attacker receives |
|---|---|---:|---:|---:|---:|
| USDC (6 dp) | `0x07d83526730c7438048D55A4fc0b850e2aaB6f0b` | `173,915` | 0.173915 USDC | `0` | `173,915` |
| WETH (18 dp) | `0xA51894664A773981C6c112C43ce576f315d5b1B6` | `42,188,298,021,007` | 0.000042188298021007 WETH | `0` | `42,188,298,021,007` |
| M-BTC (18 dp) | `0xf7fB2DF9280eB0a76427Dc3b34761DB8b1441a49` | `17,724,832,930,207` | 0.000017724832930207 M-BTC | `0` | `17,724,832,930,207` |

### Mantle block 104,977,816
| Contract | Asset | Token address | Balance before (base units) | Human amount | Balance after | Attacker receives |
|---|---|---|---:|---:|---:|---:|
| old `0xfCa1154...c801` | MNT native (18 dp) | `0x000...000` | `400,000,000,000,000,000` | 0.4 MNT | `0` | `400,000,000,000,000,000` |
| old `0xfCa1154...c801` | USDT (6 dp) | `0x201EBa5CC46D216Ce6DC03F6a759e8E766e956aE` | `107,075` | 0.107075 USDT | `0` | `107,075` |
| new `0xfCa11b85...e506` | WETH (18 dp) | `0xdEAddEaDdeadDEadDEADDEAddEADDEAddead1111` | `11,504,752,344,717` | 0.000011504752344717 WETH | `0` | `11,504,752,344,717` |
| new `0xfCa11b85...e506` | cmETH (18 dp) | `0xE6829d9a7eE3040e1276Fa75293Bde931859e8fA` | `4,529,655,789,133` | 0.000004529655789133 cmETH | `0` | `4,529,655,789,133` |
| new `0xfCa11b85...e506` | sUSDe (18 dp) | `0x211Cc4DD073734dA055fbF44a2b4667d5E5fE5d2` | `1,311,851,559,205,904` | 0.001311851559205904 sUSDe | `0` | `1,311,851,559,205,904` |

(Other chains inspect-matched: old forwarder holds 0.000001161725732871 ETH on OP ~ $0.0018, new forwarder holds 5 base units WBTC on Arbitrum (~$0.0000024), Polygon old forwarder holds FishW 1,000,000 (6 dp) plus spam dust; these are optional extra dust, not required for economics.)

## Economics

DefiLlama coins API prices at 2026-12-24 ~04:20 UTC: Taiko USDC `$0.999674563`, WETH `$1530.870780`, M-BTC `$47,124.10` (confidence 0.9); Mantle MNT `$0.191886602`, USDT `$0.999058622`, WETH `$1528.904335`, cmETH `$1665.486186`, sUSDe `$1.265101`.

- Taiko gross: `0.173915*0.999674563 + 0.000042188298021007*1530.870780 + 0.000017724832930207*47124.10` = `$0.173858 + $0.064585 + $0.835267` = **$1.073710**.
- Mantle old gross: `0.4*0.191886602 + 0.107075*0.999058622` = `$0.076755 + $0.106974` = **$0.183729**.
- Mantle new gross: `0.000011504752344717*1528.904335 + 0.000004529655789133*1665.486186 + 0.001311851559205904*1.265101` = `$0.017590 + $0.007544 + $0.001660` = **$0.026793**.
- **Total gross = $1.284232.**
- Gas (eth_estimateGas at pins): Taiko 137,244 gas × 144,000,000 wei (0.144 gwei) = 0.000019763136 ETH = **$0.030255**; Mantle old 64,132 gas + new 162,545 gas = 226,677 gas × 50,000,100,000 wei (50.0001 gwei) = 0.0113338726677 MNT = **$0.002175**; one Taiko tx + two Mantle txs gas total **$0.03243**.
- **Net after gas = $1.25180** (positive). Even if the M-BTC price is treated as zero/illiquid, net from USDC+WETH+MNT+USDT+other Mantle tokens is **$0.41651** (positive). Gas price/market moves would need >30× current gas before the M-BTC-inclusive trade turns negative.
- Capital/trigger gate: none; only gas. One-shot sweep of existing balances; balances can change if someone else sweeps first or the contract is upgraded (old forwarder has no upgrade proxy; immutable 4,237-byte runtime; new forwarder likewise immutable code).

## Reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_29/work/1delta/fuzz
forge test --match-test test_TaikoOldForwarderDustSweep -vv
forge test --match-test test_MantleOldAndNewForwarderDustSweep -vv
# or full suite: forge test -vv
```

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_29/work/1delta/fuzz/test/DustSweep.t.sol` (`foundry.toml` solc 0.8.28; no external libs; uses `vm.createSelectFork` to Taiko block 15,720,602 and Mantle block 104,977,816).
- Executed result (2026-12-24 05:07 UTC): **2 passed, 0 failed, 0 skipped in 8.11s**; Taiko call gas used 139,342 (estimate 137,244). Log: `work/1delta/fuzz/evidence_poc.log`.
- Raw eth_call checks at pins: Taiko old forwarder USDC/WETH/M-BTC all return `0x` success for the sweep calldata; Mantle old forwarder native/USDT and new forwarder WETH/cmETH/sUSDe likewise.
- Evidence: `work/1delta/evidence/chain_contract_scan_final.json`, `work/1delta/evidence/eth_recent_token_balances.json`, `work/1delta/evidence/multichain_recent_token_balances.json`, `work/1delta/fuzz/evidence_poc.log`.

## Risks / caveats

- Absolute value is dust (~$1.28 gross / ~$1.25 net); it qualifies because the campaign mandates promoting any positive-net secondary finding to EXTRACTABLE (precedent: EX-23 Hashflow deprecated-router dust). No protocol-owned funds or user approvals are at risk; these are stranded balances on a permissionless helper.
- M-BTC is the largest component (~$0.84, confidence 0.9); excluding it still yields positive net (~$0.42). Token balances are live at the pins; a competing sweeper or a future transfer could change the exact amount, and the path is one-shot.
- The old forwarder is a legacy deployment (docs currently name the new 0xfCa11b85... forwarder via repo `FORWARDER`), but both remain deployed and callable; the old 4237-byte code has identical `deltaForwardCompose(bytes)` and SWEEP semantics. No admin/pause exists on either forwarder.
- Non-realizable residual on Ethereum composer `0x8e24cfc19c6c00c524353cb8816f5f1c2f33c201`: holds 1 HEX (`0x2b591e...`, 1e8 base units) and four 1e76-supply generic spam “ERC20” tokens with no valued liquidity; Ethereum gas exceeds value. Current composer proxies on other chains had no valued token balances in the scanned recent transfer set; this does not affect the positive Taiko/Mantle finding.
- Read-only: no mainnet broadcasts, no private keys, no transactions that move funds; all proof is read-only RPC state + local fork execution.
