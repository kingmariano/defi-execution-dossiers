# SuperSwap Ink — legacy SuperSwapPortal exposes WETH/ETH to any caller (`handleV3AcrossMessage` sweep and empty-`originData` SpokePool deposit) (Ink)

- **Campaign:** remaining-defi-categories (DEX Aggregator / `aggregators`), Wave 32 Agent 22 (SuperSwap Ink DEX Aggregator).
- **Verdict:** `EXTRACTABLE` — confidence **HIGH** (deployed-bytecode Ink fork PoC + 1,000-run fuzz in GitHub Actions CI; pinned blocks 64914560 and 64914521).
- **Protocol:** SuperSwap (Ink DEX / cross-chain DEX aggregator; `superswap.ink`).
- **Chain:** Ink (chain id 57073).
- **Vulnerable contracts:**
  - `0x8763Be3Fb81DBA2e6773Ca7447d94AdB23161E6e` — legacy `SuperSwapPortal`, runtime 10,632 bytes, sha256 `0x9dfb2124a075979f87221241d1e5ab0fd944dc8c37ac8ee2aee24308b933e902`, created by deployer `0x1ea2cf45e1789118d82e2fe0bdb83fa0724cd7d2` nonce 71; holds **999,681,582,479,183 wei WETH** at live pinned block 64914560.
  - `0x51d3f0EcD9Fd194eb3cF3aB177241AfEcE4d5494` — legacy `SuperSwapPortal` (verified source), deployer `0x1ea2cf45...` nonce 110; holds **69,858,300,865,675 wei native ETH** at block 64914560.
  - `0x8aF18b5B4d31D2479d5dB70CbEa34c788BdBC505` — legacy `SuperSwapPortal` (verified source), deployer `0x1ea2cf45...` nonce 66; held **999,685,837,086,943 wei WETH** at pre-drain block 64914521, drained externally at block 64914522 (tx `0x963e865b71bcbb673cb85d11b96ad43b5a4bc53fead98c965a808eef717d6109`).
- **Common lineage:** two deployers on Ink — `0xb6c5b82b2619401f60d3a894d3e0284293293276` (nonce 212; 16 created contracts) and `0x1ea2cf45e1789118d82e2fe0bdb83fa0724cd7d2` (nonce 159; 38 created contracts) — 54 contracts total. Current family: v2 router `0x8d3cAe434bA71F195400672A9F4b8838C6A96712`, v2 portal `0x92E8C76e9058BC0cb68a88eFAB9dB37c9A70Bb9e`, v1a router `0x5839389261D1F38aac7c8E91DcDa85646bEcB414`, v1b router `0x9f64D99eA5BA69d2E6a5f19a923A26fbdfB370B9`, portal_b `0xe366bC694125292bAa1c22e88dDfA251555ef9b5`, helper `0xa35fD0cb40e47fcF2b6FB6c7aeB83A90A875E76F`.
- **Pinned live block:** **64914560** (Ink), timestamp 1798412971. Historical pre-drain block: **64914521** (0x8af18).
- **No admin/privileged role is involved for 0x8763 and 0x51d3.**

## Summary

### 1. Unauthenticated `handleV3AcrossMessage` WETH sweep (0x8af18 / 0x8763)

Legacy `SuperSwapPortal` implements the Across destination callback but does not bind it to the canonical SpokePool. In the verified source of `0x8aF18...` (and `0x8763...` by bytecode/selector match and fork execution):

```solidity
// SuperSwapPortal.sol (verified source, 0x8aF18...)
function handleV3AcrossMessage(address tokenSent, uint256 amount, address relayer, bytes memory message)
    external payable
{
    uint256 stream = InputStream.createStream(message);
    address tokenOut = stream.readAddress();
    if (tokenOut == WETH) {
        address recipient = stream.readAddress();
        IERC20(WETH).safeTransfer(recipient, amount);
    } else {
        uint256 amountOutMin = stream.readUint();
        address to = stream.readAddress();
        bytes memory routeCode = stream.readBytes();
        IERC20(WETH).safeApprove(spokePoolAddress, amount);
        emit Swap(tokenOut, amountOutMin, amount, to, routeCode);
        // processRoute call was commented out in this legacy version
    }
}
```

