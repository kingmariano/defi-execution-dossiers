# EX-276 — Cronos Gangsters — Cronos

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:29:46Z (Cronos block 114731086)
**Dossier:** `extractables/executable_now/EX-276-cronos-gangsters-lending-uncollateralized-borrow.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Cronos Gangsters' lending contract `0xBAeBA7c295a0d77a913598E351993Ff576E20aD3` still has `borrow(GANG, amount)` with no collateral/LTV check: at fresh block **114731086**, `poolLiquidity(GANG) = 100,100e18`, `totalSupplied(GANG) = 0`, and the contract holds exactly `100,100 GANG`. A zero-capital caller borrows the full pool and receives **99,799.7 GANG**, proven on a fresh fork. However, the entire exit (VVS GANG→WCRO→CRO) is only **3.640420899055986567 CRO = $0.1135** at live CRO $0.03118. Net of Cronos gas ($0.0056) the on-chain net is **$0.108**; after a standalone ETH→Cronos→ETH bridge round trip (~$0.1065) the all-in ETH-treasury net is **~$0.0014**. **NO-GO: decisive blocker is profit < $5** (gross and net), single-shot, non-loopable, no time accrual.

## 1. Dossier re-derivation against live state

- **Protocol / chain / addresses:** Cronos Gangsters lending pool `LEND = 0xBAeBA7c295a0d77a913598E351993Ff576E20aD3`, chain id 25; GANG `0x4cE15b52a34dE6F62448fDBAdDF1dB4811DDC3EF` (18 decimals, max supply 1e27, anti-whale `maxTxAmount = 20,000,000e18`, `maxTxEnabled = true`); owner `0xaA3C5749628610fF410EF9133a4ac4f58e9A52eA`.
- **Bytecode:** runtime **7,460 bytes**, keccak256 `0xb519acb72451fe49e06b2cd25d787d87d2a22e09ea5ae14c3a492a11dea5aab2` at both dossier pin 114403909 and fresh pin 114731086 — unchanged, no proxy/upgrade.
- **Bug path in deployed code (verified by fork):** `borrow(address token, uint256 amount)` (selector `0x4b8a3529`) checks only `amount > 0` and `poolLiquidity[token] >= amount`, decrements `poolLiquidity`, records `totalBorrowed`/`userBorrowed[token][msg.sender]`, and transfers `amount - amount*30/10000` to `msg.sender`. There is no `userSupplied`/collateral/LTV check (`ltv()` returns 75 but is unused). At fresh pin: `feeBps = 30`, `totalSupplied(GANG) = 0`, `userSupplied(attacker,GANG) = 0`, `userBorrowed(GANG,attacker) = 0`, `GANG.balanceOf(LEND) = 100,100e18`, `GANG.balanceOf(0x...bEEF) = 0`.
- **Fresh fork proof (`evidence/fork_test.log`, `evidence/fresh_fork_test.t.sol`):** at block 114731086, prank `0x...bEEF`, `borrow(GANG, 100100e18)` → attacker delta `99,799.7e18 GANG`; contract GANG residual `300.3e18`; `poolLiquidity = 0`; `totalBorrowed = 100,100e18`; `userBorrowed(GANG, attacker) = 100,100e18`; a second borrow reverts. Inner gas 124,298 (borrow only); whole borrow+approve+swap+unwrap 383,117 inner gas (forge estimated 441,961 total including intrinsic).
- **Exit proof:** VVS router `0x145863Eb42Cf62847A6Ca784e6416C1682b1b2Ae` `getAmountsOut(99,799.7e18, [GANG,WCRO])` = `3,640,420,899,055,986,567` WCRO; fork swap + `WCRO.withdraw` returns exactly that CRO. Pair reserves `0x1f77938...`: 119,975,656.093 GANG / 4,393.193838 WCRO; spot 3.6544 CRO, price impact 0.383%.
- **Dossier difference table:**

| Claim | Dossier (block 114403909) | Live / fresh (block 114731086) | Difference / note |
|---|---|---|---|
| LEND bytecode | 7,460 bytes, codehash `0xb519acb7…` | same length, same keccak `0xb519acb7…` | unchanged |
| `poolLiquidity(GANG)` / contract GANG | 100,100e18 / 100,100e18 | 100,100e18 / 100,100e18 | unchanged |
| `totalSupplied(GANG)` | 0 | 0 | unchanged |
| GANG/WCRO pair reserves | 126,283,921 GANG / 4,173.08 WCRO | 119,975,656.09 GANG / 4,393.19 WCRO | reserves moved; live exit 3.64042 CRO |
| CRO price assumption | $0.0332 | $0.03118 (DefiLlama/CoinGecko, 2026-12-30) | ~6% lower |
| Gas price assumption | ~568.125 gwei (base 568?) | base 375 gwei, gasPrice 378.75 gwei | live cheaper; gas ~$0.0056 for full exit |
| "207,267 gas for full drain" | 207,267 gas | borrow inner 124,298; full sequence forge estimate 441,961 | dossier number not reproducible as stated; conclusion unchanged |
| Proceeds | ~$0.11 | $0.1135 gross; $0.108 on-chain net | matches qualitatively |
| PoC path in INDEX | `.../fuzz/test/CronosGangsters.t.sol` | actual `.../fuzz/test/PoC_Lending.t.sol` | INDEX path typo (file does not exist) |

- **Is the path still reachable?** Yes, permissionless single call, no role, oracle, allowlist, pause or timing gate. No upgrade/pause mechanism observed; owner-only functions (`ownerWithdraw`, `setFeeBps`, `transferOwnership`) do not gate `borrow`. Other token balances checked (WCRO, USDC, VVS and major Cronos tokens = 0; only GANG held), so borrowable value is capped at 100,100 GANG.

## 2. Cross-chain funding and repatriation (ETH treasury)

Raw live Relay quotes in `evidence/bridge_*.json` (captured 2026-12-30; no API key):

- **ETH → Cronos (gas token CRO):** Relay depository route (`api.relay.link/quote`), raw `bridge_eth_to_cronos_0.001eth.json`: 0.001 ETH ($1.5438) → 47.9341 CRO ($1.4933); relayer fee $0.0234 + gas $0.0067 = total cost **$0.0571** (~3.7% at this size), fill ~1 s. Minimum quoted at 0.001 ETH; fallback: LI.FI (quote captured earlier: 0.001 ETH → 47.39 CRO, fees ~$0.027 + gas $0.012, time 1 s), CEX withdrawal of CRO, or bridge USDC and swap to CRO on VVS. Failure modes: relayer downtime (use LI.FI/other bridge), bridge contract risk, price/slippage.
- **Cronos → ETH:** swap GANG→WCRO→CRO (VVS), then Relay `bridge_cronos_to_eth_51.4cro.json`: 51.396 CRO ($1.6016) → 0.00100479 ETH ($1.5526); relayer service $0.0264 + relayer gas $0.0041 + CRO gas $0.0004 = total **$0.0494** (~3.1%), ~5 s. Smaller 4 CRO quote raw `bridge_cronos_to_eth_4cro.json` loses $0.0275 (22%). Fallback: LI.FI/other bridge, or CEX deposit (withdrawal/transfer fee larger than profit).
- **Gas-token acquisition:** for a fresh ETH treasury bridge ~0.001 ETH to CRO; for an already-funded Cronos wallet 0.18 CRO (~$0.006) suffices for the full exit sequence.
- **Net repatriated value:** gross $0.1135 − Cronos gas $0.0056 − bridge in+out $0.1065 = **$0.0014**. Even with zero bridge cost (existing Cronos CRO), on-chain net = **$0.108**; both far below $5.

## 3. Private mempool / front-running

- **Cronos:** no private relay/protected RPC exists on Cronos. Flashbots Protect and bloXroute Protect RPC are documented for Ethereum mainnet (and bloXroute Protect additionally BSC); bloXroute Polygon private tx is Polygon-only, and no Merkle/Titan protection covers Cronos. Cronos EVM transactions propagate to validator-local mempools / Tendermint ordering. Therefore **no private mempool route**; submit directly via a trusted Cronos RPC. Mitigation: the exploit is one permissionless call (`borrow`) with no secret; a copycat who sees it pending could front-run by paying higher gas and taking the 100,100 GANG, so broadcasting is risky only in that the tiny $0.11 prize may be stolen (worst-case loss = gas). The package keeps all exit steps in one script; because an EOA script sends borrow/approve/swap/unwrap as separate txs, a private bundle is unavailable on Cronos. Given NO-GO, do not broadcast.

## 4. Flashloan feasibility

All five hypotheses tested with exact live numbers:

1. **Atomic flashloan of required asset:** required principal = **0 GANG and 0 collateral**; `borrow` transfers GANG to `msg.sender` against `poolLiquidity` only. Exact capital = gas only: borrow inner 124,298 gas, full exit ~441,961 gas × 378.75 gwei = 0.1674 CRO ≈ **$0.0052** (at 378.75 gwei; base 375 gwei). Flashloan of GANG is unnecessary and would add a fee plus lender repayment; no lender liquidity was needed to pass the fork test (attacker starts with 0 GANG, 0 collateral). No verified atomic lender is required; we did not assume Aave exists on Cronos. **Determination: unnecessary (capital is dust; exact $0.0052 gas, zero principal).**
2. **Acquisition-only flashloan:** not applicable — no token/position must be acquired before `borrow`; the call itself delivers 99,799.7 GANG.
3. **LP/receipt/PT token flashloan:** not applicable — `borrow` mints no receipt/LP/PT token; there is no share token in this lending contract. (LP tokenization exists only in unrelated DeFi, not here.)
4. **Flashloan + collateralized loop:** not applicable — there is no collateral requirement and no loop; re-supplying borrowed GANG would restore `poolLiquidity` but each cycle pays the 30 bps fee and can never exceed the contract's 100,100 GANG balance; looping loses value.
5. **Cross-chain / non-atomic variant:** not applicable — the vulnerable call and exit are atomic on Cronos in one block; no multi-block epoch/victim/keeper dependency. Funding only needs gas CRO.

**Final:** `flashloan_feasible = false`, `flashloan_provider = "none (unnecessary: zero principal; gas 0.18 CRO ≈ $0.0056)"`, `flashloan_fee_usd = 0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** principal **$0**; gas for borrow+exit **0.1674 CRO ≈ $0.0052** (with 471k gas including four 21k intrinsic txs) or borrow-only 148k gas = 0.056 CRO ≈ $0.0018; if starting from ETH, bridge 0.001 ETH ($1.54 gross, fixed cost ~$0.057) or use CEX/own CRO. Minimum all-in ~**$0.06** including a small bridge fee (or ~$0.006 if already on Cronos). **Fits $500 budget** with >99.9% headroom, but profit is dust.
- **Loopability:** **not loopable** — single-shot. After the first `borrow(GANG, 100,100e18)`, `poolLiquidity(GANG)=0` and a second borrow reverts (`Insufficient pool liquidity`). There is no time accrual, epoch, rate, referral, or compounding path. Profits per loop: one loop only, **$0.0014 all-in** / **$0.108 on-chain**. Stop condition: pool drained. Binding constraint: 100,100 GANG pool cap.

