# Quantum Unit — self-referral fee + unfunded 1%/3s compounding drains the BNB pool

- **Protocol:** Quantum Unit (DefiLlama `Staking Pool`, track `staking-restaking`, queue rank 1166, wave 24 agent 8)
- **Chain:** BNB Smart Chain (chain id 56); single chain, live
- **Pinned block:** `141102848` (`0x8690f00`, hash `0xda3164b423be62c0569f84f4bdbfdf6591ca516de5413ae32e65ce14982679e0`, timestamp `0x6b2c47c5` = 2026-12-23 21:25:25 UTC)
- **Verdict:** **EXTRACTABLE — HIGH**
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_24/work/quantum-unit/fuzz/test/QuantumUnit.t.sol`
- **Evidence logs:** deterministic subset `research/campaigns/remaining-defi-categories/waves/wave_24/work/quantum-unit/evidence/forge_deterministic.log` (6/6 pass) and full suite `.../evidence/forge_full.log` (9/9 pass: 3 fuzz properties x 1,000 runs each + 6 deterministic tests, suite 11.49s)

## Addresses (BSC, all verified)

| Role | Address | Code / evidence |
|---|---|---|
| QuantumUnit staking proxy (UUPS/ERC1967) | `0x81889aeC6fDC400EC9786516c3adC14D59fc361E` | 1,101 B proxy (`0x3699eede...`), impl slot = `0x958c860C0195C0f66FBE46e3Bad2F416964C25e8`; owner `0xf5B00836617791C8426818FED7021239694Aa177` (EOA); token `0x7641...`; creation tx `0x17ae39ea105f9363fae608436a285029bfedd8ee3d20a35835fcc79517c7c6d8` block 32,797,620 |
| QuantumUnit implementation | `0x958c860C0195C0f66FBE46e3Bad2F416964C25e8` | 13,207 B, Sourcify match (solc 0.8.18), source matches GitHub `Quantum-Unit/contracts/contracts/QuantumUnit.sol` and De.Fi audit; creation tx `0xd92c416c...` block 32,797,614; constructor `_disableInitializers()` |
| QU token proxy (ERC1967) | `0x7641a5ea7dFaFe7462936dFA880E456F7E3b5f4d` | 1,101 B proxy, impl slot = `0x5d00d813e452f6De6614Ef77E6f5A60013a5D2AE`; `name()="Quantum Unit"`, `symbol()="QU"`, decimals 18, totalSupply `10,159,365,668,619,999,994` raw (10.159365668619999994 QU); creation tx `0x12dd7ba8...` block 32,797,478 |
| QuantumUnitToken implementation | `0x5d00d813e452f6De6614Ef77E6f5A60013a5D2AE` | 13,891 B, Sourcify match, source matches GitHub `Token.sol`; creation tx `0xf63b6133...` block 32,797,474; `MINTER_ROLE` granted to owner EOA and staking proxy |
| PancakeSwap V2 QU/USDT pair (external market) | `0xC84Ec4b65b7BF2994592D7D3e13D18BEb5CA9e0F` | 14,981 B pair, token0 USDT `0x55d3...`, token1 QU; reserves `96e18` USDT / `3e18` QU (last swap/update timestamp 1,697,920,834 = Oct 2023); created via PancakeSwap V2 Factory `0xcA143Ce...` by owner `addLiquidity` tx `0x5055a24e82921b146067b14e403fef4d388f25bfabc58d25c645e57dc5338833` block 32,806,879 |

All 4 direct creations are from EOA `0xf5B00836617791C8426818FED7021239694Aa177` (nonce 51 at pin; 52-tx history inspected). The DefiLlama adapter lists the QU token `0x7641...` as the protocol address; the value-holding staking contract is `0x81889aec...`, recovered from the historical adapter (`projects/quantum-unit/index.js` commit `0803a5556a5a`, 2023-11-01) and confirmed by the audit (implementation address `0x958c...`). No other value-holding deployment exists (QU/WBNB factory `getPair=0`; the only QU pair holder is `0xC84E...`).

## Pinned state (block 141102848)

| Field | Value |
|---|---:|
| Staking proxy native balance (A) | `49,045,194,336,038,784 wei` = **0.049045194336038784 BNB** |
| QU total supply / owner balance / pair balance | `10.159365668619999994 QU` / `7.075899585939999999 QU` / `3.000000000000000000 QU` |
| `totalInvested` | `3,241,808,032,773,376,320 wei` (3.24180803277337632 BNB) |
| `totalWithdrawn` | `3,187,313,372,399,999,895 wei` (3.187313372399999895 BNB) |
| `totalReferralPaided` | `162,090,401,638,668,815 wei` (0.162090401638668815 BNB) |
| `totalUsers` | 5 |
| `protocolFeePercent` / `refererFeePercent` | `5e16` (5%) / `5e16` (5%) |
| `withdrawFee` | `1e17` (10%) |
| `minInvestSum` / `minWithdrawSum` | `1e16` (0.01 BNB) / `5e15` (0.005 BNB) |
| `tokenReward` | `5e16` (5% of withdrawn sum minted as QU) |
| `interestPerBlock` / `blockEverySecond` | `347222222200` / `3` (≈1% per day compounded every 3 seconds) |
| `compounding(0.01 BNB, 347222222200, 200 days/3s)` | `73,890,535,323,399,014 wei` = 0.073890535323399014 BNB |
| Owner EOA `0xf5b...` | code 0; balance `10,323,879,545,686,741 wei`; nonce 51; DEFAULT_ADMIN_ROLE/MINTER_ROLE/UPGRADER_ROLE on QU, owner/upgrader of staking proxy |

## Bug / root cause

`QuantumUnit` is a HYIP-style BNB deposit contract with **unfunded, unbounded compounding** and **no self-referral check**:

1. **Unfunded promised accrual.** `getBalance(adr)` returns `ABDKMath64x64.mulu(pow(1 + interestPerBlock/1e18, (block.timestamp - lastInvest)/blockEverySecond), users[adr])` (QuantumUnit.sol lines ~65-109 in verified source). `interestPerBlock=347222222200` and `blockEverySecond=3` give ~1.005% per day compounded (~7.39× in 200 days); `users[adr]` is increased only by deposits and compounding, with no yield source, budget, cap, or solvency check. `withdraw(sum)` checks only `getBalance(msg.sender) >= sum` and `sum >= minWithdrawSum`, then sends `sum - 10% fee` from the contract's pooled BNB. The contract has only 0.049 BNB backing 5 users' accounting claims after 3.24 BNB invested / 3.187 BNB already withdrawn — liabilities far exceed assets; payouts are funded by pre-existing depositor BNB.
2. **Referer fee to arbitrary address including self.** `invest(address referer)` computes `refererFee = msg.value * 5%` and executes `referer.call{value: refererFee}("")` with no `referer != msg.sender` or registration check. `invest(attacker)` returns 5% of the deposit immediately to the attacker. The remaining 5% is sent to `owner()`; 90% stays in the contract. This makes the effective deposit fee 5% instead of 10% and shortens break-even.
3. **No funding/solvency invariant.** `withdraw` pays `sum - floor(sum * withdrawFee / 1e18)` via low-level call and only reverts if the contract lacks the BNB (failed call). Because accounting compounds without limit, an attacker who deposits the 0.01 BNB minimum and waits can choose `sum` such that the 90% payout equals the entire contract balance, draining all existing BNB while leaving only a stranded accounting remainder.
4. **QU mint side-effect.** `withdraw` also calls `tokenContract.mint(msg.sender, sum * 5%)` (staking proxy has `MINTER_ROLE` on QU). Minted QU is a small bonus; no protocol price uses QU and the only market is a 96 USDT / 3 QU pair, so QU sale value is negligible (≈$0.10 for the full 200-day path) and contributes no meaningful profit relative to BNB loss/gain.

This is the same unprivileged "promised ROI paid from pre-existing pool" class accepted in this campaign for NoxFund (`EX-20`) and BNBMiner Finance (`EX-101`): no admin role, signature, allowlist, oracle, or upgrade is required for the path; the owner is a separate privileged role that is not used.

## Attack path (deployed bytecode, BSC fork at block 141102848)

1. Attacker EOA `0xA11CE` starts with 10 BNB in the fork test (test bankroll). Call `QuantumUnit(0x81889...).invest{value: 0.01 ether}(attacker)`.
   - `referer == msg.sender` is allowed: attacker immediately receives `0.01 * 5% = 0.0005 BNB` (`500,000,000,000,000 wei`). Owner receives 0.0005 BNB protocol fee. Contract net receives `0.009 BNB`; `users[attacker] = 0.01e18`, `lastInvest[attacker] = block.timestamp`.
2. Warp time forward 200 days (real-world timing gate: attacker waits). `getBalance(attacker)` returns `73,890,535,323,399,014 wei` (0.073890535323399014 BNB).
3. Choose the largest withdrawal `sum` whose 90% payout (`sum - floor(sum * 1e17 / 1e18)`) is `<= address(stakingProxy).balance` (`58,045,194,336,038,784 wei` at this point) and `<= getBalance(attacker)`. Binary search over accounting returns `sum = 64,494,660,373,376,426 wei`; payout = `sum - floor(sum/10) = 58,045,194,336,038,784 wei` = the **entire contract BNB balance**.
4. Call `withdraw(sum)`. Contract sends `58,045,194,336,038,784 wei` to attacker, sets `users[attacker] = 73,890,535,323,399,014 - 64,494,660,373,376,426 = 9,395,874,950,022,588 wei` (stranded, contract now 0 BNB), and mints `sum * 5% = 3,224,733,018,668,821 wei` QU (`0.003224733018668821 QU`) to attacker.
5. Attacker BNB profit: `-10,000,000,000,000,000 (deposit) + 500,000,000,000,000 (referer fee) + 58,045,194,336,038,784 (withdraw payout) = +48,545,194,336,038,784 wei` = **+0.048545194336038784 BNB** on a 0.01 BNB deposit, funded entirely by pre-existing contract BNB. Contract left with `0 wei`.

A faster variant with more capital: deposit `0.1 BNB` with self-referral, wait **60 days** (compounding `getBalance = 0.182211861051643998 BNB`, contract balance = `0.049045194336038784 + 0.09 = 0.139045194336038784 BNB`), withdraw `sum ≈ 0.154494660373376426 BNB` (payout = entire 0.139045194336038784 BNB contract balance); net profit `= 0.005 (referer) + 0.139045194336038784 - 0.1 = 0.044045194336038784 BNB`. The fuzz test `testFuzz_exploit_profit` bounds deposit `[0.01, 0.15] BNB` and wait `[30, 200] days` and asserts positive attacker BNB profit on every run.

## Before / after state (deterministic test, fork block 141102848)

| Item | Before | After exploit |
|---|---:|---:|
| Attacker BNB balance | `10.000000000000000000 BNB` (fork bankroll) | `10.048545194336038784 BNB` (**+0.048545194336038784 BNB**) |
| Staking proxy BNB balance | `0.049045194336038784 BNB` | `0 BNB` |
| Owner EOA BNB gain | — | `+0.0005 BNB` protocol fee from the 0.01 BNB invest |
| `users[attacker]` accounting | `0.01 BNB` then `0.073890535323399014 BNB` after 200d | `0.009395874950022588 BNB` (stranded claim, no BNB left) |
| `totalInvested` | `3,241,808,032,773,376,320 wei` | `+1e16` = `3,251,808,032,773,376,320 wei` |
| `totalWithdrawn` | `3,187,313,372,399,999,895 wei` | `+64,494,660,373,376,426` = `3,251,808,032,773,376,321 wei` |
| QU balance of attacker | 0 QU | `0.003224733018668821 QU` (minted 5% of withdrawn sum) |
| Contract BNB / TVL | 0.049045194336038784 BNB (~$22.30) | 0 BNB |

## Economics

- **BNB price at snapshot:** `$454.7737783211993/BNB` (DefiLlama coins API, 2026-12-23).
- **Deterministic 200-day path:** gross BNB profit `0.048545194336038784 BNB = $22.077` on `0.01 BNB ≈ $4.55` capital locked 200 days. Gas on BSC for 2 transactions is ~0.0001–0.0005 BNB (~$0.05–$0.23), negligible vs $22 profit; net positive after gas. QU minted (`3.22e-3 QU`) has at most ~$0.10 spot value in the 96 USDT / 3 QU pair (not needed for profit).
- **Faster path:** `0.1 BNB` capital locked 60 days yields `0.044045194336038784 BNB = $20.03` net BNB profit. Break-even time with self-referral is ~5.5 days (`0.05 + 0.9*(1.01005)^t > 1` ⇒ `t ≈ 5.4 days`); without self-referral break-even is ~10.5 days (still positive due to 1%/3s compounding). At 30 days the `0.01 BNB` minimum yields `0.00265 BNB` (~$1.21) profit; at any wait ≥6 days the strategy is positive as long as contract balance remains.
- **Gate:** capital lockup + time (`t` days of waiting; no flash loan/oracle/slippage). Trigger: contract has live unclaimed BNB balance `0.049045... BNB` and the attacker is first to withdraw; other users (5 existing depositors) could withdraw first, reducing the pool. The owner EOA can upgrade/patch/withdraw? (owner cannot directly withdraw; but can upgrade implementation to a malicious one) — privileged risk noted below; current code is live and unpatched since deployment (last transaction 2024-01-05; last user withdraw 2023-11-22).
- **Exit from QU:** QU/USDT pair has only 3 QU / 96 USDT total; selling attacker's 0.00322 QU yields <0.11 USDT, so QU is not the profit source and cannot yield a separate immediate arbitrage.

## Why this is unprivileged

- `invest(address referer)` is `public payable` with no role/allowlist; any address can call it with ≥0.01 BNB and choose itself as referer.
- `withdraw(uint256 sum)` is `public` with only accounting/minimum checks; any address with a positive `users[msg.sender]` can call it.
- No owner/admin signature, no CLAIM_ROLE, no pause, no oracle, no keeper. Owner is a separate privileged role (can change fees/interest and upgrade) but is not required at any step.
- The contract is an insolvent Ponzi by design (`totalInvested ≈ 3.24 BNB`, `totalWithdrawn ≈ 3.187 BNB`, remaining balance `0.049 BNB` against 5 users' compounded claims); `withdraw` pays from pooled pre-existing BNB. This matches `STK-01/STK-02/STK-03/STK-07` (unfunded rate accounting, exit-before-loss/depeg, share rounding not applicable) and universal `U-02` solvency / `U-04` exit / `U-11` bad debt.

## PoC / reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_24/work/quantum-unit/fuzz
# local retrying proxy avoids public RPC 429s; or use --fork-url https://bsc-mainnet.public.blastapi.io
python3 ../../rpc_proxy.py 18550 &
forge test --fork-url http://127.0.0.1:18550 --fork-block-number 141102848 \
  --match-contract QuantumUnitForkTest -vv
```

