# Slingshot — arbitrary Curve module pool drains FUSDC held by SlingshotFlex Executioner

**Target:** `slingshot` — Slingshot (DEX Aggregator, aggregators track, wave 32 / agent 19)
**Verdict:** `EXTRACTABLE` (no EX number assigned; parent assigns from EX-01)
**Confidence:** MEDIUM (code path and live balance proven on deployed Arbitrum code; net profit is positive but small and gas-sensitive)
**Chain:** Arbitrum One (live value). The same legacy V2/Flex module architecture exists on Ethereum, Polygon, Optimism, BSC and Base, but the only non-dust live Executioner token balance found is on Arbitrum.
**Pinned snapshot:** Arbitrum block `537282665` (L1 reference block `26725072`), snapshot in `work/slingshot/evidence/exploit_state_snapshot.json`; PoC executed on a fresh Arbitrum mainnet fork in CI run `52190305255` (artifact under `work/slingshot/ci-artifacts/run-52190305255/`).

## Affected addresses

| Chain | Contract | Role | Code / selector evidence | Balance at snapshot |
|---|---|---|---|---:|
| Arbitrum | `0xAA135b6EB5943B6EB9a6C0d2b4d9184454159670` | SlingshotFlex core (`executeTrades` selector `0x7cfb0a7e`, `executioner()`, `approvalHandler()`, `moduleRegistry()`, `vault()`) | 7,326 bytes, 20 selectors | 0 ETH; holds no FUSDC itself |
| Arbitrum | `0x3C6A4e49Ef7584033A0956eac0e5DE3feEDf69E0` | Executioner (delegatecall context for registered modules; `owner()` = core) | 4,108 bytes | **91,328 FUSDC** (0.091328 Fluid USDC, 6 dp) + 0 ETH / 0 WETH / 0 USDC / 0 USDC.e |
| Arbitrum | `0x8571eb9b18201dFA3e48fFc5c37B61b52f63A975` | Registered Curve module (`swap(address curvePool,address iToken,address jToken,int128 i,int128 j,uint256 dx,bool tradeAll,bool underlyingTokens)`, selector `0x90630a2c`) | active in new registry `0x493248...` | 0 |
| Arbitrum | `0x493248DBe86CF948EE3842E976e53Ca89caAb158` | ModuleRegistry; `isModule(0x8571...) == true`; `slingshot() == 0xAA135...` | `isModule` selector `0x42f6e389` | 0 |
| Arbitrum | `0x846f737CC05f2fB104c03DcA71E1228351001c42` | ApprovalHandler; core has `SLINGSHOT_CONTRACT_ROLE` | `transferFrom` onlySlingshot | 0 |
| Arbitrum | `0x4CFA50B7Ce747e2D61724fcAc57f24B748FF2b2A` | Fluid USDC (FUSDC) drained token ⚠ note: address is the Arbitrum Fluid USDC token, 6 decimals; DEXscreener/CoinGecko price used below | ERC-20 | — |

Legacy V2 context (`0x5543550D65813c1Fa76242227CbBA0A28a297771` core / `0x63850f9dCcfc839534d5Dc69333403c90C10c6FD` Executioner) additionally holds 0.001555 USDC.e + 0.000851 FUSDC dust (`executioner` token balances below are not protocol user claims); that dust is not included in the main economics because a separate exploit transaction would not be net-positive after gas.

## Bug

Two properties combine:

1. **Module parameters are caller-controlled.** SlingshotFlex `executeTrades(...)` is permissionless, accepts an arbitrary `TradeFormat[] trades` and only checks that each `moduleAddress` is in the module registry. The registered Curve module `0x8571...` takes a caller-supplied `curvePool` address, approves that address for `IERC20(iToken).balanceOf(address(this))` when `tradeAll=true` (using `LibERC20Token.approveIfBelow`), and calls `ICurvePool(curvePool).exchange(...)` from the Executioner's delegatecall context.
2. **The Executioner holds previously stranded tokens and the module spends the full balance.** In the Executioner context, `address(this)` is `0x3C6A...`; the Curve module reads `FUSDC.balanceOf(0x3C6A...) == 91,328`, calls `FUSDC.approve(attackerControlledPool, 91,328)`, then calls `attackerControlledPool.exchange(...)`. The attacker's fake pool implementation executes `FUSDC.transferFrom(0x3C6A..., beneficiary, 91,328)` using that freshly granted allowance.

