# EISEN Finance — Unprivileged sweep of residual native/ERC20 balances held by EisenDiamond routers

**Protocol:** EISEN Finance (`eisen-finance`, queue rank 1471, wave 30 agent 12, DEX Aggregator / `aggregators`)
**Verdict:** **EXTRACTABLE — HIGH**
**Primary chain / pinned block:** Monad block **133519677** (plus BSC block 141171593, Soneium block 32480131, Mode block 48963715; all residual balances checked across 23 readable chains)
**PoC harness:** `waves/wave_30/work/eisen-finance/fuzz/test/EisenSweep.t.sol` (Foundry fork tests)
**Execution traces / evidence:** `waves/wave_30/work/eisen-finance/evidence/` (`eisen_pin_snapshot.json`, `chain_code_balances.json`, `eisen_all_token_balances.json`, `approved_contracts_base.txt`, `approved_monad.txt`, `base_facets_selectors.json`, `facet_src/`, `decomp_*`) and `/tmp/eisen_*_trace.log` copies in `evidence/traces/`.

## 1. Affected deployments

EISEN Finance's production router is an EIP-2535 diamond (`EisenDiamond` / LiFi-derived feature set plus custom UniV2/UniV3/Referrer facets). The explicit per-chain routers are the 24 fee-collector/router addresses in DefiLlama's `aggregators/eisen/index.ts` (same CREATE2-deterministic addresses where the deployer used the same salt; 23 chains have live verified bytecode; Blast is dead/unreadable — all RPC/explorer endpoints fail and protocol TVL is $0; candidate adapter address `0xd57Ed7F46D64Ec7b6f04E4A8409D88C55Ef8AA3b` excluded per dead-chain policy).

| Chain | Chain ID | EisenDiamond router | Code size (verified) | Current owner |
|---|---:|---|---:|---|
| Monad | 143 | `0x787C474B8A86354D0f5F19FB599a5FC7662A265f` | 935 | `0x6e9Ad191A8D2480CCd3D19727d28619fDAbaD27A` (EOA) |
| BSC | 56 | `0xf1afD3bbEeFE61042b2B29F42d65F71ac5bC881e` | 935 | `0x6e9Ad191A8D2480CCd3D19727d28619fDAbaD27A` |
| Soneium | 1868 | `0x7E36665858D17FD1CbFd4Fd464d2a3Da49aa3B9d` | 935 | `0x6e9Ad191A8D2480CCd3D19727d28619fDAbaD27A` |
| Mode | 34443 | `0x37Cb37b752DBDcd08A872e7dfec256A216C7144C` | 935 | `0x6e9Ad191A8D2480CCd3D19727d28619fDAbaD27A` |
| (23 readable chains total) | — | see `addresses/eisen-finance.json` | 935 / 14,688 (Abstract) | same owner except Cronos/Bitlayer (`0xdaf87a...`) |

Lineage: deployer EOA `0xdaf87a186345f26d107d000fad351e79ff696d2c` (creator of Arbitrum diamond tx `0x3df3c8b4cbe23cb8a0882822f828e897a36cef40deb839333743dc72b644f133`, nonce 135); minimal 8-byte deterministic deployer `0x6402061bacd613f632c19ed174bc4b3a00aa38e5` (runtime `0x363d3d37363d34f0`); Base facets include WithdrawFacet, UniV2Facet, an unverified 21-selector V3/Algebra facet, Curve/GMX/Velodrome/Aave/Compound/Executor/MergeExecutor/Referrer facets (27 Base facets; 11 runtime keccak clusters across chains). Full set and code hashes in `addresses/eisen-finance.json`.

## 2. Bug

Three public, unguarded value-out paths in the custom EISEN facet code (verified on Base/Etherscan; same selector installed on all read chains):

1. **`WithdrawFacet.wrapETH(uint256 amountIn, Recipient recipient)`** (selector `0x295f8433`) has **no access control** (`WithdrawFacet.sol` verified source). `LibPayments.wrapETH` treats `CONTRACT_BALANCE = 0x8000…0000` as “wrap `address(this).balance`”:

   ```solidity
   function wrapETH(uint256 amountIn, Recipient recipient) public payable {
       amountOut = amountIn;
       inputToken = Constants.ETH_ADDRESS;
       outputToken = LibPayments.WETH();
       LibPayments.wrapETH(recipient.map(), amountIn);
   }
   ```

   `recipient.map()` returns any non-sentinel address unchanged. Calling `wrapETH(CONTRACT_BALANCE, attacker)` wraps the diamond's entire native balance into WETH9 (`IWETH9.deposit{value: address(this).balance}()`) and transfers the WETH to the attacker. Verified on Monad: `cast call` trace shows `WMON.deposit{value: 21,591,556,957,863,475}` and `Transfer(diamond → 0xdead, 21,591,556,957,863,475)`.

