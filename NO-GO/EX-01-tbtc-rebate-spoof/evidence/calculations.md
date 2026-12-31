# EX-01 tBTC rebate spoof — calculations and live re-derivation

Pinned Ethereum mainnet block **26682323** (timestamp 2026-12-22T00:22:59Z,
block hash `0x9a3b4ad0505f8d582ce6c1011eb0d6f39b8cf492a1dd32e3be814918d6de77ba`,
base fee 0.061715 gwei). Initial market quote snapshot at 2026-12-22T00:22:51Z:
**BTC $44,941.086715, ETH $1,482.4994548, ALGO $0.096534081595**, WBTC
$45,026.8453, tBTC $44,869.5723. Later price capture differed <0.3%; all numbers
below use this initial snapshot for consistency.

## 1. Deployed code and proxy state (block 26682323 vs dossier block 26675098)

| Contract | Address | Runtime bytes / sha256 at pin | Unchanged vs 26675098? |
|---|---|---|---:|
| Bridge proxy | `0x5e4861a80B55f035D899f66772117F00FA0E8e7B` | 2112 / `cbd134ac8d285892…` | yes |
| Bridge impl | `0xff889b9c66c41ec7943acd362177c381995a95a7` | 23939 / `970107446c1f52fe…` | yes |
| Redemption lib | `0x1b0534bc3f43b11ebde71f0fc68cf61df4d7e29d` | 18286 / `88f81095726c6487…` | yes |
| RebateStaking proxy | `0x0184739C32edc3471D3e4860c8E39a5f3Ff85A45` | 2112 / `cbd134ac8d285892…` | yes |
| RebateStaking impl | `0x25aAF04229f77A9AE80430b3C89E3455Ab2ec22F` | 9400 / `ceea89703d058135…` | yes |
| TBTCVault | `0x9C070027cdC9dc8F82416B2e5314E11DFb4FE3CD` | 15123 / `424c2405f60f2093…` | yes |
| TBTC | `0x18084fbA666a33d37592fA2633fD49a74DD93a88` | 12877 / `586b8f5bb9ce01b4…` | yes |
| Bank | `0x65Fbae61ad2C8836fFbFB502A0dA41b0789D9Fc6` | 6481 / `7325d033f4d3e86b…` | yes |

EIP-1967 slots at both blocks: Bridge impl `0xff889b…` / admin
`0x16a76d3cd3c1e3ce843c6680d6b37e9116b5c706`; RebateStaking impl `0x25aaf…` /
same admin. No proxy upgrade between dossier block and pin.

Fix absent on-chain (selector scan at pin):
`setRebateAuthorization(address,bool)` = `0xee0282a0` **absent** from RebateImpl
and all scanned contracts; `isRebateAuthorized(address,address)` = `0x96253dad`
**absent** from RebateImpl/RedemptionLib; `rebateAuthorizations(address)` =
`0xdc490043` absent. `applyForRebate(address,uint64,uint8)` `0xcd2387f6` present
in RebateImpl and RedemptionLib. Repo HEAD `4a06aa25df` source contains the PR
#965 fix (in `Redemption.sol` and `TBTCVault.sol`), but deployed runtime bytecode
and fork behavior prove it is not on-chain. The dossier claim "fix absent on
live proxy" is correct.

Fork proof at block 26682323 (`evidence/forge_live_verify.log`):
- `test_liveSpoof` PASS gas 1,134,968: 12.4 BTC redemption with `redeemer` =
  victim `0x161537...`; `pendingRedemptions.treasuryFee = 0`; victim rebate
  before 2,720,533 sat → after 240,533 sat (−2,480,000 sat); rebate length 38 → 39.
- `test_negativeCanonicalPaysFee` PASS: canonical redeemer=attacker pays
  2,480,000 sat treasury fee.
- `test_negativeStaleUtxoReverts` PASS: dossier UTXO `0xac7e...`/201,360,943,866
  now reverts `Invalid main UTXO data` (wallet main UTXO changed).
- `test_negativeZeroRebateStakerPaysFullFee` PASS: non-staker pays full fee.
- `test_negativeFixAbsentOnChain` PASS: both PR #965 selectors revert/absent.
- `test_negativeBelowDustReverts` PASS: 899,999 sat reverts dust threshold.
- `test_exhaustCapBoundsRebate` PASS: rebate capped at victim available cap;
  remainder charged.
- `test_viewState` PASS: dust 900,000; fee divisor 500; txMaxFee 100,000;
  txMaxTotalFee 1,000,000; timeout 2,246,400 s; victim available 2,720,533 sat.

## 2. Live state diffs vs dossier (pinned difference table)

