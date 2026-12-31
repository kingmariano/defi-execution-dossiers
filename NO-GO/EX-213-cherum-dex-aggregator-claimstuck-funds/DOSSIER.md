# Cherum — `CherumFanOutRouter.claimStuckFunds` pays any BRIDGED leg from aggregate router balance, allowing unprivileged sweep of stray/returned funds (EXTRACTABLE, HIGH)

- **Protocol:** Cherum DEX Aggregator (DefiLlama parent `parent#cherum`, DEX Aggregator row rank 1447; non-custodial cross-chain fan-out router / same-chain router / claim escrow / payment forwarder family)
- **Chain:** Polygon PoS (chain id `137`), pinned block **`99590660`** (fork timestamp 1798091518). Live target: Polygon `CherumFanOutRouter` `0x925A2EdA850f786fc40BEF6AFb42c2B36631d391` (12,854 bytes, runtime codehash `0x8710a9ec90bb352dd0bb259b3ea56de9762ccfe943d9bf5dcbc6262c2650120c`, identical to the same current deployment on Ethereum/Base/Arbitrum/Optimism/BNB Chain/HyperEVM).
- **Address set / lineage:** `addresses/cherum-dex-aggregator.json` (104 rows: 61 current deployments = 54 contract instances + 7 Safe; 43 documented superseded deployments). Current source: `github.com/cherum-io/contracts` commit `d38b93d` (Solidity 0.8.35, optimizer 500, viaIR, prague); Sourcify `exact_match` for Ethereum FanOutRouter/Receiver/Router/Disperse/Claim/OriginSettler/DepositFactory/DepositForwarder; local forge build matches deployed bytecode exactly for FanOutRouter/Router/Disperse/OriginSettler. Primary deployer `0xf0c56eb79bd7620eedd3f969878b5871be0e2f8d` (Ethereum 17 creates, Polygon 16, Arbitrum 15); payments deployer `0x3f5a20ae4cc44ccd4e3cb14aa18090b77cea9df0` (DepositFactory/Forwarder). Owner of all current configurable contracts and recipient of payments is 2-of-3 Safe `0x3271Bd563cD39cAa67EC8944f2Dc7e67a81543B0`.
- **Value at target pin:** Polygon `CherumFanOutRouter` holds **30,000 USDC base units = 0.03 USDC** (`0x3c499c542cEF5E3811e1192ce70d8cC03d5c3359`, native Polygon USDC) and nothing else in the tested canonical asset set (USDC.e, USDT, WETH, DAI, WPOL all zero). Its books also carry `refundReserved[USDC] = 106,660,048` base units (106.660048 USDC) from earlier BRIDGED legs that consumed their input. All other current/legacy Cherum contracts are zero across Ethereum/Base/Arbitrum/Optimism/BNB/HyperEVM for tested canonical tokens; the Safe treasury holds ~$215 stablecoins under 2-of-3 ownership, and an enabled standard Safe `AllowanceModule` has two privileged EOA delegates with daily stablecoin/native allowances (not attacker-reachable).

## Bug

`CherumFanOutRouter` opens cross-chain legs by pulling the user's input token, approving the bridge/provider per leg, writing a per-leg `LegState` (`status = BRIDGED`, `tokenIn`, `amountIn`, `deadline`, `refundRecipient`), and incrementing an **aggregate** `refundReserved[tokenIn]` liability:

```solidity
legState[key] = LegState({refundRecipient: refundRecipient, tokenIn: tokenIn, amountIn: uint128(legAmount), deadline: uint64(deadline), status: LegStatus.BRIDGED});
refundReserved[tokenIn] += legAmount;
```

After a leg's deadline, `claimStuckFunds(intentId, legIdx)` lets `refundRecipient` (or owner) claim `st.amountIn` if only two aggregate checks pass:

```solidity
uint256 bal = IERC20(st.tokenIn).balanceOf(address(this));
if (bal < uint256(st.amountIn)) revert RouterLacksRefundBalance(...);
uint256 reserved = refundReserved[st.tokenIn];
if (reserved < uint256(st.amountIn)) revert RouterLacksRefundBalance(...);
legState[key].status = LegStatus.REFUNDED;
refundReserved[st.tokenIn] = reserved - uint256(st.amountIn);
IERC20(st.tokenIn).safeTransfer(st.refundRecipient, uint256(st.amountIn));
```

The contract never checks that **this leg's** funds were actually returned to the router, nor that `bal` consists of returned funds for that leg. Any account that opens a BRIDGED leg can claim its leg's amount from the router's **aggregate token balance** after the deadline, even if its own leg succeeded and delivered at destination. The balance check therefore only tests against whatever stray tokens, pre-existing dust, or another user's returned bridge refunds happen to sit in the router.