2. **`WithdrawFacet.unwrapETH(uint256 amountIn, Recipient recipient, Payer payer)`** (selector `0xd33ee2a4`) is public. `Payer` sentinel `address(2)` maps to `address(this)`; `LibPayments.permit2TransferFrom(WETH, address(this), address(this), amountIn)` returns early because `from == to`, then `unwrapWETH9(recipient, amountIn)` checks the diamond's WETH balance, calls `WETH.withdraw(amountIn)` and sends the native asset to the caller-supplied recipient. Any caller can drain the diamond's WETH balance (Taiko, Soneium, Mode, etc.) to themselves.

3. **Public swap facets accept the `ADDRESS_THIS` payer sentinel and spend the diamond's own ERC20 balance.** `uniV2SwapExactInput(uint256,address,address[],address,address)` (selector `0x53e9d16c`, verified UniV2Facet), `uniswapV3SwapExactInput` (selector `0x707ea9bd`, facet `0x2a42…`/chain equivalents), `algebraSwapExactInput`, `curveSwapExactInput`, `gmxSwapExactInput`, `velodromeSwapExactInput`, `mergeSwaps` etc. all call `payer.payerMap()`, where the allowed sentinels are `address(1) = msg.sender` and `address(2) = address(this)` (confirmed in decompiled Yul for 0x707ea9bd/0x8e693df5/0x35a23c65/0x71e699c2: comparisons to 1 and 2, error `GenericError(0x26)` otherwise). Passing `payer = address(2)` on a direct public call makes the facet pull `inputToken` from the diamond itself (`payOrPermit2Transfer(inputToken, address(this), pair, amountIn)` → `token.transfer(pair, amountIn)`), swap it, and send output to attacker-controlled `recipient`.

This is not limited to a single asset: the diamond holds stale/residual balances from prior routing/rounding/donations. At the pins below, unprivileged calls sweep them with only gas as cost.

## 3. Path / exploit steps (no role, no signature, no user approval)

1. Read diamond token/native balances at the pin (`balanceOf(diamond)` / `eth_getBalance`).
2. Choose the matching public function:
   - Native: `wrapETH(0x8000…0000, attacker)` (selector `0x295f8433`).
   - WETH/WMON: `unwrapETH(balance, attacker, address(2))` (selector `0xd33ee2a4`).
   - Other ERC20: `uniV2SwapExactInput(balance, address(0), [token, allowlisted factory, outToken], attacker, address(2))` (selector `0x53e9d16c`) or `uniswapV3SwapExactInput(balance, abi.encodePacked(token, factory, fee, outToken), attacker, address(2))` (selector `0x707ea9bd`).
3. Repeat on each chain; no approvals, no flash loan, no capital besides gas. A single arbitrary external account can execute all calls.

## 4. Before / after state at pinned blocks (wei / base units)

| Chain / pin | Asset held by diamond | Before (raw) | Function / output (raw) | Attacker receives |
|---|---|---:|---|---:|
| Monad 133519677 | USDC (6dp) | `64,783` (0.064783 USDC) | `uniV2SwapExactInput` via allowlisted factory `0xafe4d3eb…`, path USDC→WMON | `7,561,207,419,452,572,024` wei WMON (7.561207 WMON) |
| Monad 133519677 | native MON | `21,591,556,957,863,475` wei (0.021591557 MON) | `wrapETH(CONTRACT_BALANCE, attacker)` | `21,591,556,957,863,475` wei WMON |
| BSC 141171593 | USDT (18dp) | `59,609,482,066,915,679` wei (0.059609482 USDT) | `uniV2SwapExactInput` PancakeFactory `0xcA143Ce3…` path USDT→WBNB | `130,181,093,110,906` wei WBNB (0.000130181 WBNB) |
| BSC 141171593 | USDC (18dp) | `1,279,065,938,451,029` wei (0.001279066 USDC) | `uniV2SwapExactInput` PancakeFactory path USDC→WBNB | `2,790,719,453,270` wei WBNB (0.000002791 WBNB) |
| Soneium 32480131 | WETH (18dp) | `3,837,053,739,807` wei (0.0000038371 WETH) | `unwrapETH(balance, attacker, address(2))` | `3,837,053,739,807` wei native ETH (minus gas) |
| Mode 48963715 | WETH (18dp) | `1,691,126,418,997` wei (0.0000016911 WETH) | `unwrapETH(balance, attacker, address(2))` | `1,691,126,418,997` wei native ETH (minus gas) |

Additional non-zero residuals found and recorded (gas-negative or marginal at current gas prices, so excluded from positive net): Arbitrum ARB `38,432,984,069,017,504` wei → WETH `2,665,155,912,707` wei (~$0.0041 vs ~$0.0046 L2 gas at 20,016,000 wei gas price); Taiko WETH `9,757,331,398,575` wei (~$0.015, unwrap gas ~$0.013–0.021), Taiko TAIKO `74,943,225,291,515,056` wei → WETH `2,181,907,815,829` wei (~$0.0034 vs ~$0.03 gas), Taiko USDC 0.019213 USDC → WETH `12,502,463,474,794` wei (~$0.0193 vs ~$0.033 gas); Scroll USDT 1,528 raw / USDC 31 raw; dust on Base/Linea/Mantle/Hemi/Core/Plume. Full list `eisen_all_token_balances.json`.

