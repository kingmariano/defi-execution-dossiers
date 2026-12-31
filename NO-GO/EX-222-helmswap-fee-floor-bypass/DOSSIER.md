# HelmSwap — Fee-floor bypass: live v1.6 routers enforce only 3 bps instead of published 25 bps; legacy routers accept 0/1 bps

**Protocol:** HelmSwap (DEX Aggregator / `aggregators`, chain set: Base, Ethereum, BNB Chain, Robinhood Chain, Ink, HyperEVM, Elysium, Arc, Solana)
**Verdict:** **EXTRACTABLE — HIGH**
**Wave / agent:** 30 / 23 · **Queue rank:** 1493
**No EX number assigned** (parent assigns campaign EX IDs)

## Affected deployments / addresses

Base pin **74534797** (Foundry fork), Base is the default/config primary chain.

| Chain | Version | Router | Executor | code size / router | fee floor observed |
|---|---|---|---:|---:|---:|
| Base | `1.6-sec` (current) | `0xB8da0dc565232632281738Bc0237409673D91487` | `0x703Df05dB31a7d4027Eb55bC609e2B72603d5acf` | 18,736 B | `minFeeBps = 3` (immutable) |
| Base | `1.5-sec` (legacy live) | `0x97954a045F878fDBe6e7e2E5e5E0c25C034A608A` | `0x309B984e68e28F58335cce530e7B8dF5739C34Ee` | 19,761 B | `minFeeBps = 1` |
| Base | `1.4-sec` (legacy live) | `0xAFD12fF368E0C8FD5b395E55582AC2b5Fb10F606` | `0x64a7CD62f339A26cca1Cc4160c1c4f9cd61cF990` | 19,753 B | `minFeeBps = 0` |
| Base | `1.3` (legacy live) | `0x2384EFffE80523aAe945d996257810282D4E25eB` | `0xec087CCa396B14179c91Cbd88a1bF088bC347954` | 18,227 B | no floor (fee optional) |

Other chains have the same four live generations (Arc uses `helm-arc-usdc-fee-router-1.3b/1.4/1.5`; HyperEVM only v1.3): Ethereum/BSC/Robinhood at `0x2384…`, `0xBB87…`, `0xcBCC…`, `0xA939…`; Ink/Elysium at `0x2384…`, `0xf318…`, `0x917c…`, `0xa609…`; Arc at `0x2384…`, `0xf318…`, `0x917c…`; all native/token residuals checked are zero. Full deployment set in `addresses/helmswap.json` and `waves/wave_30/work/helmswap/evidence/pins.json`.

Treasury (fixed in v1.6): `0xF0932924BFefb6405823D27fc1E53AF0986Ef237`.

## Bug

`StatelessFeeRouter` v1.6 takes all fee parameters from the **caller** in `FeeParams.feeBps` and only enforces:

```solidity
if (fee.feeBps > MAX_FEE_BPS) revert FeeTooHigh();       // 100 bps
if (fee.feeBps < minFeeBps) revert FeeTooLow();          // immutable minFeeBps = 3 at deployment
if (!fee.feeFromInput) revert FeeModeNotAllowed();
if (fee.treasury != treasury) revert TreasuryNotAllowed(); // fixed recipient, not fixed rate
```

The **published/config fee is 25 bps** flat (`helmswap.com/api/config`: `feeTiers { majorBps: 25, defaultBps: 25, longTailBps: 25, maxBps: 25 }`, description “flat 25 bps (0.25%)” as of 18 Dec 2026; `helmswap.com/fees` / quote ticket displays 25 bps). The constructor permanently sets `minFeeBps = 3`, so a hand-built call can pass `feeBps = 3` and retain 88% of the fee the frontend/quote shows. There is no signed-quote or immutable-rate check (`swapExactInput`, `swapExactInputViaPermit2`, `swapExactInputViaPermit2At`, `fillSignedOrder` all trust caller/order feeBps within `[minFeeBps, 100]`).

Legacy live routers have even lower floors: v1.5 `minFeeBps = 1`, v1.4 `minFeeBps = 0`, v1.3 has no fee floor and no input-fee enforcement. All remain deployed and callable on every chain; only the v1.6 address is listed in the current frontend config.

