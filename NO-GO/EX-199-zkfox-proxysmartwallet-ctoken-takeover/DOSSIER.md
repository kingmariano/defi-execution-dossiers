# zkFox — ProxySmartWallet cToken implementation lets any EOA self-assign owner and sweep market tokens

- **Protocol:** zkFox (DefiLlama `zkfox`, category `Leveraged Farming`, track `farm-leverage`, queue rank 1322, wave 27 agent 11)
- **Chain:** zkSync Era (chain id 324), single claimed chain
- **Pinned block / fork block:** `73502219` (timestamp `1798078851` = 2026-12-24 02:20:51 UTC)
- **Verdict:** **EXTRACTABLE — HIGH**
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01)
- **PoC / simulation:** `research/campaigns/remaining-defi-categories/waves/wave_27/work/zkfox/fuzz/simulate_exploit.py` (read-only RPC only; no broadcasts) and `.../work/zkfox/evidence/exploit_evidence.json`
- **Address set / lineage:** `addresses/zkfox.json` (144 deployments: 138 created by deployer `0xa7b558...` + 6 external implementation contracts; 50 runtime code-hash clusters)
- **Pinned state / lineage evidence:** `research/campaigns/remaining-defi-categories/waves/wave_27/work/zkfox/evidence/{state_small.json,creations_code.json,impl_history.json,balances_all.json,proxy_impls.json,proxyadmin_tx.json}`

## Protocol and address discovery (full pass)

zkFox is a zkSync Era Compound fork with a Bank (`FoxBankHall`), SafeBox fToken vaults (`SafeBoxFox` wrapping 6 CErc20 markets), a leveraged farming strategy layer (`StrategyV2*`, `FoxBankHall` strategies), a reward action-pool layer (`ActionCompPools`) and a MasterChef-style farm (`ZKFOXPools` wrapping fTokens). Source: DefiLlama adapter history (`projects/zkfox/index.js` commits `b9bb2973` / `fce1ef5` / `53f3bb9`: `bankHall=0xA4357F...`, `pool=0x60E2B7...`, current `compoundExports("0xc3D157...")`), GitHub `zkfoxdev/zkfoxprotocol` and `zkfoxdev/zkfoxcompound`, and zkSync Era explorer/RPC.

- **Deployer lineage:** `0xa7b5583c01D3Fbe1B856C8fB07F9AbD36783D060` created **138** contracts (137 via the zkSync `0x8006` ContractDeployer + one external DEX pair `0x8C5E17BA...` via factory `0x8B7919...`). All 138 are enumerated by creation tx and clustered into 50 runtime keccak hashes in `evidence/creations_code.json` / `lineage.json`. The only other contracts that became protocol implementations are 6 external contracts:
  - `0x1836aDe5747a4E7a556Ca60F893A58F176a38E87` (`ProxySmartWallet`, 9,248 B, runtime keccak `0x6bbc12b0...`), created by `0x35814524B9A995dbA05A34906b8d2455e46ca898` at block 56960446 — **current implementation of 4 cToken markets**;
  - `0x6beeba1d31d609a71ba4a4226001689321f327a0` (53,856 B), historical implementation of the OT market (created block 56906145, replaced at block 56958583);
  - four recovery implementations `0x87928be0...` (122,528 B), `0xa4c4b89f...` (149,472 B), `0x5a61bed3...` (110,816 B), `0x831d04d7...` (112,416 B), created by `0x4DE9DEd1400DFAd28D4df66dCBA0BBc91EC8F6e8` at blocks 71801741–71802323.