## 6. Maximum profit and siblings

**Optimized size:** maximum borrowable is `min(poolLiquidity=100,100e18, contract GANG balance=100,100e18) = 100,100e18`; payout 99,799.7 GANG; exact VVS quote 3.640420899055986567 WCRO = $0.1135 gross at CRO $0.03118; net after gas **$0.1079**; all-in from ETH treasury **$0.0014**. No larger size exists; below $5 even gross. Calculations in `evidence/economics.json`.

**Sibling table (Cronos Gangsters deployer lineage, 135 contracts; fresh block 114731086):**

| Target | Chain | Address | GANG balance / est. gross USD @ $1.137e-6/GANG | Status / evidence | Why not extractable |
|---|---|---:|---:|---|---|
| Lending `LEND` | Cronos | `0xBAeBA7c295a0d77a913598E351993Ff576E20aD3` | 100,100 GANG / $0.114 | **live vulnerable**; unique codehash `b519acb7…`; fork borrow proof | capped at 100,100 GANG; <$5 |
| MasterChef `CHEF` | Cronos | `0x3713567b8DB60D7127B2614965eef71cE50871Ea` | 301,236,290.88 GANG / $342.6 | live balance; owner deployer; wave_37 tests `Attack.t.sol`/`Attack2.t.sol`; different code | no unguarded borrow/drain; `updatePool`/rewards path owner/reward-gated; separate code |
| Staking V2 | Cronos | `0x74DdcBE737a2759D844B6c6B39Edb3ddFC293836` | 101,110,150.68 GANG / $115.0 | live balance; owner deployer; `Misc.t.sol` tests | principal/reward cycles; no unprivileged withdrawal of reserve |
| StakingRewards | Cronos | `0xdCE084e86955fB3f677a9a4f94fff5e0b2236D72` | 21,673,423.07 GANG / $24.6 | live balance; owner deployer; `Misc.t.sol` | owner-staker excess path, not unprivileged; separate code |
| Staking V1 | Cronos | `0x03c3C706F0d2f4754755988A686a70E661e6925F` | 5,012,802.85 GANG / $5.70 | live balance; owner deployer; `Attack3.t.sol`/`Attack4.t.sol` | stake/withdraw/conserving; admin gated; separate code |
| Referral | Cronos | `0xd4791929e86EFE7D770b64B6dEC021dE28E8773a` | 2,000,000 GANG / $2.27 | live balance; `Attack3.t.sol` | `emergencyWithdraw`/operators admin-gated; separate code |
| Other deployer contracts | Cronos | 130 others | dust/zero or <$0.02 | `evidence/sibling_scan.json`; deployer meta | no same vulnerable bytecode (`same_codehash` count = 1); bank/vault/NFT owner-gated |

