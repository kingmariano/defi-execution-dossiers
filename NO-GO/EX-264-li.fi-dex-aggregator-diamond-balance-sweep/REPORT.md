# EX-264 — LI.FI DEX Aggregator — Nibiru/multi-chain

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:14:04Z / Nibiru block **53863438** (hash `0xde1ba9b7a1f9…`); fork test at block **53871244**
**Dossier:** `extractables/executable_now/EX-264-li.fi-dex-aggregator-diamond-balance-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The deployed `LiFiDiamond` on Nibiru (chainId 6900) still holds the same pre-existing
**100.000003 NIBI** (`100000003000000000000` wei) and the same selector-whitelisted `FeeForwarder`
(`0x0e8ae67f` on `0xC802…209F`) lets any caller sweep the Diamond's entire native balance with a
zero-value, zero-approval call. A fresh fork test at block **53871244** drains it in **73,066 gas**
to a fresh attacker (`diamond_balance_before = 100000003000000000000`, `after = 0`). However, at
fresh prices and gas the **all-in net is only $0.0538** (Nibiru NIBI atomic mark $0.03484 plus net
$0.01895 of WETH dust across 7 chains; gas on Nibiru is 0 at the pin), and every other Diamond
dust balance freshly checked is 1–21 wei or negative after gas. This is **far below the $5 GO
floor** and there is no loop/stream. **NO-GO / no_go.** If NIBI has no liquid exit, realizable
value is **$0**.

## 1. Dossier re-derivation against live state

- **Chain / addresses:** Nibiru chainId 6900; `LiFiDiamond` `0x926c22Dc753E543Cf9CaB75CeEB46ecf865d006a`
  (code size **5,176 B**, owner `0x923727995deeacedad4f4701e47cfc9641b8c93f`, native balance
  `100000003000000000000` wei); `GenericSwapFacetV3` routed via Diamond selectors
  (`0x8C3a475f88f047984De3f982792118d1Da497313` per dossier); `FeeForwarder`
  `0xC8023EBcD005A572F0Ac3abB4bE7B86Ae5eF209F` (code size **4,390 B**).
- **Whitelist live read:** `getAllContractSelectorPairs()` at pin returns 4 contracts; the
  FeeForwarder entry has selectors `0x332d746b`, **`0x0e8ae67f`**, `0x39db035e` (decoded in
  `evidence/live_state.json`). This is the exact whitelisted selector used by the PoC.
- **Bug path in deployed code:** `swapTokensMultipleV3ERC20ToNative(bytes32,string,string,address,uint256,SwapData[])`
  with `SwapData{callTo: FeeForwarder, approveTo: FeeForwarder, sendingAssetId: 0, receivingAssetId: 0,
  fromAmount: 0, callData: 0x0e8ae67f (forwardNativeFees([])), requiresDeposit: false}`. `requiresDeposit=false`
  skips the token pull; `_executeSwaps` checks the FeeForwarder/selector whitelist and calls it with
  `msg.value=0`; `_transferNativeTokensAndEmitEvent` reads `address(this).balance` and sends **all**
  of it to `_receiver`. No owner role, no approval, no capital.
- **Fresh fork proof:** `evidence/nibiru_fork_test.log` — `forge test --match-contract NibiruExploitTest -vv`
  at latest fork block **53871244** (`NIBIRU_FORK_BLOCK` unpinned because public Nibiru RPC prunes
  older state): `[PASS] test_exploit_multipleV3ERC20ToNative_sweeps_diamond_eth()` gas **73,066**;
  Diamond balance `100000003000000000000 -> 0`; attacker gain `+100000003000000000000` wei.
  `[PASS] test_state_nibiru_diamond_native_balance()` also passes (chain 6900, owner timelock,
  balance > 100 ether, selector correct).
- **Upgrade/pause/guard:** no change at pin; owner remains `LiFiTimelockController`
  `0x923727995deeacedad4f4701e47cfc9641b8c93f`; diamond code size unchanged; path reachable.

### Fresh state vs dossier

| Item | Dossier (pin 53593626, 2026-12-27) | Live (pin 53863438 / fork 53871244) | Difference |
|---|---:|---:|---|
| Nibiru block height | 53,593,626 | **53,863,438** | +269,812 blocks (~3 days) |
| Diamond code size | 5,176 B | **5,176 B** | unchanged |
| Diamond native balance | 100.000003 NIBI | **100.000003 NIBI** | unchanged |
| FeeForwarder whitelist `0x0e8ae67f` | present | **present** (decoded 4th entry) | unchanged |
| Fork gas | 73,066 | **73,066** | unchanged |
| Headline net | $0.0556 | **$0.0538** | price mark changed: NIBI $0.00035977→$0.00034839, ETH $1589.97→$1541.33; fresh gas/price arithmetic gives $0.0538 |
| Selected WETH dust chains | 7 chains | **unchanged raw balances** (0g 929497718108, Fuse 1399421549728, Kaia 6871232828295, Sei 678529107919, Stable 750000000000, Vana 698430336414, XDC 1384650891591 wei) | Telos WETH rose 43,454,430,799 wei but remains negative after gas; not counted |
| Mainnet 71 token dust | dossier 1–21 wei | **fresh mainnet pin 26740823: all 1–21 wei, no larger balance** | confirmed negligible |

No dossier claim of code/state was wrong; the dossier's profit was correctly small but slightly
overstated because token prices fell. The dossier also omitted that Nibiru is now documented as
having Stargate (LayerZero) bridging; that route is still several orders of magnitude more
expensive than $0.05 and does not change the verdict.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Nibiru:** Nibiru docs list **Stargate (LayerZero)** as the canonical bridge for
  ETH/USDC/USDT and third-party routers (Swing/Squid/Oku). A live quote was not obtained; any
  Stargate/LayerZero message fee + destination gas is **>= several cents to dollars**, already
  above the $0.0348 NIBI mark. No live route was found in LI.FI `/v1/chains` (Nibiru 6900 is not
  listed per dossier evidence). **UNVERIFIED** exact current fee; fallback CEX deposit is also
  uneconomic for 100 NIBI. The exploit itself needs **zero working capital** and **zero gas** at
  the pinned Nibiru state (baseFee=gasPrice=0), so funding is only needed if one insists on
  moving the output.
- **Nibiru → ETH:** reverse Stargate or Oku/Squid bridge; asset NIBI/WNIBI; fixed bridge
  minimum/fee > the entire $0.054 gross. Fallback: CEX deposit minimum also > value. **No
  economical repatriation exists → realizable value is $0 if no local NIBI exit is assumed.**
  Even at the CoinGecko mark, total net is $0.0538, still <$5.
- **Other dust chains:** each WETH dust balance is $0.00108–$0.0109; Across minimum deposit
  quoted elsewhere on this campaign is ~0.50 USDC, greater than every individual chain dust
  (and greater than the combined $0.019). No bridge can economically repatriate these. Gas-token
  acquisition is dust; the selected chains are all net positive only by fractions of a cent.
- **Net repatriated value:** $0 with any real bridge; $0.0538 only under an unrealistic zero-cost
  atomic mark. Either way **NO-GO**.

## 3. Private mempool / front-running

- **Nibiru:** no public Flashbots Protect / MEV Blocker / bloXroute Protect endpoint is documented
  for Nibiru (Flashbots/MEV Blocker are Ethereum mainnet; bloXroute Protect list is ETH/BSC/Base/
  Solana). No private relay exists; mitigation is a single atomic call and the fact that the prize
  is $0.05 dust. If the user's RPC offers private tx submission, use it; otherwise submit to
  `https://evm-rpc.nibiru.fi` (or own node). Copycat analysis: a searcher who sees
  `swapTokensMultipleV3ERC20ToNative` can copy it, but gains the same ~$0.05; worst-case loss is
  gas (zero at pin) and no capital. No private-mempool command exists for Nibiru.
