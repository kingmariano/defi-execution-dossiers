# EX-01 — tBTC (Threshold Network) — Ethereum

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:22:59Z / block 26682323
**Dossier:** `extractables/conditional/EX-01-tbtc-rebate-spoof.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is **real and still live**: any TBTCVault redeemer can name an
  arbitrary staker in `redemptionData`; the Bridge debits that staker's 30-day
  rebate cap and waives the 0.2% treasury fee. Fork-proven at block **26682323**
  (8/8 tests, including negative controls); PR #965 is in repo HEAD but absent
  from all three deployed contracts.
- **Expected net now (default 12.4 BTC size, best-case exit): −$1,796.69.**
  Live acquisition via WETH→WBTC→tBTC costs $558,508 for $557,269 of redeemed
  BTC even with the fee waiver: DEX slippage (~0.22% at 12.4 BTC) exceeds the
  0.2% fee waiver. Dossier's "+$1,150–$1,200" assumed zero acquisition/exit
  costs and BTC $48.4k.
- **Optimized max (unverified best-case 0.1% CEX exit tier): +$20.73** net at
  1.0 BTC ($44,874 capital). At a 0.2% exit fee every size is negative; the
  verifiable on-chain exit (BTC→tBTC bridge 0.2% deposit + swaps ~0.25–0.4%) is
  negative at every size. Under the $500 budget max fee waiver is **~$1.01**
  gross (0.0112 BTC), below the $5 floor and net negative.
- **Minimum profitable capital (best-case exit): ~$8,973** (0.2 BTC), 18× the
  $500 budget; shortfall ~$8,473. Not viable within budget.
- **Decisive blockers:** acquisition/exit costs eat the entire 0.2% fee waiver;
  worst case loses the full principal for up to the 26-day timeout because refund
  goes to the victim `redeemer`; risk-adjusted EV is negative. **NO-GO** is
  economic/risk, not a false positive.

## 1. Dossier re-derivation against live state

- **Chain/contracts at block 26682323:** Bridge proxy
  `0x5e4861a80B55f035D899f66772117F00FA0E8e7B` → impl
  `0xff889b9c66c41ec7943acd362177c381995a95a7` (23939 B sha256 `970107446c1f52fe…`);
  Redemption library `0x1b0534bc3f43b11ebde71f0fc68cf61df4d7e29d` (18286 B
  `88f81095726c6487…`); RebateStaking proxy
  `0x0184739C32edc3471D3e4860c8E39a5f3Ff85A45` → impl
  `0x25aAF04229f77A9AE80430b3C89E3455Ab2ec22F` (9400 B `ceea89703d058135…`);
  TBTCVault `0x9C070027cdC9dc8F82416B2e5314E11DFb4FE3CD` (15123 B
  `424c2405f60f2093…`); TBTC `0x18084fbA666a33d37592fA2633fD49a74DD93a88`.
  Runtime code hashes and EIP-1967 slots are **identical** at dossier block
  26675098 and live block 26682323 — no upgrade/pause.
- **Bug path (deployed code):** `TBTCVault.unmintAndRedeem` / `receiveApproval`
  → `_unmintAndRedeem` (no decoded-redeemer binding) → `Bank.approveBalanceAndCall`
  → `Bridge.receiveBalanceApproval` → `Redemption.requestRedemption(bytes)`
  decodes `redeemer` from attacker data and calls
  `RebateStaking.applyForRebate(redeemer, treasuryFee, Redemption)` without
  `redeemer == balanceOwner` or authorization check. Deployed RebateImpl lacks
  `setRebateAuthorization` (`0xee0282a0`), `isRebateAuthorized(address,address)`
  (`0x96253dad`), `rebateAuthorizations` (`0xdc490043`); RedemptionLib lacks
  `0x96253dad`. Repo HEAD `4a06aa25df` contains the PR #965 fix; deployed
  bytecode does not.
- **Fork proof at 26682323** (`evidence/forge_live_verify.log`): `test_liveSpoof`
  PASS: 12.4 BTC redemption naming victim `0x161537…` → `treasuryFee=0`,
  `redeemer=victim`, victim rebate 2,720,533→240,533 sat (−2,480,000), rebate
  length 38→39. Negative controls PASS: canonical pays 2,480,000 sat; stale
  dossier UTXO reverts `Invalid main UTXO data`; zero-rebate staker pays full
  fee; fix selectors absent; below-dust reverts; cap-exhaustion bounds rebate.
- **Live state reads** (`evidence/block_and_state.json`):
  `redemptionParameters()` = dust 900,000, treasuryFeeDivisor 500, txMaxFee
  100,000, txMaxTotalFee 1,000,000, timeout 2,246,400 s (26 days);
  `activeWalletPubKeyHash = 0x08e48c9d5929486d945594fe9a8fa465ab608f1d`;
  `liveWalletsCount = 2`; wallet state Live, pendingRedemptionsValue 0,
  mainUtxoHash `0xba16cc4774928b17d59f539b323ada15d25b3ffdbb5819e842152a40eec154f9`
  matching live UTXO display `0x233cd513…7731e3` idx 0 value **202,091,080,425
  sat** (dossier UTXO `0xac7e…`/201,360,943,866 sat is stale);
  `rebatePerToken=1e18`, `rollingWindow=2,592,000`, `unstakingPeriod=2,592,000`;
  victim `getAvailableRebate=2,720,533 sat`, `getStake=4,168,174.29 T`,
  `getRebateLength=38`, mode 0/Both; 56-staker aggregate available **243,192,280
  sat = 2.4319228 BTC** (top `0xa79a356b…` 1.59576947 BTC); TBTC totalSupply
  **2,682.70037329 tBTC**; Bank Vault balance **268,219,456,556 sat**, Bank
  Bridge balance **0 sat**; T balance in RebateStaking raw
  `265195312161341105296544604` wei = **265,195,312.1613411 T** (dossier display
  off 1,000×).
- **Is path still reachable?** Yes: current main UTXO verified; wallet Live;
  watchtower `isBanned(victim)=false` and fork `isSafeRedemption=true` for fresh
  script; victim rebate covers fee; no pending redemption for fresh script.
- **What changed since dossier?** Main UTXO rotated; victim/total rebates grew
  slightly due 30-day window expiry (+278,929 sat; no new Staked/Rebate events);
  TBTC supply −7.53348936 tBTC; Vault Bank balance −753,348,936 sat; BTC price
  $48.4k→$44,941 (−7%); T-staked dossier typo factor 1000.

### Difference table

| Dossier claim | Live observation @26682323 | Difference / verdict impact |
|---|---|---|
| Pinned block 26675098, UTXO `0xac7e…` 201,360,943,866 sat | UTXO `0x233cd513…` 202,091,080,425 sat; hash `ba16cc47…` | stale dossier input; updated package; fork stale-UTXO control reverts |
| Victim rebate 2,481,604 sat | 2,720,533 sat | +238,929 sat (window expiry); still covers 2,480,000 fee |
| 56-staker total 2.42913351 BTC | 2.4319228 BTC | +0.00278929 BTC; top cap still 1.59576947 BTC |
| T staked text "265,195.312 T" | raw 265,195,312.1613411 T | dossier 1,000× display error; no exploit impact |
| TBTC supply 2,690.23386265 | 2,682.70037329 | −7.53348936 tBTC |
| Bank Vault/Bridge 268,972,805,492 / 70,152,898 sat | 268,219,456,556 / 0 sat | Bridge balance moved; wallet live |
| Net 12.4 BTC ≈0.0248 BTC (~$1,150–$1,200), "no slippage" | 0.0248 BTC = $1,114.54 gross fee waiver, but acquisition cost $558,508 vs BTC value $557,269 ⇒ gross −$1,238 / net −$1,797 | dossier omitted DEX acquisition slippage and BTC→ETH exit cost; ROCE at live size negative |
| Bug live, fix absent | Confirmed live, fix absent | dossier correct on bug; wrong on standalone economics |
| Dossier "Gate: capital" | Capital gate exists but under $500 can't exceed $5; min profitable ~$8,973 best-case; risk-adjusted negative | NO-GO economic/risk |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Target chain is Ethereum mainnet (chain 1)** — no bridge to reach the exploit
  contract; ETH is native gas and is the treasury asset. Gas at pin: base fee
  0.0617 gwei; approve+redeem ~1.13M gas ≈ $0.17–$0.50 at ETH $1,482 (Forge
  dry-run estimate 541,330 gas = $0.06 at 0.1 gwei).
- **ETH → tBTC (live route):** wrap ETH→WETH; Uniswap V3 WETH/WBTC 0.05% pool
  `0x4585FE77225b41b697C938B018E2Ac67Ac5a20c0`; Curve WBTC/tBTC pool
  `0xB7ECB2AA52AA64a717180E030241bC75Cd946726` (`get_dy(0,1,dx)`). At 1 BTC:
  cost $44,874; at 12.4 BTC: $558,508 (0.22% slippage+impact). Alternatives:
  Curve crvUSD/TBTC tricrypto `0x2889…` or YB `0x4f52…`/`0xf1f4…` quoted
  0.7–2%+ premium at small size and worse at size; direct Uni V3 WETH/tBTC pools
  shallow (1.5 tBTC in 0.3% pool); cbBTC/eBTC Curve pools shallow. Minting tBTC
  from BTC costs 0.2% deposit fee (`depositTreasuryFeeDivisor=500`), canceling
  the fee waiver.
- **tBTC → BTC:** spoofed redemption request; active wallet pays attacker's BTC
  output script after off-chain processing + SPV proof. BTC fee: live mempool
  1–2 sat/vB; ~200–300 vB tx ≈ 400–600 sat (~$0.18–$0.27); protocol cap
  `txMaxFee=100,000 sat` ($44.94) per output; timeout 2,246,400 s (26 d).
- **BTC → ETH repatriation:**
  1. **On-chain (verifiable):** BTC deposit into tBTC Bridge `0x5e4861…` →
     mint tBTC at **0.2% deposit fee** (dust 1,000,000 sat; async sweep + SPV
     proof) → Curve tBTC→WBTC (~0.05–0.2%) → Uni V3 WBTC→WETH 0.05% → ETH.
     All-in ~0.3–0.4%, **larger than the 0.2% fee waiver ⇒ negative at all
     sizes**.
  2. **CEX (unverified fee tier):** BTC deposit → sell BTC→ETH (0.1%–0.6% +
     spread) → withdraw ETH to L1 (~$0.45–$1.50 / 0.0003–0.001 ETH). At an
     unverified best-case 0.1% + $1 fixed, optimized 1 BTC net is **+$20.73**;
     at 12.4 BTC net is **−$1,796.69**; at 0.2% exit every size is negative.
  3. **Thorchain/Chainflip:** quote endpoints returned empty/400 on 2026-12-22;
     exact fee/time UNVERIFIED.
- **Gas-token acquisition:** not applicable (ETH is native Ethereum gas).
- **Net repatriated value:** negative at dossier size; at best +$20.73 at 1 BTC
  only under an unverified 0.1% CEX tier; verifiable on-chain route is negative.
  Fallback of holding BTC does not return value to the ETH treasury and still
  requires realizing the DEX basis/slippage loss.

## 3. Private mempool / front-running

- **EVM mainnet private route:** Flashbots Protect `REDACTED`
  (or MEV Blocker `https://rpc.mevblocker.io`, bloXroute Protect
  `https://rpc.blxrbdn.com` / authenticated endpoint — never key-bearing URL in
  files). Exact command:
  ```bash
  export PRIVATE_RPC_URL=REDACTED
  export CONFIRM_BROADCAST=YES
  ./submit.sh --broadcast
  # equivalent:
  forge script BroadcastRedeem.s.sol --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
  ```
  Never submit to a public mempool on mainnet. `submit.sh` enforces chain id 1,
  env gate, and preflight; script uses `vm.startBroadcast(PRIVATE_KEY)` from env.