- **Cross-chain siblings:** deployer `0xaA3C...` has nonce on several chains but no matching LEND bytecode found; protocol DefiLlama listing is Cronos-only. No same-code factory/instance on other chains.
- **Overlap/duplicate check:** searched `pocs/INDEX.csv` and all existing `execution-campaign/reports` for `Cronos Gangsters`, `BAeBA7c…`: only EX-276 entry; no prior EX report. No overlap with EX-51/EX-400/EX-401 or EX-371/EX-150 families.
- **What caps total:** only 100,100 GANG in the lending pool; other big GANG balances sit in different, admin-gated/reward-cycle contracts.

## 7. Timing, locks and maturity

- **Gate:** none. No oracle print, epoch, keeper, report, NAV, or victim action. The pool is already funded and `borrow` is callable now by any address. Next event is simply the next Cronos block; no way to be "first" matters because it is first-come-first-served and one call drains the pool.
- **Locks >24h:** none; profit is immediate in same/next block. Maturity days = 0, no dated maturity calendar needed beyond T0 = broadcast block: T0 dry-run/preflight → T0+1 tx borrow → T0+1 approve → T0+1 swap → T0+1 unwrap WCRO → CRO. Repatriation bridge ~5 s.
- **Can gate be manufactured?** Not needed; permissionless immediate call. If wanting more value, impossible — cap is live pool liquidity; waiting does not accrue anything (no interest/rate on this pool).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: borrow path fixed/paused/upgraded between pin and broadcast | L | H | Preflight checks codehash/owner/feeBps/poolLiquidity/balance; aborts on mismatch | Low; 7,460-byte immutable contract, no proxy |
| Smart contract: hidden token transfer restriction | L | M | Live `maxTxEnabled=true`, `maxTxAmount=20,000,000e18`; 100,100 GANG transfer and 99,799.7 GANG swap verified on fork | None observed; token standard |
| Market: GANG/WCRO liquidity or price move | M | M | Live VVS pair reserves and router quote at pin; 1% minOut; immediate swap | Price may drop; dust value anyway |
| Execution: RPC failure/nonce/gas spike | M | L | Dry-run first; forge estimate; prefund ~0.2 CRO; retry | Failed tx loses gas ~$0.002-0.01 |
| MEV/front-running: copycat takes borrow | H (if public mempool watched) | M | No private mempool on Cronos; do not broadcast for profit; value is tiny | Copycat could steal $0.11 prize; worst loss gas |
| Bridge: relayer downtime / wrapped asset | L | M | Fallback LI.FI/CEX; small 0.001 ETH transfer; verify destination before exit | Bridge fees ~$0.057 in + $0.049 out exceed profit |
| Regulatory/legal: token sale/exploit classification | L | M | Not broadcasting; no funds moved; audit reproduction only | No actionable profit |
| Counterparty/admin: owner withdraws pool before us | M | H | Preflight live poolLiquidity; execute immediately; value only $0.11 | Owner can drain at any time; no impact on NO-GO |
| Token behavior: anti-whale limit or owner blacklist | L | M | Amount 100,100 GANG << 20M cap; standard ERC20 verified (Sourcify exact match GANGToken.sol) | Owner could change maxTxAmount; preflight checks live values |

