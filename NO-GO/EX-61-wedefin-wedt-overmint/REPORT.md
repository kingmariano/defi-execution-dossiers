# EX-61 — WeDeFin — Base mainnet (+ Ethereum / Arbitrum siblings)

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:35:10Z (Base pin block 73555784; head 73564653)
**Dossier:** `extractables/conditional/EX-61-wedefin-wedt-overmint.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The stale-rank over-mint is real and still live on Base: at block **73,555,784**
`totalRankSum() = 1,358,715` while the sum of the 7 ranked scores is **5,947,942**
(4.38×) and the top score is **4,181,242** (3.08×), so `WEDXTreasury.depositRewardFee`
mints `~0.9 × msg.value × score / totalRankSum` WEDT and `redeem()` pays ETH from the
treasury. But the treasury holds only **36,479,117,260,974 wei = 0.00003648 ETH
(~$0.0539 at ETH $1,478.93)**. The only path that is positive after gas belongs to the
already-ranked top EOA `0xCe70...45e3` (net ~**$0.0317**, requires its key, not
attacker-controlled). A fresh unprivileged account must create a Pro portfolio and make
10 timestamp-separated deposits (9 points → score 0); at live Base gas price 6,000,000
wei the fresh path costs 20,003,768 gas = **$0.1775** against gross **~$0.0323–$0.0329**,
for **net ~-$0.145**. Ethereum and Arbitrum forks are also deeply net-negative
(-$1.14 and -$0.41). Total ETH behind all three WEDT treasuries is only **~$0.132**;
even a zero-gas full drain is <$5. **Expected attacker net now = $0; max = $0. NO-GO.**

## 1. Dossier re-derivation against live state

**Chains / pins.** Primary Base mainnet chain ID 8453, pinned block **73,555,784**
(hash `0x56aed0d0a9a98dd9df60659fb7bea3de83774596ec24853fd9758d41d6afab5d`,
timestamp `1797901532` = 2026-12-22T01:05:32Z, baseFee 5,000,000 wei, gasPrice
6,000,000 wei). Head at packaging **73,564,653** (`0x779aa8fa...`,
2026-12-22T01:35:06Z) — totalRankSum, ranking list, scores, treasury balance and
supply were unchanged from pin. Dossier pin was Base **73,400,320**
(`0xcf9c8a3f...`, 2026-12-21T16:27:19Z). Ethereum pin 26,682,640; Arbitrum pin
535,525,559. Raw headers `evidence/block_headers.json`; raw calls `evidence/rpc_reads.json`.

**Addresses / code (live at pin; `evidence/code_hashes.json`):**

| Role | Address | Live code hash (keccak256) / size |
|---|---|---|
| WEDXManager | `0xd0cEFCeaa5743F8c5232A8BF03CdEfB72dA1310E` | `0x82ac721e...9dbba` / 21,295 B (unchanged from pin) |
| WEDXTreasury / WEDT | `0x9b2AE23A9693475f0588E09e814d6977821c1492` | `0x74549155...b75df3` / 5,350 B (same on Arbitrum; Ethereum differs) |
| DeployerPro | `0xe68bf377f1F702c92e7104882d73Db7Ea94D9b45` | `0x71e30704...ecf15` / 14,139 B |
| WEDXRanker | `0x0E36533C6ce1252F790d95e3EcA95Aa19518CaC9` | `0x341fc737...6b06f` / 3,265 B |
| USDC | `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` | canonical Base USDC |
| Owner Safe | `0x383Ea62B67FE18cF201e065DB93Cb830D2cD3677` | 2/3 Safe; not used |

**Bug path in deployed code.** `WEDXTreasury` selectors `0xd31c83f2` (`depositRewardFee()`),
`0xed2dd19b` (`depositGeneralFee()`, 1:1 mint to owner — confirmed by tx below),
`0xdb006a75` (`redeem(uint256)`). Decompilation `evidence/treasury_decompiled.sol` +
live fork:
1. `depositRewardFee{value:X}()` loops over `WEDXManager.getRankingList()` and mints
   pro-rata `~0.9*X*score_i/totalRankSum` WEDT to each ranked address. It has no cap
   tied to msg.value/backing; because sum(scores) > totalRankSum, aggregate minted WEDT
   exceeds X. Fork at pin: X=12,514,224,619,679 → top minted 35,277,140,666,192
   (2.819×) and total minted 51,386,312,242,197 (dossier); at live pin our independent
   test: top X=12,907,762,104,353 → mintedToTop 35,749,534,915,753,
   mintedAll 52,145,560,555,820, gross profit 22,841,772,811,400 wei before gas.
2. `redeem(amount)` burns caller WEDT and `transfer`s the same number of wei ETH from
   the treasury. Top-ranked caller profit = (minted − X) = ~0.9×X×score/T − X.
3. Fresh account path: `createProPortfolio()` is permissionless (`minCapitalIndex=0`);
   10 deposits at distinct timestamps yield 10 performance points; `rankMe()` enters
   the ranking list with score > totalRankSum. Verified in live fork: freshScore
   4,516,896 > 1,358,715; with X=11,178,608,026,281 minted 33,445,828,515,567 and
   gross 22,267,220,489,286 wei before gas.
   A 9-point portfolio succeeds at `rankMe()` but gets **score = 0** (tested live:
   `score9: 0`), so 10 deposits are required; 3 deposits reverted on deposit timing in
   the exploratory test (not used for economics).

**Live state reads at Base pin 73,555,784 (`evidence/state_base_pin.json`, `rpc_reads.json`):**
- `totalRankSum() = 1,358,715`; `getNPoints() = 10`.
- `getRankingList()` length 7: `0x6ffd...AC31c` (169,972), `0xC7e1...9569` (670,992),
  `0xBE54...e193` (479,896), `0x41B3...7f09` (0), `0xd739...fF0D` (0), `0x00f6...3D61`
  (445,840), `0xCe70...45e3` (**4,181,242**). Sum **5,947,942**.
- Treasury ETH = **36,479,117,260,974 wei** (0.000036479117 ETH; $0.05395 at pin ETH
  $1,478.93); WEDT totalSupply = **21,635,406,502,145,139 wei** (0.0216354 WEDT);
  supply/backing = **593×**. Top account WEDT balance = 0.
- All 7 ranked accounts are EOAs (code size 0) except `0x6ffd...AC31c`, which has
  23-byte EIP-7702 delegation code `0xef0100...` to standard smart-account delegate
  `0x63c0...32b` (delegated EOA, not a permissionless public contract). The top-ranked
  account is a plain EOA; none is attacker-controlled.
- No upgrade/pause: runtime code hashes identical at dossier pin and live; `depositRewardFee`
  and `redeem` remain public/payable.
- Treasury logs 73,400,320..73,555,784: **2 logs**, both from tx
  `0xa80eee...00e` at block 73,537,610 = `depositGeneralFee()` (selector `0xed2dd19b`)
  converting 482,034,948,534 wei ETH to WEDT minted **1:1 to owner Safe**
  `0x383E...3677`. No `depositRewardFee`/reward over-mint since dossier pin. Live
  treasury/supply deltas from dossier pin are exactly +482,034,948,534 wei each.
- Other chains at check: Ethereum treasury 38,297,739,351,608 wei ($0.05664),
  `totalRankSum 725,016` vs sum 3,708,012 (5.11×), top score 3,123,887; Arbitrum
  treasury 14,578,073,164,548 wei ($0.02156), `totalRankSum 680,593` vs sum 1,784,244
  (2.62×), top score 1,229,577 (`evidence/state_other_chains.json`).

**Fork evidence (`evidence/fork_*.log`, sources `fork_*.t.sol`):**
- Base pin fork 73,555,784 (`fork_base_tests.log`, 4/4 pass): top-account path nets
  **+21,450,198,811,400 wei ($0.03172)** at 6M wei gas (gas 231,929 = $0.00206);
  unranked caller mints **0** WEDT and loses ETH (negative control); fixed 1:1 mock
  treasury yields no profit (negative control).
- Base fresh fork (`fork_base_fresh.log`, `Detail61.log`): fresh setup gas
  **19,737,590** + exec **266,178** = **20,003,768**; gas cost **120,022,608,000,000 wei
  ($0.17750)**; measured gross 22,267,220,489,286 wei ($0.03293) including deposit-fee
  recycling → net **−97,755,387,510,714 wei (−$0.14457)**; clean pre-deposit treasury
  formula gross 21,858,023,108,439 wei ($0.03233) → net **−$0.14518**.
  Deposit of 1 USDC charged ~0.0000006768 ETH fee routed to treasury (gas/economic
  evidence `fork_base_deposit_fee_log.log`).
- Ethereum fork 26,682,640 (`fork_ethereum.log`): freshScore 3,188,575; gross
  26,216,661,893,884 wei ($0.0388); gas 12,995,741 × 61,120,054 wei =
  794,300,391,690,014 wei ($1.1747) → **net −$1.1359**.
- Arbitrum fork 535,525,559 (`fork_arbitrum.log`; Foundry logs L1 block number
  26,682,649 while state is Arb block 535,525,559): freshScore 1,435,789; gross
  6,500,297,721,814 wei ($0.00961); gas 14,035,008 × 20,014,000 wei =
  280,896,650,112,000 wei ($0.4154) → **net −$0.4058**.

**Difference table (dossier vs live):**

| Claim | Dossier (Base block 73,400,320) | Live (Base block 73,555,784 / head 73,564,653) | Difference |
|---|---|---|---|
| `totalRankSum` | 1,358,715 | 1,358,715 | unchanged (stale) |
| sum of ranked scores | 6,048,142 (4.45×) | 5,947,942 (4.38×) | scores decayed −1.66%; still stale |
| top score / top account | 4,255,742 / `0xCe70...45e3` | 4,181,242 / same | −1.75% |
| treasury ETH | 35,997,082,312,440 wei | 36,479,117,260,974 wei | **+482,034,948,534 wei** = `depositGeneralFee` tx at block 73,537,610; 1:1 mint to owner Safe |
| WEDT supply | 21,634,924,467,196,605 wei | 21,635,406,502,145,139 wei | +482,034,948,534 wei (same tx) |
| ETH price / USD | $3,000/ETH assumed | **$1,478.928/ETH** (Chainlink Base) | −50.7%; treasury only **$0.05395** |
| top-account net | ~$0.063 at $3k ETH | **$0.03172** at live gas/ETH | holder-only; requires third-party key |
| fresh path net | negative (~-$0.05) | **−$0.1446** (measured) / −$0.1452 clean | gas $0.1775 vs gross $0.0323 |
| "already-ranked unprivileged account" framing | implies attacker can act as top account | Top account is a plain EOA; only 6 EOAs + 1 EIP-7702 EOA are ranked; attacker does NOT control any | **Dossier mischaracterizes holder-only path as attacker-accessible**; fresh path required |
| same bug other chains | Ethereum/Arbitrum ~$0.20 total at $3k | Ethereum net −$1.136; Arbitrum net −$0.406; all three treasuries total **$0.132** | still live, even less economic |
| code / root cause | runtime hashes as listed | identical at pin/live; selectors 0xd31c83f2/0xdb006a75 live | unchanged |

## 2. Cross-chain funding and repatriation (ETH treasury)

Full quotes and fallback addresses: `evidence/funding_exit_routes.md`,
`evidence/bridge_quotes.json`.

- **ETH → Base:** Relay live quote 0.001 ETH → 0.0009855900 ETH (fee 0.0000144100 ETH
  + 0.0000037122 L1 gas = $0.0213, 1.44%, ~1 s, minOut 0.0009489261 ETH); 0.01 ETH →
  0.0099792900 ETH (fee $0.0306, 0.21%, ~1 s). Fallback canonical Base
  L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` → L2StandardBridge
  `0x4200000000000000000000000000000000000010` (minutes, L1 gas; withdrawal 7-day
  challenge via OptimismPortal `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e`); CEX fallback.