- **Copycat/front-run analysis:** a public-mempool `unmintAndRedeem` exposes
  the victim address + amount; a searcher can copy the call with another fresh
  output script in the next block and consume the victim's cap first, reducing
  or eliminating the fee waiver. The victim staker could also consume cap. Once
  attacker's tx is included, copycats cannot undo it (victim cap debited, key
  committed). Private RPC prevents pre-inclusion leakage (not a guarantee
  against builder leakage). Use a fresh output script and do not preannounce.
  Because the trade itself is negative at 12.4 BTC, an MEV searcher has little
  incentive to steal this flow, but private RPC is still mandatory.

## 4. Flashloan feasibility

- **Conclusion: impossible (non-atomic) / unnecessary not applicable (capital is
  not dust, but atomic loan cannot repay).**
- **Atomic flashloan (Aave V3 / Balancer V2 / Uni V3 / Morpho / Euler):**
  impossible. `unmintAndRedeem` burns tBTC and only creates a pending redemption;
  BTC payout requires off-chain wallet BTC tx + SPV proof by an SPV maintainer.
  No callback supplies BTC in the same transaction; repayment cannot occur.
  Aave V3 reserve data at pin: reserve configured, aToken
  `0x10Ac93971cdb1F5c778144084242374473c350Da` holds **0 tBTC** (raw
  `aToken_tbtc_balance_wei=0`), `FLASHLOAN_PREMIUM_TOTAL=5` (0.05%); even at
  0% fee, atomic repayment is impossible. Uniswap V3/Curve flash swaps of tBTC
  share the same repayment blocker.