There is **no `require(msg.sender == spokePoolAddress)`** and no check that `tokenSent`/`amount` came from Across. Message parsing uses `InputStream.readAddress()` (raw 20-byte packed addresses, not ABI-padded). Passing a 40-byte message `abi.encodePacked(WETH, attacker)` and `amount = WETH.balanceOf(portal)` transfers the portal's full WETH balance to the attacker. Any caller can do this directly.

**Live state and PoC:** at Ink block **64914560**, `0x8763...` holds `999,681,582,479,183` wei WETH. The CI fork PoC calls `handleV3AcrossMessage(WETH, 999,681,582,479,183, attacker, packed WETH||attacker)` and asserts the portal WETH balance becomes `0` and the attacker's WETH increases by `999,681,582,479,183`. The same call at block **64914521** drains `999,685,837,086,943` wei WETH from `0x8af18`; at block **64914522** a third party independently executed this exact drain on `0x8af18` (tx `0x963e...` with selector `0x3a5be8cb` and input message `0x2842...` = 40 bytes packed WETH + attacker `0xd96aa3fd...`), confirming the live exploitability before our fork.

### 2. Empty-`originData` `sendSwapRequest` spends portal native ETH into an Across deposit to attacker (0x51d3)

`0x51d3...` has the verified source variant with `nonReentrant` and a `tokenIn` argument. Its `sendSwapRequest` only copies/approves `tokenIn` and calls the router when `originData.length > 0`. When `originData` is empty, the entire `if` block is skipped and it proceeds directly to:

```solidity
V3SpokePoolInterface(spokePoolAddress).deposit{value: spokePoolData.inputAmount}(
    spokePoolData.depositor,
    spokePoolData.recipient,
    spokePoolData.inputToken,
    spokePoolData.outputToken,
    spokePoolData.inputAmount,
    spokePoolData.outputAmount,
    spokePoolData.destinationChainId,
    spokePoolData.exclusiveRelayer,
    spokePoolData.quoteTimestamp,
    spokePoolData.fillDeadline,
    spokePoolData.exclusivityDeadline,
    spokePoolData.message
);
```

`deposit` is called with `{value: inputAmount}` drawn from the portal's own ETH balance, not from a check that `msg.value` covered it. An attacker calls `sendSwapRequest(address(0), 0, "", data)` with `msg.value = 0`, `inputToken = bytes32(WETH)`, `inputAmount = 69,858,300,865,675`, `outputAmount = 69,858,300,865,675`, `depositor = recipient = attacker`, `destinationChainId = 8453`, valid `quoteTimestamp`/`fillDeadline`. The SpokePool wraps the portal's ETH into WETH (it receives exactly `69,858,300,865,675` wei) and emits a cross-chain deposit owed to the attacker on destination chain 8453. The portal's native balance becomes `0`.

## Bug / path (prerequisites and sequence)

### A. 0x8763 WETH direct sweep (live, no capital)
1. Read `WETH.balanceOf(0x8763Be3Fb81DBA2e6773Ca7447d94AdB23161E6e) = 999,681,582,479,183` at block 64914560.
2. Attacker calls `0x8763.handleV3AcrossMessage(WETH, 999681582479183, attacker, abi.encodePacked(WETH, attacker))` directly (no auth).
3. Handler reads `tokenOut = WETH`, `recipient = attacker`, calls `IERC20(WETH).safeTransfer(attacker, amount)`.
4. Portal WETH balance → 0; attacker gains `999,681,582,479,183` wei WETH.

