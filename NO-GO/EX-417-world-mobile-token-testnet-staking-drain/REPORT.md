# EX-417 — World Mobile Token — Base

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-31T00:26:55Z / Base block 77432197 (0xcab800e098d874f91d09e4ab3129aad31654a4b5e7364527a95e2bfff3c66536)
**Dossier:** `extractables/executable_now/EX-417-world-mobile-token-testnet-staking-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is real and live on Base, but the prize is dust: legacy `WMTStakingContractTestnet`
(`0x82cD8918aeB4FbCF859A0aBF18D9384DD3EFF429`) still holds **5,492,368 base units = 5.492368 WMTX**
and still exposes the unauthenticated mutable clock `addSomeDays(uint256)`.` Anyone can stake
10.784247 WMTX, advance the simulated clock to 99 complete months, and `unstake()` to take the
entire pre-existing 5.492368 WMTX excess (contract balance -> 0). At the fresh pin, WMTX is
$0.01498814 (DefiLlama, confidence 0.99), so **gross is only $0.08232**, with 60x headroom to the
$5 GO floor. On a Base fork the path executes exactly (gas 410,735; reward 5,492,368; contract
balance 0). Net on Base after live Aerodrome round-trip fees/gas is **+$0.07289**; after the
mandatory ETH-treasury bridge round-trip (live Relay quotes: $0.0205 L1->Base relayer + $0.0477
L1 gas + $0.0582 Base->L1 relayer + $0.0004 Base gas) the all-in net is **−$0.05381**. It is a
one-shot capped drain, not a repeatable/time-accruing stream. **Verdict NO-GO (`no_go`); expected
all-in net now −$0.0538; maximum one-shot gross $0.08232 (max on-Base net $0.07289).**

## 1. Dossier re-derivation against live state

- **Protocol / chain:** World Mobile Token (WMTX), Base mainnet chain id 8453. Target
  `WMTStakingContractTestnet` `0x82cD8918aeB4FbCF859A0aBF18D9384DD3EFF429` (8,651 B, runtime
  keccak `0xff935934b30ef2d2ef7b37f5642b681ad1026d8799bb5dfdf968e70b8a2d0622`). WMTX ERC-20
  `0x3e31966d4f81C72D2a55310A6365A56A4393E98D` (name WorldMobileToken, symbol WMTX, 6 decimals,
  13,854 B, keccak `0x97a923a5593da15eb8c3e316b40b96efedc8ce27225c4d613c4248d5501b0983`).
- **Fresh pin:** Base block **77432197**, timestamp **2026-12-31T00:26:55Z**, hash
  `0xcab800e098d874f91d09e4ab3129aad31654a4b5e7364527a95e2bfff3c66536`, baseFee 6,577,551 wei,
  `eth_gasPrice` 7,501,060 wei (`evidence/raw_base_state_pin.json`, raw `eth_getBlockByNumber`,
  `eth_getCode`, `eth_call` responses at that block). Dossier pin was 77332816
  (2026-12-30T18:55:38Z) and re-check 77348036; fresh pin is 99,381 blocks later.
- **Bug path in deployed code (verified against Etherscan source + live calls):**
  `WMTStakingContractTestnet` overrides `getCurrentTime()` to return mutable storage
  `currentBlock`, exposed by `addSomeDays(uint256)` with no access control:
  `currentBlock += _days * 1 days`. `stake()` aligns `startTime` to the next simulated month
  boundary; `calculateReward()` does `completeMonths = (currentTime - startTime)/30 days` then
  `multipliers[completeMonths]`; `unstake()` calls `checkRewardsAvailable(reward)` =
  `WMTX.balanceOf(this) >= totalStake + reward`, then transfers principal+reward. The constructor
  pushed 100 multipliers via `extendMultipiers(100)`, and `extendMultipiers` is itself public
  (permissionless) in the shared abstract. At A = 10,784,247 base units and completeMonths = 99,
  integer math gives reward exactly 5,492,368, so `balanceOf = 5,492,368 + 10,784,247 = 16,276,615 =
  totalStake + reward`; `unstake()` pays 16,276,615 and leaves 0.