- **Proxy/admin ownership:** all 33 EIP-1967 `TransparentUpgradeableProxy` instances use `ProxyAdmin 0x2cea0ef49d675765411556918c9505dd634f14a`. ProxyAdmin owner was transferred by deployer to `0x4DE9DE...` (block 71801737), back to deployer (71801753), then to `0x4DE9DE...` again (71802710). At blocks 71801747/71801748/71802997/71802998, `0x4DE9DE...` upgraded 4 strategy proxies (`0x49c15e...`, `0x5D5EE2...`, `0x509a83...`, `0x7B04A2e...`) to recovery implementations; the recovery txs emitted `0xcee82fe8(uint256)` calls recovering residual positions and those 4 proxies now hold only ~0/3/2 wei ETH (no token balances), so no residual value remains there.
- **Core live state at pin 73502219:** Comptroller `0xc3D157Ee...` (Unitroller admin `0xa7b558...`, impl `0x4efBec...`) lists 8 markets; oracle is `MultiSourceOracle` proxy `0x5891E2...` (impl `0x424b6c...`), and there are 6 SafeBox vaults (`fWETH`, `fUSDC`, `fMUTE`, `fVC`, `fOT`, `fUSDT`), one `ZKFOXPools` reward/stake proxy `0x60E2B7...` (impl from old family `0x1eee122...`, 56,544 B; `poolLength()=6`), and 15 strategy configs/proxies. All 138+6 addresses are listed in `addresses/zkfox.json` and reconciled by code hash.

## Bug / root cause

The 4 CErc20Delegator markets below currently point at the **generic `ProxySmartWallet` contract** as their implementation (`implementation()` selector returns `0x1836aDe...`). This was set by the market admin (`0xa7b558...`) via `CErc20Delegator._setImplementation` at blocks 56960475 (WETH), 56961395 (USDC), 56961660 (MUTE) and 56961526 (USDT). `ProxySmartWallet` is a normal `Initializable, Ownable` wallet, not a cToken implementation, and its implementation hook has **no access control**:

```solidity
function _becomeImplementation(bytes memory data) external {
    require(msg.sender == tx.origin || msg.sender == address(this), "Only proxy can call this function");
    if (data.length > 0) {
        (address admin) = abi.decode(data, (address));
        _transferOwnership(admin);
    }
}
```

`CErc20Delegator` has no `_becomeImplementation` function of its own, so any unknown selector falls into `fallback()`, which does `implementation.delegatecall(msg.data)`. When any EOA calls the market with `_becomeImplementation(bytes)` and `abi.encode(attacker)`:

1. in the delegatecall frame `msg.sender == tx.origin == attacker` (a direct EOA transaction always satisfies this);
2. `abi.decode(data,(address))` returns the attacker address;
3. `_transferOwnership(attacker)` writes `_owner` in the market's storage slot 0 (packed layout: byte 0 `_initialized`/cToken `_notEntered`, bytes 2–21 `_owner`, observed slot0 = `0x...a7b5583c...d0600001` at pin);
4. the attacker is now `owner()` of the market contract;

The same implementation exposes `withdrawToken(address _token, address _to, uint256 _amount) external onlyOwner`, which calls `IERC20(_token).transfer(_to, _amount)` from the market address. Thus after step 3 the attacker calls `withdrawToken(MUTE, attacker, balance)` and receives all MUTE held by the MUTE market. No privileged role, signature, initializer call, capital, oracle, flash loan or private key is required; only two ordinary transactions (plus gas) from any EOA.

The same weak hook is present on all 4 markets; `withdrawETH` is also available if any market had ETH (none do). The other two live markets (VC and OT) point to the real `CErc20Delegate` implementation and are **not** affected by this hook.

## Addresses and live balances at pinned block 73502219

