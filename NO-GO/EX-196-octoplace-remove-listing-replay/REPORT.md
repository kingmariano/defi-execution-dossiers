# EX-196 — OCTOplace — Theta mainnet / Kava EVM

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:36Z (Theta block **37,185,972**, hash `0xae7d2b65…7b1c`; Kava read block **24,098,874**, fork block **24,098,702**)
**Dossier:** `extractables/executable_now/EX-196-octoplace-remove-listing-replay.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

OCTOplace v1 `SwapFlat.removeListingById(uint256)` still pays the listing's `transactionCharge`
unconditionally on every call — neither `SwapFlat` nor `DataFlat` checks `isCancelled`/
`isCompleted` or clears the amount. **Live state at fresh pins:** Theta v1 SwapFlat
`0x6E4c614da85DD861E08f84706742239dBA892Df1` holds **50 TFUEL** with `getTxCharge()=10 TFUEL`
(listing 3 already `isCancelled=true`, owner `removeListingById(3)` eth_call returns `0x` at
block 37,185,972); Kava v1 SwapFlat `0x61F91266F6abEA61447E00EB781A3c38A3d1b925` holds
**1.007003 KAVA** with `txCharge=0.5 KAVA`. A fresh Kava fork at block **24,098,702** PASSes:
attacker deposits 0.5 KAVA, creates one mock-NFT listing, calls `removeListingById` 3 times,
receives 1.5 KAVA, leaving 0.007003 KAVA in the swap and **+1.0 KAVA net** (gas 947,659).

**All-in economics fail the `$5` floor decisively.** Target-chain net: Theta 50 TFUEL =
`$0.29143` gross − 4.8 TFUEL gas (`$0.02798`) = **`$0.26345`**; Kava 1 KAVA = `$0.02729` gross −
0.000947659 KAVA gas (`$0.0000259`) = **`$0.02726`**; combined **`$0.29072` (`$0.29`)**. No live
trust-minimized Theta bridge exists (Meter Passport page: "Bridge transfers are temporarily
unavailable"); the only exit is a KYC CEX (Binance) where ETH ERC20 withdrawal costs
**0.00015 ETH = `$0.2306`** and requires **≥0.001 ETH = `$1.5373`** (USDT min 5 USDT). The
`$0.29` combined profit cannot meet any standalone withdrawal minimum; **standalone
repatriable value = `$0.00`**; at best, with an existing Binance balance ≥0.001 ETH, marginal
net after funding fees (2.8 TFUEL + 0.002 KAVA = `$0.0164`), withdrawal fee and ~0.2% trading
is **`$0.0431` (~`$0.04`)** (before self-custody ETH deposit gas ~`$0.05`, which makes it ~$0).
No flashloan is needed (capital is dust: total target-chain working capital ≈ `$0.10`).

## 1. Dossier re-derivation against live state

**Identity and live bytecode.** Two value-bearing v1 instances were re-read from fresh state:
- **Theta mainnet (chain 361):** SwapFlat `0x6E4c614da85DD861E08f84706742239dBA892Df1` (runtime
  **19,233 B**, keccak256 `0x993435c3dcee20c984a9c4c07a7d3ac4b557703c55a93eab2cc88957c476c1da`),
  DataFlat `0xdfB00e816bC17f46f90aeD507f9e36C3C1db1f53` (13,050 B). Fresh block 37,185,972:
  balance `50,000,000,000,000,000,000` = **50 TFUEL**; `getTxCharge()=10,000,000,000,000,000,000`
  = 10 TFUEL; `readAllListings().length=17`; listing 3 has
  `isCancelled=true`, `isCompleted=false`, `transactionCharge=10e18`, owner
  `0xab1a…9a00`; `removeListingById(3)` eth_call from that owner returns `0x` (success).
- **Kava EVM (chain 2222):** SwapFlat `0x61F91266F6abEA61447E00EB781A3c38a3d1b925` (runtime
  **10,909 B**, keccak256 `0xd34b5d419032b406b688a378d4d2f76469d4dc09d4fd78fdc9ed09090c548a3a`),
  DataFlat `0xd676051dAC65E1a96ab738e94F6a5a91905dC582` (6,990 B). Fresh read at block
  24,098,874 and fork at 24,098,702: balance `1,007,003,000,000,000,000` = **1.007003 KAVA**;
  `getTxCharge()=0.5 KAVA`; `readAllListings().length=13`; listing 1 is `isCompleted=true` with
  old `transactionCharge=0.001 KAVA`, and owner `removeListingById(1)` eth_call succeeds
  (`0x`). Listing 3 is active with old 0.001 KAVA charge; the current `createListing` stores
  `txCharge=0.5 KAVA`.

All five v1 selectors are present in both live bytecodes: `createListing(uint256,address)`
`0x27425759`; `removeListingById(uint256)` **`0xcf281535`**; `getTxCharge()` **`0x6c5a909e`**;
`readListingById(uint256)` `0xb81603ba`; `readAllListings()` `0xbf34ebc8`. Verified source from
`OCTOplace/contracts` master (`contracts/v1-deployed/SwapFlat.sol` and `DataFlat.sol`) is quoted
in `evidence/source_excerpts.md`: `removeListingById` loads the listing, checks only
`_msgSender() == listing.tokenOwner`, calls `_safeTransferNative(msg.sender,
listing.transactionCharge)`, then `dataContract.removeListingById(id)` which only sets
`_listings[id].isCancelled = true` and never clears `transactionCharge`. There is no
`isCancelled`/`isCompleted` guard and no one-time payout cap.

**Fork proof (Kava).** Foundry fork at latest block **24,098,702** (`evidence/fork_kava_fresh.log`)
PASS: `kava_block: 24098702`; asserts swap balance `1,007,003,000,000,000,000` and fee
`0.5 ether`, deploys minimal MockNFT, creates listing, calls `removeListingById` 3 times,
asserts residual `7,003,000,000,000,000` and attacker net `+1 ether`. Measured gas breakdown:
deploy MockNFT 214,635; mint+approval 92,002; createListing 196,816; remove1 79,004; remove2
56,601; remove3 56,613; test total 947,659. Theta cannot be forked on public RPC with Foundry
(dossier notes Theta RPC object-format issue); live `eth_call` on the already-cancelled listing
3 succeeds, and the deployed bytecode/source/selector proof matches Kava. Negative control:
`remove` requires listing owner (non-owner would revert); zero-balance/newer v2 contracts have
no funds (`theta_v2` proxies `0xa536…`, `0x1445…`: 0 native, `getTxCharge=0`; Kava v2 proxy
`0xBfb7…`: 0 native). Other Theta/Kava OCTOplace contracts hold only dust: Kava five other
addresses hold `0.000002 KAVA` each = `0.00001 KAVA` total (~$0.0000003), no drain path found.

### Dossier difference table

| Dossier claim | Live at fresh pin | Difference / effect |
|---|---|---|
| Theta v1 balance 50 TFUEL, `getTxCharge=10e18`, listing 3 cancelled, owner remove eth_call succeeds (observed ~block 37,177,109) | Same at block 37,185,972: 50 TFUEL, 10e18, listing 3 cancelled, owner remove `0x`; code hash/size match | State unchanged; fresh pin confirms |
| Kava v1 balance `1,007,003,000,000,000,000`, txCharge `500,000,000,000,000,000`, listing 1 completed with old `0.001 KAVA` charge (pin 24,088,007) | Same at block 24,098,702 fork and 24,098,874 read; code hash/size match | State unchanged; fork PASS at fresh block |
| Dossier text: selectors `0x4c8ed8ed removeListingById`, `0xb81603ba getTxCharge` | Correct selectors are `0xcf281535 removeListingById`, `0x6c5a909e getTxCharge`; `0xb81603ba` is `readListingById`, `0x4c8ed8ed` is a different function | **Dossier claim wrong**, but bytecode contains correct selectors and bug is unchanged |
| Dossier says Kava listing 1 pays `0.001 KAVA` old `transactionCharge` and marks removed again | Confirmed listing 1 `transactionCharge=1e15`; owner eth_call succeeds. Attacker cannot use listing 1 (owner check) but can create own listing at current 0.5 KAVA charge | Paid-out amount differs by listing; attacker path uses current 0.5 KAVA fee and fork PASSes |
| Dossier total gross ~$0.315 before gas; Kava net ~$0.02; Theta net ~$0.259 using ≤5 TFUEL gas | Live prices: Theta gross $0.29143, Kava gross $0.02729, total **$0.31872**; gas 1.2M×4e12 = 4.8 TFUEL $0.02798; target net **$0.29072** | Dossier's gas/econ approximations were close; all-in repatriation lowers realizable to **$0** standalone |
| Dossier says no flashloan required; no lock; single block | Confirmed: capital dust (<$0.11); no gate; atomic helper can deploy mock + create + remove in one tx | No change |

**Is the bug still present / reachable?** Yes on both v1 SwapFlat contracts at fresh state;
no pause/upgrade/role gate on `removeListingById` beyond being listing owner, which attacker
satisfies by creating their own listing. Funds are limited to contract native balances; the
4.43 USDC stranded in Kava v1 has no public ERC-20 sweep and is excluded.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Theta:** The documented Theta↔Ethereum/BSC/Avalanche bridge (Meter Passport) is not
  usable: live `https://passport.meter.io` (2026-12-24, `evidence/bridge_routes.json`) reports
  "Bridge transfers are temporarily unavailable" (reviewed Sep 2026 as under maintenance), so
  fee/time/minimum are **UNVERIFIED while disabled**. Fallback: KYC CEX **Binance** (Theta
  network): TFUEL withdrawal fee **2.8 TFUEL** (~$0.0163), minimum **5.6 TFUEL**, reported
  deposit/withdrawal open 2026-12-24; spot spread/trading ~0.1%. Thirdweb advertises a Theta
  bridge (`thirdweb.com/theta`) but exact contract/fee/minimum could not be verified
  (**UNVERIFIED fallback**). Gas token is native TFUEL; need 10 TFUEL deposit + 4.8 TFUEL gas =
  14.8 TFUEL (~$0.0863) before execution.