**Worst-case loss:** gas for a failed borrow/swap ~0.06-0.18 CRO **≈ $0.002-$0.006**; if bridging 0.001 ETH and the exploit or bridge fails, up to ~$1.6 temporarily bridged/at risk plus ~$0.057 bridge fee (recoverable residual CRO/ETH with fallback; worst-case total loss < **$2**). Not a meaningful loss relative to $500 but still not worth doing for $0.001 profit.

## 9. Execution package

- **Files:** `broadcast/README.md` (commands, addresses, expected output, abort conditions, explorer links, private-mempool note, cross-chain, rollback); `broadcast/run.sh` (dry-run default; broadcast requires `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` env); `broadcast/submit.sh` (guarded `cast publish` of a signed tx file or `run.sh --broadcast`); `broadcast/script/Exploit276.s.sol` (Foundry script); `broadcast/unsigned_tx.json` (unsigned tx templates); `broadcast/foundry.toml`; vendored `broadcast/lib/forge-std/` (unlisted).
- **Commands:** `export RPC_URL="https://cronos.drpc.org"; ./run.sh --dry-run`; broadcast only with `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` in env. Keys never written to files or command args; `PRIVATE_KEY` is read by the script via `vm.envUint("PRIVATE_KEY")`.
- **Preflight checks:** chain id 25, code present, owner unchanged, feeBps=30, poolLiquidity>0, contract GANG balance >= liquidity, payout equals `liq - 30bps`, quote>0, minOut=99% of quote, deadline+600s.
- **Expected output:** `borrowed GANG 99799700000000000000000`, `swapped WCRO 3640420899055986567`; explorer `https://explorer.cronos.org/address/0xBAeBA7c295a0d77a913598E351993Ff576E20aD3`.
- **Simulation evidence:** `evidence/fork_test.log` (fresh fork at 114731086, both tests PASS), `evidence/fresh_fork_test.t.sol`, `evidence/economics.json`.
- **Private mempool:** none exists on Cronos; direct RPC only (see §3).
- **Rollback/exit plan:** if borrow lands and swap fails, holder keeps 99,799.7 GANG and can swap manually via VVS router then unwrap WCRO; if approve fails, retry; contract pool becomes 0 so no second borrow. No partial lock/state risk to other funds beyond gas.