- **Acquisition-only flashloan:** same blocker — must hold tBTC until BTC
  settlement (hours–days; timeout 26 days); cannot repay atomically.
- **LP/receipt/PT token flashloan:** tBTC is the underlying ERC-20; no LP/receipt
  token grants redemption rights; flash-borrowing tBTC still burns it into a
  pending redemption. Not feasible.
- **Collateralized loop (Aave variable borrow):** could borrow tBTC against
  overcollateralized collateral and redeem/sell/repay later, but Aave aToken
  tBTC liquidity is 0 at pin and V3 variable borrow rate ray
  `2522790322151665738319849` ≈ 0.252% APR; >100% collateral + interest and
  non-atomic, strictly worse than direct buy; not under $500.
- **Non-atomic substitute:** direct tBTC purchase with capital; no flashloan.

## 5. Minimum capital and loopability

- **All-in minimum:** For **> $5 net**, best-case 0.1% CEX exit + $1 fixed:
  0.2 BTC target costs **$8,972.36** (and yields net +$5.69); add ~$1 gas ⇒
  **~$8,973**, shortfall vs $500 = **~$8,473**. Under $500 max redemption
  0.0112 BTC ⇒ fee waiver ~$1.01 gross, net negative after exit/gas.
- **Default package (12.4 BTC):** capital ~$558,508 (1,117× budget); net
  **−$1,796.69** best-case; worst-case loss full principal if timeout/veto.