| Quantity | Dossier @26675098 | Live @26682323 | Difference |
|---|---:|---:|---|
| Active wallet main UTXO | display `0x?`/dossier internal `0xac7e6532…` idx 0 val 201,360,943,866 sat | display `0x233cd513b3c23d6bd47ef6691639e834d5b1afa2adb822e736e09da23f7731e3` idx 0 val **202,091,080,425 sat** | changed; mainUtxoHash `ba28d2af…` → `ba16cc47…` |
| Wallet pendingRedemptionsValue / state | 0 / Live | 0 / Live (1) | same |
| Active wallet pubkey hash | `0x08e48c9d…` | `0x08e48c9d5929486d945594fe9a8fa465ab608f1d` | same |
| liveWalletsCount | 2 | 2 | same |
| redemption T fee divisor / dust / txMaxFee / timeout | 500 / 900000 / 100000 / 2246400 | same | same |
| deposit fee divisor | — | 500 (0.2%), dust 1,000,000 sat | mint+redeem cancels rebate |
| victim `getAvailableRebate` | 2,481,604 sat | **2,720,533 sat** | +238,929 sat (30-day rolling window expiry) |
| victim `getRebateLength` | 38 | 38 | same |
| victim stake T | 4,168,174.29 T | 4,168,174.289940059 T | same |
| 56-staker aggregate `getAvailableRebate` | 242,913,351 sat (2.42913351 BTC) | **243,192,280 sat (2.4319228 BTC)** | +278,929 sat (window expiry; no new Staked/Rebate events since 26675098) |
| Largest staker `0xa79a356b…` | 159,576,947 sat | 159,576,947 sat (cap 1.59576947 BTC) | same |
| RebateStaking `rebatePerToken` / `rollingWindow` / `unstakingPeriod` | 1e18 / 2,592,000 / — | 1e18 / 2,592,000 / 2,592,000 | same |
| T balance in RebateStaking | text: 265,195.312 T (dossier conversion error) | raw 265,195,312,161,341,105,296,544,604 wei = **265,195,312.1613411 T** (T has 18 decimals) | dossier off by 1,000× in displayed T |
| TBTC totalSupply | 2,690.23386265 | **2,682.70037329** | −7.53348936 tBTC |
| Bank balance Vault / Bridge | 268,972,805,492 / 70,152,898 sat | **268,219,456,556 / 0 sat** | Vault −753,348,936 sat; Bridge 0 |
| Watchtower bans | victim not banned | `isBanned(victim)=false`, top stakers `a79a…`, `c377…`, `1b6f…` false | same |
| BTC price / dossier net basis | ~$48.4k/BTC → 0.0248 BTC ≈ $1,150–$1,200 | $44,941/BTC → fee waiver 0.0248 BTC = **$1,114.54** | price −7% |
| Dossier claim "no slippage/flash fee; capital returned as BTC" | asserted | DEX acquisition slippage at 12.4 BTC is **0.22% negative before exit**; not free | dossier omits acquisition/exit costs |

Other staker caps at pin exclude dust; all 56 addresses were re-read via
Multicall3 (`staker_rebates_live.json`). No `Staked`/`Unstake*`/`RebateReceived`
logs occurred in RebateStaking between 26675098 and 26682323, so the 56-address
list remains complete (the +278,929 sat change is rolling-window expiry).

## 3. Bug path in deployed code

1. `TBTCVault.unmintAndRedeem(amount, redemptionData)` → `_unmintAndRedeem(msg.sender,...)`
   burns caller TBTC and calls `Bank.approveBalanceAndCall(Bridge, amount/1e10, redemptionData)`.
   Deployed Vault bytecode lacks the PR #965 decoded-redeemer binding
   (`decodedRedeemer == redeemer`).
2. `Bank.approveBalanceAndCall` → `Bridge.receiveBalanceApproval(balanceOwner=vault, amount, data)`
   → `Redemption.requestRedemption(self, balanceOwner, amount, data)`.
3. `Redemption.requestRedemption(bytes)` decodes `(address redeemer, bytes20 walletPkh, ...)`
   from attacker data and after validation calls
   `RebateStaking.applyForRebate(redeemer, treasuryFee, Redemption)` whenever
   `treasuryFee>0 && rebateStaking!=0`; deployed Redemption library (`0x1b0534…`)
   contains no `isRebateAuthorized` check/call (selector `0x96253dad` absent).
4. `RebateStaking.applyForRebate` (deployed impl `0x25aaf…`, no authorization
   mapping; `__gap` is uint256[49]) resolves `getStaker(victim)=victim`, checks
   enabled mode, debits victim rolling cap, pushes `Rebate` entry, returns 0 fee
   for full rebate. Pending redemption stores `redeemer = victim` while
   `redeemerOutputScript` is attacker-chosen; the wallet pays the output script.
5. Alternative entry point: `TBTCVault.receiveApproval` (via `TBTC.approveAndCall`)
   with non-empty `extraData` routes to the same `_unmintAndRedeem(from,...)`; same
   primitive.