- **Base → ETH:** Relay 0.001 ETH → 0.0009829352 ETH (fee 0.0000170648 ETH +
  0.0000002113 Base gas = $0.0252, 1.71%, ~5 s, minOut 0.0009463700 ETH);
  0.00003 ETH → 0.0000131292 ETH (fee $0.02496, 56.24%, ~5 s). Fallback canonical
  L2→L1 withdrawal (7-day challenge) or CEX.
- **Gas token acquisition:** Base uses ETH; bridge native ETH (Relay ~1 s) or canonical
  bridge; no swap needed. Gas at pin = 6,000,000 wei (0.006 gwei) → 20M gas =
  0.000120 ETH = $0.1775.
- **Net repatriated value:** Base fresh net is already **−$0.145** before bridge; a
  $0.03 profit bridged Base→ETH via Relay loses ~$0.025 fixed fee (56% at $0.03).
  Canonical withdrawal locks funds 7 days. No ETH→Base→ETH round-trip is economical.
  Total all-three-chain treasury is 0.00008935 ETH = **$0.132**, below the $5 floor.

## 3. Private mempool / front-running

- **Base (OP Stack L2):** centralized sequencer, **no public mempool**; Flashbots
  Protect / MEV Blocker are Ethereum-mainnet services with no documented Base endpoint.
  Submit directly to Base sequencer `https://mainnet.base.org` (default
  `BROADCAST_RPC_URL`) or a private RPC/own node; script uses `forge script --rpc-url
  "$BROADCAST_RPC_URL" --broadcast`. No `cast` key in commands; use `${PRIVATE_KEY}`.
