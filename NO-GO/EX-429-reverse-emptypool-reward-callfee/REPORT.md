# EX-429 — Reverse — Harmony

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-09-10T14:41:43Z / Harmony shard-0 final block 93624315 (re-verified 2026-12-31)
**Dossier:** `extractables/executable_now/EX-429-reverse-emptypool-reward-callfee.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The CoffinMakerV2/ReverseVault bug is real and fork-reproduces exactly at the final Harmony block:
`ReverseVault.earn()` pays an EOA caller 365,849.697985337133541459 T2, which swaps to
98.035813655829633956 WONE and 1.382778291998577443 UST. **But Harmony shard 0 permanently halted
block production on 2026-09-10 at block 93,624,315**; two RPCs agree, block 93,624,316 is `null`,
and no transaction can be mined. Realizable value now is **$0**. Moreover the dossier's **$17.84**
valuation is wrong by **277.5×**: it valued Harmony bridged 1USDC at $1 from the WONE/1USDC pool,
but WONE traded at **$0.00064727** at the halt (DefiLlama historical / CoinGecko close $0.00064558),
so the true historical gross was **$0.064326** and net **$0.064284** — below $5 even pre-halt.
**NO-GO (`no_go`)**: chain permanently halted + true value <$5 + no live exit.

## 1. Dossier re-derivation against live state

- **Chain/tip:** Harmony One shard 0 chain id `1666600000`. `eth_blockNumber` on
  `api.harmony.one`, `rpc.s0.t.hmny.io` and `harmony-0.drpc.org` = `0x59497fb` = **93,624,315**
  (hash `0xfe561c86435707025a2652675585da26382eef247b97aafdc9452c4e78c67c90`, timestamp
  `1789051303` = **2026-09-10T14:41:43Z**). `eth_getBlockByNumber(93624316)` = `null`;
  `net_peerCount=1`, `eth_syncing={0,0,0}`. Block gasLimit 30,000,000; `eth_gasPrice` =
  100,000,000,000 wei (100 gwei). Raw: `evidence/live_state_harmony_raw.json`,
  `evidence/live_state_harmony_decoded.json`.
- **Deployed code (unchanged):** ReverseVault `0x9a50FBc4…b9Ae` size 8,287 B keccak
  `0x5d3793f7…c16b6`; CoffinMakerV2 `0xa385399b…dB8f` size 14,478 B keccak `0x95f19629…4e0c8`;
  T2 `0x5A24E33c…2658` size 6,382 B keccak `0x652093cb…dd31`; Reverseum `0xB6901a6A…EfD5D`
  size 2,573 B keccak `0x7f6b96d3…8ee16`; pairs 0x006d/0x5135/0x6135 size 8,664 B keccak
  `0xd455e944…1662c`. All match dossier evidence.
- **Bug path in deployed code/live state:**
  - `ReverseVault.earn()` is public, `paused()=false`, requires EOA (`msg.sender==tx.origin`, no
    code). Live `eth_call` from `0x…bEEF` succeeds; from a contract (`T2`) reverts
    `"contract not allowed"`. `token()=T2`, `masterchef()=0xa385…`, `treasury()=0xB690…`,
    `totalShares()=balanceOf()=2312e18`, `performanceFee()=200`, `callFee()=50`.
  - `CoffinMakerV2`: `rewardToken()=T2`, `fund()=Reverseum`, `dev_fund()=marketing_fund()=0x2b1f…`,
    `rewardPerSecond()=1.5e18`, `totalAllocPoint()=100`, `endTime()=0`, `startTime()=1636500860`,
    `poolLength()=4`. `poolInfo(0)=[T2,40,1,636,839,426,54,274,132,039,292,248]`;
    `poolInfo(1)=[T2/WONE pair,50,1,636,742,629,108,122,383,770,429,410]` (zero staked LP —
    alternate same-root path). `endTime` never caps `updatePool`, so at block 93,624,315 the
    ~152.2M seconds since 2021 accrue 91,327,126 T2; `earn()` harvests and pays caller 0.5% =
    365,849.697985337133541459 T2, 2% to treasury, rest restaked.
  - Pairs live: T2/WONE `0x006d…` reserves 105.011713960651436257 T2 / 98.064115410053324169 WONE
    (Reverseum owns 100,356,656,314,599,949,127 of 101,341,687,345,063,671,318 LP = 99.03%);
    UST/T2 `0x5135…` reserves 1.384891535296890658 UST / 1.523674171492158375 T2. T2 totalSupply
    10,001,400,606.349999583102959616 (18 dec).
- **Fork proof:** `evidence/fork_test_final_block.log` (run at block 93,624,315) passes:
  `t2_callfee_gain=365849697985337133541459`, `wone_gain=98035813655829633956`,
  `ust_gain=1382778291998577443`, gas 647,810 test / 639,944 exploit slice. Broadcast dry-run
  reproduces same outputs (`evidence/broadcast_dry_run.log`).
- **Dossier differences:**

| Dossier claim | Live at final block / source | Difference |
|---|---|---|
| executable_now exploit; no halt in body | Harmony L1 ceased 2026-09-10T14:41:43Z at block 93,624,315; block 93624316 null; ONE migrated to ERC-20 on Ethereum; settlement closed | **Decisive: NO-GO**; requires chain resume/fork (none planned) |
| UST/WONE pair `0x4dab…`, 0.9742 WONE/UST | `0x4dab…` has **no code**; official map pair `0x61356c85…538b` has 68,380.5266 UST / 66,693.9326 WONE = 0.97533 WONE/UST | Dossier address wrong (minor; not used in PoC) |
| WONE ≈ $0.1796 from WONE/1USDC (1USDC=$1); net ≈ $17.84 | WONE = **$0.00064727** at ts 1789051303 (DefiLlama; CoinGecko 2026-09-10 close $0.00064558); WONE/1USDC ratio implies 1USDC = $0.003603 (depegged, not $1). True gross **$0.064326**, gas $0.0000418, net **$0.064284** | **Dossier overstated 277.5×**; true value <$5 even pre-halt |
| PoC gas 645,790 @100 gwei = 0.064579 ONE ≈ $0.0116 | Same gas; at true ONE $0.00064727 gas ≈ **$0.0000418** | Dossier gas USD also overstated ~277× |
| Pool1 empty-pool alternate captures ~102M T2 | Same root cause; exit still bounded by pair reserves ($0.0644 gross at true prices) | No extra realizable value |

**Still present/reachable?** The contracts are frozen intact at the final block and the exploit
simulates, but **no transaction can ever be mined** on the halted chain. Live broadcast is impossible.

## 2. Cross-chain funding and repatriation (ETH treasury)

**No executable route exists.** Harmony shard 0 stopped producing blocks on 2026-09-10; the
official sunset allowed validators to shut down from that day; `explorer.harmony.one` closed.
ONE balances were snapshotted at the final block and reissued as an ERC-20 on Ethereum, but
**contract-held assets (T2/WONE/UST pools, vault stakes, LP)** are not migrated by that process and
cannot be transferred without a Harmony tx. Major venues permanently closed Harmony-network
deposits (Binance.US reopened ERC-20 ONE deposits 2026-10-27). There is no ETH→Harmony route for
gas and no Harmony→ETH route for profit; fallback none. Pre-halt, ONE traded at $0.00064727, so
even a hypothetical 100% exit of both pools yields <$0.065; net repatriated value now = **$0**.

## 3. Private mempool / front-running

Harmony had no Flashbots-style private relay; txs go directly to validator RPCs (`api.harmony.one`,
`s0.t.hmny.io`) and propagate through public nodes. No private route exists or helps now because
there is no block production. Historically, the exploit was a 2-4 tx EOA flow; a copycat seeing
the `earn()` tx could call `earn()` first and take the T2 callFee; the helper (`ReverseDumper`)
makes the dump atomic/owner-only so its WONE/UST output cannot be stolen once T2 is in it. Worst
case loss if copycatted: gas ≈ 0.0646 ONE ≈ $0.000042; but this is moot on a halted chain.

## 4. Flashloan feasibility

- **1. Atomic flashloan of required asset:** required asset = **none**; attacker needs 0 principal,
  only 0.064579 ONE gas (~$0.0000418). T2/WONE pair holds 105.01 T2 and could flash-swap T2, but
  borrowing T2 adds fee/risk and no benefit. No Harmony Aave/Balancer/Morpho/Euler market was found
  for T2; not needed. **Unnecessary pre-halt; impossible now (no blocks).**
- **2. Acquisition-only flashloan:** not applicable — no token/position acquisition; `earn()` is
  EOA-only and harvests/pays T2 itself.
- **3. LP/receipt/PT token flashloan:** no receipt token required; vault shares (totalShares
  2312e18) do not determine callFee; no LP/receipt market on Harmony. **Not applicable.**
- **4. Flashloan + collateralized loop:** no collateral/loop needed; profit is one-time callFee
  on the 4-year backlog; after harvest, rewards accrue at only 1.5 T2/s. No lending market. **N/A.**
- **5. Cross-chain/non-atomic:** Harmony halted; no other chain has ReverseVault/CoffinMakerV2
  (Arbitrum sibling has only RVRSToken/RewardClaim/RVRSBond; RewardClaim underfunded, RVRSBond
  holds 0.975758 USDC.e, no vault). No substitute.

**Final determination:** impossible now (permanently halted chain); unnecessary historically (gas
dust). `flashloan_feasible=false`, `flashloan_provider=""`, `flashloan_fee_usd=0`. Evidence:
`evidence/flashloan_hypotheses.json`.

## 5. Minimum capital and loopability

- Historical all-in capital = gas only: 645,790 gas × 100 gwei = **0.064579 ONE = $0.0000418** at
  WONE $0.00064727 (no bridge usable now). Not lockable/executable.
- Loopability: **false / 0 loops**. After `earn()`, the uncapped backlog is consumed; subsequent
  accrual is only 1.5 T2/s split across pools (~$0.0009/s gross split at true price, mostly
  protocol-owned; callFee 0.5% of 0.6 T2/s ≈ 0.003 T2/s ≈ $0.0000018/s, below gas even on a live
  chain). One-shot max bounded by 98.064 WONE + 1.3849 UST pool reserves. Chain halted ends all loops.

## 6. Maximum profit and siblings

- **Maximum realizable now: $0.** Historical fork-proven max at final block: 365,849.698 T2 callFee
  → 98.035813655829633956 WONE + 1.382778291998577443 UST; at WONE $0.00064727 and official
  UST/WONE pair (1.344599 WONE out using 0.3% fee) = **gross $0.064326, gas $0.0000418, net $0.064284**.
  Max exit is capped by pair reserves (T2/WONE 98.064 WONE; T2/UST 1.3849 UST); no deeper T2 market.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| ReverseVault/CoffinMakerV2 (primary) | Harmony | 0x9a50…/0xa385… | 98.064 WONE + 1.3849 UST pools; 91.3M T2 backlog | Hist. $0.0643 gross; **$0 now** | Harmony halted at 93624315; bug live only on frozen state | `live_state_harmony_decoded.json`, `fork_test_final_block.log` |
| CoffinMakerV2 first deployment + other Reverse Harmony contracts | Harmony | 0xeea718… etc (59 addresses) | frozen pools/contracts | $0 now | Same halted chain | `shutdown_evidence.json`, addresses/reverse.json |
| RVRSToken / RewardClaim / RVRSBond | Arbitrum 42161 | 0x6b50…/0x33A4…/0xF86C… | RVRS supply 9,489,677; RewardClaim 866,200 RVRS raw underfunded; RVRSBond 0.975758 USDC.e | ~$0 (no vault/masterchef; no same path) | Live chain 538,206,031 but no same bug; claim sends to _user | `arbitrum_siblings_live.json` |
| DefiLlama chains | — | reverse only on Harmony | — | — | no cross-chain deployment | `defillama_reverse_protocol.json` |

- Duplicate/overlap: only EX-429 in `pocs/INDEX.csv`; no prior EX-01..EX-416 report mentions these
  addresses/contracts (`evidence/duplicate_overlap_check.md`). No double count.

## 7. Timing, locks and maturity

No executable timing gate: **chain permanently halted**. Final block 2026-09-10T14:41:43Z; all
post-halt blocks absent (`null`), so no maturity date is reachable. If a resumed fork existed
(no official plan found), it would be an immediate one-shot claim of the frozen backlog at that
fork state; but on mainnet the clock stopped. Dated calendar: T0 = 2026-09-10 final block →
no next block/gate → no exit/repatriation possible → as of 2026-12-31 still frozen.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Chain permanent halt (no block production since 2026-09-10) | H (occurred) | H ($0 realizable) | Do not broadcast; NO-GO. Only a chain resume/fork could change verdict | H |
| Smart contract: bytecode/guard changes or pause | L | H | Codehash checked at final block; paused=false; earn EOA-only eth_call succeeds; but chain cannot execute | H (blocked by halt) |
| Market/exit: 1USDC depeg, tiny pools, no exit after halt | H | H | True WONE $0.00064727; pool reserves cap gross $0.0643; realizable $0 | H |
| Execution: RPC/validator unavailable/frozen; no nonce progress | H | H | Confirmed all endpoints head 93624315, block 93624316 null; broadcast guard aborts | H |
| MEV/copycat: EOA earn publicly copyable pre-halt; no private relay | M | L | Historical only; loss gas $0.00004; helper dump owner-only | M |
| Bridge/funding: ONE migration does not cover contracts; CEX Harmony deposits closed | H | H | No route exists; no funds movable | H |
| Regulatory/legal: Harmony sunset/migration deadlines | M | M | No execution attempted; no securities claim | L |
| Counterparty/admin: Reverse deployer controls 99.03% LP/value; chain governance | M | M | No admin path in target; protocol-owned LP is victim lost; chain dead | H |

- Worst-case loss: **$0** principal if nothing is sent; a broadcast attempt on the dead chain cannot
  land (fails preflight); historical theoretical loss is gas ≈$0.00004 if copycatted on a live chain.
- Global risk matrix covers smart contract, market, execution, MEV, bridge, regulatory, counterparty, token.

## 9. Execution package

Files: `broadcast/README.md` (commands/abort/cross-chain/private mempool/rollback), `broadcast/run.sh`
(`status` / default `dry-run` / `--broadcast` guard; aborts with exit 10 because head <= 93624315),
`broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/script/Exploit.s.sol`
(`ReverseDumper` owner-restricted + guarded `ExploitScript`; codehash/state preflight),
`broadcast/unsigned_txs.json`.

Exact commands (copy-paste):
```sh
cd execution-campaign/reports/EX-429-reverse-emptypool-reward-callfee/broadcast
export RPC_URL=https://api.harmony.one
./run.sh status
./run.sh dry-run
# NO live broadcast possible:
./run.sh --broadcast   # exits 10: Harmony L1 permanently halted at 93624315
```
Env names only: `RPC_URL`, `CONFIRM_BROADCAST`, `PRIVATE_KEY`, `PRIVATE_RPC_URL` (never keys in files).
Expected dry-run output: `t2_harvested=365849697985337133541459`, `wone_gain=98035813655829633956`,
`ust_gain=1382778291998577443`. Preflight abort conditions: chain id !=1666600000, head<=93624315 on
broadcast, vault/T2 codehash mismatch, paused, totalShares=0, T2 bal <=1000e18, pair order/reserve
errors. Simulation evidence: `evidence/broadcast_status.log`, `broadcast_dry_run.log`,
`broadcast_abort.log`, `fork_test_final_block.log`. Private mempool: none on Harmony / moot.
Rollback: no tx possible; helper has owner `rescue(token)` if a fork were ever used.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive blockers:
1. **Harmony L1 permanently halted at block 93,624,315** (2026-09-10T14:41:43Z); latest RPC head on
   api.harmony.one/rpc.s0/drpc = 0x59497fb, block 93624316 null, chain migrated to ERC-20 on
   Ethereum; no tx can be mined → realizable value now **$0**. Requires chain resume/fork.
2. **True economics are $0.0643, not $17.84** — dossier valued depegged 1USDC at $1; actual WONE
   $0.00064727, so 98.0358 WONE + 1.3446 WONE from UST = $0.064326 gross, $0.064284 net. Even on a
   live chain this is <$5 by ~78× with no loop reaching $5.
3. No live exit/bridge; all contract liquidity stranded; unlock/migration not available.
What would flip verdict: an official resumed/forked Harmony chain with this state (still only
~$0.064, still NO-GO on economics), or a real deep exit/price for T2/WONE making value ≥$5
(not present—pools hold only 98 WONE and 1.38 UST). Residual caveats: UST/WONE dossier address
typo (`0x4dab` has no code; official 0x6135 used); historic 1USDC USD inferred from WONE price.

## 11. Evidence index

- `evidence/live_state_harmony_raw.json` / `live_state_harmony_decoded.json` — raw RPC calls and
  decoded state at final block 93,624,315; two-RPC tip check, block 93624316 null, code hashes, vault/
  masterchef/pair/token state, earn eth_call EOA vs contract.
- `evidence/shutdown_evidence.json`, `shutdown_page_extract.txt` — Harmony halt sources/RPC proof.
- `evidence/defillama_reverse_protocol.json` — DefiLlama protocol chain = Harmony check.
- `evidence/defillama_wone_historical_1789051303.json`, `coingecko_one_history_2026-09-10.json` —
  true WONE USD price at halt ($0.00064727 / $0.00064558).
- `evidence/economics_calc.py`, `economics_calc.json` — full arithmetic $0.064326 gross / $0.064284
  net vs dossier $17.8404 (277.5× overstatement), UST/WONE swap, gas.
- `evidence/arbitrum_siblings_live.json`, `arbitrum_siblings_live.py` — Arbitrum sibling state.
- `evidence/ReversePoC_fork_test.t.sol`, `fork_test_final_block.log` — fork test at final block.
- `evidence/broadcast_status.log`, `broadcast_dry_run.log`, `broadcast_abort.log` — package run logs.
- `evidence/dossier_reconciliation.md`, `duplicate_overlap_check.md`, `flashloan_hypotheses.json`,
  `UNVERIFIED.md`.
- `broadcast/` package files (README.md, run.sh, submit.sh, foundry.toml, script/Exploit.s.sol,
  unsigned_txs.json). No keys/secrets; no signature/broadcast done.
- UNVERIFIED: no resumed Harmony chain exists; UST/WONE dossier address had no code; 1USDC USD
  inferred from WONE price. None affect the NO-GO because realizable value is $0 and historic <$0.07.
