# WagmiDAO — redeem contract pays 1USDC at ~612x the GMI market price, allowing an unprivileged buyer to drain the 0.692 1USDC residual

**Campaign:** remaining-defi-categories / wave 68 / agent 16
**Target:** WagmiDAO (`wagmidao`, Reserve Currency, `stablecoins` track)
**Chain:** Harmony One (chain id 1666600000)
**Pinned block:** 93,624,315 (timestamp 1789051303; Harmony final block, chain halted after this block)
**Verdict:** EXTRACTABLE (confidence HIGH; path deterministic on deployed code; Harmony is halted so execution requires a chain restart or fork, as with wave-68 `reverse`)
**Dossier path:** `extractables/wagmidao-redeem-ratio-arbitrage.md` (no EX number assigned)

## Addresses

| Role | Address | Notes |
|---|---|---|
| Vulnerable redeem contract C | `0x0D4db79a2927de0bc1C7236aeEd9096c54306c3a` | Runtime code 4,321 bytes (c4321 cluster), `owner()` = 0x4ec5… EOA, `usdc()` = 1USDC, `wagmi()` = GMI, `ratio()` = `45454545454545`, 1USDC balance = `692000` raw (**0.692 USDC**), GMI balance = `14e18` raw (14 GMI) |
| Same-code redeem contract A | `0x5cE6B9bc3754568946D59C18039412b73b80ab94` | owner 0xe10e…, ratio 45,454,545,454,545, 1USDC balance `0`, holds 11,588,977.112456916424748866 GMI (redeemed GMI stuck; owner-only `0xb148f4ce`) |
| Same-code redeem contract B | `0x37a26727b7eA4AC859cb65bd1a322eBa814c5e7E` | owner 0x4ec5…, ratio 50,000,000,000,000, 1USDC balance `0`, holds 252 GMI |
| GMI token | `0x8750F5651AF49950b5419928Fecefca7c82141E3` | WagmiToken 18 decimals, supply 57,456,506.767707342893456420 GMI; minter = WagmiEarn 0xf046… |
| 1USDC token | `0x985458E523dB3d53125813eD68c274899e9DfAb4` | Harmony 1USDC, 6 decimals, totalSupply 22,260,389.512035; symbol `1USDC` |
| GMI/1USDC pair | `0x73919726cC9d988cEa1a378772e5f775dF33C049` | token0 GMI, token1 1USDC; reserves 7,693,082.757854939273112028 GMI / 276.207297 1USDC at block 93,624,315 |
| 1USDC/WONE pair | `0x14e505d9961Ee91AbC151da22D4DAcB1366e0EC1` | token0 1USDC, token1 WONE; reserves 1.106485 1USDC / 6.105841487496187575 WONE (WONE ≈ $0.18122) |
| WONE | `0xcF664087a5bB0237a0BAd6742852ec6c8d69A27a` | wrapped native ONE, 18 decimals |
| Attacker | `0x000000000000000000000000000000000000bEEF` | unprivileged EOA; starts with 0 tokens, 0.02 ONE capital |

All addresses were discovered from scratch (no prefetch): 4 team EOAs scanned via CREATE-nonce sweeps (nonces 23, 209, 9562, 2254) produced 26 contracts; `SwapFactoryFinal` 0xfe33… produced 21 LP pairs; see `addresses/wagmidao.json` and `work/wagmidao/evidence/deployer_all_contracts.json`. The three c4321 redeem contracts are deployer-created contracts outside the DefiLlama adapter and outside the audited repo.

## Bug

The 4,321-byte redeem contract `0x0D4d…` (and its two siblings) exposes a public, unauthenticated fixed-rate redemption:

```solidity
// decompiled from deployed runtime bytecode (panoramix; no owner check on redeem)
function redeem(uint256 amount) public {
    require(GMI.transferFrom(msg.sender, address(this), amount), "wagmi tranfer failed!");
    redeemed[msg.sender] += amount;                    // SafeMath checked add; unused except getter
    require(USDC.transfer(msg.sender, amount / 45454545454545), "usdc transfer failed");
}
```

`amount` is GMI in 18 decimals and `USDC.transfer` amount is in 1USDC 6 decimals. At `ratio = 45,454,545,454,545`, 1 whole GMI (`1e18` raw) redeems for:

`1e18 / 45,454,545,454,545 = 22,000` raw 1USDC = **0.022 USDC per GMI**.

At the pinned block, the GMI/1USDC pair prices GMI at `276.207297 / 7,693,082.757854939273112028 = 0.0000359035 USDC per GMI`, and the GMI/WONE pair independently confirms `364.719000215649640090 WONE / 1,818,883.529481558022035644 GMI × 0.1812174459926464 USDC/WONE = 0.00003633 USDC/GMI`. The redeem ratio overpays by a factor of **~612x**. No access control, signature, allowlist, staking requirement, or time/block check exists on `redeem()` (only `transferFrom` of caller-owned GMI). The only limitation is the contract's 1USDC balance: `0x0D4d…` holds exactly `692,000` raw 1USDC = **0.692 USDC**.

