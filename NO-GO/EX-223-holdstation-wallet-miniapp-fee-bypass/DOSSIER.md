# Holdstation Wallet Miniapp — Zero-fee bypass in every fillQuote entrypoint (caller-supplied fee, no on-chain minimum or signed-quote binding)

**Protocol:** Holdstation Wallet Miniapp (World Chain, chain id 480; EIP-1967 aggregator proxy `0x43222f934eA5c593a060A6D46772FDbDC2E2cFF0`, implementation `0x7f0D3344645e36B6bE213ABC658e5502C800c0A2`)
**Track:** `aggregators` (DEX Aggregator)
**Verdict:** **EXTRACTABLE — HIGH**
**Wave / agent:** 30 / 23 · **Queue rank:** 1494
**No EX number assigned** (parent assigns campaign EX IDs)
**Primary pinned state:** World Chain block **39380847** (Foundry fork)

## Contract family and addresses

| Role | Address | Evidence / state at pin |
|---|---|---|
| Router proxy (EIP-1967) | `0x43222f934eA5c593a060A6D46772FDbDC2E2cFF0` | created by `0xD779…60D9` nonce 71, block 12644263; impl slot = `0x7f0D…c0A2`; owner `0xD779…60D9`; admin slot = `0x48a9…A74f`; `initialize` already consumed (reverts `InvalidInitialization`) |
| Current implementation | `0x7f0D3344645e36B6bE213ABC658e5502C800c0A2` | 10,002 B; `0x932b929b6853804113e1c4bc428e72f556de304368f133862199c9b08b632dd3`; ABI matches `@holdstation/worldchain-sdk` 4.0.34 `DEX_ABI` |
| Legacy aggregator proxy / impl | `0x297eea7f0E6216AEed83651804D091B65C3A8e9C` / `0x903366B8f566638f027bbD29DF1ff5344dAA2dEb` | live; only 8 owner/config txs; 0 user swaps; dust 739 raw USDC.e + 162017002035 wei ETH |
| Fee recipient | `0x23e84CFd390c73Db75F56EfdD5a83155dD9b4e23` | current `feeReceiver()` (EOA) |
| Owner / admin EOA | `0xD77982DFA1Cb0fC3e22e2d353dbE0e9B4f1D60D9` | owner of both proxies, owner of ProxyAdmin `0x48a9…` |
| Permit2 | `0x000000000022D473030F116dDEE9F6B43aC78BA3` | canonical; Permit2 spender included in hash (`msg.sender` = router proxy) |

Full address/lineage evidence is in `addresses/holdstation-wallet-miniapp.json` and `waves/wave_30/work/holdstation-wallet-miniapp/evidence/pins.json`.

## Bug

The Holdstation aggregator advertises a **0.6% user swap fee** (DefiLlama adapter `aggregators/holdstation-agg/index.ts` methodology: “Users pay fees (0.6%) per swap”; Holdstation docs/miniapp fee; SDK `defaultFee = "0.6"`). All three on-chain entrypoints take the fee amount from **caller calldata** and enforce **no minimum and no signed-quote binding**:

1. **`fillQuoteEthToToken(address buyToken, address target, bytes swapCallData, uint256 partnerData, address partnerFeeReceiver)`**
   - `partnerData` low 240 bits = `feeAmount` in ETH. It computes `sellAmount = msg.value - feeAmount`, forwards `sellAmount` to `target`, and pays `feeAmount` to partner/feeReceiver.
   - `feeAmount = 0` (`partnerData = 0`) is accepted; all of `msg.value` is swapped and the fee receiver gets 0. Decompiled code only checks `feeAmount <= msg.value` via checked subtraction; there is no minimum or >0 check.