The core's output check does not protect the Executioner's pre-existing balance because the attacker chooses a different token pair (`fromToken = attacker contract ERC20`, `toToken = WETH`). The core measures the Executioner's WETH output after the trade; the attacker's fake pool sends 1 wei WETH back to the Executioner during `exchange` so `finalAmountMin = 1` is satisfied. The core then pays that 1 wei WETH to the attacker (`recipient`), while the stolen FUSDC is already sent to the attacker by the fake pool. The core's own native balance and admin-rescue balances are never touched.

This is an unprivileged, permissionless call; it does not require a Slingshot admin/owner role, a signed backend quote, or victim interaction. It is a direct extraction of ERC20 funds held by the Executioner contract (the protocol's Executioner is a shared delegatecall environment for every user's trade; any token accidentally left there is spendable through the same open module path).

## Path / state change (Arbitrum PoC)

1. Attacker deploys `Exploit` (in `work/slingshot/fuzz/test/SlingshotArb.t.sol`), which also acts as a minimal ERC20 (`fromToken`) and as the malicious Curve pool. It gives itself 1 atomic unit of its own token and approves `0x846f...` (ApprovalHandler) for 1 unit.
2. Attacker calls `Exploit.attack{value: 1 wei}()`:
   - wraps 1 wei into WETH (held by the exploit contract);
   - calls `0xAA135...executeTrades(ExploitToken, WETH, 1, [CurveModule.swap(pool=Exploit, iToken=FUSDC, jToken=FUSDC, i=0, j=1, dx=0, tradeAll=true, underlying=false)], 1, attacker, false, 0)`.
