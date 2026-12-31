# EX-431 — WagmiDAO — Harmony One

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-31T00:50:00Z (final block 93624315, 2026-09-10T14:41:43Z)
**Dossier:** `extractables/executable_now/EX-431-wagmidao-redeem-ratio-arbitrage.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is real on deployed code: `0x0D4db79a…6c3a.redeem(uint256)` pays
`amount / 45,454,545,454,545` raw 1USDC for caller-supplied GMI with no owner/role/block
check, and the contract holds **692,000 raw 1USDC (0.692 1USDC)**. But the execution
package is **NO-GO** on two independent, decisive blockers: (1) **Harmony One is halted at
final block 93,624,315** (timestamp 2026-09-10T14:41:43Z; three public RPCs agree on
2026-12-31, no block for ~3.7 months), so **no transaction can be mined now**; and (2) even
at $1/1USDC the **maximum gross is $0.692, below the $5 GO floor** before any gas, exit or
bridge cost. At live prices (WONE $0.000881; DefiLlama & CoinGecko agree) the best on-chain
exit for the 0.692 1USDC is 3.792 WONE = **$0.00334**; the dossier's $0.67939 net used a
stale WONE $0.18122 that is ~200× too high. **Expected net now = $0; max live realizable
= $0.0033; min capital = $0.00007.** One-shot residual; loops=0.

## 1. Dossier re-derivation against live state

- **Protocol / chain / addresses:** WagmiDAO on Harmony One chainId `1666600000`.
  Redeem target `0x0D4db79a2927de0bc1C7236aeEd9096c54306c3a`; siblings
  `0x5cE6B9bc3754568946D59C18039412b73b80ab94` and
  `0x37a26727b7eA4AC859cb65bd1a322eBa814c5e7E`; GMI `0x8750F5…41E3`; 1USDC
  `0x985458…DfAb4`; WONE `0xcF664…A27a`; pairs `0x739197…C049` (GMI/1USDC) and
  `0x14e505…0EC1` (1USDC/WONE); GMI/WONE pair `0x82010f…6af5`; factory `0xfe33…84b8`.
- **Deployed code:** target runtime 4,321 B, sha256
  `c616452d1f38b1a231eb1cc3ba01b133144c480fd589b02e327d1d714d8346d6` (same as sibling A);
  `redeem.usdc()==1USDC`, `redeem.wagmi()==GMI`, `redeem.ratio()==45454545454545`,
  `owner()==0x4ec5…6504`; selectors include `redeem(uint256)` (0xdb006a75), owner functions
  `0xb148f4ce` and `0xfee84d4e`; a non-owner call to `0xb148f4ce` on sibling A reverts
  `Ownable: caller is not the owner`.
- **Live state at block 93624315:** redeem 1USDC balance **692,000** raw; GMI balance
  14e18 raw; sibling A/B 1USDC **0 / 0** (GMI 11,588,977.112456… / 252); GMI/1USDC reserves
  7,693,082.757854939273112028 GMI / 276.207297 1USDC; 1USDC/WONE reserves 1.106485 1USDC /
  6.105841487496187575 WONE; GMI totalSupply 57,456,506.7677; 1USDC totalSupply
  22,260,389.512035; gasPrice 100 gwei. All match dossier (`evidence/fresh_state.json`).
- **Chain alive?** No. `eth_blockNumber` returns `0x59497fb` = **93,624,315** on
  `api.harmony.one`, `harmony-0.drpc.org`, and `1rpc.io/one`, all with identical block hash
  `0xfe561c86…c67c90` and timestamp `2026-09-10T14:41:43Z`
  (`evidence/multi_rpc_probe.json`). No transaction can be mined.
- **Bug still present?** Yes on frozen state; fork test at block 93624315 reproduces exact
  path: 0.02 ONE → WONE → 2,000 raw 1USDC → 55.537621358156083571 GMI → redeem
  31,454,545,454,545,140,000 GMI → 692,000 raw 1USDC; redeem contract drained to 0;
  sibling control shows 0 1USDC in A/B (`evidence/fork_poc.log`, gas 584,771).
- **Dossier differences** (`evidence/dossier_reconciliation.md`): state and code match
  exactly. Material error: **WONE price**. Dossier values WONE at $0.18122 and 1USDC at $1
  → net $0.67939 after gas. Live DefiLlama/CoinGecko (2026-12-31) give WONE
  **$0.000880–$0.000889**; realizable on-chain exit for 0.692 1USDC is 2.345 WONE direct
  ($0.002065) or 3.792 WONE via 1USDC→GMI→WONE ($0.003339). No external 1USDC price exists
  (DefiLlama empty). Even at par $1 and zero costs, gross $0.692 < $5. Dossier also labels
  it EXTRACTABLE while acknowledging the halted chain; under execution rules it is NO-GO.

## 2. Cross-chain funding and repatriation (ETH treasury)

Full detail `evidence/bridge_routes.md`.

- **ETH → Harmony:** **no live route** while chain is halted: no transaction can be mined,
  so bridged/CEX funds cannot be delivered to a Harmony address. Historical Horizon bridge
  was compromised (Aug 2022) and is not a safe route; third-party bridges may have delisted
  Harmony. Fallback if chain ever resumes: CEX ONE withdrawal (KYC; fee/min UNVERIFIED) or
  a supported bridge quote checked live at that time. **Cannot acquire gas/token now.**
- **Harmony → ETH:** **no live route.** If the chain resumed, exit for the 0.692 1USDC would
  be 1USDC→GMI (0.019168 GMI? raw 19,168,276,263,163,764,735,156) → WONE (3.792210589
  WONE), worth **$0.00334** at live WONE or $0.687 at dossier WONE; bridging/CEX fixed cost
  (>$1) exceeds value, so repatriation is uneconomic even hypothetically. Realizable value
  now = **$0**.
- **Gas token acquisition:** gas price 100 gwei; whole path 584,771 gas = 0.0584865 ONE
  ($0.000052 live / $0.0106 at stale dossier WONE). Capital is dust; flashloan unnecessary.
- **Net repatriated value:** **$0** today; even under optimistic par-$1, stale-WONE
  assumptions after gas = **$0.679** (< $5).

## 3. Private mempool / front-running

Harmony One has **no Flashbots-style private mempool or builder relay**, and while halted
there is no submission path at all. If the chain resumed, the exploit is one atomic EOA tx;
submit directly to a trusted/own Harmony RPC (or validator) rather than a public mempool.
A copycat seeing `redeem(31454545454545140000)` could replicate the buy+redeem with their own
~0.02 ONE and take the 692,000 raw 1USDC first; our tx would revert at `transferFrom`/balance
with only gas lost (~0.0585 ONE = ~$0.00005 live). Prize <$0.70 caps competition, but the
race exists. No private relay exists to prevent it.

## 4. Flashloan feasibility

Tested hypotheses (detail in `evidence/economics_calc.json`, `evidence/fresh_state.json`):

1. **Atomic flashloan of required asset:** Not needed and no external lender is live on
   halted Harmony. The local Uniswap-V2-style pairs support flash swaps (1USDC/WONE pair
   holds 1,106,485 raw 1USDC = 1.106485; GMI/1USDC holds 276.207 1USDC), but borrowing
   2,000 raw 1USDC would add a 0.3% fee (~6 raw 1USDC) and extra callback complexity for no
   benefit: the entire gas+wrap cost of the direct path is **0.02 ONE = $0.0000176 live**
   ($0.003624 at dossier WONE $0.18122), below any conceivable lender fee/overhead. No Aave
   V3/Balancer/Morpho/Euler deployment is usable on a halted Harmony chain; **UNVERIFIED**
   whether any existed historically, and irrelevant.
2. **Acquisition-only flashloan:** 0.0110897 WONE is spent to acquire 2,000 raw 1USDC then
   55.54 GMI; this is dust ($0.00001 live). Non-atomic? Path is atomic, but chain halted.
3. **LP/receipt/PT token flashloan:** not applicable; there is no receipt/PT token involved;
   LP tokens cannot be flash-borrowed from any lender and would not help.
4. **Flashloan + collateralized loop:** not applicable; no collateral/market on halted chain.
5. **Cross-chain/non-atomic variant:** impossible while halted (no bridge/chain), atomic
   path exists only on fork.
**Final determination: unnecessary (capital is dust) and impossible live (chain halted).**

## 5. Minimum capital and loopability

- **All-in minimum capital:** 0.02 ONE wrap + 0.0584865 ONE gas = ~0.0785 ONE; at live WONE
  $0.0008806 that is **$0.000069** (brief says $0.00007); at dossier WONE $0.18122 it would
  be $0.0142. Fits $500 trivially, but chain halt prevents execution.
- **Loopability:** **false, loops=0**. One call drains the contract's 692,000 raw 1USDC to
  zero (`require(IERC20(USDC).balanceOf(REDEEM) == 0)`); sibling redeem contracts hold 0
  1USDC; no second residual; no time-accruing stream, epoch, referral or compounding.
  Cumulative profit after loops is one-shot $0 (unexecutable) or at most $0.69 par; never
  reaches $5. Stop condition immediate.

## 6. Maximum profit and siblings

- **Maximum extractable:** gross contract balance 692,000 raw 1USDC (0.692). Best on-chain
  exit at live reserves is 1USDC→GMI→WONE = 3,792,210,589,239,244,902 wei WONE
  (3.79221 WONE): **$0.00334** at live WONE, or $0.6872 at stale dossier WONE. Plus leftover
  24.083 GMI (value via GMI/WONE negligible, ~0.005 WONE). Pair liquidity caps: 6.1058 WONE
  in direct pair + 364.719 WONE in GMI/WONE = 370.825 WONE total ≈ **$0.33 at live WONE**;
  no external 1USDC market. Max net after gas at dossier price was $0.67939; live
  unexecutable now.
- **Sibling table** (`evidence/sibling_scan.json`, `evidence/overlap_check.md`):

| Target | Chain | Address | TVL/liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Redeem C (target) | Harmony | 0x0D4db7…6c3a | 0.692 1USDC + 14 GMI | gross $0.692 par; live exit $0.0033 | **NO-GO** (halted + <$5) | fork_poc.log |
| Redeem A sibling | Harmony | 0x5cE6B9…ab94 | 0 1USDC, 11.589M GMI | $0 (1USDC); GMI sweep owner-only (0xb148f4ce reverts for non-owner) | closed | fresh_state.json |
| Redeem B sibling | Harmony | 0x37a267…5e7E | 0 1USDC, 252 GMI | $0 | closed | fresh_state.json |
| FamilyContract current | Harmony | 0xdae622…92cf | 18.124 1USDC + 289,185 GMI | not shown extractable by dossier (block/burn gate); even if, live WONE exit depth $0.33 total | not a GO | sibling_scan.json |
| Pairs holding 1USDC | Harmony | 0x7391… (276.207), 0x34b1… (181.329), 0x14e5… (1.106), 0x4d87/0x4318 (<0.003) | LP reserves | 0 unprivileged sweep | not extractable | sibling_scan.json |
| Cross-chain WagmiDAO | other chains | none | — | 0 | none | address registry |
- **Overlap:** only EX-431 in `pocs/INDEX.csv`; no `EX-01…EX-416` report mentions
  WagmiDAO/these addresses; EX-358 CircleWarp unrelated; no duplicate GO.
- **Cap:** entire 1USDC float across holders is ≤~19.6 + pairs; live WONE exit depth
  $0.33; chain halt stops all.

## 7. Timing, locks and maturity

- **Gate:** no time/epoch/oracle gate in `redeem`; only block inclusion. Chain halted, so
  next block does not exist. No permissionless action can manufacture a block.
- **Locks >24 h:** none (no lock); maturity_days=0. **Dated calendar:** not executable —
  block 93,624,315 frozen since 2026-09-10T14:41:43Z; as of 2026-12-31 no new block. If a
  restart occurred, T0 = setup gas funding → atomic redeem → swap exit; still <$5 and
  unbridgeable economically.
- **Can gate be shortened/bypassed?** No; chain halting is protocol-level, not a contract
  gate. Sibling contracts A/B have no 1USDC.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Chain liveness: Harmony halted at block 93624315, no tx can be mined | H | H | Verified on 3 independent RPCs; broadcast script refuses while latest<=93624315 | H (decisive, not executable now) |
| Economy: gross 0.692 1USDC < $5 floor | H | M | Even at $1 par and zero costs max $0.692; live exit $0.0033 | H (decisive) |
| Price/exit: WONE collapsed ~200x vs dossier $0.18122; 1USDC no external market; thin ~370 WONE total exit | H | H | Live DefiLlama+CoinGecko pricing; DEX reserve math in economics_calc | H |
| Smart contract: hidden guard/owner function blocks redeem | L | H | Fork test proves redeem succeeds for arbitrary 0x…BEEF; owner-only sweep verified reverts non-owner | L |
| Market/liquidity: 1USDC/WONE slippage or no exit | M | H | Exact 2-hop quote shows 3.792 WONE max; total pool $0.33 live | H |
| MEV/copycat: no private mempool on Harmony; duplicate redeem race | M | M | Atomic tx; race loses only gas; chain halted anyway | M |
| Bridge/funding: no live bridge/CEX route while halted; Horizon bridge compromised | H | M | No broadcast; documented fallback if resumed; not needed for NO-GO | H |
| Regulatory/legal: CEX KYC or token classification | L | L | No execution; if resumed use compliant venue | L |
| Counterparty/admin: owner sweeps 0.692 1USDC via owner-only function | M | H | State static on halted chain; balance unchanged at final block; preflight abort if changed | M |
| Token behavior: non-standard 1USDC/GMI transfer or hidden pause | L | M | Fork test confirms exact transfer/redeem deltas and drained balance | L |

**Worst-case loss:** if a user ignored the blockers and attempted a tx, gas is not even
spendable while halted; on a restarted fork path with failed tx, loss ≈0.0585 ONE
($0.00005 live) plus dust 0.02 ONE. No principal is at risk; NO-GO because no executable
positive value exists.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`,
  `broadcast/foundry.toml`, `broadcast/script/WagmiRedeem.s.sol` (guarded
  `vm.startBroadcast`, reads `PRIVATE_KEY` env, preflight exact state),
  `broadcast/test/WagmiRedeemFork.t.sol` (fork proof + sibling control),
  `broadcast/unsigned_tx.json` (7 unsigned steps); evidence in `../evidence/`.