- **Live state at pin (raw returns):** `WMTX.balanceOf(testnet) = 5,492,368`;
  `totalStake() = 0`; `paused() = false`; `stakingDeadline() = 0`;
  `getCurrentTimePublic() = 1,788,178,397`; `owner() = 0x28ae2a5840f78d5776b25459d23ab4c1a5ebd7df`;
  `stakes(0x...dEaD) = (0,0,0)`; `calculateReward(dummy) = 0`; `REWARD_RATE = 500`,
  `PRECISION = 50`, `SECONDS_IN_MONTH = 2,592,000`. No pause, role, allowlist or signature gate.
- **Fresh fork proof (`evidence/forge_fresh_fork.log`):**
  `test_pinned_state_matches_evidence` PASS; `test_drain_with_model_capital` PASS — startTime
  1,788,220,800, `daysToAdd = 2971`, reward 5,492,368, contract after 0, attacker net gain
  5,492,368 base units (gas 410,735); `test_negative_control_without_time_advance` PASS — no
  clock advance gives reward 0 and only principal is returned; `test_negative_control_unstake_without_stake_reverts`
  PASS; `test_morpho_zero_fee_flashloan_drain_feasible` PASS — Morpho Blue 0-fee WMTX flashloan of
  10,784,247 repaid exactly, profit 5,492,368 (gas 881,216). Script dry-run
  (`evidence/broadcast_dryrun.log`) logs excess 5,492,368, DRY-RUN attacker WMTX after 17,492,368,
  testnet WMTX after 0.

### Dossier vs live reconciliation (`evidence/dossier_reconciliation.json`)

| Item | Dossier | Live at 77432197 | Difference |
|---|---|---|---|
| testnet code | 8,651 B, `0xff935934...0622` | 8,651 B, `0xff935934...0622` | match |
| excess balance | 5,492,368 raw | 5,492,368 raw | match |
| totalStake / paused / deadline | 0 / false / n/a | 0 / false / 0 | match |
| currentBlock | 1,788,178,397 | 1,788,178,397 | match |
| reward at A=10,784,247 / months=99 | 5,492,368 | 5,492,368 (fork) | match |
| gas measured | 454,693 | 410,735 (fresh fork test) | −43,958 gas; same order |
| gas price / ETH | 6,000,120 wei; $1556.94 | 7,501,060 wei; $1605.45 | L2 basefee +3.1% ETH move |
| WMTX price | $0.014896–$0.014903 | $0.01498814 | +0.57% |
| net now | +$0.0775 (on Base, bridge omitted) | on-Base +$0.07289; all-in from L1 **−$0.05381** | dossier omitted L1↔Base bridge fees (~$0.079) and round-trip DEX fees/gas |
| codehash/size/decimals/addresses | as stated | identical | no dossier error on bug/number except economics |

**Dossier correction:** the dossier's headline +$0.0775 is only an on-Base mark net of exploit gas.
After the mandatory ETH-treasury funding+repatriation (Relay quotes: 0.0002 ETH L1->Base gives
0.000187292623058573 ETH after $0.047689 L1 gas + $0.020499 relayer; Base->L1 fixed relayer
$0.058224 + $0.000386 Base gas), the all-in ETH-treasury net is **−$0.05381**. The bug and the
$0.08232 gross cap are otherwise confirmed exactly.

## 2. Cross-chain funding and repatriation (ETH treasury)

All quotes are live read-only Relay API snapshots saved in `evidence/bridge_quotes_relay.json`
(fetched 2026-12-31T00:30Z; no transaction submitted).