3. Core pulls 1 ExploitToken from the exploit contract via ApprovalHandler into the Executioner (fromToken), measures Executioner's WETH balance, and calls `executioner.executeTrades(trades)` (selector `0xc62bd31d`).
4. Executioner delegatecalls the registered Curve module `0x8571...`; the module reads `FUSDC.balanceOf(Executioner) = 91,328`, approves `Exploit` pool for 91,328 FUSDC, and calls `Exploit.exchange(...)`.
5. `Exploit.exchange` transfers 91,328 FUSDC from the Executioner to `attacker` and transfers 1 wei WETH to the Executioner (from the exploit contract's wrapped 1 wei).
6. Core measures Executioner WETH balance = 1 wei (initial measured after token pull was 0), passes `finalAmountMin=1`, and calls `executioner.sendFunds(WETH, attacker, 1)`; attacker receives the 1 wei WETH back. The FUSDC transfer is final.
7. Net result: attacker keeps 91,328 FUSDC; Executioner FUSDC is zero; core/old-core admin balances are unchanged.

Before / after at Arbitrum fork:

- Executioner `0x3C6A...` FUSDC: `91,328` → `0` atomic units (−0.091328 FUSDC)
- attacker FUSDC: `0` → `91,328` atomic units (+0.091328 FUSDC)
- attacker ETH/WETH: net ~0 (sends 1 wei, receives 1 wei; gas only)
- SlingshotFlex core `0xAA135...` ETH: 0 → 0; native token/balance unchanged
- old V2 core `0x554355...` ETH 0.0281 and DAI 13.0: unchanged

## Economics

- Gross value: `0.091328 FUSDC × $0.898297/FUSDC = $0.08203` (CoinGecko token price at snapshot; FUSDC is Fluid USDC).
- Gas measured by the deployed-code PoC: deploy `Exploit` `623,287` gas + `attack()` `313,143` gas = **936,430 gas**. At Arbitrum base fee observed in the PoC (`20,000,000` wei = 0.02 gwei) and ETH `$1,607.96`:
  `936,430 × 20,000,000 wei = 18,728,600,000,000 wei = 0.0000187286 ETH ≈ $0.03011`.
- Net profit before any priority fee: **≈ +$0.0519** per exploit. Even at 2× base fee (~$0.060 gas), the path remains positive; at >~2.7× base fee it becomes negative. This is why confidence is MEDIUM rather than HIGH.
- Capital required: 1 wei ETH for the WETH round-trip plus deploy/attack gas; no flash loan, no slippage, no oracle, no timing gate, no allowlist/signature. The exploit contract can be reused for repeated sweeps if more FUSDC/dust accumulates.
- Other balances found at snapshot (not counted in net): old V2 Executioner `0x6385...` holds 0.001555 USDC.e + 0.000851 FUSDC (~$0.0023, separate tx gas > value), Polygon Executioner `0x706c...` holds 0.000166 USDT0, Base Executioner `0x7659...` holds 149 atomic USDC ($0.000149), and core contracts hold admin-only rescue balances (e.g., Base core `0xe633...` 0.120791 ETH, Arbitrum old core 13 DAI, Polygon old core 30.61 MATIC + 0.1 WPOL, BSC core 0.0145 BNB + 0.01 USDC). Those core balances are protected by `rescueTokens` onlyAdmin; they are not reachable by this permissionless path.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_32/work/slingshot/fuzz/test/SlingshotArb.t.sol`
- CI: `bash ci/ci_heavy.sh --wave 32 --slug slingshot --job poc-fuzz-invariant3 --timeout 45 --command 'cd fuzz && set -o pipefail; forge test -vv 2>&1 | tee ../ci-output/slingshot_tests.log'`
- CI run: `52190305255` — status success, artifact:
  `research/campaigns/remaining-defi-categories/waves/wave_32/work/slingshot/ci-artifacts/run-52190305255/audit-ci-w32-slingshot-poc-fuzz-invariant3/`
- Key result from CI log (`.../ci-output/slingshot_tests.log`):
  - `[PASS] testPoC_drainExecFUSDC()` — `exec FUSDC before: 91328`, `exec FUSDC after: 0`, `attacker FUSDC: 91328`, `deploy gas: 623287`, `attack gas: 313143`.
  - `[PASS] invariant_core_admin_funds_preserved() (runs: 100, calls: 50000, reverts: 0)`
  - 4 fuzz properties × 1,000 runs = 4,000 fuzz runs, including known-positive `VulnApprovalRouter` approval drain (1,000/1,000 fires) and admin-rescue revert fuzz.
- Local reproduction:
  `cd research/campaigns/remaining-defi-categories/waves/wave_32/work/slingshot/fuzz && forge test --match-test testPoC_drainExecFUSDC -vv`
  (the test forks `https://arbitrum-one-rpc.publicnode.com` at latest; at the pinned snapshot block `537282665` the balance is 91,328 FUSDC).

## Risks / notes

- The attacker contract is a combined minimal ERC20 + fake Curve pool; no external protocol, oracle, or special token behavior is needed. The fake pool only uses `FUSDC.transferFrom` and a 1-wei WETH transfer.
- Fix direction: registered modules must not accept user-controlled arbitrary call targets/pools without validating them against canonical factories/pools, and modules should only spend an amount attributable to the current trade (measured balance delta), never the Executioner's entire pre-existing token balance. The core should also measure the Executioner's token deltas before/after in a way that cannot be satisfied by returning a different token, and should sweep/refund only trade-attributable amounts.
- The same architectural pattern exists in legacy V2 cores (`executeTrades` `0x06e75722`/`0xedf15928`) whose registry modules include arbitrary-pool Curve modules; currently their Executioners hold only dust or zero, but any future token sent there is at risk.
- Slingshot's hosted app was sunset on 2026-02-28 and DefiLlama TVL is $0; the live Solidity contracts remain callable and the Arbitrum Executioner balance is live.
- Canto deployments were not recoverable: every listed RPC/explorer endpoint failed/timed out, DefiLlama Canto TVL is $0, and Canto is recorded as a dead-chain exclusion in `addresses/slingshot.json`; it does not affect the Arbitrum finding.

## Skills used

`nemesis-auditor` + `state-inconsistency-auditor` + `feynman-auditor`:
- State inconsistency: identified coupled state between the Executioner's pre-existing token balance and the modules' `tradeAll`/`balanceOf(address(this))` accounting; mapped core vs Executioner delegatecall context and verified core admin-only balances cannot be reached.
- Feynman: challenged the naive "modules are stateless" assumption, traced each call from `executeTrades` through `ApprovalHandler` and `Executioner.delegatecall`, questioned whether the core's `finalAmountMin` check could be bypassed, and validated the complete two-token round-trip on the deployed Arbitrum fork.
- Nemesis loop: converged on an concrete exploit that satisfies the core's min-output check while draining pre-existing Executioner ERC20 funds, then verified net economics, known-positive control, and invariant coverage in CI.