- **Commands:**
  ```bash
  cd execution-campaign/reports/EX-431-wagmidao-redeem-ratio-arbitrage/broadcast
  export RPC_URL_HARMONY=https://api.harmony.one
  ./run.sh --dry-run            # read-only fork test at block 93624315, no key
  # Broadcast is REFUSED while chain head <= 93624315, and additionally requires
  # CONFIRM_BROADCAST=YES + PRIVATE_KEY (read from env only; never printed).
  ```
- **Preflight/abort:** chainid 1666600000; ratio 45454545454545; redeem 1USDC balance
  692000; exact pair token order and reserves; `gmiOut>=31454545454545140000`; script
  refuses broadcast if latest block <=93624315 or state drift; any revert reverts atomic tx.
- **Simulation evidence:** `evidence/fork_poc.log`: `[PASS] test_Exploit_RedeemRatioArbitrage
  (gas 584771)` and `[PASS] test_Control_ZeroUsdcRedeemNotProfitable (gas 10891)`;
  `evidence/broadcast_dry_run.json`.
- **Private mempool:** none on Harmony; halted. If resumed, direct own/trusted RPC, atomic tx.
- **Rollback/exit:** atomic; failed tx loses only gas; success leaves 692,000 1USDC +
  24.083 GMI + 0.00891 WONE; exit 1USDC→GMI→WONE yields 3.792 WONE; no live bridge.