- **Ethereum sibling:** public mempool exists; use Flashbots Protect
  `REDACTED` (env `RPC_URL` is configured to that endpoint locally) or
  `eth_sendPrivateRawTransaction` via Flashbots/MEV Blocker/bloXroute/Titan; never send
  to public mempool. Base primary has no such public pending-tx surface.
- **Copycat analysis:** `depositRewardFee` mints to every ranked address, not just the
  caller; a searcher observing the tx could race their own ranked-account `redeem` to
  drain treasury ETH between the attacker's `depositRewardFee` and `redeem` txs. On
  Base, sequencer/RPC operator sees submissions; on Ethereum public mempool a sandwich
  is trivial. Use private submission/own node. For a fresh attacker, ranking requires
  10 blocks/txs; no atomic protection; holder-only top path needs third-party key. The
  race is only over ~$0.03–$0.06; not worth attacking, but confirms copycat risk.

## 4. Flashloan feasibility

- **Atomic flashloan of ETH for X:** unnecessary/impossible economically. Required X for
  fresh path is ~1.1e13 wei (~0.000011 ETH); any Aave V3 Base/Balancer/V2 flashloan fee
  or gas exceeds the ~$0.032 gross. There is no need for flash capital for X (self-funded
  dust); theorem: borrow X, pay premium + gas, minted WEDT ≤0.9×bal < X+fee.