- **Theta → ETH:** deposit TFUEL to Binance (Theta network, free deposit/KYC), sell to ETH or
  USDT, withdraw to Ethereum. Binance ETH ERC20 fee **0.00015 ETH** = `$0.2306`, minimum
  **0.001 ETH** = `$1.5373`; USDT ERC20 min **5 USDT**, fee `0.40–0.60 USDT`. Combined
  `$0.291` profit is below every minimum; standalone withdrawal impossible. Fallback:
  ThetaSwap TNT-20/DEX exit has no verified deep stable pool; custodial swaps (GhostSwap/xswap)
  are KYC/AML with unverified minimums. Realizable to self-custody ETH treasury = **$0.00**;
  marginal if an existing Binance balance already exceeds 0.001 ETH ≈ `$0.04`.
- **ETH → Kava EVM:** Stargate Finance supports wETH/USDT on Kava EVM per Kava docs; native KAVA
  can be bought/withdrawn on Binance KAVA EVM (withdrawal fee **0.002 KAVA**, minimum
  **0.1 KAVA**) or bridged via Cosmos IBC. Axelar was publicly reported paused by Kava on
  2026-11-14; current status **UNVERIFIED** — do not rely on it without rechecking. Any bridge
  fixed fee/minimum exceeds the `$0.027` Kava profit. Working capital 0.50095 KAVA (~$0.0137).