- **Selected WETH dust chains:** no meaningful private relay; same single-call sweep; copycat value
  $0.001–$0.011; not worth MEV. On chains with bloXroute/48Club private routes (not relevant at
  these values), submit privately; otherwise public RPC is acceptable because loss is dust.

## 4. Flashloan feasibility

Every hypothesis is resolved with exact arithmetic; principal is **0**, so no flashloan is needed:

1. **Atomic flashloan of required asset:** required principal = **0 token units**. Nibiru has no
   verified Aave V3 Pool / Balancer V2 Vault / Morpho / Euler deployment found in reliable public
   sources; even if one existed, borrowing 0 costs 0. Fee = 0, repayment = 0. Path uses
   `msg.value=0`, `transferFrom(0)` skipped via `requiresDeposit=false`.
2. **Acquisition-only flashloan:** no token acquisition; output is native NIBI already held by the
   Diamond. 0 borrow, 0 fee.
3. **LP/receipt/PT token flashloan:** not applicable — no LP/receipt/PT token is involved; the
   target is the contract's own native balance.
4. **Flashloan + collateralized loop:** not applicable — 0 principal, no collateral, no loop.
5. **Cross-chain / non-atomic variant:** not needed — exploit is atomic in one tx (fork-proven
   at block 53871244); no lock or epoch.
6. **Final determination:** **unnecessary (capital is dust/zero)** — exact numbers: required
   principal `0 wei`, flashloan fee `$0`, gas `73,066 × 0 wei = $0` at pin. Recorded as
   `flashloan_feasible: false`, `flashloan_provider: "unnecessary — zero principal; no lender
   needed..."`, `flashloan_fee_usd: 0`.