At the pinned block Polygon `CherumFanOutRouter` has exactly such a balance: 30,000 USDC units of stray USDC plus an elevated legacy reserve. An attacker can therefore open a 30,000-unit leg (their own Provider calldata is user-signed, and the contract permits self-submission), cause the allowlisted provider to pull that 30,000 and return it to the attacker (or deliver it as a valid bridge leg), and then, after the mandatory 1-hour minimum deadline, call `claimStuckFunds` to take the pre-existing 30,000 stray USDC from the contract. No owner role, signature from another user, voucher, or protocol privilege is required.

## Path (unprivileged, PoC)

All calls below are executed at Polygon fork block `99590660` in `waves/wave_29/work/cherum-dex-aggregator/fuzz/test/CherumFork.t.sol::test_polygon_claimStuckFunds_dust`.

1. Choose attacker EOA `0xD93B486f6e7d14C3c57D6Ea6062FDf73E98eB8c9` (private key used only on local fork; fresh EOA; no code on Polygon at pin — test keys 0xA11CE etc. are EIP-7702 delegated on Polygon, so a fresh key is used).
2. Acquire 30,000 native Polygon USDC (0.03 USDC) and approve Permit2 `0x000000000022D473030F116dDEE9F6B43aC78BA3`.
3. Build one signed `CherumOrder` with:
   - `tokenIn = 0x3c499c542cEF5E3811e1192ce70d8cC03d5c3359` (USDC), `totalAmountIn = 30000`, fee 0, `account = refundRecipient = attacker`, `intentId = 0xC0FFEE`, `deadline = block.timestamp + 3601` (the contract enforces `deadline >= now + 1 hours` and `<= now + 24 hours`).
   - One `BridgeLeg` to allowlisted provider **`0xCcC88a9d1B4ED6b0EABA998850414b24f1c315bE` (RelayApprovalProxyV3)**, selector **`0xf9e4bab4` `transferAndMulticall(address[],uint256[],(address,bool,uint256,bytes)[],address,address,bytes)`**, split 10000 bps. Both provider and selector were enabled on Polygon FanOutRouter by owner events at blocks 94243413/96976221.
   - Calldata: `tokens=[USDC]`, `amounts=[30000]`, `calls=[Call3Value(target=USDC, allowFailure=false, value=0, callData=USDC.transfer(attacker,30000))]`, `refundTo=attacker`, `nftRecipient=0`, `metadata=""`.
4. Call `CherumFanOutRouter.bridgeAndCallBatch(...)` with the Permit2 witness signature. The router pulls 30,000 USDC to itself (balance becomes 60,000: 30,000 stray + 30,000 attacker input), approves RelayApprovalProxyV3 for 30,000, and calls it. RelayApprovalProxyV3 transfers 30,000 from the router to RelayRouterV3 `0xb92fe925DC43a0ECdE6c8b1a2709c170Ec4fFf4f` and calls `RelayRouterV3.multicall`, which executes the attacker-supplied call `USDC.transfer(attacker,30000)` from RelayRouter (public, no auth), returning the attacker's own 30,000. The router's post-call balance check sees `preBridgeBal - postBridgeBal == 30000` and marks the leg `BRIDGED`, `refundReserved[USDC] = 106,660,048 + 30,000 = 106,690,048`. The router still holds the 30,000 stray USDC.
5. Since `claimStuckFunds` requires `block.timestamp > st.deadline`, wait one hour (advance fork timestamp past `deadline`). Call `claimStuckFunds(intentId, 0)` from the attacker. Checks: `bal = 30,000 >= 30,000` passes; `reserved = 106,690,048 >= 30,000` passes; status set `REFUNDED`; `reserved` reduced by 30,000; router transfers 30,000 USDC to `refundRecipient = attacker`.
6. Attacker balance: started with 30,000 USDC (from deal in fork test), after step 4 back at 30,000, after step 5 at **60,000**; net **+30,000 USDC base units (0.03 USDC)**. Router balance goes 30,000 → 0; `refundReserved` returns to 106,660,048 (existing legacy liability unchanged).

`forge test --match-path test/CherumFork.t.sol --match-test test_polygon_claimStuckFunds_dust -vv` → **PASS** at block `99590660`.

## Before / after state (Polygon block 99590660)

| State | Before | After step 4 (leg opened) | After step 5 (claim) |
|---|---:|---:|---:|
| `USDC.balanceOf(FanOutRouter)` | `30,000` (0.03 USDC) | `30,000` | `0` |
| `refundReserved(USDC)` | `106,660,048` | `106,690,048` | `106,660,048` |
| `legState(intentId,0).status` | `NONE` | `BRIDGED` | `REFUNDED` |
| Attacker USDC | `30,000` (deal) | `30,000` (own 30,000 recovered via Relay router) | `60,000` |
| RelayRouter USDC | `0` | `0` (pass-through in same tx) | `0` |