## 4. Economics: acquisition, redemption, exit, net (all costs priced)

### Route chosen for live quotes (Ethereum mainnet, pin 26682323)

- **ETH → tBTC:** wrap ETH→WETH; Uniswap V3 WETH/WBTC 0.05% pool
  `0x4585FE77225b41b697C938B018E2Ac67Ac5a20c0` (`quoteExactInputSingle`);
  Curve WBTC/tBTC pool `0xB7ECB2AA52AA64a717180E030241bC75Cd946726`
  (`get_dy(0,1,dx)`). Quotes stored in `optimizer_quotes.json` and
  `curve_pool_quotes.json`.
- **tBTC → BTC:** spoofed redemption, fee waiver = 0.2% of requested amount; BTC
  output = amount − actual BTC tx fee (≤100,000 sat protocol max; at 1–2 sat/vB
  a typical ~200–300 vB tx costs 400–600 sat ≈ $0.18–$0.27).
- **BTC → ETH exit:** verifiable on-chain route = deposit BTC to tBTC bridge
  (0.2% deposit fee + async SPV) → tBTC → WBTC (Curve) → WETH (Uni 0.05%) =
  ~0.25–0.4% cost, **negative at every size**. CEX route sensitivity computed
  at 0.1% / 0.2% / 0.3% + $1 fixed (account tier **UNVERIFIED**).

### Sized results (exact quotes; from optimizer_quotes.json)

| Target tBTC (BTC) | Cost USD (ETH→WBTC→tBTC) | BTC redeemed value USD | Gross USD before exit | Gross % | Net @0.1% exit +$1 | Net @0.2% exit +$1 |
|---:|---:|---:|---:|---:|---:|---:|
| 0.01 | $449 | $449 | +$0.6 | +0.14% | −$0.8 | −$1.3 |
| 0.1 | $4,486 | $4,494 | +$7.9 | +0.18% | +$2.4 | −$2.1 |
| 0.2 | $8,972 | $8,988 | +$15.7 | +0.18% | +$5.7 | −$3.3 |
| 0.5 | $22,433 | $22,470 | +$37.1 | +0.17% | +$13.7 | −$8.8 |
| 1.0 | $44,874 | $44,941 | +$66.7 | +0.15% | **+$20.7** | −$24.2 |
| 1.5 | $67,323 | $67,411 | +$88.5 | +0.13% | +$20.1 | −$47.3 |
| 2.0 | $89,779 | $89,882 | +$102.8 | +0.11% | +$11.9 | −$78.0 |
| 3.0 | $134,714 | $134,823 | +$108.9 | +0.08% | −$26.9 | −$161.7 |
| 5.0 | $224,672 | $224,705 | +$33.1 | +0.02% | −$192.6 | −$417.3 |
| 10 | $450,069 | $449,411 | −$658.2 | −0.15% | −$1,108.6 | −$1,558.0 |
| 12.4 (dossier) | **$558,508** | **$557,269** | **−$1,238.4** | **−0.22%** | **−$1,796.7** | **−$2,354.0** |

Dossier error: it valued 12.4 BTC at $48.4k and assumed zero acquisition cost;
at live prices and live pool depth, acquiring 12.4 tBTC via the deep route costs
$558,508 for $557,269 of BTC output **even with the fee waiver**, because
Uniswap/Curve execution slippage (~0.45% on $558k) exceeds the 0.2% fee waiver.
The optimizer peaks at ~1 BTC gross +$66.7 / net +$20.7 only under an unverified
0.1% CEX exit tier; at 0.2% exit every size is negative. On-chain exit (0.25%+)
is negative even at the gross peak.

### Under $500 wallet budget

$500 buys ~0.0112 tBTC; fee waived = 0.0112 × 0.2% = 0.0000224 BTC ≈ **$1.01**
gross, below the $5 threshold and wiped out by any exit fee/gas (0.01 BTC net at
0.1% exit = −$0.8). Minimum capital to net >$5 under best-case 0.1% CEX exit =
0.2 BTC ≈ **$8,973 all-in** (shortfall vs $500 ≈ **$8,473**); under verified
on-chain exit there is **no profitable size**.

## 5. Flashloan hypotheses

- **Atomic flashloan (Aave V3 / Balancer / Uni V3): impossible.** Requesting
  redemption burns tBTC and creates `pendingRedemptions`; BTC is paid only after
  off-chain wallet construction + SPV proof (`submitRedemptionProof`, restricted
  to SPV maintainers). No callback brings BTC into the same Ethereum tx, so a
  flashloan cannot be repaid atomically. Aave V3 tBTC reserve exists at pin:
  aToken `0x10Ac93971cdb1F5c778144084242374473c350Da`, aToken tBTC balance **0**
  (no borrowable liquidity), variable borrow rate raw
  `2522790322151665738319849` ray ≈ 0.2523% APR; flashloan premium total =
  **5 bps (0.05%)** (raw `FLASHLOAN_PREMIUM_TOTAL=5`). Even at 0 fee, repayment
  is impossible.
