# Scrooge DEX Aggregator — unprivileged whole-balance refund sweep of stranded router token/ETH balances

- **Protocol:** Scrooge DEX Aggregator (`scrooge-dex-aggregator`, DEX Aggregator / `aggregators`; queue rank 1583)
- **Campaign / wave / agent:** remaining-defi-categories, wave 32, agent 18
- **Verdict:** **EXTRACTABLE — HIGH**
- **No EX number assigned** (parent assigns campaign EX IDs)

## Deployments / addresses

Scrooge's aggregator family was deployed by the same EIP-7702 delegated EOA `0xC30461bFDd72C8CF08d6Cd60388F0E29281E07f0` (direct CREATE + deterministic deployment proxy `0x4e59b44847b379578588920cA78FbF26c0B4956C`). The target-family address set and complete lineage (34 deployments; 33 Robinhood + 1 Elysium) are in `research/campaigns/remaining-defi-categories/addresses/scrooge-dex-aggregator.json`.

Primary target / vulnerable contracts:

| Chain | Contract | Address | Runtime | Role |
|---|---|---|---:|---|
| Robinhood Chain (4663) | **ScroogeRouter** | `0x7668b4F9E949E392DC3A1B562bf03086Fd35bb82` | 10,601 B; codehash `0xd72b21b3dce1128f5114ab617a1f5ca62e5093b893e5eb97613ad1e1c5a614a0` | core swap router (`swap`, `swapMany`) |
| Robinhood Chain | ScroogeMulti | `0xCCfDFfA522F477Cd560EA79B9f07e10C0a3214a2` | 4,296 B | batch-sell wrapper; propagates router over-refund to caller |
| Robinhood Chain | ScroogeMultiBuy | `0x72F9EE853C144ad144d290bfddbb865D414C2882` | 4,144 B | retired batch-buy wrapper; same propagation (0 own balances) |
| Robinhood Chain | ScroogePartner | `0x405AE06D4204A94D341597B513116A43D10b0712` | 4,199 B | partner-site swap wrapper; same propagation (0 own balances) |
| Robinhood Chain | ScroogeSchedules | `0xCD594d87fddD72ec1C07e3A08A86c0a65402cAbd` | 10,991 B | DCA/TWAP schedules; over-refund forwarded to trader |
| Robinhood Chain | CandyRouter ×4 (retired) | `0xC545BB…`, `0xE72d5c…`, `0x3ED61A…`, `0xb5f755…` | 10–22 KB | legacy routers with same `left = balanceOf(this)` bug; 0 balances at pin |
| Elysium (99901) | ScroogeRouter | `0x42645831687C3F442ca692E09135650188A2D499` | 10,601 B; codehash `0x5b0064a5…` | same source; 0 HYPE/0 token balances at pin block 32,508,086 |

Robinhood allowlist at pin (verified by `targets(address)` + TargetActivated logs): Uniswap SwapRouter02 `0xcaf681a6…`, Uniswap UniversalRouter `0x88767899…` (only permit2Venue), Uniswap v2 Router `0x89e5db8b…`, KyberSwap `0x6131b5fa…`, Nordstern `0x603206D6…`, SushiSwap `0x8e6fd69a…`, Velora `0x6a000f20…`, Mancer router `0xa6285865…` and allowanceTarget `0x4c162690…`, RouteFun `0x27f38c4f…`/`0x2cdd127b…`/`0x15dbb64b…`. `MancerAdapter` `0x11758645…` was proposed then removed (block 104319606) and is `targets=false`.

**Pinned state (Robinhood block 147932523, hash `0x50f2fb63b565487dc0f958fba6c567b659416ffec7c304128e3d7e79d7df0924`, baseFee 20,000,000 wei, timestamp 1798410720):**
- ScroogeRouter `owner()` `0xd2DD276fA11947FdF3ABBA35344dDF3B6bA751dC`, `feeRecipient()` `0xd21Ba2Ac73E7e825F929D4b2f70228E806f439aE`, `pendingOwner()` 0, `ponsFactory()` `0x7eD598BcEf8bd9Edd8C97A195C6d13f40801EC7e`, `MAX_FEE_BPS` 100, `TARGET_DELAY` 86400, `MAX_LEGS` 16.
- ScroogeRouter native balance **0 ETH**; **53 ERC-20 balances** were confirmed at this exact block by batch `balanceOf(router)` RPC calls (all 53 match the Blockscout snapshot; 0 differences). Nominal value **$0.517839** at Scrooge API token marks; top token (18-dec fake USDG `0xA1e87F50…`) raw `11e18` worth `$0.079716`; top-8 nominal `$0.267997`.
- Auxiliary aggregator contracts (Partner/Multi/MultiBuy/Schedules/MancerAdapter/4 CandyRouter) all hold **0** native and **0** tokens at pin. (Sibling ScroogeStaking and ScroogeOTC hold expected product balances but are outside DEX aggregator custody; no aggregator path reaches them.)

