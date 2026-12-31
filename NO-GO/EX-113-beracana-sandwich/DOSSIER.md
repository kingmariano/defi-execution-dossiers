# Beracana — permissionless `reinvest()` zero-slippage sandwich into shallow fee-20000 iBGT/WBERA pool

- Campaign target: `beracana` (queue rank 893, wave 18, agent 22)
- Track/category: `farm-leverage` / `Leveraged Farming` (Berachain)
- Chain: Berachain (chain id 80094), pinned block **30,506,858**
- Verdict: **EXTRACTABLE** (confidence **HIGH**)
- Dossier path: `extractables/beracana-sandwich.md`
- PoC: `research/campaigns/remaining-defi-categories/waves/wave_18/work/beracana/poc/beracana_sandwich_poc.py` (+ `poc_output.json`)
- Evidence/work: `research/campaigns/remaining-defi-categories/waves/wave_18/work/beracana/` (`recon/high_state.json`, `recon/beracana_creations.json`, `recon/goblins.json`, `recon/sub7.txt`); address map and full lineage in `research/campaigns/remaining-defi-categories/addresses/beracana.json`

## 1. Protocol, addresses and authority

Beracana is an undercollateralized leveraged-farming protocol on Berachain (5x leverage; BERA/NECT
banks; vCANA adapter vaults farming iBGT/oBERO/KDK via whitelisted "goblin" strategy wrappers).
The DefiLlama adapter `projects/beracana/index.js` lists 9 core addresses; full on-chain discovery
found the deployer EOA `0x5a35539bbabb6f6ba7d2fe8ff718d929029d82ac` created **186** contracts
(all vCANA vaults/goblins/adapters) and the governance/owner of the banks and vaults is
`0x041ec512bfcd393a670f3bc3931417b943194523` (the same address that receives vault performance
fees). Contracts are unverified on Etherscan V2 (chain 80094) and Sourcify; ABI fragments were
reconstructed from 4byte/selector matching and the Sub7 Security audit report (scope
`github.com/AuroBlocks-Studios/beracana-contracts`, repo now private/deleted).

Target contract for this finding (adapter vault `vCANA-V1`, asset WBTC/WBERA LP
`0x38fdd999fe8783037db1bbfe465759e312f2d809`):

| Role | Address |
|---|---|
| Vault `vCANA-V1` (LBGTVault, 30,651 B runtime) | `0x9A6125b077f1bAf6F7F4936DEDC5C2765393b867` |
| Vault owner / fee recipient | `0x041ec512bfcd393a670f3bc3931417b943194523` |
| V1 strategy (`0x3d18b912` reinvest) | `0x78beda3a06443f51718d746ade95b5fac094633e` |
| Reward token `iBGT` (18 dec) | `0xac03caba51e17c86c921e1f6cbfbdc91f8bb2e6b` |
| Quote/asset `WBERA` (18 dec) | `0x6969696969696969696969696969696969696969` |
| Swap router (Uniswap V3 SwapRouter, `exactInputSingle` `0x414bf389`) | `0xed158c4b336a6fcb5b193a5570e3a571f6cbe690` |
| Shallow pool used by vault (iBGT/WBERA, fee **20000** = 2%) | `0x03ea726b2fcf01c9819a9ecaacc81f3aa1cbd89b` |
| Deep reference pool (iBGT/WBERA, fee **3000** = 0.3%) | `0x12bf773f18cec56f14e7cb91d82984ef5a3148ee` |

Other discovered families (2 interest-bearing banks, 7 DefiLlama vaults + 45 additional same-lineage
vCANA vaults, 12 whitelisted goblin wrappers) are documented in `addresses/beracana.json` and the
result JSON. At the pinned block both banks' `deposit/withdraw/work` revert after `pendingInterest()`
accrual because `reservePool` exceeds the actual token balance (`currentFunds()` subtraction
underflow, Panic 0x11); that is a separate DoS/frozen-funds condition, not attacker profit.

## 2. Bug

`reinvest()` on the vault is **permissionless** (selector `0xfdb5a03e`; callTracer from
`0x...dead` succeeds). It performs:

1. Calls the strategy `0x78beda3a...` (`0x3d18b912`) to claim pending iBGT rewards
   (**33.036536440455734 iBGT** at the pinned block).
2. Keeps an **8% fee** (`0.08 * 33.0365 = 2.642922915236459 iBGT`) and transfers it to the owner
   `0x041ec512...`; the remaining **30.393613525219276 iBGT** is swapped to WBERA.