- Expected dry-run output exact values shown in `broadcast/README.md`.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** Decisive blockers (both independently sufficient):
1. **Harmony One chain is halted at final block 93,624,315** (timestamp
   2026-09-10T14:41:43Z; 3 RPCs agree on 2026-12-31); no transaction can be mined, no
   funding/repatriation route exists, and no block can be manufactured.
2. **Maximum gross value is 0.692 1USDC < $5 GO floor** even at $1 par and zero cost; live
   on-chain exit via the only pairs yields **3.792 WONE = $0.00334** at live WONE
   $0.000881 (DefiLlama+CoinGecko), with total exit depth only ~370 WONE ≈ $0.33; dossier's
   $0.67939 relied on stale WONE $0.18122 (~200× higher).
Additionally one-shot residual (loops=0, siblings 0 1USDC) and no external 1USDC market.
What would change the verdict: Harmony chain restart with fresh blocks AND a liquid exit
worth >$5 for the residual — neither exists; even a restart leaves max gross $0.692 unless
1USDC redeemed at par externally and gas/fees negligible (still board floor <$5).
Residual caveat for parent: FamilyContract 18.124 1USDC path not fully re-audited; even if
extractable, live WONE exit depth caps realization at ~$0.33 and chain is halted.

## 11. Evidence index