- **Loopability:** not loopable. Each redemption needs fresh output script and
  waits for off-chain wallet settlement (variable, timeout 26 d). Per-slice
  best-case net ≤$20.73 on ~$44.9k; repeated slices are capped by the 30-day
  rolling rebate window (2.4319228 BTC total = 1,215.96 BTC redemption volume /
  $54.65M notional) and DEX slippage; at 12.4 BTC per slice the edge is already
  negative. Binding constraint: DEX acquisition slippage + exit cost; `loopable:
  false`, `loops: 0`, decay to negative beyond ~2.5 BTC per slice.

## 6. Maximum profit and siblings

- **Live-liquidity-optimized gross peak:** +$109.6 at 2.5 BTC / $112,243
  (table in `evidence/calculations.md`; optimizer_quotes.json).
- **Live-liquidity-optimized net peak:** **+$20.73 at 1.0 BTC / $44,874**
  (unverified 0.1% CEX exit +$1 fixed); at 0.2% exit all sizes negative;
  verifiable on-chain exit negative. At 12.4 BTC: cost $558,508, output
  $557,269, gross −$1,238.4, net −$1,796.7 best-case.
- **Maximum rebate ceiling (all 56 stakers):** 2.4319228 BTC = $109,293 at
  $44,941, requiring 1,215.96 BTC redemption volume ($54.65M); capped by DEX
  depth/slippage and exit cost; not extractable economically.