- **Acquisition-only flashloan of USDC for 10 deposits:** impossible atomically because
  `rankMe()` needs 10 strictly increasing deposit timestamps/performance points
  (10 separate blocks/txs). A flashloan must be repaid in the same tx; setup is
  non-atomic. Minimum own capital is only ~1 USDC; no lender needed.
- **LP/receipt/PT token flashloan:** no WEDT/portfolio receipt market or borrowable LP;
  not applicable.
- **Collateralized loop / flashloan + loop:** no loop; treasury ETH ~$0.054; after one
  max extraction treasury left ~1–2%, cannot service a loan premium; collateralized
  rank/portfolio not borrowable.
- **Non-atomic substitute:** own 1 USDC + ~$0.18 gas on Base (or ~$1.05 USDC + $1.17 gas
  Ethereum; ~$1 USDC + $0.42 gas Arbitrum). All-in min ~$1.18 on Base, <=$500, but
  net negative. **Verdict: flashloan unnecessary / impossible for setup; no feasible
  atomic path.**

## 5. Minimum capital and loopability

- **Base fresh all-in minimum:** 1.0001 USDC seed (1 USDC + nine 100-wei deposits) +
  gas 20,003,768 × 6,000,000 wei = 0.000120023 ETH ($0.17750) + deposit fee ~$0.001
  ≈ **$1.18** (principal 1 USDC is held in the Pro vault; withdrawability not fully
  verified, so count at risk). **Fits $500** (no shortfall). Ethereum ~$2.17; Arbitrum
  ~$1.42. Top-account holder path requires only gas ~$0.002 but requires the top EOA key.