## 5. Minimum capital and loopability

- **Minimum capital:** principal **$0**; Nibiru gas **$0** at pin (`eth_gasPrice=0`,
  `baseFeePerGas=0`); if Nibiru base fee becomes nonzero, 73,066 gas × 0.6 gwei = 0.000044 NIBI
  ≈ $0.000000015 (still $0.00). No approval, no bridge, no token acquisition. Fits $500 budget
  trivially. For the selected WETH chains, gas costs are ~$0.0006 total at fresh gas prices, also
  covered by no initial capital because the sweep needs no token. **Minimum capital = $0.00.**
- **Loopability:** **not loopable.** The exploit transfers the Diamond's entire existing balance
  to the receiver; after one successful call the Nibiru Diamond balance is 0 and cannot be swept
  again. There is no reward stream, epoch, deposit, or repeatable accrual; no loop count; stop
  condition is immediately after one call. Same for the other Diamonds (their dust is one-shot).

## 6. Maximum profit and siblings

Optimized extractable value at fresh state (all arithmetic in `evidence/economics.json`):

| Target | Chain / pin | Balance / dust | Gross USD | Gas USD | Net USD |
|---|---|---|---:|---:|---:|
| LiFiDiamond native | Nibiru 53863438 | 100.000003 NIBI | $0.034839 | $0.000000 | **$0.034839** |
| 0g WETH | 0g 54221194 | 929,497,718,108 wei | $0.001433 | $0.000037 | $0.001396 |
| Fuse WETH | Fuse 45901031 | 1,399,421,549,728 wei | $0.002157 | $0.000011 | $0.002146 |
| Kaia WETH | Kaia 236387556 | 6,871,232,828,295 wei | $0.010590 | $0.000092 | $0.010498 |
| Sei WETH | Sei 251608127 | 678,529,107,919 wei | $0.001046 | $0.000220 | $0.000826 |
| Stable WETH | Stable 52472253 | 750,000,000,000 wei | $0.001156 | $0.000150 | $0.001006 |
| Vana WETH | Vana 11663040 | 698,430,336,414 wei | $0.001077 | $0.000067 | $0.001010 |
| XDC WETH | XDC 110859753 | 1,384,650,891,591 wei | $0.002134 | $0.000043 | $0.002091 |
| **Total** | | | **$0.054432** | **$0.000647** | **$0.053785** |

*Gas USD for the 7 dust chains uses the fresh pinned gas prices and dossier's CoinGecko native
prices; even at $1/native token the total gas is <$0.003 and total net remains <$0.06. Telos WETH
(2,257,015,222,717 wei) is excluded because fresh gas cost > value; Optimism/Plume/Rootstock/
Arbitrum USDx and Injective/Somnia are negative or blocked; mainnet 71 positions are 1–21 wei
each (fresh pin 26740823), base/monad/etc ≤57 wei.*

- **Optimized max:** $0.0538 net at fresh state; cannot exceed $0.06 even before realization.
- **Sibling table:** above rows are the sibling Diamonds sharing the same `GenericSwapFacetV3`
  sweep; all other chains hold ≤dust / negative after gas. No sibling with value ≥$5 exists in
  the dust scan.
- **Cap:** real exit liquidity; NIBI itself has no verified sell route and would add fixed bridge
  cost > value (so realizable = $0). Total capped max = **$0.0538** nominal / **$0** realized.

## 7. Timing, locks and maturity

- No gate: call is permissionless and atomic at any block. Fresh state unchanged since dossier over
  ~270k blocks; the 100 NIBI has been stranded since block 26,963,627 (2025-08-01).
- No lock >24h; maturity = immediate (0 days); no dated execution calendar beyond next block:
  T0 (now) → single tx `swapTokensMultipleV3ERC20ToNative` → output in receiver same block →
  exit attempt (uneconomic / no verified route).
- **Best execution window:** none matters; if one executes, do it at Nibiru gasPrice=0; any
  base fee >$0.05 further reduces already sub-$5 economics. No way to shorten/bypass anything;
  no time accrual.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Diamond upgraded/paused or facet selector removed | L | H | Preflight code size 5,176, owner read, whitelist decode; abort if changed | L (timelock owner active) |