Tests in `test/QuantumUnit.t.sol`:
- `test_pinned_state_and_authority` — impl slot, params, totals, native balance, QU roles/balances, pair reserves.
- `test_exploit_selfReferral_compounding_drain` — deterministic 0.01 BNB / 200-day drain (logs `accounting_after_200d=73890535323399014`, `withdraw_sum=64494660373376426`, `withdraw_payout=58045194336038784`, `profit_wei=48545194336038784`, `contract_left_wei=0`).
- `testFuzz_exploit_profit(depositAmt, waitDays)` — 1,000 runs bounds `[0.01,0.15] BNB`, `[30,200] days`; asserts `attacker.balance > start` every run.
- `testFuzz_immediate_roundtrip_loss(depositAmt)` — 1,000 runs; immediate self-referral deposit+withdraw is always a net BNB loss (≥4% of deposit), proving the timing gate.
- `test_reentrancy_no_profit` — reenters `withdraw` inside the referer callback during `invest`; ends with 0.095 BNB from 0.1 BNB (loss 5%), no extra BNB.
- `test_knownPositiveControl_immediateBonusDetected` — mock paying 10% immediate bonus is detected (+0.01 BNB profit); harness would catch an immediate-profit code bug.
- `test_fee_split_conservation` — owner/referer each receive exactly 5% and contract receives 90%; 30-day accounting > deposit.
- `test_authority_reverts_for_unprivileged` — all owner/role/upgrade/initializer calls revert for attacker; proxy rejects plain BNB transfer (no receive).