- **Kava → ETH:** deposit KAVA to Binance KAVA EVM (KYC), sell, withdraw ETH (same fee/minimum:
  `$0.2306` fee, `$1.5373` min) — standalone impossible; or swap KAVA→USDT on Kava DEX then
  Stargate USDT to Ethereum (fixed fee/min dominates). Combined marginal with existing CEX
  balance: target net `$0.29072` − funding fees `$0.01637` − ETH withdrawal fee `$0.23059` −
  ~0.2% trading `$0.00064` = **`$0.04312`**; adding self-custody ETH deposit gas (~$0.05)
  brings standalone net to ~$0. Standalone realizable = **$0.00**.

## 3. Private mempool / front-running

- **Theta:** no verified Flashbots/MEV Blocker/bloXroute/Merkle/Titan/private builder relay
  for Theta mainnet; transactions are ordered through Theta validators/consensus. Use direct
  RPC or own node (`PRIVATE_RPC_URL`) and keep all steps in the single atomic
  `OctoplaceExecutor.attack()` call (mock NFT deployment is done in executor constructor, then
  createListing + N×removeListingById + beneficiary transfer in one tx). A copycat seeing a
  public-mempool tx could copy the same attack; first successful tx drains 50 TFUEL, our tx
  then reverts losing only gas (~3.6–4.8 TFUEL ≈ `$0.02–$0.03`).