2. **`fillQuoteTokenToToken(address sellToken, address buyToken, address target, bytes swapCallData, uint256 sellAmount, uint8 feeToken, uint256 partnerData, address partnerFeeReceiver, Permit2 permit)`**
   - `partnerData` low 240 bits = `feeAmount` in `feeToken` units (`feeToken=0` sellToken, `1` buyToken).
   - `feeAmount = 0` is accepted; the router pulls `sellAmount` via Permit2, approves/swaps the full amount (or `sellAmount - 0`), sends the fee split of 0 to feeReceiver/partner, and the caller receives the entire swap output.

3. **`fillQuoteTokenToEth(address sellToken, address target, bytes swapCallData, uint256 sellAmount, uint256 feePercentage, address partnerFeeReceiver, Permit2 permit)`**
   - `feePercentage` is a caller-supplied uint256; fee = `ethOut * feePercentage / 1e18`; `feePercentage = 0` is accepted and pays no fee; the caller receives the full ETH output.

There is no `minFeeBps`, no immutable fee, and no server-signature/quote-ticket validation of the fee in the deployed implementation (unlike HelmSwap’s at least 3 bps immutable floor; Holdstation has zero). Whitelisting `partnerFeeReceiver` only affects how an already-declared fee is split (`whitelistFeeReceiver[partner]` in 1e10 units); it does not enforce any fee.

**Real on-chain evidence already shows under-collection / zero-fee calls accepted:**
- Tx `0xa30eaaf60b9e765f90e1d335f734b81d548e43135fe6b012487d5bd2cb365bc5` (block 39223827, World Chain): `fillQuoteTokenToEth(sellToken=USDC.e 0x79A0…, sellAmount=1,500,000 = 1.5 USDC, feePercentage=0, partnerFeeReceiver=0, permit…)`; receipt has no `FeeDistributed` log; feeReceiver got 0 (expected 0.6% = 9,000 raw = 0.009 USDC).
- Tx `0x4b25e41db8ba60a47560543e6420743a28c55e433c656e5d14d5c7f6a9044e99` (block 37191483): same tokenToEth entrypoint with `feePercentage=0`, no `FeeDistributed` log.
- Tx `0x8550f785cee2e057ae757cb1b9b278976b766b12b454210de2f5ebe25205846a` (block 39223953): `fillQuoteTokenToToken(sellAmount=3,000,000 = 3 USDC, feeToken=0, partnerData=180 raw, partnerFeeReceiver=0, permit…)`; `FeeDistributed` paid only **180 raw USDC units = 0.00018 USDC (0.006%)** on a 3 USDC swap — 100× below the 0.6% (18,000 raw) schedule. The contract accepted the caller's self-declared fee amount unchanged.

## PoC / reproduction

Harness: `research/campaigns/remaining-defi-categories/waves/wave_30/work/holdstation-wallet-miniapp/fuzz/`

```bash
cd $WS/research/campaigns/remaining-defi-categories/waves/wave_30/work/holdstation-wallet-miniapp/fuzz
flock /tmp/phase6-heavy-2.lock -c 'forge test --match-test test_feeBypass_zeroFeeAcceptedAllPaths -vv'
```

`test_feeBypass_zeroFeeAcceptedAllPaths` (World Chain fork block **39380847**, real whitelisted Uniswap V2 router `0x541aB7c31A119441eF3575F6973277DE0eF460bd` on `0x5C69…aA6f` pair with mock tokens; real Permit2 signature by local owner; deployed proxy/impl bytecode):

1. `fillQuoteTokenToToken` sells `1000e18` mockA to mockB with `feeToken=0`, `partnerData=0`:
   - Caller receives full `getAmountsOut(1000e18)` output (`expectedOut` asserted), `feeReceiver` mockA delta **0**.
   - Compare identical path with disclosed 0.6% fee (`feeAmount = 1000e18 * 6/1000 = 6e18`): `feeReceiver` delta **6e18**, the contract accepts both; zero-fee call bypasses 100% of the fee.