### Sibling/duplicate table

| Target | Chain | Address | Liquidity / cap | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Bridge/RebateStaking (this EX) | Ethereum | Bridge `0x5e4861…`; RebateStaking `0x018473…` | 2.4319228 BTC cap across 56 stakers; Curve WBTC/tBTC ~$6M TVL, Uni WBTC/WETH ~$30M | gross peak +$109.6; net max +$20.7 (bestcase exit); on-chain ≤0 | LIVE, fork-proven | block_and_state.json, staker_rebates_live.json, forge log |
| `TBTCVault.receiveApproval` entry | Ethereum | `0x9C0700…` | same cap | same constraints | LIVE, identical `_unmintAndRedeem` | source_diff.md |
| Staker siblings: `0xa79a…` (159,576,947 sat), `0xc377…` (50,000,000), `0x1b6f…` (16,000,000), `0x0b51…` (6,310,318), victim `0x1615…` (2,720,533) | Ethereum | RebateStaking mapping | total 243,192,280 sat | same per-slice economics; none banned | all LIVE | staker_rebates_live.json, watchtower_checks.json |
| tBTC L2 gateways/tokens (Arbitrum/Optimism/Base/Polygon/BOB/Solana/Starknet/Sui) | L2/non-EVM | gateways in campaign addresses | n/a | 0 | no callback redemption/RebateStaking | campaign address sweep |
| Legacy tBTC v1 / vending machines | Ethereum | `0x8dAEBADE…` etc | ~4 tBTC v1 supply; ~0 balances | 0 | no rebate path | campaign address sweep |
| Other EX dossiers | all | `extractables/` | n/a | no duplicate | tBTC only EX-01; Reti only EX-02; no prior reports | README/INDEX grep |

## 7. Timing, locks and maturity

- **Gate:** off-chain tBTC wallet processing of `pendingRedemptions` + SPV proof;
  no permissionless trigger for BTC payout and no fixed maturity. Active wallet
  Live with 2,020.91 BTC main UTXO (capacity 2,020.91 BTC > request).
- **Lock/maturity:** attacker must hold tBTC/tBTC burned until BTC arrives;
  protocol timeout **2,246,400 s = 26 days** (`redemptionTimeout`). If timeout is
  reported, `Bank.transferBalance(request.redeemer, requestedAmount)` refunds
  the **victim redeemer**, not attacker; watchtower veto likewise detains/refunds
  to victim. Dated calendar (for a request at pin 2026-12-22T00:23Z):
  - T0 2026-12-22 00:23Z preflight + acquire tBTC; T0+minutes approve + request
    via private RPC; watchtower accepts fresh script; pending redemption created.
  - T0+hours–days: wallet constructs BTC redemption tx, maintainer submits SPV
    proof; attacker receives BTC to output script (fee ≤100k sat).
  - 2026-12-22 + 26d = **2027-01-17T00:23:00Z timeout**. If still pending and
    reported timed out, principal is lost to victim.
  - Then BTC→ETH via CEX (minutes–hours) or on-chain tBTC re-mint (hours–days).
  - Shortening/bypass: none; no cancel, no secondary market for pending
    redemption receipt; smaller slice reduces capital but not wait/risk;
    requesting redemption directly from another caller-specified vault entry
    has same path.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: watchtower veto/delay or redemption timeout refunds principal to victim | M | H | fresh output script, avoid banned stakers, private tx, monitor; no cancel | H — full principal at risk for up to 26 d |