- **Kava EVM:** Cosmos/Tendermint mempool is visible to validators; no verified private bundle
  endpoint found. Mitigation: single atomic helper tx (no interleaving between create and
  removes), direct validator/own-node RPC, low value. Copycat/front-run takes the same form:
  duplicate attack tx wins ordering, drains 1 KAVA; our tx reverts (gas only).
- Do not use a multi-transaction EOA flow where `createListing` and `removeListingById` can be
  observed/interleaved; the package uses one atomic `attack()`.

## 4. Flashloan feasibility

| Hypothesis | Provider / interface / asset / amount / fee / repayment | Result |
|---|---|---|
| 1. Atomic flashloan of required asset | Attack requires native msg.value deposit: Theta 10 TFUEL ($0.059) + gas 4.8 TFUEL; Kava 0.5 KAVA ($0.0136) + gas 0.00095 KAVA. Canonical Aave V3 Pool `0x87870bca…a4e2` and Balancer V2 Vault `0xBA122222…2C8` have **code size 0** on both Theta and Kava (live check, `evidence/live_reads_raw.json`); no verified native flash lender exists. Kava WKAVA `0xc86c7C0e…A225b` exists (2,567 B) with **8,385,592.399 KAVA** native backing but no flashloan source on Kava; borrowing/unwrapping would still need a provider and wrapper gas. | **Impossible as native flashloan with verified providers; unnecessary** — direct deposit is $0.059/$0.0136 dust. |
| 2. Acquisition-only flashloan | Acquire 0.5 KAVA or 10 TFUEL, create listing, repay from withdrawals in same tx. No lender exists for native TFUEL/KAVA; a wrapped-token flashloan would require unwrap liquidity and a provider (none verified), and direct capital is cheaper than wrapper gas. | **Not needed / no feasible provider**; direct capital <$0.10. |
| 3. LP / receipt / PT token flashloan | No LP/receipt/PT token is required to call `createListing`/`removeListingById`; WKAVA exists but is only wrapped gas (needs unwrap; no flash source). | **Not applicable**. |
| 4. Flashloan + collateralized loop | No lending/loop market for the mock NFT or listing; repeat calls only drain the finite SwapFlat balance until residual < txCharge, and no collateral is accepted. | **Impossible/not applicable**; one-shot per chain, no loop. |
| 5. Cross-chain / non-atomic substitute | Attack is atomic and single-chain per deployment. Funding native gas from Ethereum is non-atomic via CEX/bridge (needed before tx); no atomic cross-chain flashloan can deliver native TFUEL/KAVA with verified providers. | **Non-atomic funding via CEX is feasible but uneconomic for $0.29**; no flashloan needed. |