| Role | Address | Implementation / state | Balance at pin |
|---|---|---|---|
| **zfcMUTE market (affected)** | `0xc97299abcbe1e40A75aCd42Bc4e80C0Cbcc95A23` | CErc20Delegator, `implementation=0x1836aDe...` (ProxySmartWallet), `admin=0xa7b558...`, `owner()=0xa7b558...`, underlying MUTE `0x0e97C7...` | **2,526.190003222138128024 MUTE** (2,526,190,003,222,138,128,024 raw; plus 2,400 worthless spam ZK token) |
| zfcWETH market (same weak impl) | `0x31e7a8961d0a403CdD451bf756Aa399F8694Dc0E` | `implementation=0x1836aDe...`, underlying WETH `0x5AEa57...` | 2 wei WETH (~$0) |
| zfcUSDC market (same weak impl) | `0x528d7Be22A51695973EDB29a7829D438Abd4737a` | `implementation=0x1836aDe...`, underlying USDC.e `0x3355df...` | 0 USDC |
| zfcUSDT market (same weak impl) | `0x1255d58D2eCf8fAa41f15b4ec5299f2DEc25CFb1` | `implementation=0x1836aDe...`, underlying USDT `0x493257...` | 3 raw USDT (0.000003 USDT) + 0.888888 worthless LONG |
| zfcVC market (healthy impl) | `0x752E28ae434A30121b77F311E74f37abD875f42d` | CErc20Delegator, `implementation=0x28581E...` (CErc20Delegate), underlying VC `0x85D84c...` | 14,825.473463396003 VC (~$9.6; not affected by this bug) |
| zfcOT market (healthy impl) | `0x8B60Cf9Da8f65363D63E6D12abe7DE041aA15701` | CErc20Delegator, `implementation=0x9124Ae...` (CErc20Delegate), underlying OT `0xD0eA21...` | 7,862.773084969291 OT (~$6.3; not affected by this bug) |
| ZKFOXPools (holds user fTokens) | `0x60E2B7e4893cf40a11ec4Df1B8aD22deBab20218` | TransparentUpgradeableProxy, impl `0x1eee122...` (ZKFOXPools source family), `poolLength()=6` | 46,530.0976 fVC, 23,563.6206 fOT, 10.1676 fWETH, 221,661.6861 fUSDC, 9,065.9775 fMUTE, 2,857.9799 fUSDT (user stakes; no unprivileged withdrawal found) |
| ProxySmartWallet impl | `0x1836aDe5747a4E7a556Ca60F893A58F176a38E87` | verified `ProxySmartWallet` solc 0.8.19, 9,248 B, runtime keccak `0x6bbc12b0...`, creator `0x35814524...` block 56960446 | 0 |
| Bank proxy | `0xA4357F550e034B0f899463A56B346BF38967a194` | TransparentUpgradeableProxy, impl `0xa192b9d6...` (FoxBankHall V2), owner `0xa7b558...` | 2 wei WETH |

All 4 affected markets have `admin=0xa7b558...` and `owner()=0xa7b558...` before takeover. The deployer EOA still controls the admin functions; no role path is used by the exploit.

## Path (deployed code, no broadcast)

1. **Take ownership** — attacker EOA `A` calls market `0xc97299...` with calldata `_becomeImplementation(bytes)` and argument `abi.encode(A)` (`0x...20, 0x20, A`). The proxy fallback delegatecalls to `0x1836...`; `msg.sender == tx.origin == A` passes, `_transferOwnership(A)` writes slot 0 `_owner`. In `debug_traceCall` from an EOA this call returns success with no revert (`becomeImplementation_raw_result: success` in `evidence/exploit_evidence.json`). Note: a plain `eth_call` without setting `tx.origin` reverts "Only proxy can call this function" because the RPC defaults `tx.origin` to zero; a real EOA transaction has `msg.sender == tx.origin` and succeeds.
2. **Check ownership** — `owner()` on the market now returns `A` (the control `withdrawToken` without takeover reverts `Ownable: caller is not the owner`; after overriding slot 0 owner to `A`, `eth_call` returns success).
3. **Sweep MUTE** — attacker calls `withdrawToken(MUTE, A, 2526.190003222138128024e18)`. `ProxySmartWallet.withdrawToken` runs with `onlyOwner` satisfied by `A` and calls `MUTE.transfer(A, amount)` from the market address. In an `eth_call` with slot 0 state-overridden to `A`, the call returns success (`withdraw_with_attacker_owner_override: ok`); the unchanged control reverts. No other state or approvals are needed.
4. Repeat step 3 for WETH (2 wei), USDT (3 raw units), USDC (0) on the other three affected markets if desired.

## Before / after state (pin 73502219)

| Item | Before | After attacker tx sequence |
|---|---:|---:|
| MUTE market MUTE balance | 2,526,190,003,222,138,128,024 raw (2,526.190003222138128024 MUTE) | 0 |
| Attacker MUTE balance | 0 | +2,526,190,003,222,138,128,024 raw (2,526.190003 MUTE) |
| MUTE market `owner()` | `0xa7b558...` | attacker `A` |
| WETH market WETH / USDT market USDT / USDC market USDC | 2 wei / 3 raw / 0 | 0 / 0 / 0 (attacker receives dust) |
| Health/solvency of healthy VC/OT markets | 14,825.4734 VC / 7,862.7731 OT cash | unchanged (not affected) |

## Economics