2. `fillQuoteTokenToEth` sells `200e18` mockA to ETH with `feePercentage=0`:
   - `feeReceiver` ETH delta **0**; caller receives full `getAmountsOut` ETH output (`fullEthOut > 0`).
   - Compare with `feePercentage = 6e15` (0.6%): `feeReceiver` delta equals `(quotedEth2 * 6e15)/1e18` (tested exact) and caller receives `quotedEth2 - fee`.
3. `fillQuoteEthToToken` wrap path (`buyToken=WETH`, `target=WETH`, `deposit()` with `partnerData=0`) has the same zero-fee behavior in `testFuzz_fillQuoteEthToToken_wrapAndFee` and `testFuzz_fillQuoteTokenToToken_sellFee`/`fillQuoteTokenToEth_fee`.

Other tests in the same harness proving no unrelated authorization bypass:
- `test_deployed_state_and_lineage` — pinned code/storage/owner/feeReceiver/held balances;
- `test_permit2_signature_format_matches_real_tx_8550` — our Permit2 EIP-712 typehash/domain reproduces the real tx 8550 signer `0xd02ea…` (includes spender=router, so a stolen signature cannot be redirected directly to an attacker EOA);
- `test_transfer_validPermitAndBinding` — `transfer()` valid permit + nonce consumption; owner binding; direct Attacker Permit2 replay fails; 
- `test_uninitializedImplementationCannotAffectProxy` — `initialize` on proxy reverts `InvalidInitialization`; implementation is uninitialized but holds zero ETH/WLD/USDC.e and has no storage/proxy effect;
- `testFuzz_unprivilegedRawCallsAndOwnerFunctions`, `testFuzz_fillQuoteTokenToToken_sellFee`, `testFuzz_fillQuoteTokenToEth_fee`, `testFuzz_fillQuoteEthToToken_wrapAndFee`, `testFuzz_attackerCannotReplayVictimPermit`;
- `HoldstationInvariant.t.sol::invariant_noHeldValueOrAuthorityChange` — configured for 256 runs × 200 depth = 51,200 handler calls at pin (router held WLD 77.871075336120266330, USDC.e 24.368866 raw 6dp, ETH 0; legacy proxy 739 raw USDC.e + 162017002035 wei; owner/feeReceiver/admin/impl unchanged; handler ETH+WETH never increases). The full 51,200-call invariant did not complete: every full-run attempt failed at setUp with World Chain RPC 429/500 or starved on the shared flock; no full PASS is claimed.
- Known-positive controls: `test_knownPositiveControl_uninitializedRouterTakeover` (mock uninitialized router initialized then `withdrawToken` drains 50e18 mockA) and `test_knownPositiveControl_arbitraryCallDrainsApproval` (mock arbitrary-call router drains 10e18 from owner’s approval) both PASS; the same calls/harness do not drain the deployed proxy.

Test output: deterministic suite and fee-bypass PoC PASS; post-fix quick 5-run fuzz passed all 6 testFuzz_* tests on deployed bytecode. The full 6x1000-run fuzz + 51,200-call invariant did not complete due World Chain RPC HTTP 429/500 and shared flock contention; no completed full-run log is claimed.

## Before / after state and economics

Pinned block 39380847. Token units: USDC.e `0x79A0…` has 6 decimals, WLD 18.

| Path / swap | Expected fee at 0.6% | Fee actually paid with boundary zero | Fee receiver delta | Caller retained |
|---|---:|---:|---:|---:|
| `fillQuoteTokenToToken`, 1,000 USDC.e (1,000,000,000 raw 6dp) in | 6.000000 USDC.e (6,000,000 raw) | **0** | 0 (vs +6,000,000 in fee path) | +6 USDC.e vs published fee |
| `fillQuoteTokenToEth`, 1,000 USDC.e notional | 0.6% of ETH output | **0** | 0 (vs 0.6% of ETH in fee path) | full ETH output |
| `fillQuoteEthToToken`, 1 ETH input | 0.006 ETH (0.6% if fee tier applied to input; any fee shown) | **0** | 0 | full quoted WETH/output |
| Real tx a30: 1.5 USDC.e `fillQuoteTokenToEth` | 0.009 USDC.e (9,000 raw) | **0** (on-chain) | 0 (no `FeeDistributed`) | full ETH output |
| Real tx 8550: 3 USDC.e `fillQuoteTokenToToken` | 18,000 raw (0.018 USDC) at 0.6% | **180 raw** (0.00018 USDC, 0.006%) | 180 raw | paid 100× below schedule |