**Final determination: unnecessary (capital is dust), not feasible with verified flashloan
providers.** Total target-chain working capital ≈ `$0.0999` (Theta 14.8 TFUEL = $0.0863; Kava
0.50095 KAVA = $0.0137); from an Ethereum treasury including CEX funding fees + Ethereum deposit
gas ≈ `$0.17`. Far below `$500`; direct capital is cheaper than any flashloan wrapper.

## 5. Minimum capital and loopability

- **All-in minimum capital from ETH treasury:** Theta 14.8 TFUEL (`$0.0863`: 10 TFUEL refundable
  deposit + 4.8 TFUEL gas), Kava 0.500948 KAVA (`$0.0137`: 0.5 KAVA refundable deposit +
  0.000948 KAVA gas); CEX funding fees 2.8 TFUEL + 0.002 KAVA (`$0.0164`); plus ~$0.05
  Ethereum deposit gas if funding from self-custody → ≈ **`$0.17`**. Fits `$500` trivially
  (target-chain only `$0.10`). Gross target-chain net after gas = `$0.29072`.
- **Loopability:** **not loopable**, loops = `0`. Each SwapFlat has only one pooled native
  balance; after one listing's repeated removals the residual is `< txCharge` (Theta 0; Kava
  0.007003 KAVA < 0.5 KAVA) and no further native payout is possible. Binding constraint is the
  finite contract balance; no repeatable emission/epoch, no decay curve, no stop condition
  beyond balance < txCharge. (You could create multiple listings before draining, but total
  payout is still capped at the same 50 TFUEL / 1.007003 KAVA, with extra deposit/gas; not a
  loop.) At most 6 calls (Theta) or 3 calls (Kava): 6×10 = 60 TFUEL returned vs 10 deposited;
  3×0.5 = 1.5 KAVA returned vs 0.5 deposited.

## 6. Maximum profit and siblings

Optimized path per chain drains the full native balance with a single listing and repeated
removes: Theta max net 50 TFUEL − 4.8 TFUEL gas = 45.2 TFUEL = **`$0.26345`**; Kava max net
1 KAVA − 0.000947659 KAVA gas = 0.999052341 KAVA = **`$0.02726`**. Combined target-chain max
net = **`$0.29072`**; after mandatory CEX repatriation standalone realizable = **$0.00**; max
marginal with existing Binance balance meeting min = **`$0.04312`**. There is no larger
sibling pool: all 47 Theta OCTOplace addresses and 25 Kava addresses were balance-scanned at
fresh state; only Theta v1 SwapFlat (50 TFUEL) and Kava v1 SwapFlat (1.007003 KAVA) hold
material native value; Kava five other contracts hold 0.000002 KAVA each; Theta/Kava v2
proxies hold 0 native and `getTxCharge=0`; Avalanche Glacier token family has no unprivileged
mint/withdraw found (dossier lineage; 29 Avalanche addresses scanned historically, no native
value). 

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| OCTOplace v1 SwapFlat (primary) | Theta | `0x6E4c614d…92Df1` | 50 TFUEL (~$0.2914) | 50 TFUEL gross; 45.2 TFUEL net ($0.2635) | Live, unprivileged; `eth_call` remove replay passes; no fork RPC |
| OCTOplace v1 SwapFlat (primary) | Kava EVM | `0x61F91266…b925` | 1.007003 KAVA (~$0.0273) | 1.0 KAVA net ($0.0273) | Live; fork PASS at 24,098,702; residual 0.007003 KAVA |
| OCTOplace v1 DataFlat | Theta / Kava | `0xdfB00e81…1f53` / `0xd676051d…C582` | 0 native | $0 | Stores listings; only DATA_WRITER (SwapFlat) can mutate |
| OCTOplace v2 proxies | Theta | `0xa53693f5…afac7`, `0x14459D6C…5781b` | 0 native; `txCharge=0` | $0 | Live checked at Theta pin; no value |
| OCTOplace v2 proxy | Kava | `0xBfb7Dde2…4842` | 0 native; `txCharge=10 KAVA` | $0 | Dossier/lineage; no balance |
| Kava other OCTOplace contracts | Kava | `0x33ca…9259`, `0x1210…84ef`, `0x2677…d064`, `0x2281…5a8a`, `0x494c…9dbb` | 0.000002 KAVA each (total 0.00001 KAVA) | ~$0.0000003 | Dust, no drain path; ignored |
| Avalanche Glacier token/minter | Avalanche | `0x37128714…28F6`, `0xB8923e69…609F` | token supply; no native balance | $0 | Dossier lineage; no unprivileged mint/withdraw found |