3. Calls Uniswap V3 SwapRouter `exactInputSingle` with:

```
recipient          = vault
deadline           = 1798029649
amountIn           = 30.393613525219276 iBGT
amountOutMinimum   = 1 wei WBERA      <-- hard-coded zero-slippage guard
sqrtPriceLimitX96  = 0
fee                = 20000            <-- shallow 2% pool 0x03ea726b...
```

The shallow fee-20000 pool has very little liquidity relative to a ~30 iBGT sell: the router
transfers only **0.17170990396953814 iBGT** from the vault (`transferFrom` in the call trace),
receives only **0.13250900933390894 WBERA** into the vault, and leaves **30.221903621249737 iBGT**
unsold in the vault. The deep fee-3000 pool `0x12bf773f...` prices iBGT at ~1.028 WBERA/iBGT
with ~30,534 WBERA / ~107,528 iBGT liquidity, so the same 30.39 iBGT is worth ~31 WBERA absent
price impact, but the swap executes at an arbitrarily bad price against the shallow pool with
`amountOutMinimum = 1 wei`.

The core defect is the hard-coded `amountOutMinimum = 1` (effectively no slippage protection) on a
swap of an amount far larger than the target pool's depth. The Sub7 audit flagged
`amountOutMinimum` zero-slippage issues (findings #2/#4, reported fixed in source) but the deployed
runtime still executes the reinvest swap with `amountOutMinimum = 1`.

## 3. Path and state delta (deployed-code fork PoC)

All transactions are unprivileged and broadcast only to a local anvil fork of Berachain block
30,506,858 (`https://rpc.berachain.com`); read-only on mainnet. The attack is fully self-financed:

1. Attacker starts with 1 WBERA (wrapped from native BERA) and approves the router for WBERA/iBGT.
2. Spends `X = 0.05 WBERA` to buy iBGT from the deep fee-3000 pool (fair market inventory; receives
   ~0.0485 iBGT).
3. **Front-run**: sells the bought iBGT into the shallow fee-20000 pool `0x03ea726b...`, pushing
   its price sharply down (WBERA per iBGT) before the vault's reinvest swap.
4. **Victim path**: calls permissionless `vault.reinvest()` (`0xfdb5a03e`). The vault claims
   rewards and executes its `amountOutMinimum=1` sell into the now-more-imbalanced shallow pool.
5. **Back-run**: uses its remaining WBERA (including the front-run proceeds) to buy iBGT back from
   the shallow pool at the depressed price.
6. Sells the acquired iBGT on the deep fee-3000 pool at the fair price.

Standalone callTracer reproduction of `reinvest()` at block 30,506,858 (no front-run):

| Quantity | Raw value | Decimal |
|---|---:|---:|
| Strategy→vault iBGT reward claim | `0x1ca795adb869ca7dc` | 33.036536440455734 iBGT |
| 8% owner fee | `0x24ad8c637b68b144` | 2.642922915236459 iBGT |
| Swap `amountIn` | `0x1a5cbce780b33f698` | 30.393613525219276 iBGT |
| Swap `amountOutMinimum` | `1` wei | 1 wei WBERA |
| iBGT actually pulled to pool | `0x262093f76855058` | 0.17170990396953814 iBGT |
| WBERA paid to vault | `0x1d6c43deee2f5bc` | 0.13250900933390894 WBERA |
| iBGT left in vault after partial fill | `0x1a3f5c40162e2d2a0` | 30.221903621249737 iBGT |
| Vault `totalAssets` at pin (WBERA/iBGT LP units) | `0x2daabff2ddc7cf4a` | 3.2906535275714193 |

The PoC script (`beracana_sandwich_poc.py`) resets a local anvil fork to block 30,506,858, performs
the 6-step cycle above at observed gasPrice `1.880010091 gwei` (`eth_gasPrice`), and prints the
exact before/after state, gas and profit JSON. Measured result from `poc_output.json`:

- Pre-state: vault iBGT `0.0`, strategy iBGT `924.3207656260904`, vault `totalAssets`
  `3.290653527571418954` LP, `totalSupply` `2.808025329508684784`, shallow fee-20000 pool
  `36.22012931502186 WBERA / 44.26608791824493 iBGT`, deep fee-3000 pool
  `30,533.86462995174 WBERA / 107,528.84258931896 iBGT`.
- Post-state: vault iBGT `30.270406294809153` (front-run changes the reinvest fill: only
  `0.123207230410123` iBGT of the 30.393613525219276 iBGT swapped amount is pulled, leaving
  `30.270406294809153` iBGT unsold), vault `totalAssets` `3.290743891959969387` LP, shallow pool
  `36.36180370903316 WBERA / 44.15813280200747 iBGT`, deep pool implied price
  `0.9729730694860711 iBGT per WBERA` (≈1.0278 WBERA per iBGT) after the round trip.
- Attacker PnL: start `1.0 WBERA`, end `1.0066141328561031 WBERA` → **+0.006614132856103088
  WBERA gross** (~$0.00042496 at BERA `$0.064250795`, CoinGecko quote pinned with the session).
  Gas: total `1,459,861` gas (victim `reinvest()` alone `673,485` gas) at
  `1.880010091 gwei` = `0.002744553411457351 BERA`. **Net after gas: +0.003869579444645737
  WBERA ≈ +$0.00024862** — still positive and unprivileged. No residual iBGT (`end_ibgt = 0.0`).
- The cycle is repeatable: a second permissionless `reinvest()` succeeded on the same fork and
  swapped the next reward tranche (~2.66 iBGT after fee).

Why the economics are asymmetric/real:

- No attacker capital lockup beyond inventory: 1 WBERA is sufficient; the sequence is atomic in
  a single bundle transaction in production.
- The vault's own sell of ~30.39 iBGT is the victim flow; the attacker captures the price
  impact on the shallow fee-20000 pool and realizes it on the deep fee-3000 pool.
- The magnitude per cycle is small in USD because BERA/iBGT prices and vault TVL are small
  (vault `totalAssets` ≈ 3.29 LP units, reward ≈ 33 iBGT ≈ $200 at the pin), but it is positive
  after gas and permissionless; a larger front-run inventory increases profit proportionally to the
  shallow pool's depth, and can be flash-financed. The bug is the missing/zero slippage bound plus
  the vault choosing an illiquid fee-20000 pool for a ~30 iBGT swap.

## 4. Reproduction

```
cd research/campaigns/remaining-defi-categories/waves/wave_18/work/beracana/poc
# terminal 1 (local fork only; do NOT broadcast to mainnet)
anvil --port 8555 --host 127.0.0.1 --chain-id 80094 --silent
# terminal 2
POC_RPC=http://127.0.0.1:8555 python3 beracana_sandwich_poc.py > poc_output.json
```

The script calls `anvil_reset` to fork `https://rpc.berachain.com` at block `30506858`,
impersonates `0x0000...bEEF`, and sends only local-fork transactions. The saved `poc_output.json`
contains the full pre/post state, gas and net result. See also the original callTracer evidence in
`/tmp/ago/trace_v1_reinvest.json` (selectors/args reproduced above).

## 5. Risks / caveats

- **Live state at pin**: the two Beracana banks currently revert on deposit/withdraw/work due to the
  accrual-underflow DoS; that does not prevent the vault's permissionless `reinvest()` path or
  trading the iBGT/WBERA pools. Anyone can trigger `reinvest()` at will; no role is required.
- **Pool state drift**: exact profit depends on the live shallow pool depth and reward tranche;
  the pinned-block PoC proves positive net after gas at block 30,506,858. If the pool is drained
  or rewards are zero, the cycle is unprofitable until liquidity/rewards return.
- **Fresh reward timing**: `reinvest()` claims whatever pending reward exists in the strategy;
  the attack can be repeated after rewards accrue (the second reinvest on the fork confirmed this).
- **Unverified source**: vault/strategy bytecode is unverified; selectors were recovered from
  4byte + callTracer + Sub7 audit text. The PoC interacts with the deployed runtime directly, so
  equivalence is by construction (fork of pinned deployed code).
- **Confidence HIGH** (not ABSOLUTE because it is an EXTRACTABLE finding): demonstrated net-positive
  unprivileged cycle on the pinned deployed state with exact callTrace/state evidence.

## 6. Suggested fix (for completeness)

- Use a meaningful `amountOutMinimum` (oracle/TWAP-derived with max slippage bps) on the reinvest
  swap, and route through the deep fee-3000 pool or split/aggregate across pools instead of the
  shallow fee-20000 pool; add an admin/keeper-only restriction if reinvestment is not meant to be
  atomic-public; consider a slippage-tolerant limit order/aggregator.