| Market: NIBI price falls / no exit liquidity | H | H | Value already <$0.04; no bridge/swap; verdict NO-GO regardless | H — realizable likely $0 |
| Execution: RPC failure / wrong chain / base fee spike | L | L | Check chainId 6900 and code sizes; scripts abort; gas was zero at pin | L |
| MEV/front-running: copycat copies public call | M | L | Single atomic call; zero capital; prize ~$0.05; use private RPC if available | L |
| Bridge: Stargate/LayerZero outage or minimum fee > profit | H | H | No bridge needed for exploit; do not bridge below minimum; fallback CEX also uneconomic | H — no repatriation |
| Regulatory/legal: sweeping stranded protocol balance | L | L | Permissionless on-chain sweep of contract's own residual; not user allowance; no KYC route | M (jurisdiction review) |
| Counterparty: LiFi Timelock rescues/reassigns balance | L | H | Execute now if ever; balance unchanged 3+ days; owner rescue not present | M |
| Token behavior: NIBI/WETH dust transfer/exit quirks | L | L | Native sweep has no token transfer; WETH is standard; protocol transfers verified in CI/fork | L |

- **Worst-case loss:** $0 principal + gas at pin $0 (if nonzero base fee, <$0.0001); no bridge if
  rational; if user bridges to Nibiru and back to chase $0.035, loss = bridge/CEX fees (>$0.50),
  arbitrarily worse than upside. Do not do that.

## 9. Execution package

- `broadcast/README.md` — exact commands, env names (`RPC_URL`, `PRIVATE_KEY`,
  `CONFIRM_BROADCAST`, optional `CHAIN=erc20` + `TARGET_*`), addresses, expected output, abort
  conditions, explorer links, private-mempool note, rollback/exit plan.
- `broadcast/src/SweepNibiru.s.sol` — standalone Foundry script, `vm.startBroadcast(pk)`,
  builds the `FeeForwarder.forwardNativeFees([])` swap and sweeps to `vm.addr(pk)`.
- `broadcast/src/SweepERC20.s.sol` — generic `swapTokensMultipleV3ERC20ToERC20`,
  `requiresDeposit=false` for optional WETH dust chains.
- `broadcast/run.sh` / `broadcast/submit.sh` — dry-run default; broadcast only with
  `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` from env; key never printed.
- `broadcast/tx_nibiru.json`, `broadcast/tx_nibiru.calldata.txt`, `broadcast/encode_tx.py` —
  unsigned raw tx template (receiver placeholder `0x1111…`, regenerate with `encode_tx.py <EOA>`).
- **Simulation evidence:** `evidence/broadcast_dryrun_sim.log` (fresh live simulation success,
  gas 77,188, broadcasts 0), `evidence/nibiru_fork_test.log` (fork test PASS).
- **Private mempool command:** none exists on Nibiru; use RPC; no public submission command
  recommended because NO-GO.
- **Rollback/exit:** transaction is irreversible sweep; if it reverts no state change; if success
  receiver holds NIBI with no economical exit. Do not broadcast.

## 10. Verdict and reasoning

**NO-GO / `no_go`.** Decisive live-state numbers: 100.000003 NIBI = **$0.034839** at
CoinGecko $0.00034839; 7 WETH dust chains = **$0.019592** gross / **$0.018946** after gas; total
net **$0.053785**, i.e. **0.054× the $5 GO floor**. Verified fork at block 53871244 drains the
Diamond (73,066 gas, 100 NIBI) but the asset has no verified economical exit and bridge fees
exceed its value. The bug is real and live, but the economics cannot reach $5 even across every
sibling dust balance.

What would change the verdict: a fresh inflow of ≥$5-equivalent native/token value into a
Diamond (or another facet path to its balance) before sweep. No such balance exists at pin.

Residual caveats for parent: Nibiru public RPC prunes historical state; live pin used is from
2026-12-30 02:14 UTC and fork at 03:44 UTC block 53871244; Nibiru Stargate live quote was not
obtained (labelled UNVERIFIED; irrelevant because NO-GO).

## 11. Evidence index

- `evidence/live_state.json` — fresh reads at Nibiru pin 53863438 (block/hash/ts, code size/hash,
  balance, owner, decoded whitelist) plus 19 chain scans with pins.
- `evidence/nibiru_raw_rpc.json` — raw JSON-RPC requests/responses at Nibiru pin 53876467.
- `evidence/nibiru_fork_test.log` — fork test PASS at block 53871244 (gas 73,066; balance delta).
- `evidence/mainnet_dust_fresh.json` — fresh mainnet pin 26740823 scan of 71 positions (1–21 wei).
- `evidence/economics.json` — all fresh prices, balances, gas and net arithmetic.
- `evidence/broadcast_dryrun_sim.log` — actual dry-run simulation log (no broadcast).
- **UNVERIFIED:** Nibiru Stargate live fee/time/minimum quote; NIBI local DEX exit liquidity (no
  verified pair queried); neither can change NO-GO because gross <$0.06. Mainnet/other dust
  exact token lists rely on dossier's dust scan extended by fresh mainnet balance read.