**Duplicates/overlap:** `pocs/INDEX.csv` has only EX-196 for OCTOplace/`0x6E4c…`/`0x61F9…`;
grep across all 223 dossiers and prior EX-01…EX-83 reports finds no other OCTOplace report.
No overlap with other EX packages.

## 7. Timing, locks and maturity

No oracle, epoch, keeper, victim, or privileged action: attacker creates their own listing and
can repeat `removeListingById` immediately in the same transaction (helper contract). **Maturity:
immediate (0 days)**, no lock beyond the transient `txCharge` deposit which is returned on the
first withdrawal (Theta deposit 10 TFUEL returned within 6 withdrawals; Kava 0.5 KAVA returned
within 3). Best execution window: now while balances are 50 TFUEL / 1.007003 KAVA; first
successful tx drains each swap. Dated calendar (no wait):
- T0: preflight Theta block 37,185,972 (balance 50 TFUEL, txCharge 10, code hash match) and
  Kava latest (balance 1.007003 KAVA, txCharge 0.5, code hash match).
- T0 (if needed): fund via Binance/CEX or bridge; TFUEL withdrawal min 5.6 (need 14.8), fee
  2.8; KAVA min 0.1 (need 0.50095), fee 0.002; time minutes to hours, KYC required.
- T0: deploy `OctoplaceExecutor` (harmless; no funds) then atomic `attack()` per chain.
- T0 + seconds: proceeds are native TFUEL/KAVA in attacker EOA; exit via CEX only with
  existing balance meeting withdrawal minimum; standalone ETH withdrawal impossible.
No way to manufacture a larger balance; if another caller drains first, abort.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: revert/upgrade/pause/hidden guard | L | H (value tiny) | Code hash/size match pinned; Kava fresh fork PASS; Theta live eth_call replay succeeds; preflight exact balances/txCharge | If state changes or code differs, abort; loss gas/deploy only |
| Market: TFUEL/KAVA price / liquidity / depeg | M | L | Native assets have CEX markets; amounts are $0.29 total; price shifts cannot move $5 threshold | Small price moves change cents; no DEX depth needed |
| Execution: gas/RPC/nonce/ordering/CEX failure | M | L | 1.2M gas budget on Theta; exact preflight; single atomic tx; direct RPC/own node; CEX min handled | Failed tx loses gas (~$0.02–$0.03); CEX delay/KYC blocks exit |
| MEV/front-running/copycats | M | M | Atomic helper tx; no private relay on Theta/Kava; direct validator/own-node RPC; low value | Copycat can copy tx and drain balance; our tx reverts (gas loss) and profit lost |
| Bridge contract/delay/wrapped-asset/counterparty | H | M | Meter Passport disabled; use documented fallback Binance (KYC), verify route in app; Stargate for Kava wETH/USDT not native KAVA | No trust-minimized Theta bridge; CEX/KYC/withdrawal-min risk dominates; standalone exit blocked |
| Regulatory/legal: jurisdiction/sanctions/KYC/AML | M | M | On-chain exploit permissionless; CEX fallback requires KYC/AML; user must check local law/sanctions | CEX route may be unavailable; on-chain proceeds remain native TFUEL/KAVA |
| Counterparty/admin: deployer/admin keys, upgradeability | L | L | v1 contracts non-upgradeable; no admin call needed; no off-chain keeper; deployer EOA can't pause v1 | Deployer could change v2 only; v1 bug unaffected |
| Token behavior: native transfer failure / reentrancy | L | L | Native transfers via `.call` with require success; no token hooks; atomic helper forwards only after all removes | Beneficiary revert could revert whole tx; use EOA beneficiary |
| Economics: profit < $5; repatriation minimum blocks exit | **H** | H (NO-GO) | Verified target net $0.2907; standalone realizable $0.00; max marginal $0.0431; ACK_BELOW_5USD guard | Decisive blocker; only larger balance/waived CEX min+fee would flip |