### B. 0x51d3 ETH-to-Across deposit (live, no capital)
1. Read `0x51d3.balance = 69,858,300,865,675` wei at block 64914560.
2. Attacker calls `0x51d3.sendSwapRequest(address(0), 0, "", SpokePoolDepositData{depositor: bytes32(attacker), recipient: bytes32(attacker), inputToken: bytes32(WETH), outputToken: bytes32(WETH), inputAmount: 69858300865675, outputAmount: 69858300865675, destinationChainId: 8453, exclusiveRelayer: 0, quoteTimestamp: block.timestamp, fillDeadline: block.timestamp+1800, exclusivityDeadline: 0, message: ""})` with `msg.value = 0`.
3. `originData.length == 0` skips transfer/swap; SpokePool `deposit{value: 69,858,300,865,675}` wraps the portal's ETH to WETH and records an Across deposit from depositor/recipient attacker.
4. Portal native balance → 0; SpokePool WETH balance increases by exactly `69,858,300,865,675`; attacker receives a claim on destination chain 8453.

### C. Historical 0x8af18 WETH sweep (pre-drain reproduction)
Same as A at block 64914521 with `amount = 999,685,837,086,943`; confirms the same implementation family and that the third-party drain at block 64914522 was this exact bug.

## Before / after state

### At Ink block 64914560 (live)

| State | Before | After |
|---|---|---|
| 0x8763 WETH balance | `999,681,582,479,183` wei | `0` |
| Attacker WETH gain | `0` | `+999,681,582,479,183` wei |
| 0x51d3 native ETH balance | `69,858,300,865,675` wei | `0` |
| SpokePool `0xef684...` WETH delta | baseline | `+69,858,300,865,675` wei (portal ETH wrapped into deposit to attacker) |

### At Ink block 64914521 (pre-drain)

| State | Before | After |
|---|---|---|
| 0x8af18 WETH balance | `999,685,837,086,943` wei | `0` |
| Attacker WETH gain | `0` | `+999,685,837,086,943` wei |

## Economics (net positive)

- **Primary live value:** `0.000999681582479183 WETH` at `0x8763` = **$1.58** at Ink WETH price $1,582.18 (2026-12-27); direct transfer requires only ~86k gas (Ink gas ~0.004 gwei → <$0.001), net **≈ +$1.58** with zero capital.
- **Secondary live value:** `0.000069858300865675 ETH` at `0x51d3` = **~$0.11** spent into an Across deposit to attacker on destination chain 8453 (subject to Across relayer/liquidity fee; still positive vs zero input). Total live protocol-held value reached by both paths ≈ **$1.69**.
- **Historical value already taken:** `0.000999685837086943 WETH` (~$1.58) at `0x8af18` was drained by third party at block 64914522; this is not included in current extractable total, but evidences liveness.
- No approvals, flash loans, oracle manipulation, bridging on source chain, or capital lockup (only native gas). Trigger is a single permissionless call for the primary WETH drain.

## PoC / reproduction

- Foundry harness: `research/campaigns/remaining-defi-categories/waves/wave_32/work/superswap-ink-dex-aggregator/fuzz/test/SuperSwapLegacyDrain.t.sol`
  - `test_live_8763_noAuthWethDrain()` — fork block **64914560**; calls `handleV3AcrossMessage` with packed message; asserts 0x8763 WETH goes to 0 and attacker gains `999,681,582,479,183`.
  - `test_live_51d3_emptyOriginDataSpendsPortalEthIntoAcrossDeposit()` — fork block **64914560**; calls `sendSwapRequest` with empty originData and `msg.value=0`; asserts portal ETH 0 and SpokePool WETH +`69,858,300,865,675`.
  - `test_historical_8af18_noAuthWethDrain()` — fork block **64914521**; asserts 0x8af18 WETH goes to 0 and attacker gains `999,685,837,086,943`.
  - `test_negative_6b2d_handleDoesNotPayWeth()` — fork block 64914560; asserts 0x6b2d's `1,999,474,424,265,647` wei WETH remains and attacker gains 0.
- Fuzz harness: `.../fuzz/test/SuperSwapFuzz.t.sol`
  - `testFuzz_anyAmountWethTransferableToArbitraryRecipient(uint256 amount)` — 1,000 runs, amount bound `[1, 999681582479183]`; asserts exact attacker gain and `portalBal - amount` remaining.
- CI runs (GitHub Actions, machine `github-actions`):
  - PoC **run 52186641647** (job `poc`) — PASS 4/4 tests; artifact `work/superswap-ink-dex-aggregator/ci-artifacts/run-52186641647/`.
  - Fuzz **run 52186927007** (job `fuzz`) — PASS (`runs: 1000`); artifact `work/superswap-ink-dex-aggregator/ci-artifacts/run-52186927007/`.