## 5. Economics (priced 2026-12-24, DefiLlama coins API)

Prices: WMON `$0.008535967`, MON `$0.008520063`, WBNB/BNB `$457.266663`, WETH/ETH `$1,545.896930`, ARB `$0.1069`, TAIKO `$0.0455269`, USDT `$0.99884`.

| Item | Gross USD |
|---|---:|
| Monad USDC→7.561207 WMON | $0.064542 |
| Monad native 0.0215916 MON (wrapped) | $0.000184 |
| BSC USDT→0.000130181 WBNB | $0.059527 |
| BSC USDC→0.000002791 WBNB | $0.001276 |
| Soneium WETH unwrap | $0.005932 |
| Mode WETH unwrap | $0.002614 |
| **Gross total** | **$0.134076** |

Gas (eth_estimateGas at current state, gas price at pin):
- BSC USDT 120,546 gas × 50,000,000 wei = 6.0273e12 wei = **$0.002756**; BSC USDC 129,484 × 50M = **$0.002960**.
- Monad USDC 229,799 × 102,000,000,000 wei = 0.0234395 MON = **$0.000200**; Monad wrapETH 93,972 × 102e9 = 0.0095851 MON = **$0.000082**.
- Soneium unwrapETH 57,076 × 13,000,000 wei = 7.42e11 wei = **$0.001147**.
- Mode unwrapETH 56,880 × 1,000,252 wei = 5.69e10 wei = **$0.000088**.
- **Total gas ≈ $0.007233**; **net after gas = $0.126843** (positive). No flash-loan fee, no bridging, no capital lockup; one tx per asset/chain. Break-even would require gas to rise ~18.5× or residual balance to be swept first. Monad alone ($0.0647 gross vs ~$0.00028 gas) and BSC alone ($0.0608 gross vs ~$0.0057 gas) independently exceed gas.

## 6. Risks / caveats

- Value is small residual dust (~$0.13 net), comparable to other dust-sweep extractables (1delta, Bebop settlement); it qualifies because execution is permissionless, deterministic, and net-positive after gas.
- Balances are live, mutable, one-shot: another sweeper or future flows can change them; the pinned before/after states and call traces prove current value.
- No user principal or user approvals are at risk: the balances are the router diamond's own residual holdings. The owner is an EOA (`0x6e9Ad…` / `0xdaf87…`) and can upgrade facets (centralization trust, not used by this path).
- Blast was excluded under the dead-chain policy (all endpoints fail, TVL $0); no claim about Blast.
- Read-only: no mainnet broadcast, no private keys, no fund-moving tx. Proof is `eth_call`/`eth_call --trace` against live state and Foundry fork tests.

## 7. Reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_30/work/eisen-finance/fuzz
flock /tmp/phase6-heavy-2.lock -c 'forge test --no-match-test testFuzz -vv'
# or single tests:
forge test --match-test test_Monad_uniV2_sweep_USDC_to_WMON_and_wrapETH -vv
forge test --match-test test_BSC_uniV2_sweep_USDT_and_USDC -vv
forge test --match-test test_Soneium_unwrapWETH -vv
forge test --match-test test_Mode_unwrapWETH -vv
```

Deterministic `cast call --trace` reproductions (latest-state, no tx broadcast):
- BSC USDT swap trace: `Transfer(USDT diamond → pair 59,609,482,066,915,679)`, `Transfer(WBNB pair → 0xdead 130,191,996,776,313)` (latest block; pinned block 141171593 gives `130,181,093,110,906`).
- Monad USDC swap trace: `Transfer(USDC diamond → pair 64,783)`, `Transfer(WMON pair → 0xdead 7,561,207,419,452,572,024)`; Monad wrapETH trace: `WMON.deposit{value: 21,591,556,957,863,475}`, `Transfer(WMON diamond → 0xdead 21,591,556,957,863,475)`.
- Taiko unwrapETH trace: `WETH.withdraw(9,757,331,398,575)` to caller recipient.

## 8. Falsifier

If at the pinned blocks the diamond balances listed above are zero/swept, or gas cost exceeds each item's value at execution, or `wrapETH`/`unwrapETH` is access-gated, or `Payer=address(2)` reverts in the deployed facet bytecode, then this extraction is not realizable. Exact observation that would overturn: a read of `balanceOf`/`eth_getBalance` at the pinned block showing zero (or value below gas), or a successful `wrapETH`/`unwrapETH`/`uniV2SwapExactInput` call reverting with `UN_AUTHORIZED`/`INVALID_PARAMS` on the verified selector.