## Risks / limitations

- **Timing/capital lockup:** the 200-day deterministic path and 60-day faster path require waiting; if competing depositors withdraw first, the contract's 0.049 BNB balance can be reduced. Even at 30 days 0.01 BNB yields positive BNB (+0.00265 BNB); break-even ~5.5 days with self-referral.
- **Tiny absolute TVL:** current contract holds only `0.049045 BNB` (~$22.30); maximum extraction equals that balance. This is an economically tiny target, like BNBMiner's GooseFarmFinance/secondary contracts, but the mechanism is real and unprivileged.
- **Owner centralization:** owner EOA `0xf5b...` is `owner()` and holds all QU roles/UPGRADER_ROLE; it can upgrade the UUPS implementation, change `interestPerBlock`/fees/token at any time (or add blacklist) and thereby block the path. No such action observed; contract untouched since 2024. This is a privileged mitigation risk, not a reason to waive the current unprivileged path.
- **No external funding/yield:** payouts come solely from existing contract BNB (other users' deposits); the contract is insolvent by design (`totalInvested` 3.24 vs balance 0.049).
- **Fixed-point math:** ABDKMath64x64 `mul`/`mulu` have overflow bounds checks; the exploit uses normal compounding with no overflow (`n=5,760,000` periods yields 7.39×), so no arithmetic wrap is needed.

## Fix direction

Remove fixed-rate unfunded accrual (or fund it from an explicit budget and check `totalAssets >= liabilities` before mint/withdraw); reject `referer == msg.sender` or escrow referral fees; cap/withdraw only pro-rata against actual contract balance; add pause/upgrade only under multisig/timelock with a documented solvency invariant. Not applied (read-only).