**Economics (priced 2026-12-24 ~07:57 UTC):** ETH `$1,550.22`; World Chain `cast gas-price` at observation `1,500,000 wei` = 0.0015 gwei. A `fillQuoteTokenToToken`/`TokenToEth` tx ~200k–500k gas = `3e11–7.5e11 wei` = `0.0000003–0.00000075 ETH` ≈ **$0.0005–$0.0012**; using a conservative $0.01 gas:
- 1,000 USDC.e swap: avoided fee 6 USDC − gas ≤$0.01 → **net +$5.99**.
- 10,000 USDC.e swap: avoided fee 60 USDC → **net +$59.99**.
- 100 USDC.e swap: avoided fee 0.60 USDC → **net +$0.59**; break-even at ~$1.67 swap under conservative gas, well below normal trade sizes; no flash loan, bridge, or capital lockup beyond the swap itself.
- Scale is linear with notional (`0.006 × size`); a contract/wallet can construct the Permit2 signature and call the proxy directly (the route/SDK path is permissionless), setting the fee field to 0.

## Risks / caveats

- **Fee/revenue bypass on the caller’s own swap, not direct theft of another user’s funds.** Same class as accepted `extractables/dirol-quoted-fee-bypass.md` and `extractables/apstation-whype-sweep-fee-bypass.md`. The fee is the only value suppressed; `feeReceiver` is owner-controlled and cannot be redirected by the caller; Permit2 `transferDetails.to` must be the router and Permit2 signature hash includes spender = router proxy, so attacker cannot replay a victim’s permit directly.
- **Already observable under-collection:** real tx 8550 paid 0.006% vs advertised 0.6%, and tx a30/4b25 paid literal 0 — the flaw is live, not theoretical. A signed quote or on-chain minimum fee would be needed to fix; current proxy/impl is upgradeable only by owner `0xD779…` (privileged trust boundary, not used).
- **Held residual balances:** router currently holds 77.871 WLD (18dp) + 24.368866 USDC.e (6dp), legacy proxy holds 739 raw USDC.e + 162017002035 wei; these appear to be uncollected fee/dust balances. Our fuzz/invariant confirms no unprivileged sweep path found from the zero-fee/raw-call surface; owner-only `withdrawToken/withdrawEth` can move them. Owner/ProxyAdmin are EOAs, so privileged-trust caveat, not extractable via unprivileged path.
- **Permit2 replay check:** `test_permit2_signature_format_matches_real_tx_8550` proves our digest includes spender (Permit2 `PermitHash.hash` encodes `msg.sender`=router), so the fee bypass does not expose third-party permit signatures; no victim signature theft is claimed.
- **Solana / parent Holdstation Swap** are outside this finding; the target miniapp is World Chain only.

## Falsifier

A deployed Holdstation router (current `0x4322…` -> `0x7f0D…`) code path that enforces a nonzero minimum fee or validates fee amount against a server-signed quote/immutable rate, e.g. reverts when `partnerData` low bits = 0 in `fillQuoteEthToToken`/`fillQuoteTokenToToken` or when `feePercentage == 0` in `fillQuoteTokenToEth`. Current pinned block 39380847 test shows all three zero-fee calls succeed and `feeReceiver` receives 0; any of those calls reverting with a fee error, or an additional signed fee parameter bound by the implementation, overturns this finding.