## Bug

`ScroogeRouter.swap()` and `swapMany()` intend to refund only the input the venue did not spend, but compute the refund from the contract's **entire balance** instead of the current swap's leftover delta:

```solidity
// ScroogeRouter.swap() lines 267-278 (same pattern in swapMany lines 337-341)
if (s.tokenIn != ETH) {
    if (!permit2Venues[s.target]) _approve(s.tokenIn, s.target, 0);
    uint256 left = IERC20(s.tokenIn).balanceOf(address(this));   // ENTIRE balance, not delta
    if (left != 0) _push(s.tokenIn, msg.sender, left);
} else if (address(this).balance != 0) {
    _push(ETH, msg.sender, address(this).balance);                // ENTIRE ETH balance
}
```

The contract NatSpec claims it “holds nothing between transactions” and that `sweep()` is owner-only for tokens sent by mistake. In reality any pre-existing token/ETH balance (accidental transfers, airdrops, forced sends, leftovers) is paid to whoever calls a successful swap. The same `balanceOf(this)` / `address(this).balance` refund exists in:
- `ScroogeMultiBuy.multiBuy()` (retired but live; 0 own balances; can forward router over-refund to `msg.sender`)
- `ScroogePartner.swapMany()` (0 own balances; can forward router over-refund to `msg.sender`)
- `ScroogeMulti.multiSwap()` (0 own balances; forwards router over-refund to `msg.sender` for up to 8 distinct `tokenIn`s in one tx)
- `ScroogeSchedules._settle()` (router over-refund of a scheduled `tokenIn` is forwarded to the schedule trader)
- four retired `CandyRouter` instances (`swap`/`swapMany` same whole-balance refund; all 0 balances at pin; latent).

This is **not** a user-approval drain: `swap` only pulls `tokenIn` from `msg.sender`; the target allowlist (12 venues + immutable Pons curve exception) prevents arbitrary targets; `MancerAdapter` is not allowlisted; Pons curves are deterministic CREATE2 contracts from immutable `PonsV2LaunchFactory` + `PonsV2LaunchDeployer`; victim allowance controls pass.

## Path / state change (live-value PoC)

1. Attacker `0x000000000000000000000000000000000000bEEF` calls `ScroogeRouter.swap` with:
   - `target = 0x89e5DB8B5aA49aA85AC63f691524311AEB649eba` (allowlisted Uniswap v2 Router)
   - `data = 0xc45a0155` = `factory()` (no-op successful call)
   - `tokenIn = 0xA1e87F506118AD30D6A35102c6C1226A4830Dd52` (stranded token with 11e18 balance)
   - `amountIn = 0`, `tokenOut = WETH 0x0Bd7D308f8E1639FAb988df18A8011f41EAcAD73`, `minOut = 0`, `feeBps = 0`, `recipient = attacker`.
2. `_pull(tokenIn, attacker, 0)` and `_approve(tokenIn, target, 0)` succeed; `target.call(factory())` succeeds with no output; `received = 0`, `fee = 0`, `userOut = 0 >= minOut`.
3. `left = IERC20(tokenIn).balanceOf(address(this))` returns the router's full pre-existing balance `11e18`; `_push(tokenIn, attacker, 11e18)` sends it to attacker; router balance becomes 0; `_push(WETH, attacker, 0)` succeeds.
4. Same call with `amountIn=0` sweeps each of the 53 tokens (all 53 `eth_call` simulations succeed), or 8 distinct tokens in one **ScroogeMulti.multiSwap** call (verified 299e18 raw sum across top 8). A seeded/forced native ETH balance is swept by any ETH-input swap (`else if (address(this).balance != 0) _push(ETH, msg.sender, address(this).balance)`; verified with `vm.deal(router, 1 ether)`).

Before/after at pin (CI-fork PoC, block 147932523):
- Router top token `0xA1e87F50…`: `11,000,000,000,000,000,000` → `0` raw; attacker delta `+11e18` raw; router native `0` → `0`.
- Router top-8 raw sum: `299e18` → `0`; attacker delta `+299e18` raw across 8 tokens; Multi residual `0`.
- Victim WETH `1e18` with infinite approval to router: unchanged (attacker swap reverts; `1,000`-run fuzz no attacker pull).