- **Loopability:** not loopable. Bind constraint = tiny treasury ETH + 10-block fresh
  setup gas. One max top-holder cycle drains 98% of treasury (at pin test left
  719,941,646,248 wei ≈ $0.00106); a second cycle yields ~$0.001 before gas; fresh
  setup is 20M gas for $0.032 gross. Stop condition: treasury ETH < gas or X rounds to
  zero. **loops=0.**

## 6. Maximum profit and siblings

**Optimized live numbers (all arithmetic in `evidence/economics.json`):**

- **Top-ranked holder (not attacker-accessible):** ratio `0.9*score/T = 2.769615`;
  max gross `bal*(ratio-1) = 23.308e12 wei ($0.03447)` (with X=bal/(ratio) capped);
  measured fork net after 231,929 gas = **21.450e12 wei ($0.03172)**. If treasury
  fully drained by top holder, remaining ~$0.001.
- **Fresh attacker (only permissionless path):** `gross = bal*(0.9 - T/score)` with
  score 4,516,896 → **21.858e12 wei ($0.03233)** clean; vault deposit-fee recycling
  raises measured gross to $0.03293. Gas **$0.17750** → **net −$0.1452**. Break-even
  gas price = **1.0927e6 wei** (0.00109 gwei) vs live 6.0e6; break-even treasury balance
  = 0.0002003 ETH. To net >$5 needs treasury >~0.00584 ETH (~$8.64) on Base.
- **Maximum extractable net now = $0** (no unprivileged positive path). Theoretical
  zero-gas full drain of all three treasuries = **$0.132** (<$5).

**Sibling / duplicate table:**

| Target | Chain | Address | TVL / balance | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| WEDXTreasury / WEDT | Base | `0x9b2A...1492` | 36,479,117,260,974 wei ETH ($0.05395) | $0 gross top-holder; fresh net −$0.145 | live bug; top holder-only / fresh gas-negative | `state_base_pin.json`, `fork_base_*` |
| WEDXTreasury / WEDT | Ethereum | `0x9CD8...2Bc` | 38,297,739,351,608 wei ($0.05664) | fresh net −$1.136 | live stale T=725,016 vs sum 3.71M (5.1×); gas-negative | `state_other_chains.json`, `fork_ethereum.log` |
| WEDXTreasury / WEDT | Arbitrum | `0x5F2D...b892` | 14,578,073,164,548 wei ($0.02156) | fresh net −$0.406 | live stale T=680,593 vs sum 1.78M (2.6×); gas-negative | `state_other_chains.json`, `fork_arbitrum.log` |
| Legacy V1 modules / vaults (70 legacy vaults, 17 WEDXlenderSingle) | Base/Eth/Arb | `addresses/wedefin.json` lineage | legacy vaults not current WEDT treasuries | 0 (no WEDT treasury/over-mint contract at legacy addresses) | no sibling treasury; legacy WEDXswap/old modules lack depositRewardFee | dossier lineage + code hash scan; `treasury_selectors.txt` |
| Other EX dossiers overlap | n/a | EX-01..EX-83 | n/a | n/a | no duplicate; grep `extractables/` and reports found only EX-61 for WeDeFin; no prior report | `grep -Ril wedefin` |

Caps: treasury ETH (total $0.132), gas setup, and 10-block ranking requirement. No
market/DEX liquidity to sell WEDT (WEDT only redeemable at treasury; no Uniswap pool
needed).

## 7. Timing, locks and maturity

- **Gate:** none external; stale `totalRankSum` is live and `depositRewardFee`/`redeem`
  permissionless. The only "gate" is obtaining a ranked account: top EOA key (not
  available) or fresh 10-point setup requiring 10 different block timestamps (Base
  ~20 s, Ethereum ~2 min, Arbitrum ~a few s). **No >24 h maturity/lock** on extraction;
  the 1 USDC seed is deposited in the Pro vault (withdraw mechanics not needed for NO-GO).
- **Triggerability:** fresh ranking is permissionless but costs gas > gross; cannot
  manufacture a cheaper rank because 9 points yields score 0. Top-ranked path cannot be
  triggered as attacker because it mints to the ranked EOA's address, and calling
  depositRewardFee as an unranked address mints 0 to caller (negative control).