## Exploit path (Foundry fork at block 93,624,315)

PoC: `research/campaigns/remaining-defi-categories/waves/wave_68/work/wagmidao/poc/test/WagmiRedeemPoC.t.sol` (`test_Exploit_RedeemRatioArbitrage`).

1. Attacker wraps `0.02 ONE` to WONE (18 decimals) — only capital.
2. On pair `0x14e5…` (1USDC/WONE), attacker sends `11,089,718,972,889,347` wei WONE (`0.011089718972889347 WONE`, worth `~0.00201 USDC`) and receives `2,000` raw 1USDC (`0.002 USDC`) via `swap(2000,0,attacker,"")`.
   Exact input quote: `rWONE * 2000 * 1000 / ((rUSDC - 2000) * 997) + 1 = 11,089,718,972,889,347` wei WONE.
3. On pair `0x7391…` (GMI/1USDC), attacker transfers the `2,000` raw 1USDC to the pair and calls `swap(amount0Out = 55,537,621,358,156,083,571, 0, attacker, "")`, receiving `55.537621358156083571 GMI` (more than the `31.45454545454514 GMI` required).
4. Attacker approves `0x0D4d…` for `31,454,545,454,545,140,000` raw GMI and calls `redeem(31,454,545,454,545,140,000)`. Contract transfers `31,454,545,454,545,140,000 / 45,454,545,454,545 = 692,000` raw 1USDC to attacker and 31.45454545454514 GMI to itself (matching the deployer's own token accounting).
5. Result: attacker 1USDC balance `692,000` (0.692 USDC), contract 1USDC balance `0`; attacker keeps leftover `24.083075903610943571 GMI` (ignored conservatively in net value) and `~0.008910281027110653 WONE` leftover.

### Before / after state deltas (block 93,624,315)

| Account / item | Before | After | Delta |
|---|---:|---:|---:|
| Attacker WONE after wrap | 0.02 WONE | 0.008910281027110653 WONE | −0.011089718972889347 WONE |
| Attacker 1USDC | 0 | 0.692000 USDC | +0.692000 USDC |
| Attacker GMI | 0 | 24.083075903610943571 GMI (leftover) | +24.083075903610943571 GMI |
| Redeem contract 0x0D4d… 1USDC | 0.692000 USDC | 0 | −0.692000 USDC |
| Redeem contract 0x0D4d… GMI | 14 GMI | 45.45454545454514 GMI | +31.45454545454514 GMI |
| GMI/1USDC pair 1USDC reserve | 276.207297 USDC | 276.209297 USDC | +0.002000 USDC |
| GMI/1USDC pair GMI reserve | 7,693,082.757854939273112028 GMI | 7,693,027.220233581117028457 GMI | −55.537621358156083571 GMI |
| 1USDC/WONE pair 1USDC reserve | 1.106485 USDC | 1.104485 USDC | −0.002000 USDC |
| 1USDC/WONE pair WONE reserve | 6.105841487496187575 WONE | 6.116931206469076922 WONE | +11,089,718,972,889,347 wei WONE (+0.011089718972889347 WONE) |

### Economics

- Initial attacker value measured in 1USDC raw via the 1USDC/WONE pair price: `0.02e18 * 1,106,485 / 6,105,841,487,496,187,575 = 3,624` raw 1USDC = **0.003624 USDC**.
- Final attacker value: `692,000` raw 1USDC + `8,910,281,027,110,653` wei WONE × `1,106,485 / 6,105,841,487,496,187,575` = `1,614` raw 1USDC ≈ **0.693614 USDC** (leftover 24.08 GMI not valued).
- **Net profit = ~689,990 raw 1USDC = ~0.68999 USDC** before gas.
- Gas: Harmony `eth_gasPrice = 100 gwei` at block 93,624,315; Foundry reports **584,865 gas** for the full path (`poc.log`), gas cost = `584,865 × 100 gwei = 0.0584865 ONE = 0.0584865 WONE × 0.1812174459926464 USDC/WONE ≈ 0.010600 USDC`, so net after gas is still **≈0.67939 USDC**.
- No flash loan, no privileged key, no role, no capital lock beyond one transaction. The lost 1USDC is the residual balance left in the deployer’s wind-down redeem contract (owner 0x4ec5…); the owner-only `withdrawUsdc()` could have swept it but did not.

## Caveats / risks

- **Harmony final block:** Harmony One stopped producing blocks at 93,624,315 (timestamp 1789051303, 2026-09-10) and is sunsetting; a mainnet transaction cannot currently be mined. The PoC proves the deterministic path on a pinned-state fork, exactly as wave-68 `reverse` (`extractables/reverse-emptypool-reward-callfee.md`) records a Harmony fork exploit at block 93,624,315. On any live/restarted Harmony state with these contracts and the residual 0.692 1USDC, an ordinary EOA can execute it.
- **Value size is small ($0.69)** because only `0x0D4d…` has a nonzero 1USDC balance; the two sibling redeem contracts hold zero 1USDC (verified by `test_Control_ZeroUsdcRedeemNotProfitable`). The 11.59M GMI held by `0x5cE6…` is not attacker-withdrawable (owner-only `0xb148f4ce`).
- The 1USDC/WONE and GMI/1USDC pairs are thin; quotes above use exact pinned reserves and the PoC asserts the exact amounts. Slippage is bounded because only 2,000 raw 1USDC is traded against 276.2 USDC and 7.69M GMI reserves.
- **Falsifier:** the path is falsified if `0x0D4d…` has 1USDC balance 0 at the audit block, its `redeem(uint256)` is not callable by an arbitrary EOA or does not transfer `amount / 45454545454545` 1USDC, or the GMI purchase + redeem combination produces a net non-positive balance delta. None of these hold at block 93,624,315.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_68/work/wagmidao/poc
forge test --match-test test_Exploit_RedeemRatioArbitrage -vv
```

The test uses `vm.createSelectFork("https://api.harmony.one", 93_624_315)` and deployed runtime bytecode; assertions require attacker final 1USDC = `692000`, contract 1USDC = `0`, and net value gain > 0.68 USDC. Observed run (5.77 s, 584,865 gas) log at `work/wagmidao/evidence/poc.log`:

```
[PASS] test_Exploit_RedeemRatioArbitrage() (gas: 584865)
  initial_wone: 20000000000000000
  wone_spent: 11089718972889347
  final_wone: 8910281027110653
  gmi_bought: 55537621358156083571
  gmi_redeemed: 31454545454545140000
  leftover_gmi: 24083075903610943571
  initial_value_usdc_1e6: 3624
  final_value_usdc_1e6: 693614
  profit_usdc_1e6: 689990
```

Local fallback: CI dispatch `ci/ci_heavy.sh --wave 68 --slug wagmidao --job poc` and `poc2` failed with GitHub Actions `startup_failure` (run ids 52852645586, 52852699821; 0 jobs/artifacts), so the short local fork PoC was run (5.77 s, below the 60 s short-test threshold; completed without leaving any anvil/forge process).

## Fix

- Do not leave public fixed-rate redemption open when the quoted ratio is not backed by a bounded reserve; add `require(usdc.balanceOf(address(this)) >= amount / ratio)` (already implicitly required by transfer), cap/reconcile ratio to oracle, and sweep residual 1USDC to a guarded treasury via owner-only `withdrawUsdc()` (owner already has that function).
- The core issue is operational: a stale fixed redeem ratio of `45,454,545,454,545` (0.022 USDC/GMI) was left live after the GMI market collapsed (~0.000036 USDC/GMI) and the contract was left with 0.692 1USDC. Sweep idle 1USDC or pause/renounce after wind-down.

## Skills used

- **nemesis-auditor:** Feynman first pass mapped all value stores (pair reserves, redeem contracts, FamilyContract, AutoStake, WagmiEarn, bonds, withdrawers, Treasury, Timelock) and flagged the three undeployed-from-adapter redeem contracts as the novel code/state surface; State pass traced `redeem()`’s token-in / USDC-out coupling and confirmed no balance/ratio aux state reconciles the ratio to market; feedback pass ruled out AutoStake/WagmiEarn/bond routes (nonReentrant, lpSupply accounting, exact 1USDC/17 remittance), leaving the fixed-ratio redeem path.
- **state-inconsistency-auditor:** Coupled map: GMI balance of redeem contract ↔ 1USDC reserve; mapped `redeem()` mutation (GMI in, USDC out, `redemption[caller] += amount`) vs owner-only `withdrawUsdc`/`0xb148f4ce`; found ratio constant decoupled from market reserves and no pausing/rate update; parallel path comparison with `FamilyContract` old/new (block check + burn permission) separated the live path from blocked ones.
- **feynman-auditor:** Asked why `redeem()` exists without access control or freshness check, why amount division uses 18→6 decimals at ratio that yields 0.022 USDC/GMI when pair price is 0.000036, and what breaks if GMI is bought from the pair and redeemed same-block; verified with forked PoC (`test_Exploit_RedeemRatioArbitrage`) showing +0.68999 USDC net and contract 1USDC drained to zero.