- **Acquisition-only flashloan:** same atomic repayment blocker; must hold tBTC
  until BTC settlement (variable hours; protocol timeout 26 days). Not feasible.
- **LP/receipt/PT token flashloan:** tBTC is itself the ERC-20; no LP/receipt
  token grants redemption rights. Flash-borrowing tBTC from a Curve pool/Uni V3
  or using LP tokens still requires returning the same tBTC in the same tx;
  impossible after burning it into a pending redemption.
- **Collateralized loop (Aave variable borrow):** could borrow tBTC against
  overcollateralized ETH/USDC, redeem to BTC, sell, repay later, but Aave aToken
  tBTC liquidity is 0 at pin and the loop requires >100% collateral capital and
  interest; worse than direct purchase; non-atomic and far above $500.
- **Non-atomic substitute:** direct purchase of tBTC with capital; minimum
  ~$8,973 for >$5 net at best-case CEX exit (0.2 BTC), or $44,874 for the
  optimizer peak (+$20.7). No flashloan.

## 6. Capital / loopability / max extraction

- Binding constraint: DEX acquisition slippage + BTC→ETH exit cost, not rebate
  cap. At the 30-day rolling cap ceiling of **2.4319228 BTC** ($109,293 at
  $44,941), the protocol would require **1,215.96 BTC of redemption volume**
  ($54.65M notional at $44,941) within 30 days; DEX liquidity/price impact and
  exit costs make that unreachable (single 12.4 BTC trade already negative).
- Max live-liquidity-optimized gross = **+$108.9 at 3 tBTC / $134.7k**; net best
  case (0.1% CEX exit) = **+$20.7 at 1.0 tBTC / $44.9k**; verified on-chain exit
  = negative. Max on-chain extractable = **0**.
- Loopability: each redemption requires a fresh output script; a slice can be
  repeated, but per-slice best net is ≤$20.7 on ~$45k, turnover requires waiting
  for off-chain BTC payout (hours–days, timeout 26 days), rebate caps roll over
  30 days, and victim cap is 0.0272 BTC (top staker 1.5958 BTC). Not loopable in
  any economically meaningful sense; `loopable=false`, `loops=0`.

## 7. Siblings / duplicates

| Target | Chain | Address | Cap / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---:|---|
| EX-01 Bridge/RebateStaking (this finding) | Ethereum | Bridge `0x5e4861…`; RebateStaking `0x018473…` | 2.4319228 BTC total 56 stakers; top `0xa79a356b…` 1.59576947 BTC | max net +$20.7 bestcase; on-chain 0 | LIVE, fork-proven | block_and_state.json, staker_rebates_live.json, forge log |
| Sibling entry point: `TBTCVault.receiveApproval` | Ethereum | TBTCVault `0x9C0700…` | same 2.4319 BTC cap | same constraints | LIVE (code path identical) | TBTCVault source; same `_unmintAndRedeem` |
| Sibling stakers (all 56 incl. `0xa79a…`, `0xc377…` 0.5 BTC, `0x1b6f…` 0.16 BTC, `0x0b51…` 0.0631 BTC, victim 0.0272 BTC) | Ethereum | RebateStaking mapping | total 2.4319228 BTC | same per-slice cap; no extra profit | LIVE, none banned | staker_rebates_live.json + watchtower calls |
| tBTC L2 tokens/gateways (Arbitrum/Optimism/Base/Polygon/BOB/Solana/Starknet/Sui) | L2/non-EVM | gateways listed in campaign addresses | n/a | 0 | no RebateStaking/callback redemption on L2 | repo/address sweep |
| Legacy tBTC v1 token / vending machines | Ethereum | `0x8dAEBADE…`, vending machines | 4 tBTC v1 supply; vending balances near 0 | 0 | no redemption rebate path | addresses sweep |
| Other EX dossiers | all | `extractables/` | n/a | no duplicate | grep: tBTC only EX-01; Reti only EX-02; no prior reports | README/INDEX grep |

## 8. Worst-case loss

For default 12.4 BTC redemption, principal at risk = 12.4 BTC = **$557,269**
(tBTC acquisition cost $558,508). If redemption times out at 2,246,400 s
(2027-01-17 ~00:23 UTC for a 2026-12-22 request) or is vetoed by the watchtower,
the Bank balance is refunded to `request.redeemer` = **victim staker**, not the
attacker: loss = full principal + acquisition/exit costs + gas (~$1,797 best
case at exit). For optimizer size 1 BTC, worst-case loss ~$44,874 + fees. Under
the $500 budget, worst-case loss of a 0.0112 BTC attempt ≈ $500 + gas.