- **Dated calendar:** T0 = today 2026-12-22; fresh setup T0..T0+~20 s (10 blocks);
  extraction T0+~20 s; exit/repatriation immediate if self-funded / Relay 5 s; no lock
  >24 h. The only time condition is waiting for 10 blocks, which is economic negative.
  There is no meaningful maturity date.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: stale-state over-mint may be fixed/upgraded (owner Safe 2/3, UUPS? current modules not verified) | L | H | run.sh checks live codehash/state (topScore>T, treasury>0); abort on mismatch | M: unverified source; upgrade could change without notice |
| Smart contract: deposit/redeem ordering / non-atomic two-tx race | M | M | private submission; atomic not possible for EOA; top-holder only | H for holder-only path; irrelevant to fresh negative net |
| Market: ETH/USD moves; WEDT/ETH depeg/backing already 593× undercollateralized | L | M | values recomputed at live ETH; treasury dust | L: $0.05 scale |
| Execution: gas spike, RPC failure, 10 timestamp-separated deposits revert (timing), wrong chain | H | M | chain-id/codehash preflight, dry-run fork, explicit gas/fee prints; do not broadcast | H: fresh path already net-negative |
| MEV/front-running: ranked holder copycat redeem between depositRewardFee and redeem | M | M | Base no public mempool, direct sequencer/private RPC; on Ethereum Flashbots Protect | M: sequencer/RPC sees tx; tiny value |
| Bridge: Relay quote/fee changes, canonical bridge 7-day delay, wrong asset | M | L | Relay quotes saved; canonical fallback; no bridge economically warranted | L: profit < fee |
| Regulatory/legal: permissionless over-mint / self-dealing accounting bug; sanctions/KYC if CEX | L | M | read-only; no broadcast; local keys only | L: on-chain permissionless; no third-party victim theft |
| Counterparty: ranked EOAs/portfolios not under attacker control; top EOA may sell/withdraw; owner Safe can upgrade | H | H | no reliance on top EOA; fresh path modeled; do not broadcast | H: decisive blocker (not attacker-controlled) |
| Worst-case loss: Base fresh ~$1.18 (1 USDC + $0.18 gas + fees); Ethereum ~$2.17; Arbitrum ~$1.42; bridge ~$0.02–$0.03 each way; no key risk if dry-run only | M | M | default dry-run; double confirmation; NO-GO gate; never expose key | M if user ignores NO-GO and broadcasts |

## 9. Execution package

Files in `broadcast/`: `README.md` (commands, env names, addresses, expected output,
abort conditions, explorer links, private-mempool/MEV route, funding/repatriation,
rollback), `run.sh` (preflight + chain-id/codehash/stale checks + dry-run default +
double confirmation), `submit.sh` (delegates `run.sh --broadcast`), `foundry.toml`,
`script/EX61WeDefinOvermint.s.sol` (vm.startBroadcast(pk) for setup/deposit/rank/extract;
local fork simulate dry-run), `unsigned_tx.json`, `calldata.txt`.

Exact commands (copy-paste; see README for full detail):

```bash
cd execution-campaign/reports/EX-61-wedefin-wedt-overmint/broadcast
export RPC_URL="<base-mainnet-read-rpc>"
./run.sh --dry-run
# Broadcast (NOT RECOMMENDED / NO-GO):
export PRIVATE_KEY="<attacker-key-in-env>"
export BROADCAST_RPC_URL="https://mainnet.base.org"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_NO_GO"
ACTION=setup ./run.sh --broadcast
for i in 1 2 3 4 5 6 7 8 9; do sleep 3; ACTION=deposit ./run.sh --broadcast; done
ACTION=rank ./run.sh --broadcast
ACTION=extract ./run.sh --broadcast
```