| Smart contract: Bridge/RebateStaking upgrade/pause/fix deployed (PR #965) before execution | L | H | re-run preflight/code-hash check immediately before broadcast | M |
| Smart contract: cap exhausted/partial rebate, wrong script/dust revert | M | L | preflight `getAvailableRebate>=fee`, fresh standard script; cap-bounded | L |
| Market: tBTC/WBTC/ETH basis + DEX slippage exceeds 0.2% edge | H | H | optimize size; but 12.4 BTC already negative, bestcase only +$20.7 | H — decisive NO-GO |
| Market: BTC price moves during async redemption; exit fee/spread on BTC→ETH | H | M | hedge/CEX limit; short exposure; exit sensitivity 0.1–0.6% | M–H |
| Execution: RPC failure, nonce/order, key handling, approve+redeem partial failure | M | M | dry-run, `submit.sh` checks, private RPC, separate approve; reset allowance on failure | L–M |
| MEV/front-running: copycat consumes victim cap from public mempool | M | M | Flashbots Protect/MEV Blocker; fresh script; atomic 2-call sequence | L–M |
| Bridge/BTC: off-chain wallet/infrastructure liveness, BTC tx fee spike up to 100k sat, SPV delay | L–M | H | active wallet live, fee cap; monitor; but timeout loses principal to victim | M |
| Regulatory/legal: CEX KYC/sanctions/withdrawal freeze, tax reporting on BTC redemption | M | M | use compliant CEX/self-custody; on-chain exit negative; jurisdiction review | M |
| Counterparty: BridgeGovernance/Council admin upgrade; tBTC wallet operators; CEX solvency | L | H | code-hash/preflight monitoring; small CEX exposure only during exit | M |

**Worst-case loss:** default 12.4 BTC redemption = **12.4 BTC ≈ $557,269**
principal lost to victim on timeout/veto, plus acquisition/exit costs (~$1,797
best-case model) and gas (~$0.20–$2), total ~$558.5k. Optimizer 1 BTC size worst
case ~$44,874 + fees. Under $500 budget worst-case loss ≈ $500 + gas.

## 9. Execution package

- `broadcast/README.md` — commands, env names, addresses, expected output,
  abort conditions, explorer links, bridge route, private-mempool command,
  failure handling.
- `broadcast/BroadcastRedeem.s.sol` — Forge script (`vm.startBroadcast(pk)` reads
  `PRIVATE_KEY` and RPC from env); full preflight (chain 1, fee params, victim
  rebate, active wallet/mainUtxoHash/state/capacity, pending key, attacker
  balance, dust); approves TBTC and calls `unmintAndRedeem`. Logs post
  `treasuryFee=0` in simulation. Pinned constants block 26682323.
- `broadcast/submit.sh` — default dry-run; requires `CONFIRM_BROADCAST=YES` and
  `PRIVATE_RPC_URL` for `--broadcast`; chain-id checks both RPCs; env
  checks; calls `forge script`.
- `broadcast/unsigned_txs.json` — unsigned calldata templates for approve +
  unmintAndRedeem at default 12.4 BTC with placeholder script.
- `broadcast/foundry.toml`, `broadcast/remappings.txt`, vendored
  `broadcast/lib/forge-std/` (not listed in verdict files).
- Verification: `forge build` passes; `forge script` dry-run on a local anvil
  fork at block 26682323 with a funded attacker succeeded:
  `SIMULATION COMPLETE`, logs `post_treasuryFee_sat: 0`,
  `post_requestedAmount_sat: 1240000000`, `post_redeemer: 0x161537...`
  (`evidence/broadcast_script_dryrun.log`). Fork test `evidence/forge_live_verify.log`.
- Rollback: if approve lands and redeem fails, reset allowance; if redeem lands
  there is no cancel; monitor pending redemption and await BTC/SPV; timeout
  refunds victim (loss).

## 10. Verdict and reasoning

**NO-GO (`no_go`).** The finding is live, unpatched and fork-proven, but it is
not economically viable as an extractable from the ETH treasury:

1. Under the $500 budget, max fee waiver is ~$1.01 gross (<$5 floor) and net
   negative after exit/gas.
2. At the dossier's 12.4 BTC size, live acquisition via WETH→WBTC→tBTC costs
   $558,508 for $557,269 BTC output even with the fee waiver (gross −$1,238,
   net −$1,797 at best-case 0.1% exit). Dossier omitted acquisition slippage and
   exit cost.
3. Optimized peak is only **+$20.73** at 1.0 BTC on $44,874 capital, and only
   if an unverified 0.1% CEX exit tier is achievable; at 0.2% exit every size is
   negative; the verifiable on-chain BTC→tBTC deposit + swap exit (~0.25–0.4%)
   is negative even gross-positive sizes. Worst-case loses the full principal to
   the victim on timeout/veto (up to 26 days), making risk-adjusted EV negative.

**What flips the verdict to GO:** (a) acquiring tBTC without DEX slippage at a
large discount (e.g. deep OTC/CEX tBTC at ≥~0.3% below BTC) **and** a verified
BTC→ETH exit <~0.1%; or (b) an existing tBTC holder who already owns the tBTC
and intends to redeem anyway (fee saving up to $1,114 at 12.4 BTC, $557 after
0.1% exit; still a capital-locked, principal-at-risk NO-GO for the campaign's
ETH treasury); or (c) deploy/change to a route where tBTC trades at >0.4%
discount to BTC with >$500k executable depth plus a <0.1% exit.

## 11. Evidence index

- `evidence/block_and_state.json` — pinned block headers (26682323 vs 26675098),
  raw RPC code hashes/EIP-1967 slots/calls, threshold wallet API, mempool fees,
  prices, Aave V3 tBTC reserve.
- `evidence/staker_rebates_live.json` — all 56 stakers' live rebate/stake/length
  via Multicall3 at block 26682323.
- `evidence/forge_live_verify.log` + `evidence/live_redeem_test.sol` — 8-test
  fork suite at block 26682323 (spoof + independent negative controls).
- `evidence/broadcast_script_dryrun.log` — Forge script dry-run against local
  anvil fork at block 26682323 with funded random attacker; SIMULATION COMPLETE.
- `evidence/optimizer_quotes.json`, `evidence/curve_pool_quotes.json`,
  `evidence/market_liquidity.json` — live Uni V3/Curve quotes, prices, fees,
  optimizer outputs, LPs.
- `evidence/watchtower_checks.json` — watchtower ban status for victim/top
  stakers.
- `evidence/calculations.md` — full arithmetic, difference table, sibling table,
  worst-case loss.
- `evidence/source_diff.md` — repo HEAD fix vs deployed bytecode/selectors.
- `evidence/unverified.md` — exact UNVERIFIED blockers:
  1. CEX BTC→ETH fee tier / withdrawal time (account-dependent; sensitivity
     0.1–0.6%).
  2. Thorchain/Chainflip BTC→ETH quotes (endpoints empty/400 at check).
  3. Off-chain tBTC wallet processing time / watchtower veto behavior.
  4. Broadcast UTXO constants must be refreshed if wallet rotates UTXO (script
     aborts cleanly with `STALE main UTXO`).
  5. Live DEX quotes drift after pin; re-quote before any execution.