- `evidence/fresh_state.json` — fresh reads at final block 93624315 (code hashes, all calls,
  pair reserves, balances, raw block header); `evidence/live_checks.py` reproducible script.
- `evidence/multi_rpc_probe.json` — three RPCs confirm latest block 93624315 / same hash /
  2026-09-10 timestamp; chain halted.
- `evidence/prices.json` — DefiLlama & CoinGecko snapshots (WONE $0.00088, no 1USDC price).
- `evidence/sibling_scan.json` — all 47 deployments scanned for 1USDC/GMI/WONE balances.
- `evidence/fork_poc.log` + `evidence/wagmi_fork_test.sol` — fork exploit PASS 584,771 gas
  + zero-USDC sibling control PASS.
- `evidence/economics_calc.json` — exact gross/live exit/liquidity/gas arithmetic.
- `evidence/dossier_reconciliation.md`, `evidence/bridge_routes.md`,
  `evidence/overlap_check.md`, `evidence/broadcast_dry_run.json`, `evidence/UNVERIFIED.md`.
- **UNVERIFIED:** live bridge/CEX quotes while halted (no chain/explorer), historic 1USDC
  peg / external market, FamilyContract full audit, historical dossier-time WONE price,
  exact name of owner sweep selector 0xb148f4ce (owner-gate verified). None affects NO-GO.