Preflight aborts on wrong chain id (not 8453), codehash mismatch, topScore ≤
totalRankSum, zero treasury, missing env/double confirmation, or broadcast RPC wrong
chain. Dry-run executes the full path locally on a fork using `vm.prank`/`vm.deal`
(no PRIVATE_KEY) and asserts over-mint and negative net at live gas. Evidence logs:
`evidence/fork_base_tests.log`, `fork_base_fresh.log`, `fork_base_deposit_fee_log.log`,
`fork_ethereum.log`, `fork_arbitrum.log`. Private-mempool submission command:
`cast send --rpc-url "$BROADCAST_RPC_URL" --private-key "$PRIVATE_KEY" ...` or
`forge script ... --rpc-url "$BROADCAST_RPC_URL" --broadcast` as run.sh does.
Rollback: depositRewardFee is irreversible; if redeem fails, attacker's WEDT remains
but X is stuck and other ranked addresses can redeem; fresh setup leaves 1 USDC in the
pro vault + fees spent; worst-case loss ~$1.18 Base.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.**

Decisive numbers: Base treasury **$0.05395** (36,479,117,260,974 wei); fresh attacker
gross max **$0.0323–$0.0329** vs non-atomic setup gas **20,003,768 gas = $0.1775**
→ **net −$0.145**; Ethereum net **−$1.136**; Arbitrum net **−$0.406**; total treasury
across all three chains **$0.132**. The one positive path (top-ranked EOA net
**$0.0317**) requires the private key of third-party EOA `0xCe70...45e3` (and all
ranked addresses are EOAs or a delegated EOA, none attacker-controlled). Profit is
**< $5** with no loop capable of exceeding $5; fresh path is negative on every chain;
bridge fees exceed any possible profit. Dossier's "already-ranked unprivileged account"
is actually a holder-only third-party EOA; and its $3,000/ETH and $0.063 figures are
stale (live ETH $1,478.93, gross top $0.0338, net $0.0317).

**What would flip to GO:** treasury ETH backing on Base/Ethereum/Arbitrum rises above
~**0.00584 ETH (~$8.64)** on a chain where fresh setup gas is covered (Base break-even
balance at live gas 0.0002003 ETH; net >$5 at ~0.00584 ETH), or Base gas price falls
below ~1.09e6 wei with treasury still >0.0002003 ETH (gives positive but <$5 until
treasury grows), or the attacker already legitimately controls a ranked portfolio
(no permissionless way found). If any of those occur, re-run preflight/fork;
otherwise NO-GO.

## 11. Evidence index

- `evidence/block_headers.json` — Base 73,400,320/73,555,784/head 73,564,653, Ethereum
  26,682,640, Arbitrum 535,525,559, Hyper pins; hashes/timestamps/baseFee/gas.
- `evidence/state_base_pin.json`, `evidence/rpc_reads.json` — raw state/calls/code
  hashes/ranking accounts at Base pin 73,555,784.
- `evidence/state_other_chains.json`, `evidence/code_hashes.json` — Ethereum/Arbitrum
  state and runtime code hashes all chains (including EIP-7702 delegate code).
- `evidence/treasury_decompiled.sol`, `treasury_abi.json`, `treasury_selectors.txt` —
  heimdall 0.9.2 decompilation and selectors of deployed treasury.
- `evidence/treasury_logs_since_pin.json`, `evidence/deposit_general_fee_tx.json` —
  2 logs since pin, 1:1 general fee to Safe; no reward over-mint extraction.
- `evidence/fork_Live61.t.sol`, `fork_LiveCross.t.sol`, `fork_Detail61.t.sol` and
  `fork_base_tests.log`, `fork_base_fresh.log`, `fork_base_deposit_fee_log.log`,
  `fork_ethereum.log`, `fork_arbitrum.log` — independent fork tests (positive path,
  fresh path, negative controls fixed 1:1 and unranked caller, cross-chain).
- `evidence/economics.json` — all arithmetic and USD conversions.
- `evidence/bridge_quotes.json`, `evidence/funding_exit_routes.md` — live Relay quotes,
  canonical bridge fallback, min/fee/time.
- `evidence/UNVERIFIED.md` — unverified source/withdrawal/delegate caveats and blockers.

**UNVERIFIED blockers:** current V1.5 Solidity source not explorer-verified (decompiled
+ live bytecode/fork verified); 1 USDC seed withdrawal/timelock not exhaustively
verified; EIP-7702 delegate selectors not exhaustively audited (score share tiny; plain
EOA top account); historical archive fetches on Arbitrum required official RPC due
publicnode archive token; bridge quotes not executed. None affects the decisive NO-GO.