**Worst-case loss:** if executing from an Ethereum treasury: deposit + funding fees + gas
≈ `$0.10–$0.17`; if a copycat front-runs, tx reverts so deposit is not lost (the 10 TFUEL /
0.5 KAVA deposit is only sent inside `attack()`), leaving gas/deploy loss ≈ `$0.03` plus CEX
funding fee `$0.016`; if success but CEX exit blocked, up to `$0.29` stranded in TFUEL/KAVA or
CEX account. No leverage, no collateral, no bridge lock.

## 9. Execution package

- Files: `broadcast/README.md`; `broadcast/run.sh` (chain-id auto-detect 361/2222; default
  dry-run; gates `CONFIRM_EXECUTE=yes` and `ACK_BELOW_5USD=yes` for `--broadcast`; env-only
  key/RPC); `broadcast/submit.sh` (alternate preflight); `broadcast/script/OctoplaceExploit.s.sol`
  (`OctoplaceExecutor` atomic mock NFT + createListing + N×removeListingById + native payout;
  guards chain id/code/balance/txCharge); `broadcast/unsigned_tx.json` (deployment + attack
  templates for Theta/Kava); `broadcast/foundry.toml` (solc 0.8.17, evm_version istanbul).
- Exact commands (env names only): from `broadcast/`:
  `export RPC_URL="<Theta or Kava RPC>"; export PRIVATE_KEY="<key>"`
  then `./run.sh --dry-run`; broadcast requires
  `CONFIRM_EXECUTE=yes ACK_BELOW_5USD=yes ./run.sh --broadcast`. Script auto-selects chain from
  `block.chainid` (361 Theta / 2222 Kava).
- Preflight: Theta chain 361, SwapFlat code length 19,233, hash `0x9934…c1da`, balance `50e18`,
  `getTxCharge=10e18`; Kava chain 2222, code length 10,909, hash `0xd34b…8a3a`, balance
  `1,007,003,000,000,000,000`, `getTxCharge=5e17`; attacker native balance ≥ txCharge + gas.
- Expected output: Theta dry-run logs `swap_balance_before=50000000000000000000`,
  `expected_net_target_wei=50000000000000000000`, simulated `profit_wei=50000000000000000000`,
  `swap_balance_after=0`; Kava logs `profit_wei=1000000000000000000`,
  `swap_balance_after=7003000000000000`. Fork evidence `evidence/fork_kava_fresh.log` PASS.
- Private mempool: no private relay on Theta/Kava; use direct RPC/own node (`PRIVATE_RPC_URL`
  optional), one atomic tx; do not submit multi-step EOA flow.
- Rollback: if deployment lands but attack reverts, executor holds no funds (constructor only
  deploys MockNFT); retry only after re-checking balance/txCharge, or abandon (loss gas).
  If attack lands, all withdrawals and beneficiary payout occur atomically; no second leg.
  Exit: hold TFUEL/KAVA or use CEX only with existing balance meeting minimums; worst-case
  stranded ~$0.29.

## 10. Verdict and reasoning