- **ETH → Base:** Relay native ETH route (`https://api.relay.link/quote`, chains 1→8453, native
  ETH 0x000...000): 0.0002 ETH input → **0.000187292623058573 ETH** on Base after
  **$0.020499 relayer** + **$0.047689 L1 origin gas**; total L1 outlay **$0.36878**; seconds to
  ~1 minute. 0.0005 ETH input → 0.000487083380091773 ETH (relayer $0.020836, gas $0.047714).
  Fallback: official Base L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35`
  (ETH deposit, ~1–3 min L1→Base but L1 gas ~$0.05+); CEX withdrawal of ETH on Base (KYC, fixed
  fee). Relay is cheaper at this size.
- **Base → ETH:** Relay native ETH 8453→1: 0.0001 ETH input → **0.000063973406775585 ETH**
  after **$0.058224 fixed relayer** + **$0.000386 Base gas**; 0.00005 ETH input → 0.000013983406775585
  ETH (fee $0.0581; 72% total impact). Fallback: official BasePortal withdrawal
  `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` (7-day challenge period, L1 prove/finalize gas
  > value); CEX deposit/withdraw (KYC). At $0.0823 gross, any Base→ETH route destroys the profit.
- **Gas-token acquisition:** Base gas is native ETH; Relay 1→8453 quote above delivers ETH
  directly. On Base, wrapping/unwrapping WETH uses the canonical WETH
  `0x4200000000000000000000000000000000000006`.
- **All-in arithmetic (`evidence/economics.json`, `evidence/calculate_economics.py`):**
  Start L1 cost = 0.0002 ETH × $1605.4487 = $0.3210897 + L1 gas $0.047689 = **$0.3687787**;
  Base receives 0.000187292623058573 ETH = $0.3006897. On Base, exact Aerodrome constant-product
  round-trip (buy 10,784,247 WMTX with 101,759,471,475,336 wei WETH, exploit, sell 16,276,615
  WMTX for 152,615,871,823,227 wei WETH) yields **+50,856,400,347,891 wei WETH = $0.081647**.
  Subtract exploit gas 410,735 × 7,501,060 wei = $0.004946, conservative 300,000 swap gas =
  $0.003613, L1 data fee ~$0.0002 → on-Base net **$0.072888**; Base ETH after cycle =
  0.000232693181765009 ETH. Repatriate via Relay fixed costs $0.058224 + $0.000386 → output
  0.000196186254606761 ETH = **$0.314967**; all-in net vs $0.368779 outlay = **−$0.053812**.
- **Realizable value:** WMTX has observable deep exit (DexScreener: Hydrex WMTX/WETH CLAMM
  $260,557.68 liquidity, price $0.01503; Aerodrome WMTX/WETH volatile pool
  `0x1DDa8b6469df243971381f1f3F4137814ca68722` reserves 16,816.412377 WMTX / 0.1581011118171605
  WETH, fee 30 bps). At $0.0823 size, pool impact is negligible; reward-only sale yields
  51,465,354,249,160 wei WETH = $0.082625 before gas. Token is acquirable; profit is not
  economically bridgeable to L1.

## 3. Private mempool / front-running

Base is an OP Stack L2 with a single sequencer; Base nodes do not expose/gossip a public
pending-tx mempool (all submissions are forwarded to the sequencer). **Flashbots Protect and
MEV Blocker are Ethereum-mainnet-only**, so there is no keyless Flashbots Protect endpoint for
Base. The exact private/priority route used by the package is **bloXroute Base Fast RPC
`https://base.rpc.blxrbdn.com`** (documented private submission path; overridable via
`PRIVATE_MEMPOOL_RPC` in `run.sh --broadcast`). Fallback: standard Base RPC
`https://mainnet.base.org` / `https://base-rpc.publicnode.com` (the RPC/sequencer operator sees
the tx first; Base's sequencer ordering is still first-come/priority-fee).

Copycat analysis: any observer can reproduce the 3-call path with 10.784247 WMTX and call
`addSomeDays`/`unstake` for themselves; there is no secret. Because the excess is finite
5.492368 WMTX and the exploit is first-come-first-served, a copycat can steal the $0.0823
gross. Worst case is gas loss (~$0.005); principal is recoverable by `unstake`/
`unstakeWithoutRewards` even if the excess is gone. Proposed broadcast is 4 EOA calls; if ever
used, prefer an atomic contract wrapper or private/priority RPC. The 4-step EOA path can be
front-run only at the excess-drain step; it cannot steal the attacker's stake.

## 4. Flashloan feasibility

Full hypothesis matrix and live reads: `evidence/flashloan_hypotheses.json`; fork proof in
`evidence/forge_fresh_fork.log`.

**Required principal:** 10,784,247 base units WMTX = 10.784247 WMTX = **$0.1617** at pin, fully
recovered in the same `unstake()` plus the 5.492368 WMTX reward. All lender state read at pin
77432197.

1. **Atomic flashloan of WMTX (10,784,247):**
   - **Aave V3 Base Pool** `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5`: `getConfiguration(WMTX) = 0`
     (WMTX not listed/no reserve); `FLASHLOAN_PREMIUM_TOTAL() = 5` (5 bps). Cannot lend WMTX.
   - **Balancer V2 Vault** `0xBA12222222228d8Ba445958a75a0704d566BF2C8`: WMTX balance **0**;
     protocol flash fee 0% (collector `0xce88686553686DA562CE7Cea497CE749DA109f9F`). No WMTX.
   - **Uniswap V3 WMTX/WETH 3000 pool** `0x28368FcD3feFDf9082E0e7Ed0eFcF19B53359f42`: holds
     **1 raw WMTX**, 1 wei WETH, `liquidity() = 0`; unusable.
   - **Morpho Blue** `0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb` (15,623 B): WMTX balance
     **93,160,097,721 raw = 93,160.097721 WMTX**. Verified source: `flashLoan(token, assets,
     data)` transfers `assets`, calls `onMorphoFlashLoan`, then `safeTransferFrom(msg.sender,
     address(this), assets)` — **fee = 0**. Fork-tested at pin: borrowed 10,784,247 WMTX,
     executed stake→addSomeDays→unstake, approved exact repayment; Morpho balance unchanged,
     profit 5,492,368 WMTX; test PASS gas 881,216. **Mechanically feasible, fee $0.**
   - **Aerodrome WMTX/WETH pair** `0x1DDa...8722`: 16,816,412,377 raw WMTX; fee 30 bps. Flash
     swap of 10,784,247 would need 323,527 raw WMTX fee (0.0323527 WMTX = $0.000485), repay
     10,816,599 WMTX; mechanically possible via callback (not fork-tested; Morpho 0-fee already
     proven). Unnecessary.
2. **Acquisition-only flashloan:** could borrow 101,759,471,475,336 wei WETH to buy 10.784247
   WMTX. Aave V3 WETH aToken `0xD4a0e0b9149BCee3C920d2E00b5dE09138fd8bb7` holds
   20,983.397088234825777249 WETH (WETH listed; 5 bps fee = $0.0000817); Balancer V2 Vault holds
   19.761045930371639722 WETH (0% fee); Morpho holds 93,093.978590170789985582 WETH (0% fee).
   Repayment path: borrow ~0.00010181 WETH, buy/stake/drain/sell 16.276615 WMTX for
   0.000152616 WETH, repay loan, net ~$0.0816 before gas. Feasible but unnecessary.
3. **LP/receipt/PT token flashloan:** not applicable. `stake()` requires plain WMTX ERC-20 via
   `transferFrom`; no receipt/PT token is accepted, and Aerodrome LP tokens cannot substitute.
4. **Flashloan + collateralized loop:** not applicable. No WMTX collateral market on Base
   (Aave config 0; Balancer/Morpho hold inventory only). One-shot extraction is capped by the
   contract's own 5,492,368 WMTX excess; leverage cannot enlarge the cap or create a stream.
5. **Cross-chain / non-atomic:** not applicable. The testnet contract code exists only on Base
   (same address has no code on Ethereum/BSC/Arbitrum/Optimism/Polygon/Avalanche). Attack is
   atomic in one block on Base; cross-chain is only treasury funding/repatriation, which loses
   money (see §2).

**Final determination: unnecessary (capital is dust) — not used.** Principal 10.784247 WMTX = $0.1617
(0.032% of the $500 budget), recovered atomically; a 0-fee Morpho WMTX flashloan is fork-proven
feasible (gas 881,216) but adds contract complexity for no economic benefit. `verdict.json`:
`flashloan_feasible=false` (final determination: unnecessary / not needed; mechanical 0-fee Morpho
loan is documented and fork-proven in the provider note), fee $0.

## 5. Minimum capital and loopability

- **Minimum capital (all-in from ETH treasury):** **$0.36878** (0.0002 ETH completed via Relay →
  0.000187292623058573 ETH on Base, plus $0.047689 L1 gas; includes the $0.1617 WMTX principal
  that is recovered). On-Base-only operator: $0.1617 principal + ~$0.00876 gas/fees =
  **$0.17046**; principal is returned in `unstake()`. Under $500 budget in both cases. At-risk
  capital is gas only (~$0.005 on Base; bridge fees are sunk if attempted).
- **Loopability: NOT loopable / no time-accruing stream.** The binding constraint is the fixed
  5,492,368 raw WMTX contract excess. Every `unstake()` pays at most `balanceOf(this) - totalStake`
  (checkRewardsAvailable), so the cumulative reward across any number of stakes/attacks is
  bounded by that finite excess. One full drain leaves `WMTX.balanceOf(testnet) = 0` and
  `totalStake = 0`; no epochs, referrals, compounding or reinvestment exist in this contract.
  Cumulative gross stays capped at **$0.08232** forever; cumulative on-Base net after one pass
  $0.07289; all-in from L1 −$0.05381. Break-even vs gas is met on Base only if WMTX price stays
  >~$0.0017 (gas $0.0094/5.492368), already true; reaching the $5 cumulative floor would require
  WMTX ≥ **$0.91035** (60.8× live) or 60.8× more excess, neither exists. No maturity date; T0
  execution is immediate and one-shot.

## 6. Maximum profit and siblings

- **Optimized size:** Stake amount chosen so reward at completeMonths=99 equals exactly the
  excess: A = 10,784,247 raw WMTX, reward 5,492,368 raw. Larger A increases reward but
  `checkRewardsAvailable` reverts because `balance < totalStake + reward`; smaller A leaves
  excess behind and can be swept in a second call, but cumulative reward is still capped at
  5,492,368. Max gross **5.492368 WMTX = $0.0823204**; max on-Base net after DEX/gas
  **$0.0728883**; all-in from ETH treasury **−$0.0538118** (live liquidity capped; Aerodrome
  $506 TVL at 5.49 WMTX has negligible impact; Hydrex $260.6k TVL confirms price $0.01503).
- **Sibling table (`evidence/siblings_overlap.json`, `evidence/siblings_scan.json`):**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| WMTStakingContractTestnet (this) | Base | 0x82cD8918...Ff429 | 5.492368 WMTX ($0.0823); Aerodrome $506 / Hydrex $260.6k | $0.0823 gross / $0.0729 on-Base net | LIVE vulnerable, one-shot; raw_base_state_pin.json, fork log |
| WMTStakingContractMainnet | Base | 0x19705b7e...66b8c | 51,647,356.194808 WMTX ($774k) | $0 | NOT vulnerable: verified source getCurrentTime()=block.timestamp, no addSomeDays selector, public extendMultipiers harmless; totalStake 51,436,488.57549 WMTX |
| 15 other Base WMT contracts (LockedStaking, WMTPremierStaking, WMTVestingToken, stats, pool) | Base | inventory scan | 0xBD4f... 10,244,450 WMTX; 0xD069... 14,370,924 WMTX; 0x54a0... 30,010 WMTX; others 0 | $0 | no addSomeDays selector 0x80766d6e in any; legitimate liabilities |
| Same testnet address on 6 chains | Eth/BSC/Arb/Optimism/Polygon/Avax | 0x82cD...Ff429 | no code on all six | $0 | not deployed (siblings_scan.json) |
| WMTX token deployments (Ethereum/BSC/Arbitrum 0xDBB5...4D7, Solana, Cardano) | multi | token addresses | token only; no testnet staking contract | $0 | no same public-clock code; Cardano validators admin/signature-gated per dossier review |
| Duplicate/overlap check | all | 435 pocs/INDEX.csv + 416 prior EX reports | n/a | $0 | only EX-417 matches WMTX/World Mobile; no prior EX-* report overlap; no double-count |

**Cap:** finite contract excess and market price; no path to >$0.0823 gross. No sibling GO.

## 7. Timing, locks and maturity

No gate, oracle, epoch, keeper or victim action: the path is permissionless now. The only
timing dependency is the mutable simulated clock, which the attacker advances within the same
sequence (`addSomeDays(2971)` at current state; script recomputes from `startTime`). No lock
>24h; T0→approve→stake→addSomeDays→unstake→sell WMTX on Aerodrome→Relay to L1 completes in
minutes. Maturity date: **N/A** (immediate one-shot). Only owner action (`withdrawRewardsByAdmin`)
could remove the excess first; owner `0x28aE...bd7DF` has not done so as of pin 77432197;
preflight aborts if balance != 5,492,368.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: contract paused/owner calls withdrawRewardsByAdmin first; token is unusual | L | H | Preflight asserts paused false, deadline 0, totalStake 0, balance == 5,492,368, codehash; owner unchanged | Excess swept externally before tx; gas sunk (~$0.005) |
| Market/exit: WMTX price falls or Aerodrome liquidity migrates | L | L | Live DexScreener/Aerodrome reads; size $0.082 vs $506/$260k pools; price $0.014988 | Profit remains dust; gross already 60x below $5 |
| Execution: RPC failure/nonce/gas spike on Base | M | L | Dry-run preflight, private/priority RPC, retry; worst-case gas ~$0.005 | Minor gas loss; principal recoverable |
| MEV/front-run/copycat: observer replicates and drains excess first | H | H | Base sequencer has no public pending mempool; use bloXroute Base Fast RPC; atomic wrapper; preflight balance | Copycat takes $0.0823; attacker loses gas only; excess gone |
| Bridge: Relay quote/route changes; fee exceeds profit | H | M | Live quote snapshot; fallback official Base bridge/CEX; all-in net already negative | Bridge destroys profit; do not bridge |
| Regulatory/legal: exploiting abandoned testnet contract | L | M | Read-only deliverable; user legal review; permissionless on-chain call, no KYC | User jurisdiction risk |
| Counterparty/admin: owner can pause/upgrade? (testnet not upgradeable; owner can pause/sweep) | L | H | Codehash/size and owner preflight; execute quickly; no admin role needed | Owner sweeps excess before inclusion |
| Token behavior: WMTX standard ERC-20 6 decimals, no fee/rebase/blacklist observed | L | L | Live symbol/decimals/balance/transfer in fork; standard mapping | Negligible |

**Worst-case loss:** gas only ~$0.0049–$0.009 plus any bridge fees if attempted (~$0.08); the
$0.1617 WMTX principal is recoverable via `unstake()`/`unstakeWithoutRewards()`. If the full
L1→Base→L1 cycle is attempted and the exploit is front-run, loss is ~$0.087 (L1 gas + Relay
fees + Base gas) with principal returned; no more than ~$0.37 is ever exposed at peak.

## 9. Execution package

Files under `broadcast/`:

- `script/WorldMobileDrain.s.sol` — Foundry script with preflight (chain 8453, code sizes/hashes,
  paused/deadline/totalStake/excess) and `vm.startBroadcast(PRIVATE_KEY)` live branch; dry-run
  branch uses local prank + model funding via `vm.store` (simulation only) and never reads a key.
- `test/WorldMobileFreshFork.t.sol` — five fresh-fork tests (pinned state, exploit, Morpho flashloan
  proof, no-time-advance negative control, unstake-without-stake revert), all PASS (log:
  `evidence/forge_fresh_fork.log`).
- `run.sh` / `submit.sh` — default `--dry-run`; `--broadcast` requires `CONFIRM_BROADCAST=YES`
  and `PRIVATE_KEY`; chain-id check; default private broadcast RPC `https://base.rpc.blxrbdn.com`
  (override `PRIVATE_MEMPOOL_RPC`).
- `unsigned_txs.json` — unsigned 4-step calldata at pin 77432197.
- `README.md` — commands, env names, addresses, explorer links, abort conditions, rollback.
- `lib/forge-std/` — vendored unmodified Foundry library (not authored; unlisted).

Exact commands:

```bash
cd execution-campaign/reports/EX-417-world-mobile-token-testnet-staking-drain/broadcast
BASE_RPC=https://base-rpc.publicnode.com FORK_BLOCK=77432197 ./run.sh --dry-run
BASE_RPC=https://base-rpc.publicnode.com PINNED_BLOCK=77432197 \
  forge test --match-path test/WorldMobileFreshFork.t.sol -vv
# Broadcast only after explicit decision (NO-GO):
# export PRIVATE_KEY (env only), CONFIRM_BROADCAST=YES; ./submit.sh
```

Preflight/abort: wrong chain, codehash/size mismatch, paused, deadline != 0, totalStake != 0,
balance != 5,492,368, attacker WMTX < 10,784,247 (broadcast), reward != 5,492,368,
completeMonths != 99, leftover contract balance != 0. Private-mempool submission is via
`PRIVATE_MEMPOOL_RPC` in `run.sh --broadcast` (default bloXroute Base Fast RPC
`https://base.rpc.blxrbdn.com`). Rollback: if stake lands but later calls fail, call
`addSomeDays` + `unstake`, or `unstakeWithoutRewards()`/`unstakeWithoutRewards2()` to recover
principal; if copycat drained excess, principal still returns. Exit WMTX via Aerodrome pair
`0x1DDa...8722` or Hydrex `0x18c7...86e2`; do not bridge to L1 (fee > gross).

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified blockers:
1. **Hard <$5 cap:** maximum one-shot extraction is 5.492368 WMTX = **$0.0823204 gross**
   (60.8× below $5); max on-Base net **$0.072888**.
2. **Not loopable/time-accruing:** the contract's excess drains to 0 in one tx; no epochs,
   referral, compounding or repeatable stream; cumulative profit is capped at the same $0.0823
   forever, and reaching $5 requires WMTX ≥ $0.91035 (60.8×).
3. **All-in treasury net negative:** live Relay L1→Base and Base→L1 fees plus L1 gas total more
   than gross; all-in net **−$0.05381** (on-Base-only +$0.07289).
4. **Permissionless owner race:** owner can sweep excess via `withdrawRewardsByAdmin` at any
   time; no admin needed for exploit, but front-run risk on dust.

What would change the verdict: contract balance increased to ≥ ~$5 worth of WMTX at the same
price (i.e. ≥ ~333.6 WMTX, 60.8× current 5.492368) or WMTX price ≥ $0.91035, with no owner
sweep/pause; even then bridge costs need a non-dust size. Residual caveat: bridge/ETH price are
live off-chain quotes; even zero bridge fee cannot lift the $0.0823 gross above $5.

## 11. Evidence index

- `evidence/raw_base_state_pin.json` — raw JSON-RPC pin block 77432197 header, code, calls, prices.
- `evidence/collect_live_state.py` — reproducible collector (read-only, env `BASE_RPC`, optional `PINNED_BLOCK`).
- `evidence/testnet_runtime_code.hex` — runtime bytecode of testnet contract.
- `evidence/prices_defillama.json`, `evidence/exit_liquidity_dexscreener.json` — live price/exit raw.
- `evidence/bridge_quotes_relay.json`, `evidence/collect_bridge_quotes.py` — live Relay quotes.
- `evidence/economics.json`, `evidence/calculate_economics.py` — full arithmetic.
- `evidence/forge_fresh_fork.log` — five fork tests PASS.
- `evidence/broadcast_dryrun.log` — script dry-run output (excess 5492368, attacker 17492368, testnet 0).
- `evidence/flashloan_hypotheses.json` — H1–H5 provider reads, Morpho proof, math.
- `evidence/negative_controls.json` — test list and independent controls.
- `evidence/siblings_scan.json`, `evidence/siblings_overlap.json`, `evidence/source_mainnet_staking.json`.
- `evidence/dossier_reconciliation.json`, `evidence/duplicate_overlap_check.json`, `evidence/unverified_notes.json`.
- **UNVERIFIED:** exact Base L1 data fee (estimated $0.0002; immaterial), Relay quote/gas
  variability (snapshot captured; even zero fee still <$5), bloXroute Base Fast RPC privacy
  guarantee (operator trust; not material). All are documented in
  `evidence/unverified_notes.json`; none changes the NO-GO.