## 10. Verdict and reasoning

**NO-GO.** Decisive verified blockers:
1. **Profit < $5** — even gross proceeds are **$0.1135** (99,799.7 GANG → 3.64042 CRO); on-chain net after gas $0.1079; all-in ETH-treasury net after bridge round trip **$0.0014**.
2. **Single-shot, non-loopable, no time accrual** — pool is drained in one call; no stream/epoch/rate that could cumulate above $5.
3. **No private mempool/ordering protection** on Cronos; a public-mempool copycat can take the tiny prize.

The original bug is real and still live (fresh fork PASS, codehash unchanged, zero-collateral borrow verified), but it is economically dust. **What would change the verdict:** a >~44× increase in GANG/CRO value or a new deposit that lifts `poolLiquidity(GANG)`/contract value above ~$5 (plus enough to cover bridge/gas), or a zero-cost way to hold CRO and execute with no bridge; absent that, NO-GO. **Confidence: HIGH** (live state, bytecode, fork proof, exit quote, and bridge quotes all verified; only minor UNVERIFIED item is exhaustive all-token enumeration of LEND, mitigated by major-token zero balances and contract holding only GANG).

## 11. Evidence index

- `evidence/live_state.json` — raw RPC reads at pin 114731086 and dossier pin 114403909: block headers/hashes/timestamps, codehash/length, owner/ltv/feeBps, poolLiquidity/totalSupplied/totalBorrowed/user mappings, GANG/WCRO/major token balances, GANG maxTx, pair token0/token1/reserves/factory/totalSupply, VVS router `getAmountsOut` raw response, gas price, attacker eth_call simulation.
- `evidence/fork_test.log` + `evidence/fresh_fork_test.t.sol` — fresh Foundry fork at 114731086: borrow full + borrow+swap+unwrap PASS, exact deltas and gas.
- `evidence/economics.json` — exact arithmetic: reserves, quote, gross CRO/USD, price impact 0.383%, gas, on-chain net, bridge costs, all-in net, verdict fields.
- `evidence/price_quotes.json` — DefiLlama price snapshot (CRO $0.03118, ETH $1539, DAI/USDC/USDT, POL, BTC).
- `evidence/bridge_eth_to_cronos_0.001eth.json`, `evidence/bridge_cronos_to_eth_51.4cro.json`, `evidence/bridge_cronos_to_eth_4cro.json` — raw Relay quotes (no API keys).
- `evidence/sibling_scan.json` — 135 deployer contracts, unique LEND codehash, top GANG holders with fresh balances and owner/status.
- `evidence/fresh_fork_test.t.sol` — self-contained fresh test source.
- **UNVERIFIED:** exhaustive enumeration of every possible ERC-20 ever sent to LEND (Cronos free RPC limits `eth_getLogs` to 100 blocks; explorer API Cloudflare-challenged). Mitigation: checked GANG/WCRO/USDC/VVS/WETH balances (only GANG nonzero), `poolLiquidity` only GANG relevant; no other token balance exists to borrow; conclusion unchanged.