**NO-GO / `no_go`.** The vulnerability is real and unprivileged on both v1 SwapFlat contracts
(Theta live eth_call replay; Kava fresh fork PASS), but the decisive verified blocker is
economics + no standalone ETH exit: combined target-chain net **$0.29072** is far below `$5`;
standalone ETH treasury realizable value is **$0.00** because Meter Passport is disabled and the
only fallback (Binance) has ETH ERC20 fee `$0.2306`/min `$1.5373` (USDT min 5 USDT), exceeding
the profit; even with an existing Binance balance meeting the minimum, marginal net is only
**$0.04312** (~$0.04) before any self-custody deposit gas. Min capital `$0.10` target-chain /
`~$0.17` from ETH treasury fits `$500`; no lock; no flashloan needed. What would flip: a live
Theta bridge with sub-$0.20 fee/no minimum, or contract balances rising to ≥~`5.3` combined
gross (or a fee/withdrawal-min waiver plus balance ~$5+), or a CEX/exchange route with no
minimum and negligible fee so net ≥$5 (still requires ~$5.3 gross). Residual caveats for parent:
Theta fork not available due public RPC; live eth_call + bytecode/source and Kava fork prove
behavior; CEX fee/min data from public trackers dated 2026-12-24 (not direct Binance API);
Meter Passport disabled status live-checked; Kava Axelar status UNVERIFIED. No keys/secrets in
files; no transaction signed/broadcast.

## 11. Evidence index

All files under `execution-campaign/reports/EX-196-octoplace-remove-listing-replay/`:
- `evidence/live_reads_raw.json` — raw JSON-RPC calls: block headers/hashes/timestamps
  (Theta 37,185,972; Kava 24,098,874), code/codehash, balances, `getTxCharge`,
  `readAllListings`, listings 1–3 decoded, owner `removeListingById` eth_calls, Theta/Kava
  nonzero native balance scans, v2 proxy balances/txCharge, canonical lender code checks,
  WKAVA code/native backing.
- `evidence/calculations.json` — exact prices, gas (Theta 1.2M×4e12; Kava fork 947,659×1e9),
  gross/net target, CEX funding/withdrawal fees/minimums, standalone/marginal net, min capital,
  flashloan determination.
- `evidence/bridge_routes.json` — live Meter Passport disabled message, Binance Theta/Kava/ETH
  withdrawal fees & minimums with source URLs/dates, Stargate/Axelar caveats, thirdweb
  UNVERIFIED note.
- `evidence/source_excerpts.md` — SwapFlat/DataFlat source excerpts, selector correction
  (`0xcf281535 removeListingById`, `0x6c5a909e getTxCharge`).
- `evidence/OctoplaceExploit_fresh.t.sol` — fresh fork harness with gas instrumentation.
- `evidence/fork_kava_fresh.log` — Kava fork at block 24,098,702: PASS, gas breakdown,
  residual `7,003,000,000,000,000`, net +1 KAVA.
- `evidence/fork_kava_fresh_first.log` — earlier Kava fork at block 24,098,639: PASS.
- `evidence/prices_llama.json` — live DefiLlama prices (ETH $1,528.34, TFUEL $0.0058286,
  KAVA $0.0272906, USDT $0.99932).
- `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`,
  `broadcast/script/OctoplaceExploit.s.sol`, `broadcast/unsigned_tx.json`,
  `broadcast/foundry.toml`.
- `REPORT.md`, `verdict.json`.
**UNVERIFIED / caveats:** Theta full fork unavailable on public RPC (live eth_call + verified
source + matching code hash/size used; Kava fork PASS); Binance fee/minimums from public
trackers dated 2026-12-24 (not direct authenticated API); Meter Passport fee/time UNVERIFIED
while disabled; Kava Axelar status not live-checked (dossier/news report paused 2026-11-14);
exact self-custody ETH deposit gas ~$0.05 estimate; all numbers saved raw.