## Economics / gate

Gas basis: Robinhood block 147932523 baseFee **20,000,000 wei** (0.02 gwei), ETH ≈ **$1,579** (Scrooge API WETH price at snapshot). Token USD marks from Scrooge API `/api/agent?action=token`.

| Path | Gas | Gas cost | Gross nominal USD | Net nominal USD |
|---|---:|---:|---:|---:|
| Top token 0xA1e87F50… single `swap(amountIn=0)` | 197,221 | $0.006228 | $0.079716 | **+$0.073487** |
| Top-8 tokens via `ScroogeMulti.multiSwap` | 1,309,052 | $0.041340 | $0.267997 | **+$0.226657** |
| All 53 tokens nominal (53 separate calls would cost more gas) | — | — | $0.517839 | positive if batched per 8 |

- **Capital required:** none (amountIn=0, msg.value=0); no flash loan, no lockup, no slippage requirement, no signature/role/allowlist/timing/oracle gate.
- **Gate:** none. Trigger is a single permissionless call; any pre-existing router token/ETH balance is immediately sweepable (including future accidental transfers until fixed).
- **Realization caveat:** current 53 balances are mostly airdrop/spam tokens with API marks; at least top tokens list substantial API liquidity (e.g. `0xA1e87F50…` API liquidity $5.39M) and several are listed liquid tokens, but actual exit value may vary. The deterministic transfer is proven; gross nominal value is $0.517839 at pin with top-8 net positive under documented low gas. This is a structural recurring sweep of any accidental real token/ETH sent to the router, not a victim-approval exploit.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_32/work/scrooge-dex-aggregator/fuzz/test/ScroogeSweep.t.sol` (`foundry.toml` in same dir).
- CI run: `52182370779` (`bash ci/ci_heavy.sh --wave 32 --slug scrooge-dex-aggregator --job fuzz --timeout 30 --command 'mkdir -p ci-output && cd fuzz && forge test --fuzz-runs 1000 -vv | tee ../ci-output/fuzz.log'`).
- Artifacts/log: `research/campaigns/remaining-defi-categories/waves/wave_32/work/scrooge-dex-aggregator/ci-artifacts/run-52182370779/audit-ci-w32-scrooge-dex-aggregator-fuzz/ci-run-fuzz.log`; log confirms **7 tests PASS (1,000 fuzz runs)**, deployed codehash `0xd72b21b3…` asserted on fork.
- Reproduce locally: `cd research/campaigns/remaining-defi-categories/waves/wave_32/work/scrooge-dex-aggregator/fuzz && ROBINHOOD_RPC=https://rpc.mainnet.chain.robinhood.com forge test --fuzz-runs 1000 -vv`.
- Evidence snapshot: `work/scrooge-dex-aggregator/evidence/` — `pin_state_router.json` (53 raw balances at pin), `router_token_values.json`, `eth_call_sweep_results.json` (53/53 success), `robinhood_codehashes.json`, `created_token_balances.json`, `pin_native_balances_created.json`, `elysium_router_source.json`, `deployer_txs_summary.json`.

## Risks / scope notes / fix

- The live-value drain at pin is of the router's stranded balances only; user ERC-20 approvals are payer-bound (`_pull` uses `msg.sender`) and not spendable by attackers (verified).
- Elysium ScroogeRouter has identical code but 0 HYPE/token balances at block 32,508,086; it carries the same latent bug for any accidentally sent funds.
- ScroogePartner/Multi/MultiBuy/Schedules and four retired CandyRouters also contain the whole-balance refund bug (0 balances at pin, latent); `MancerAdapter` had the same general adapter shape but is not allowlisted and onlyRouter.
- Sibling ScroogeStaking/OTC balances (outside target custody) were checked and are not reachable via aggregator paths.
- **Fix:** compute the refund as the caller's accounted unspent input delta (e.g. cache `balanceBefore` after pull and refund `balanceOf(this) - balanceBefore` on the exact token; for native ETH track `msg.value - valueSpent`; for `swapMany` track per-swap input balance snapshot). Native ETH branch should never push `address(this).balance` wholesale; restrict residual rescue to `sweep()` onlyOwner.

Skills applied: nemesis-auditor (Feynman→State loop, converged on whole-balance refund vs owner-only sweep mismatch; verified no user-approval path), state-inconsistency-auditor (coupled balance ↔ refund-delta invariant broken across swap/swapMany/wrappers/legacy routers), feynman-auditor (final critical check of payer binding, allowlist/Pons curve, fee/minOut, codehash equivalence, economics caveat).