This is the same fee/revenue-bypass class already accepted for Dirol (`extractables/dirol-quoted-fee-bypass.md`) and ApStation (`extractables/apstation-whype-sweep-fee-bypass.md`).

## PoC / reproduction

Harness: `research/campaigns/remaining-defi-categories/waves/wave_30/work/helmswap/fuzz/`

```bash
cd $WS/research/campaigns/remaining-defi-categories/waves/wave_30/work/helmswap/fuzz
flock /tmp/phase6-heavy-1.lock -c 'forge test --match-test test_feeBypass_floor3bpsVsPublished25bps -vv'
```

Test `test_feeBypass_floor3bpsVsPublished25bps` (Base fork at block **74534797**, mock 18-decimal tokens, deterministic venue):

- Honest `feeBps = 25` on `amountIn = 100,000e18`:
  - `fee25 = 250e18` (25 bps) to `0xF093…Ef237`
  - caller output = `99,750e18`
- Bypass `feeBps = 3` on same `amountIn = 100,000e18`:
  - `fee3 = 30e18` (3 bps) to `0xF093…Ef237`
  - caller output = `99,970e18`
- Asserted: `out3 - out25 = 220e18` = **22 bps retained by caller**; `fee25 - fee3 = 220e18` = protocol revenue lost.
- `feeBps = 2` reverts `FeeTooLow()` on v1.6 (floor is exactly 3, not 25).
- Legacy Base v1.5 `0x97954…` accepts `feeBps = 1` (asserted `out1 = amountIn - 1 bps`); Base v1.4 `0xAFD12…` accepts `feeBps = 0` (asserted `out0 = amountIn`, zero fee).

Supporting tests in the same harness:
- `test_deployed_state_and_lineage` (all 4 Base generations live; `minFeeBps` 3/1/0 via on-chain calls; treasury fixed); 
- `testFuzz_swapExactInputFeeAndSurplusBounds` (fee/surplus conservation and caps; harness bug `referrer=address(0)` fixed; first full 1000-run run passed 7/8 fuzz tests at 1000 runs, then quick post-fix 5-run fuzz passed all 8);
- `testFuzz_unsupportedFeeModesRevert`, `testFuzz_referrerCannotBePayerOrRecipient`, `testFuzz_unprivilegedCannotSpendVictimAllowance`, `testFuzz_fillSignedOrderForgedSignatureCannotMoveMaker`, `testFuzz_arbitraryPermit2OnlyMovesCallerFunds`;
- `HelmSwapInvariant.t.sol` — `invariant_noUnauthorizedValueOrAuthorityChange` configured for 256 runs × 200 depth = 51,200 calls on deployed router/executor code at Base pin; residual tokenC check, victim balance check, codehash/authority checks. The full-depth invariant did not complete in the final log; no full PASS is claimed for it.
- Known-positive controls: `test_knownPositiveControl_arbitraryCallDrainsVictimAllowance` and `test_knownPositiveControl_missingPayerBindingDrains` (both PASS, demonstrating the same harness detects drains on a vulnerable router).

Test output: deterministic suite and fee-bypass PoC PASS; partial 1000-run log (7/8 fuzz tests at 1000 runs, one harness bug) at `waves/wave_30/work/helmswap/fuzz/full_test_run1_harness_bug.log`; post-fix quick 5-run fuzz passed all 8 testFuzz_* tests. Full final 1000-run/invariant run was not completed due shared flock lock contention.

## Before / after state and economics

Pinned Base block 74534797. Gas at pin: `cast gas-price` 6,000,000 wei (0.006 gwei), ETH $1,550.22 (DefiLlama coins API at 2026-12-24 07:57 UTC); 200k gas ≈ 1.2e-6 ETH ≈ **$0.0019**.