- Read-only state/explorer evidence:
  - `cast call 0x4200...0006 "balanceOf(address)(uint256)" 0x8763... --block 64914560 --rpc-url https://rpc-qnd.inkonchain.com` → `999681582479183`.
  - `cast balance 0x51d3... --block 64914560 --rpc-url ...` → `69858300865675`.
  - `cast code 0x8763...` size 10,632 bytes; selectors include `0x3a5be8cb handleV3AcrossMessage(address,uint256,address,bytes)`.
  - Ink explorer tx list for `0x8af18` shows the block 64914522 drain tx `0x963e865b...6109` with selector `0x3a5be8cb`, `amount=0x38d357f34e0df` = `999,685,837,086,943`, 40-byte packed `WETH || 0xd96aa3fd...`.
  - Verified sources saved under `work/superswap-ink-dex-aggregator/evidence/legacy_0x8af18...sol`, `legacy_0x51d3...sol`, `legacy_0x6b2d...sol`, `legacy_0x839072...sol`.

## Negative controls / other legacy portals reviewed

- `0x6B2D07A679eCCE149917Aa48a8B378c6FB2fA0ba` holds `1,999,474,424,265,647` wei WETH (~$3.16), but its verified source `handleV3AcrossMessage` only sends native ETH when `tokenOut == NATIVE_ADDRESS` (it has 0 ETH) or forwards `amount` as native ETH in a call to `superSwapAddress`; it never transfers WETH, and no WETH allowance to router/SpokePool exists. PoC negative control confirms WETH unchanged and attacker gain 0. Funds are owner-only (`withdrawTokens`).
- `0x839072F294FE180AA471e224c26F0172Ff5329E4` holds `369,340,324,318,649` wei WETH (~$0.58) but its verified `handleV3AcrossMessage` requires `msg.sender == spokePoolAddress`, and `sendSwapRequest` sweeps tokenOut residue to the owner's feeTakerWallet (`0xec288...`), not to the attacker.
- `0xC8e4f0F2bD61b195d48c64b69C0ab23dF271863f` holds ~`1,998,345,352,106` wei ETH but has authenticated handler and owner-only withdraw; not attacker-extractable.
- Legacy portal family includes many other non-value-bearing deployments from nonces 56–138; all 54 Ink deployer contracts are enumerated in `addresses/superswap-ink-dex-aggregator.json` and runtime code-hash clusters recorded.
- Current v2 portal `0x92E8...` `sendSwapRequest` zero-input fee bypass was observed via `eth_call` (empty originData, inputAmount=0) but is not included in the primary finding / net USD.

## Risks / notes

- **Scope of loss:** protocol-held residual WETH/ETH on legacy portals, not user deposits or user approvals. The current v2 router/portal family has the same general legacy lineage but only the identified legacy handlers expose unauthenticated value; current contracts' spend paths are owner/route-gated.
- **Third-party liveness observation:** `0x8af18` was drained by `0xd96aa3fd...` at block 64914522, likely another observer/bot; `0x8763` remained funded at block 64914560 and `0x51d3` remained funded. Pinning blocks preserves reproducibility in CI.
- **Fix/remediation:** add `require(msg.sender == spokePoolAddress)` to all legacy `handleV3AcrossMessage` implementations; validate `tokenSent == tokenOut` and bind recipient/amount to expected Across fills; require `msg.value >= spokePoolData.inputAmount` (or explicitly measure balance delta) in `sendSwapRequest` when `originData` is empty; send legacy portal residuals to treasury or revoke/destroy the legacy handlers.
- **Skills:** Feynman questioned callback caller assumptions and empty-originData branch; State mapped portal balances vs auth across all 54 deployments and current/legacy portals; Nemesis feedback confirmed the missing `msg.sender` check and `InputStream` packed-address parse with fork PoCs.
- Read-only audit; no mainnet broadcasts; all state reads pinned to block 64914560/64914521.