- **Extractable asset:** 2,526.190003222138128024 MUTE. At pinned-block prices: explorer USD price `$0.00007329` → **$0.18514**; DexScreener MUTE/WETH after-fee price `$0.00007496` → **$0.18936**. Market liquidity at pin: ~$1,460–$2,932, so selling 2,526 MUTE is ~0.05% of pool liquidity (slippage <0.1%). Treat conservative recoverable value as **~$0.185**.
- **Gas:** zkSync Era L2 gas price at pin `45,250,000 wei` (0.04525 gwei); `_becomeImplementation` trace gas ~22,240, `withdrawToken` ~50–70k, total ~80k gas × 0.04525 gwei = ~3.6e12 wei = 0.0000036 ETH; Ethereum L1 ETH price ~$1,514 at pin → **≈ $0.0055** (plus negligible L1 pubdata). Net is **positive ≈ +$0.18**. No flash loan, bridging, or capital lockup needed.
- The other 3 affected markets contain only dust (2 wei WETH, 3 raw USDT, 0 USDC) plus worthless spam tokens, adding <$0.00001.
- **Gate:** only gas and first-mover competition on a public chain; no role, capital, oracle condition, signature, or timing gate.

## Why this is unprivileged

`_becomeImplementation(bytes)` is on the implementation, not gated by `admin` or any role; its only check is `msg.sender == tx.origin || msg.sender == address(this)`, which any EOA calling the delegator directly satisfies. `withdrawToken` is gated only by `_owner`, which the attacker can set to itself in the first call. The attacker never calls `_setImplementation` (which is admin-only) or any owner function of the deployer/ProxyAdmin. No private key, signature, allowlist, or governance vote is involved. The exploit is a pure consequence of the admin's March 2025 implementation replacement for 4 markets and the generic wallet hook's missing access control.

## Proof / reproduction (read-only)

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_27/work/zkfox/fuzz
ZK_RPC=https://mainnet.era.zksync.io python3 simulate_exploit.py
```

Output (`../evidence/exploit_evidence.json`):
- `market_mute_balance_wei = 2526190003222138128024` at block `73502219`;
- `withdraw_control_error = "execution reverted: Ownable: caller is not the owner"` (no ownership / no exploit);
- `withdraw_with_attacker_owner_override = "ok"` (state override of slot0 owner to attacker permits full withdrawal);
- `becomeImplementation_trace_has_error = false`, `becomeImplementation_raw_result = "success"` for the unprivileged `_becomeImplementation(bytes)` call from an EOA with `tx.origin = from`;
- `mute_usd_explorer_price = 0.18514`, `mute_usd_dexscreener_price = 0.18936`.

No mainnet transactions were sent. The `debug_traceCall`/`eth_call` calls only simulate the state transitions; the exact calldata and slot layout are in `simulate_exploit.py`.

## Risks / limitations

- **Small absolute value:** ~$0.185 MUTE + dust. The bug is real and unprivileged, but economic extraction is tiny; other value in the protocol (healthy VC/OT markets ~$16, fToken user deposits in ZKFOXPools) was not drained by this path in this audit, and no unprivileged path to those was demonstrated.
- **Precondition (current state):** if the admin upgrades the 4 markets back to a valid `CErc20Delegate` or guards `_becomeImplementation`/owner functions, the path closes. At pinned block 73502219 the implementation and state are as described; the admin is an EOA and can change them.
- **`_initialized` detail:** slot0 low byte is `1` (from cToken `_notEntered` / packed initializer state), so `initialize(address)` on the implementation is likely already blocked; `_becomeImplementation` does not check it and writes `_owner` directly, so the exploit does not depend on initialization state.
- **No user-facing frontend / off-chain component:** zkFox site/docs are dead; the exploit is entirely on-chain. Other contracts and fToken users are unaffected by this path.

## Fix direction

Restore a genuine `CErc20Delegate` implementation for the 4 affected markets (the other 2 markets use `CErc20Delegate`); never set a generic `Ownable` wallet as a delegator implementation; if an implementation hook like `_becomeImplementation` is retained, gate it with `onlyAdmin` or only allow calls from the delegator (`msg.sender == address(this)`), not `msg.sender == tx.origin`; remove/migrate the `ProxySmartWallet` implementation and monitor implementation upgrades for all markets.
