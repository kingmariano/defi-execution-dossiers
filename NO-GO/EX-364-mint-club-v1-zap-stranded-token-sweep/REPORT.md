# EX-364 — Mint Club V1 — BSC

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:23:14Z / BSC block 142303103 (`0x745649e14d7acf557ad50bce608be2c23cd18cf349fba953f21a7a3d7be33959`)
**Dossier:** `extractables/executable_now/EX-364-mint-club-v1-zap-stranded-token-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is real and still live at fresh BSC block **142303103**: `MintClubZapV2` holds **550 BUIDLER** and `MintClubZapV5` holds **250 ECW**, and a 1,000-wei MINT `zapIn` transfers each Zap's entire token balance to the caller. Selling both swept tokens into the live MintClubBond yields **817,278.688043784494467034 MINT**. At live Pancake V2 prices this is **$0.06368** realized after the MINT→WBNB→USDT swap (spot $0.06398). After the 0.00001 BNB MINT acquisition and gas (~1.419M gas at 0.05 gwei), on-chain net is **$0.03139 USD**. That is 150× below the $5 floor, one-shot, and any ETH↔BSC bridge round-trip (~$0.09+) exceeds gross, so net to the ETH treasury is **$0**. **NO-GO.**

## 1. Dossier re-derivation against live state

- **Chain/addresses:** BSC chain id 56. `MintClubBond` `0x8BBac0C7583Cc146244a18863E708bFFbbF19975` (6,620 B, codehash `0x946bc06c…79efb`); `MintClubToken` impl `0xbA7Be0cb77CB89274196D29F098b2e37168154d4` (4,490 B, `0x745efbd3…1629`); `MINT` `0x1f3Af095CDa17d63cad238358837321e95FC5915` (4,477 B, `0x212bfffa…f1a6`); `ZapV2` `0x5d1f0031eC952761294D6326A41f123AE7785546` (6,203 B, `0xd7e4d5d5…5708`); `ZapV3` `0x9111A272e9dE242Cf9aa7932a42dB3664Ca3eC9D` (9,093 B); `ZapV4` `0xa27f40B02dD20eBA689791aE0F7E59a18963F521` (11,064 B); `ZapV5` `0x35A358F72024ac7ca040CAAE314296E5377E6157` (11,769 B, `0x4ca8d991…94d0`); `ZapV6` `0x070F062C43aa593AA826FBA1A986Ab55Ca426523` (11,826 B). All bytecode hashes/sizes are **identical** to the dossier pin 142028095 (no upgrade/fix).
- **Bug path verified in verified source and fork:** `MintClubZapV2._buyMintClubTokenAndSend` (and the identical function in ZapV3/V4/V5/V6) calls `BOND.buy(tokenAddress, mintAmount, minAmountOut, beneficiary)` then executes `token.transfer(_msgSender(), token.balanceOf(address(this)))`, transferring the Zap's entire pre-existing token balance, not only the amount bought. `zapIn(address,address,uint256,uint256,address)` pulls `amount` MINT from the caller, and `zapIn(MINT, target, 1000, 0, address(0))` succeeds. The Bond's `sell(token, amount, 0, address(0))` burns the swept tokens and pays MINT (1.3% sell tax retained by the Bond). No role, signature, allowlist, pause, owner action, or victim is needed.
- **Live state at pin (raw RPC in `evidence/bsc_live_state_and_scan.json`):** Bond reserve token = MINT, tokenImplementation = impl, `tokenCount = 4801`, defaultBeneficiary `0x82CA6d…66b1`. `reserveBalance(BUIDLER) = 162498990389191734439889`, `reserveBalance(ECW) = 3886427196220663862923503`; `totalSupply(BUIDLER) = 570085941572306682750`, `totalSupply(ECW) = 2787983929731541283628`. ZapV2 holds `550000000000000000000` BUIDLER and 0 MINT/BNB; ZapV5 holds `250000000000000000000` ECW and 0 MINT/BNB. ZapV3/V4/V6 hold zero MINT, BUIDLER, ECW and BNB.
- **Full token scan:** using Multicall3 at pinned block, all **4,801** Mint Club tokens (`tokens(0..4800)`) were checked against all five Zaps' `balanceOf` (24,005 calls, 0 errors). The only nonzero holdings are the two above (`evidence/bsc_live_state_and_scan.json` → `tokens_scan.nonzero`).
- **Fresh fork:** `forge test` at block 142303103 passes (`evidence/fork_test.log`, harness `evidence/MintClubFresh.t.sol`). It proves the sweep, exact MINT profit `817278688043784494467034` wei, the zero-balance ZapV3 negative control (buys 1 wei and loses fees, no free profit), and the full acquisition/exit sequence. Dry-run script simulation also succeeds (`evidence/dry_run_simulation.log`).
- **Difference table:**

| Claim | Dossier (block 142028095) | Live (block 142303103) | Difference |
|---|---|---|---|
| ZapV2 BUIDLER / ZapV5 ECW | 550e18 / 250e18 | 550e18 / 250e18 | unchanged |
| MINT profit | 817,278.688043784494467034 | same exact | unchanged |
| MINT spot price | $7.928e-8 → $0.064793 gross | $7.8285e-8 at live pair → $0.063981 spot; **$0.063680 after DEX fees** | −$0.00111 gross; dossier ignored DEX fee/impact |
| Gas estimate | 855,703 gas → $0.019625 | 1,167,612 measured calls + 231,000 base (11 txs) + ~20,000 calldata = **1,419,000 gas** → **$0.032260** | dossier undercounted approvals/router swap and txs |
| Attacker MINT source | free 2,000 wei from beneficiary impersonation | requires 0.00001 BNB swap (~$0.004547) + fees | acquisition cost added |
| Net USD | $0.04517 | **$0.03139** direct optimum (or $0.02548 with deploy+atomic helper) | −$0.01378 |
| Full Zap-token universe | “same sweep in V3/V4/V6 but zero” | verified all 4,801 tokens × 5 Zaps; only 2 nonzero | confirmed |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → BSC (gas BNB + working capital):** live LiFi quote `evidence/lifi_bridge_quotes.json` (2026-12-30): 0.01 ETH ($15.7189) → 0.03408734 BNB ($15.6669), fees $0.0393 + $0.016761 plus source gas $0.0390, 24 s (layerswap). Contract routes verified live: Relay deposit `0x4cd00e387622c35bddb9b4c962c136462338bc31` and deBridge DLN DlnSource `0xeF4fB24aD0916217251F553c0596F8Edc630EB66` on Ethereum and BSC; fallback Stargate V2 BSC USDT pool `0x138EB30f73BC423c6455C53df6D89CB01d9eBc63` + swap to BNB, or CEX Binance ETH→BNB. `evidence/bridge_contracts.json` records live chain ids/code sizes.
- **BSC → ETH:** swap MINT → WBNB → USDT on PancakeSwap V2 router `0x10ED43C718714eb63d5aA57B78B54704E256024E` (live pair MINT/WBNB `0x3EBa…65DcF`, WBNB/USDT `0x16b9…eb0dAE`), then live LiFi quote 0.001 BNB ($0.4596) → 0.000272962752312080 ETH ($0.4291), cost ≈$0.0305, 10 s (gasZipBridge), or Relay/deBridge to native ETH. Fallback Stargate BSC USDT pool or CEX BNB deposit/ETH withdrawal.
- **Gas-token acquisition:** bridged native BNB arrives directly from ETH via Relay/deBridge/LiFi; fallback swap USDT→BNB on Pancake V2.
- **Net repatriated value:** live quotes show any ETH↔BSC crossing costs **$0.03–$0.09+** versus **$0.0637 gross**; round-trip cost exceeds gross, so **net to ETH treasury = $0**. The only positive number is the BSC-local **$0.03139** net. Fixed bridge fees > $0.10 make funding from an ETH-only treasury strictly loss-making.

## 3. Private mempool / front-running

- BSC has no canonical Flashbots Protect default. Exact private routes: **bloXroute BSC Protect/BDN**, **48Club validator private RPC**, **NodeReal MegaNode private mempool**, or own BSC node; pass via `PRIVATE_RPC_URL`. Exact guarded command: `CONFIRM_BROADCAST=YES_I_UNDERSTAND ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_031_USD PRIVATE_KEY=<env> PRIVATE_RPC_URL=<env> ./run.sh --broadcast` (env names only; no keys or key-bearing URLs in files). Fallback: single atomic helper contract (`evidence/MintClubFresh.t.sol` `MintClubSweeper`) submitted directly via trusted RPC.
- **Copycat/front-run analysis:** everything is permissionless and visible once the calldata hits any public mempool; a copycat can sweep the same two balances first. Because the full EOA sequence is not atomic across txs, a searcher could interleave the Zap calls; the helper contract makes it atomic and bounds theft. Loss is limited to gas (`~$0.03`) and the tiny acquired MINT. No secret, signature, or private order flow exists.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (MINT):** Required principal is **2,000 wei MINT** (1,000 per Zap) = 2000/1e18 × $7.8285e-8 = **$1.566e-22**. No flashloan needed; any borrow fee (even 1 wei = 1e-18 MINT > principal×?) adds cost with zero added capacity. Borrowing the swept BUIDLER/ECW makes no sense (they are already in the Zaps and swept by 1,000 wei MINT). Final: **unnecessary (capital dust).**
2. **Acquisition-only flashloan:** Acquiring 0.00001 BNB of MINT needs own BNB (flashloans cannot pay gas; WBNB flashloan adds ~0.05% fee and a repayment tx). Exact own-capital path is $0.00455 BNB, verified in fork; flashloan adds fee/complexity for no benefit.
3. **LP/receipt/PT token flashloan:** Not applicable — no LP, receipt, or PT token is needed; the exit is a spot MINT→WBNB→USDT Pancake V2 swap. Flash-borrowing LP tokens would add fee and cannot increase the fixed Zap balances.
4. **Flashloan + collateralized loop:** Not applicable — no collateral, no yield stream, no repeatable loop; the 550 BUIDLER/250 ECW are one-shot fixed balances consumed on first sweep.
5. **Cross-chain / non-atomic variant:** Not applicable — the exploit is BSC-local and atomic in a helper. Cross-chain only concerns funding/repatriation, and bridge round-trip cost exceeds gross.
6. **Final determination:** **Unnecessary (capital is dust):** required MINT $1.57e-22, gas/working capital $0.0368 total, far below $500; no lender changes the $0.0637 gross ceiling.

## 5. Minimum capital and loopability

- **All-in minimum (BSC on-chain):** 0.00001 BNB MINT acquisition + 1,419,000 gas at 50,000,000 wei/gas = **0.00008095 BNB = $0.03681** at live $454.68/BNB. Fits the $500 budget trivially. From ETH treasury, add bridge fixed cost (>$0.09; live LiFi min practical 0.01 ETH) → all-in > $15.8 and net negative.
- **Loopability:** **not loopable** (`loops = 0`). Binding constraint is the finite stranded balance: after one sweep both Zaps hold 0 and the reserve tokens are burned; a second call mints only ~1 wei and loses fees (ZapV3 negative control). No time accrual, epoch, emission, or referral stream exists. Stop condition: one execution.
- **Capital comparison:** dossier’s inferred $0.045 net omitted real gas/swap costs; corrected net is $0.03139 (<$5 GO floor).

## 6. Maximum profit and siblings

- **Maximum extractable:** fixed by live state — 550 BUIDLER + 250 ECW → **817,278.688043784494467034 MINT**. Realized USDT after full swap = **$0.063680** (sweep-only) / **$0.068193** including the 0.00001 BNB conversion; after BNB spend $0.004547 and gas $0.032260 → **net $0.031387**. Atomic helper alternative: 879,609 deploy + 757,384 sweep + 42,000 base gas = 1,678,993 gas → $0.03817 gas → net **$0.02548**. Max to ETH treasury **$0**.
- **Sibling table:**

| Target | Chain | Address | Live balance/TVL | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| MintClubZapV2 BUIDLER | BSC | `0x5d1f…5546` | 550 BUIDLER; reserve 162,498.99 MINT | ~$0.043 net share (total $0.031 net) | LIVE, fork-proven | `evidence/bsc_live_state_and_scan.json`, `evidence/fork_test.log` |
| MintClubZapV5 ECW | BSC | `0x35A3…6157` | 250 ECW; reserve 3,886,427.20 MINT | included above | LIVE, fork-proven | same |
| ZapV3/V4/V6, all other 4,799 tokens | BSC | `0x9111…`, `0xa27f…`, `0x070F…` + tokens(0..4800) | 0 tokens, 0 BNB | $0 | scanned at pin, zero | `evidence/bsc_live_state_and_scan.json` |
| All other 4,799 Mint Club token balances | BSC | MintClubBond 4,801 tokens | none in any Zap | $0 | 24,005 balanceOf calls, only 2 nonzero | same |
| Same protocol other chains | multi | — | no deployed sibling verified in dossier/recon | $0 | not present in scope | dossier lineage; BSC-only production family |

- **Cap:** fixed $0.0637 gross (live stranded balances × MINT price), and exit depth $6.18M USDT in the WBNB/USDT pair is ample but irrelevant. No sibling ≥$5.
- **Duplicate/overlap:** `pocs/INDEX.csv` has only EX-364 for Mint Club V1; `execution-campaign/reports` grep for Mint Club returns only EX-280 (Emit EmitZap on PulseChain — unrelated protocol). No EX-01..EX-223 overlap.

## 7. Timing, locks and maturity

- **Best window:** immediate; permissionless and atomic; no oracle/epoch/keeper/victim gate. Race risk: a public-mempool copycat can take it first; private route mitigates for seconds.
- **Locks >24 h:** none (`maturity_days = 0`, `maturity_date = ""`). No way to grow balances permissionlessly; only accidental future transfers to a Zap would create new dust, and those would still be sub-$5 at current MINT price unless a very large transfer occurs.
- **Dated calendar:** T0 (now) → single EOA sequence or 1-tx helper sweep → USDT on BSC same block/seconds → no lock/maturity → keep on BSC or (uneconomic) bridge to ETH. No future gate.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: MintClubZap/Bond code upgrade/fix or balance drained before tx | L | H | Preflight codehash `0x946bc…`, `0xd7e4…`, `0x4ca8…` and exact balances 550e18/250e18; abort on any change | Third party can sweep first |
| Smart contract: unexpected revert in `bond.sell` due supply/maxSupply | L | M | Fork simulation at pin proves exact sweep+sell; atomic helper rolls back on failure | None at pin |
| Market: BNB/MINT price move or Pancake slippage/fees reduce $0.064 gross | M | L | Live pair reserves read at pin; round-trip quote in fork gives $0.06368 realized; dust size has negligible price impact | Profit remains dust |
| Execution: gas spike/revert/nonce/RPC/key handling | M | L | `run.sh` preflight, dry-run fork, env-only key, private RPC; worst-case lose gas ~$0.03 | Failed tx costs ~$0.01–0.03 |
| MEV/front-run: copycat sweeps public balances | H | L | private BSC route (bloXroute/48Club/NodeReal/own node) + atomic helper | No secret; a searcher may pre-empt dust |
| Bridge: ETH↔BSC fixed fee/liveness/failure | H | H | Do not bridge for $0.064 gross; if testing use LiFi/Relay/deBridge with fallback Stargate/CEX; live quote fee > gross | Net to ETH treasury negative regardless |
| Regulatory/legal: none material (permissionless sweep of stranded balances on public contract) | L | L | Self-custody wallet, lawful jurisdiction, no KYC/allowlist on path | No material issue |
| Counterparty/admin: Bond owner can update implementation or change beneficiary | L | L | Monitor codehash/impl before tx; path uses immutable current implementation and user-supplied beneficiary=0 | Owner could pause/upgrade in future; not relied on |
| Token behavior: MintClub clones standard ERC20, no fee-on-transfer/rebase | L | L | Fork uses deployed bytecode; transfer/approve/burnFrom confirmed in trace | None observed |
| Worst-case loss | — | — | On-chain gas+swap only (~$0.035); bridge attempt would lose >$0.09 fee; no locked principal | Worst-case ~$0.035 on-chain / ~$0.13 if attempting bridge |

## 9. Execution package

- `broadcast/README.md` — exact commands, env names, addresses, expected output, abort conditions, explorer links, private route, rollback, cross-chain routes.
- `broadcast/run.sh` — `status`, `--dry-run` (fork simulation, PRIVATE_KEY prohibited), `--broadcast` (double-gated: `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_031_USD`, `PRIVATE_KEY`, `PRIVATE_RPC_URL`).
- `broadcast/submit.sh` — wrapper for `--broadcast` with identical gates.
- `broadcast/script/Sweep.s.sol` — no-dependency Foundry script; `DRY_RUN=1` forks `RPC_URL` with local actor, checks codehashes and exact balances, runs the full sequence; `DRY_RUN=0` reads `PRIVATE_KEY` from env and uses `vm.startBroadcast(pk)` from the chain-56 RPC.
- `broadcast/foundry.toml`, `broadcast/unsigned_tx.json` (unsigned template only, no key/signature/nonce).
- Exact commands: see README; default dry-run `./run.sh --dry-run` with `RPC_URL` env (no key). Broadcast is discouraged NO-GO and requires the two confirmation envs above plus private RPC.
- Preflight/expected output: chain 56; codehashes match; ZapV2=550e18 BUIDLER, ZapV5=250e18 ECW; dry-run prints `SweepRun` and USDT ≈ 0.0689e18 (incl. 0.00001 BNB input); net after input+gas ≈ $0.0314.
- Rollback/exit if first tx lands but second fails: acquired MINT (~$0.0045) can be sold back via router; if one Zap is swept, sell that token via Bond and re-run the other; no funds locked; exit USDT→BNB or keep USDT. Broadcast is not recommended.

## 10. Verdict and reasoning

**NO-GO.** Decisive live numbers: swept MINT value is **$0.06368 realized** ($0.06398 spot), total on-chain net after acquisition+gas at pinned state is **$0.031387 USD**, far below the $5 floor; `loops=0` with no time-accruing mechanism; live ETH↔BSC bridge quotes cost **$0.03–$0.09+** so net to the ETH treasury is **$0**. The dossier’s vulnerability analysis is confirmed, but its $0.04517 net overstates the result by omitting DEX fees and the full approval/swap gas path. What would flip: a catastrophic Zap transfer pushing stranded token value above ~$5.10 gross on a funded BSC wallet, or a new bridge-free path to realize >$5; re-derive at a fresh block if balances change. Residual caveat: the balances are permissionless and anyone can sweep first.

## 11. Evidence index

- `evidence/bsc_live_state_and_scan.json` — raw pinned block header/hash/timestamp, code sizes/hashes, all core live reads, full 4,801-token × 5-Zap Multicall3 scan.
- `evidence/fork_test.log`, `evidence/MintClubFresh.t.sol` — Foundry fork at block 142303103: live state, sweep+swap, helper, negative control.
- `evidence/dry_run_simulation.log` — guarded Foundry script dry-run at live state; no broadcast.
- `evidence/economics.json` — exact all-in arithmetic and flashloan hypotheses.
- `evidence/lifi_bridge_quotes.json`, `evidence/bridge_contracts.json` — live bridge quotes/contract checks.
- `evidence/fork_test.log` proves gas/net; all values are internally consistent with `verdict.json` and this report. No UNVERIFIED blocker affects the NO-GO; live bridge quotes captured; Zaps/reserves directly read. Secret scan: no keys/URLs with keys in package.