The attacker's net token delta is `+30,000` base units. The protocol's `refundReserved` liability is not reduced in aggregate (new leg reserve cancels claim decrement), so the 30,000 comes from pre-existing stray balance; if other returned bridge refunds arrive while `refundReserved` is elevated, the same path can take up to the attacker's opened leg amount from other users' returned refunds (first-come first-served). Because the router owner's `withdraw()` computes `free = bal > reserved ? bal - reserved : 0` and `reserved (106.66 USDC) > bal (0.03 USDC)`, the owner cannot rescue this stray balance while paused either; the attacker path is the only current withdrawal.

## Economics (exact, pinned block 99590660)

- Gross extraction: `30,000 USDC base units = 0.03 USDC`; DefiLlama USDC price `$0.9997988436` → **$0.0299939653**.
- Gas: transaction 1 `bridgeAndCallBatch` ≈ 303,695 EVM gas inside the call; transaction 2 `claimStuckFunds` ≈ 71,740 gas; plus 2 × 21,000 intrinsic and ~12k calldata → **≈ 430,000 gas total** (test gas with setup overhead 752,496; `gasleft` deltas recorded 303,695 + 71,740). Polygon `eth_gasPrice` at the pin = `276,000,000,000 wei = 276 gwei` (block base fee 250 gwei).
  - Gas cost = `430,000 * 276 gwei = 118,680,000,000,000,000 wei = 0.11868 POL`; POL price `$0.056633094` → **$0.006721**.
  - **Net after gas = $0.029994 - $0.006721 = $0.023273 (positive).** Even at `1,000,000` gas the cost is `$0.015635` and net remains `$0.014359`. Break-even gas price at 430k gas is ~`1,232 gwei`; current 276 gwei leaves ~4.4× headroom.
- Capital / timing gate: only `0.03 USDC` of working capital is pulled and returned within the first transaction (recovered same tx via allowlisted provider), and the remaining capital is gas; the claim needs a **1-hour elapsed wait** because `claimStuckFunds` enforces `block.timestamp > leg.deadline` and order creation enforces `deadline >= now + 1 hours`. No flash loan, victim signature, holder-only position, oracle, keeper or admin role is required. The finding is a positive-net secondary finding promoted to EXTRACTABLE per the campaign rule; the directory classification (`conditional` vs `executable_now`) is for the parent to assign given the short self-imposed deadline wait.
- The same accounting bug is not merely dust: existing `refundReserved[USDC]` is 106.66 USDC and `refundReserved[WPOL]` is 521.82 WPOL on Polygon (currently balance 0); any bridge leg whose funds are returned to the router can be front-run/claimed by an attacker's successful leg of equal or smaller size, up to the router's then-current balances. At the pinned block only the 30,000 stray USDC is funded, so the proven net value is $0.03.

## Risks and caveats

- No mainnet broadcasts; all proof is read-only state plus local Foundry fork execution. The private key in the test is a fresh randomly generated key used only inside the fork.
- The attacker must have a valid Permit2 witness signature over the order (self-signed; `relayerEnabled = false` does not block `account == msg.sender`). The allowlisted provider and selector are live on Polygon at the pin. If owner removes RelayApprovalProxyV3 / selector f9e4bab4 or kills the provider before execution, this exact leg calldata fails; other allowlisted providers (Symbiosis MetaRouterGateway `0xa11b1198`, Socket proxy `0x4d8160ba`, RelayApprovalProxy `0xf9e4bab4`) are also enabled at pin.
- The dust can be first-claimed by another actor, or the owner can pause/reconfigure; the contract's `withdraw` cannot free the 30,000 USDC while `reserved > balance`.
- If the `0.03 USDC` stray is swept/removed before the exploit, the path still targets any other returned-leg/stray balance in the router; the accounting flaw remains.

## Suggested fix

Do not pay `claimStuckFunds` from aggregate balance. Track a per-leg returned/refund credit that is only set by a verified bridge refund/callback (or by an owner-signed reconciliation) and require `claimStuckFunds` to consume that credit; alternatively remove the post-deadline claim for legs that already bridged and have the owner return verified refunds via a per-leg balance attestation. In addition, ensure stray token dust is not counted as claimable reserve (e.g., snapshot `balanceOf(this)` at leg completion/refund and index returned legs by bridge callback/event).

## Files / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_29/work/cherum-dex-aggregator/fuzz/test/CherumFork.t.sol`
- Run (Polygon fork pin `99590660`):
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_29/work/cherum-dex-aggregator/fuzz
  ETH_RPC=https://ethereum-rpc.publicnode.com \
  POLYGON_RPC=https://polygon-bor-rpc.publicnode.com \
  forge test --match-path test/CherumFork.t.sol --match-test test_polygon_claimStuckFunds_dust -vv
  ```
- Evidence/lineage: `addresses/cherum-dex-aggregator.json`, `waves/wave_29/work/cherum-dex-aggregator/{all_deployment_balances.json,all_deployment_rows.json,evidence/lineage.json}`
- Result: `waves/wave_29/results/cherum-dex-aggregator.json`