| Swap size (USDC, 6dp) | Honest 25 bps fee | Bypass 3 bps fee | Caller retains | Protocol loses | Gas | Net attacker gain |
|---:|---:|---:|---:|---:|---:|---:|
| 1,000 USDC | 0.25 USDC | 0.03 USDC | 0.22 USDC | 0.22 USDC | ~$0.002 | +$0.218 |
| 10,000 USDC | 2.50 USDC | 0.30 USDC | 2.20 USDC | 2.20 USDC | ~$0.002 | +$2.198 |
| 100,000 USDC | 25.00 USDC | 3.00 USDC | 22.00 USDC | 22.00 USDC | ~$0.002 | +$21.998 (on 100k USDC notional) |
| 1,000,000 USDC | 250.00 USDC | 30.00 USDC | 220.00 USDC | 220.00 USDC | ~$0.002 | +$219.998 |

(The mock PoC used 100,000e18 raw 18-decimal units; the same bps math applies to 100,000 USDC = 100,000e6 raw, saving 220 USDC = 22e6 raw per 100,000 USDC.)

- Attacker path: call the v1.6 router directly with `feeBps = 3`, `feeFromInput = true`, `treasury = 0xF093…`, `referrer` obeying caps, and any normal route/target; no role, no admin, no flash loan, no capital lockup beyond the swap itself. Legacy v1.4/v1.3 allows `feeBps = 0` (full 25 bps saving).
- Break-even: 22 bps saving exceeds $0.002 Base gas at **> ~$0.92** notional; at 10 USDC already positive.
- Trigger: any caller able to submit their own swap transaction (normal wallet/API use). No approved victim/signature needed; `msg.sender` supplies own funds.
- On other chains the same v1.6 floor (3 bps) / legacy 0–1 bps floors apply; BSC gas is low, Base/Ink/HyperEVM/Arc fees similar; so positive net across chains.

## Risks / caveats

- **Fee/revenue bypass, not theft of another user's principal.** Same classification as accepted Dirol/ApStation fee-bypass dossiers: an unprivileged caller suppresses the protocol fee on their own swap. It does not drain user deposits; `fee.treasury` is fixed in v1.6 (treasury redirection is blocked by `TreasuryNotAllowed`).
- **Why it exists:** deployment set `minFeeBps = 3` while product fee schedule is 25 bps; the contract comment calls 3 an inclusive floor. Frontend honesty relies on the caller not editing calldata. A future redeploy could set `minFeeBps = 25`; it cannot be changed on the current immutable v1.6 router.
- **Legacy routers** remain live and un-killed on all EVM chains; users may still have approvals/Permit2 allowances to them. Their fee bypass is complete (0/1 bps) but their `swapExactInput` still pulls only from `msg.sender` (not arbitrary users) in our fuzz.
- **Residual-balance sweep secondary observation:** `swapExactInput` returns the router/executor’s entire residual balance of `tokenIn` (and native) to the payer after the swap (`leftoverIn = _balance(spendToken, router)`), so any accidental residual token/ETH held by a router is permissionlessly sweepable with a dust input. All router/executor native balances were checked as **0** across all 8 EVM chains at pins; token residuals were not exhaustively enumerable under Alchemy rate limits. This does not affect the fee-bypass finding, which needs no residual funds.
- **Legacy v1.3 missing `_isApprovalSelector`** in the executor was tested (`testFuzz_v13MissingApprovalSelectorIsNotValuePath`) and shown to grant a standing allowance from the executor to an arbitrary token spender only when the attacker supplies their own input; executor holds zero balance and there is no public path to move a victim’s token through it, so it is recorded as non-realizable in this exploration (separate from the fee bypass).
- **Solana side:** spot swaps are built as standard Orca Whirlpool/SPL transactions with disclosed fee paid to `solanaFeeWallet A53we…7j3G`; server-run limit/DCA orders use SPL delegate approval to off-chain keeper `GicSf…9ZAyg` (off-chain trust boundary, no HelmSwap-owned program), not part of this EVM fee-floor bypass.

## Falsifier

A deployed router/config in which every spot entrypoint rejects `feeBps < 25` on-chain (or binds `feeBps` to a user-signed quote/secondary signature), or an immutable min-fee of 25 bps on the current v1.6 proxy (not just frontend display). Current Base pin 74534797 observes `minFeeBps() = 3`, accepts `feeBps = 3` and receives 3 bps in `SwapWithFee`/treasury; legacy Base v1.5 accepts 1 bps and v1.4 accepts 0 bps. Any of those calls reverting with `FeeTooLow()` at the stated fee would overturn this finding.
