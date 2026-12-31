# EX-290 — Picnic (DeFi Basket) — Polygon

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:46:46Z / Polygon block 99926447
**Dossier:** `extractables/executable_now/EX-290-picnic-allowance-theft.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`DeFiBasket.createPortfolio()` mints the portfolio NFT with `_safeMint`, then `_depositToWallet()`
reads `ownerOf(nftId)` twice to `transferFrom` victim ERC-20s, and `_writeToWallet()` delegatecalls
a caller-supplied bridge in the fresh Wallet clone. An attacker contract can transfer the fresh NFT
to a victim inside `onERC721Received`, making DeFiBasket pull the victim's standing allowance into
the attacker's Wallet, then delegatecall its own `sweep()` to take 99.9% (0.1% fee to `owner()`).
The bug is live and fork-verified at fresh block **99926447** (victim USDC 667,728 → 0; attacker
+667,061). **However, the maximum extractable value is only $0.6545** (top-3 pairs optimized; top
victim alone $0.6463) after live Polygon gas, and ~$0.61 all-in from an Ethereum treasury. That is
**7.6× below the $5 GO floor**, so the verdict is **NO-GO (no_go)**. The dossier's gas arithmetic
was also wrong by 1000×.

## 1. Dossier re-derivation against live state

- **Chain/addresses (unchanged):** Polygon PoS, chain id 137. `DeFiBasket` =
  `0xee13C86EE4eb1EC3a05E2cc3AB70576F31666b3b`, runtime 11,370 bytes, keccak256
  `0xd6c44e8b890efb59112c57578715e8474d592510647e78fcf69585a2c657c555`, verified source
  (Solidity 0.8.6). `Wallet` implementation `0x2b0c8762904fcce8112492a2d21ddc39e8bb5234` (2,970 B,
  keccak `0xe8e27c5c7de5b0cbaa11a9f98d9ecfa21ff66b36414846e2b74231c4a1eaaab2`). Owner
  `0x13be18cee264d1bda8ed618a4b5d836ceca871ea`; `tokenCounter()` = 15056 (both pins); DeFiBasket
  holds 0 POL and 0 USDC at pin.
- **Deployed bug path (verified source):** in `createPortfolio`, `_mintNFT(msg.sender)` calls
  `Clones.clone(implementationWalletAddress)` then `_safeMint(nftOwner, nftId)` (external callback
  window). After return, `_depositToWallet` executes
  `safeTransferFrom(ownerOf(nftId), owner(), inputs.amounts[i]/1000)` and
  `safeTransferFrom(ownerOf(nftId), walletAddress, inputs.amounts[i] - fee)`, so the spender source
  is the live NFT owner, not cached `msg.sender`. `_writeToWallet` calls
  `Wallet(walletOf(nftId)).useBridges(bridgeAddresses, bridgeEncodedCalls)`; Wallet's modifier only
  checks `msg.sender == _defibasketAddress`, then `bridgeAddresses[i].delegatecall(...)`.
  A fresh wallet only has funds from this deposit, so sweeping it out via attacker bridge is safe
  for the attacker.
- **Fresh live state at block 99926447:** victim `0x15306610741d09355F6D6F68a963b40CF7580e10`
  holds `667,728` native USDC (`0x3c499c...`) and allowance
  `115792089237316195423570985008687907853269984665640564039457584007913120079935` to DeFiBasket.
  Full Multicall3 scan of all 7,520 previously-approved owner/token pairs at the fresh pin found
  **43 live pairs / 40 owners / 12 tokens**, identical to the dossier's 43 rows (0 diffs). Total
  live stealable = **$0.709896** at fresh DefiLlama prices (dossier said $0.709948).
- **Fresh fork proof (`evidence/fork_live.log`):** fork at block 99926447, deploy Attacker +
  SweepBridge and call `attack(USDC, 667728, attackerEOA, 0)`: gas `1,396,895`; result
  `nft_owner_after = victim`, `victim_usdc_after = 0`, `attacker_usdc_after = 667061`,
  `fee_to_protocol = 667`, `wallet_usdc_after = 0`. PASS. No pause/role/allowlist gate exists;
  `createPortfolio` is permissionless and takes `msg.value = 0` when only ERC-20 inputs are used.
- **No new approvals:** Etherscan V2 chainid=137 `logs` query for `Approval` with topic2 =
  DeFiBasket over blocks 99820219..99926447 returned 0 records; method validated by re-querying
  blocks 50000000..50010000 and getting 2 known approval logs. No new victims/tokens appeared.

| Dossier claim | Live observation at 99926447 | Difference |
|---|---|---|
| Block 99820218, 43 live pairs, 40 owners, 12 tokens | Star: 99926447; same 43/40/12, raw values identical | none (state frozen) |
| Victim USDC 667,728 units; max allowance | Same | none |
| Aggregate stealable $0.709948 | $0.709896 live prices (NZDS 4 raw unpriced) | −$0.000052 price update |
| Gas `1,038,391 × 280 gwei = 0.0002907 POL ≈ $0.0000163` | `1,396,895 × 275 gwei = 0.384146 POL = $0.020677` | **dossier 1000× arithmetic error**; correct value at its own inputs is 0.29075 POL / $0.01627 |
| Aggregate 43 pairs ~`$0.7097 after gas` | All-43 net $0.4890 (14.87M gas = $0.2202); optimal top-3 net **$0.6545**; top-only **$0.6463** | dossier ignored aggregate gas; 'sweep all' is suboptimal |
| `tokenCounter` 15056 / 15,056 wallets | 15056, no new CREATE logs; new nftId in fork is 15056 | none |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Polygon (profit asset USDC native):** Circle CCTP V2 `TokenMessengerV2`
  `0x28b5a0e9C621a5BadaA536219b3a228C8168cf5d` (code 2,175 B verified live on both Ethereum and
  Polygon at pins; same address per Circle docs). Ethereum USDC native
  `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48` → approve → `depositForBurn(amount, destinationDomain=7,
  mintRecipient, USDC_ETH)` → Circle attestation → Polygon `receiveMessage` mints native USDC
  `0x3c499c542cEF5E3811e1192ce70d8cC03d5c3359`. Standard transfer protocol fee 0 (fast fee
  variable/UNVERIFIED live quote); time ~15–30 min; no protocol minimum; failure modes: CCTP pause,
  attestation delay, wrong domain, USDC blacklist. Fallback: official Polygon PoS bridge
  RootChainManager `0xA0c68C638235ee32657e8f720a23ceC1bFc77C77` (code present on Ethereum) /
  ChildChainManager `0xA6FA4fB5f76172d178d61B04b0ecd319C5d1C0aa` (code present Polygon), or CEX.
- **Gas token (POL):** native POL. Need 0.384 POL ≈ $0.0207 for 1.397M gas at 275 gwei / POL
  $0.05383. Acquire by swapping ~$0.05 bridged USDC → POL on a Polygon DEX (route/slippage quote
  UNVERIFIED, negligible at this size), or bridge POL ERC-20 `0x455e53CBB86018Ac2B8092FdCd39d8444aFFC3F6`
  (code 8,736 B on Ethereum) via PoS bridge; fallback CEX withdrawal.
- **Polygon → ETH:** attacker EOA receives native USDC; approve to Polygon TokenMessengerV2 and
  `depositForBurn(amount, destinationDomain=0, mintRecipient, USDC_POLY)` → Ethereum
  `receiveMessage` mints native USDC. Standard 0 fee, ~15–30 min; Ethereum mint gas ~150–330k at
  live 57,397,269 wei (0.0574 gwei) and ETH $1,540.06 ≈ $0.013–0.029.
- **Net repatriated value:** live round-trip bridge/gas estimate ≈ $0.034
  (`evidence/calculations.json`); attack gas $0.0207; top-victim attacker USDC $0.66693; all-in
  ETH-treasury net ≈ **$0.61** (still far below $5). If profit were larger, accumulate on Polygon
  and bridge once. Details: `evidence/cross_chain_routes.md`.

## 3. Private mempool / front-running

- **Exact private route:** bloXroute **Polygon Protect RPC** `https://polygon.rpc.blxrbdn.com`
  (public Protect endpoint per bloXroute docs). Submit with
  `forge script PicnicExploit.s.sol:PicnicExploitScript --rpc-url https://polygon.rpc.blxrbdn.com --broadcast`
  or `PRIVATE_RPC_URL=https://polygon.rpc.blxrbdn.com CONFIRM_BROADCAST=YES ./broadcast/run.sh`.
- **Not available:** Flashbots Protect / MEV Blocker are Ethereum-mainnet only; Polygon PoS has no
  permissionless bundle relay. `evidence/private_mempool.md` has details.
- **Copycat analysis:** public mempool reveals victim/calldata; a searcher can copy with higher gas
  and sweep the ~$0.67 to itself. Tx is atomic; `MIN_OUT_USDC` guard in `PicnicAttacker.attack`
  reverts the whole tx if the victim balance/allowance changed, so worst-case loss is gas only
  (~$0.021). Private relay mitigates ordering exposure; sub-$1 edge makes copycat risk economically
  small but real.

## 4. Flashloan feasibility

**Final determination: unnecessary — exact required principal is 0.** The victim's USDC is pulled
by `DeFiBasket` via the victim's own standing allowance (`transferFrom(ownerOf(nftId), ...)`); the
attacker needs no ERC-20 principal and no token acquisition. Required working capital is gas only:
1,396,895 gas × 275 gwei = 0.384146 POL = **$0.020677** at pin (all-in from ETH treasury adds
~$0.034 bridge/gas). Hypotheses tested with numbers:

1. **Atomic flashloan of required asset (USDC):** not needed — borrowed amount would be 0. Paying
   Aave V3 Polygon 5 bps (or any fee) on a flashloan cannot improve a zero-principal path and
   cannot pay gas. No provider/liquidity test is required for a 0-USDC requirement, so we do not
   assert/borrow any lender.
2. **Acquisition-only flashloan:** not applicable — no token/position is acquired; the exploit
   only consumes gas.
3. **LP/receipt/PT token flashloan:** not applicable — the exploit does not stake, hold, or redeem
   any LP/receipt/PT token; the NFT and Wallet clone are freshly created inside the tx and the NFT
   is given to the victim.
4. **Flashloan + collateralized loop:** not applicable — no collateral, no leverage, no loop
   needed; 0 principal.
5. **Cross-chain / non-atomic variant:** atomic single tx on Polygon; no cross-chain dependency.
6. **Final:** **unnecessary** (zero principal, gas $0.0207); no flashloan provider used,
   `flashloan_feasible=false`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum (on Polygon with existing POL):** 0 principal + gas 0.384146 POL = **$0.02068**.
  From an Ethereum treasury add ~$0.034 bridge/claim gas + a POL swap (~$0.005) → ~$0.06 all-in
  funding overhead; total capital is far under the $500 budget.
- **Loopability:** not loopable. Each `createPortfolio` creates a new `nftId` and Wallet clone; the
  beneficiary is whoever owns the NFT at the `_depositToWallet` read. Repeating on the same victim
  fails after the first drain because victim balance becomes 0; 43 live pairs total, but only
  top 3 exceed marginal per-pair gas ($0.00475 at 320,879 marginal gas / 275 gwei). After sweeping
  top 3, remaining 40 pairs have dust and negative net; **loops = 0** for profitable cycles.
- **Profit per action:** top victim $0.6463 net; top 3 prefix $0.6545 net; all 43 $0.4890 net.
  No carry; persistent exposure exists if a new large allowance/balance arrives (monitor Approval
  logs / victim balances), which would change the verdict if total stealable > ~$5.1 after gas.

## 6. Maximum profit and siblings

- **Optimized against live balances and gas:** see `evidence/calculations.json`. Ranked prefix
  results with fresh measured gas (1,396,895 first, 320,879 marginal):
  | # | pair | attacker 99.9% | cumulative gas | net |
  |---|---|---:|---:|---:|
  | 1 | USDC 667,728 (`0x153066...`) | $0.666933 | $0.020677 | **$0.646256** |
  | 2 | amDAI 0.01 (`0x164df5...`) | $0.009990 | $0.025427 | $0.651496 |
  | 3 | jEUR 0.007284 (`0x9b6131...`) | $0.007734 | $0.030177 | **$0.654480 (max)** |
  | 4 | USDC 0.002327 (`0xaca8aa...`) | $0.002324 | $0.034927 | $0.652055 |
  | all 43 | — | $0.709186 | $0.220167 | $0.489019 |
  Marginal per-victim gas $0.00475 exceeds every reward after rank 3. **Max extractable value at
  current state = $0.6545**, net of all costs (assuming Polygon gas; $0.61 all-in from ETH).
- **What caps it:** victim balances/allowances (43 pairs, $0.71 total; top 40% is one wallet's
  667,728 USDC units), no protocol-held balances (DeFiBasket holds 0 POL/USDC at pin), no other
  entry point with value (Wallet `useBridges` restricted to DeFiBasket; `onlyNFTOwner` guards
  deposit/edit/withdraw; admin owner EOA path privileged).
- **Sibling table:**
  | target | chain | address | TVL/liquidity | est. extractable | status | evidence |
  |---|---|---|---|---:|---|---|
  | DeFiBasket same-contract 43 live pairs | Polygon | `0xee13...` | $0.7099 stealable (43 pairs) | $0.6545 max net; $0.489 all-43 | live, fork-verified | `evidence/live_allowances.json` |
  | Wallet clones (15,056) | Polygon | impl `0x2b0c...` | 0 (per-portfolio clones; not independently callable) | $0 | no separate path | source/dossier + pin reads |
  | Other chains | — | — | none found | $0 | no deployment (DefiLlama Polygon only) | dossier discovery; not re-indexed |
- **Duplicate/overlap:** `pocs/INDEX.csv` only EX-290 names Picnic/this address; no `EX-01…EX-223`
  report references `0xee13...`/`DeFiBasket` (grep 0 hits); known batch duplicates EX-400/401 vs
  EX-51 and EX-371 vs EX-150 are unrelated. Details: `evidence/siblings_overlap.md`.

## 7. Timing, locks and maturity

- No lock, no epoch/oracle/keeper gate, no victim action needed for the existing 43 approvals; the
  attack is atomic in one tx and permissionless. Best execution anytime state is live; T0 →
  preflight (chain/codehash/victim reads) → simulate → broadcast → tokens in attacker EOA (same
  tx) → optional CCTP bridge to ETH (~15–30 min).
- New approvals after block 99820218: **0** through 99926447 (Etherscan logs); no scheduled unlock
  or reward event found on DeFiBasket. **Maturity 0 days.** If a user later grants a large
  allowance and holds >$5.1 of balance, the path becomes a live executable attack against that
  victim; monitor Approval logs spender=DeFiBasket.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: source/proxy behaviour, pause/upgrade/guard | L | M | verified source at 0xee13; codehash pinned; fork test PASS at pin 99926447; no admin path used | low |
| Smart contract: victim balance/allowance changes or spent between preflight and tx | M | L | atomic tx + on-chain `MIN_OUT` guard reverts; only gas lost | low |
| Market: USDC/amDAI/jEUR depeg or price mark | L | L | USDC native $0.9998; values dust; net <$5 regardless | low |
| Execution: gas spike/nonce/RPC failure | M | L | gas cost $0.021 at 275 gwei; preflight reads gas price; 0 principal at risk | low |
| MEV/front-running/copycat | M | L | bloXroute Polygon Protect RPC; atomic + MIN_OUT guard; worst case gas only | low |
| Bridge (CCTP/PoS): pause, attestation delay, wrong domain, USDC blacklist | L | M | standard CCTP 0 fee; fallback PoS bridge/CEX; profit is sub-$1 so bridge is optional | low |
| Regulatory/legal: sanctions/KYC, token classification | L | M | no mixer; standard USDC; own clean wallet; tiny value | low |
| Counterparty/admin: DeFiBasket owner EOA `0x13be...` can only set baseURI (Ownable); no pause found | L | L | owner functions do not gate createPortfolio; codehash check | low |
| Token behavior: non-standard transfer/fee-on-transfer/reentrancy on dust tokens | L | L | USDC native standard; top-3 tokens standard; transaction reverts if transfer fails | low |

- **Worst-case loss:** if the tx reverts after gas or is copycatted, **~$0.021** (1.4M gas at
  275 gwei). If starting from ETH treasury and bridging, worst case additionally wastes ~$0.034
  bridge/gas and 15–30 min; no principal is ever sent to the protocol, no flashloan fee, no lock.

## 9. Execution package

`broadcast/` contains:

- `PicnicExploit.s.sol` — standalone Foundry script; defines Vm/IERC20/IDeFiBasket interfaces,
  `PicnicAttacker` (self-delegatecall `sweep`, `onERC721Received` transfers NFT to victim, `MIN_OUT`
  guard), and `PicnicExploitScript.run()` reading `PRIVATE_KEY`, optional `MIN_OUT_USDC`, deploying
  and calling. `vm.startBroadcast`/`stopBroadcast`.
- `run.sh` — preflight [1] chain-id 137, [2] DeFiBasket codehash, [3] victim balance/allowance,
  [4] gas/net-profit gate default `MIN_PROFIT_USD=5` (live $0.646 aborts), [5] dry-run default /
  confirmation gate, [6] sender POL balance, [7] broadcast only if `CONFIRM_BROADCAST=YES` and
  nonzero `MIN_OUT_USDC`. Supports `PRIVATE_RPC_URL`.
- `README.md`, `addresses.json`, `foundry.toml` (solc 0.8.19, optimizer 200), `unsigned_txs.json`
  (unsigned calldata template).

**Commands (env names only):**
```bash
cd execution-campaign/reports/EX-290-picnic-allowance-theft/broadcast
export RPC_URL=https://polygon.drpc.org PRIVATE_KEY=<your-funded-polygon-eoa-key>
./run.sh                                   # preflight -> aborts at $5 gate
MIN_PROFIT_USD=0.01 ./run.sh               # dry-run simulation (no --broadcast)
CONFIRM_BROADCAST=YES MIN_OUT_USDC=667000 PRIVATE_RPC_URL=https://polygon.rpc.blxrbdn.com ./run.sh
```
- **Expected output at current state:** preflight prints victim `USDC_balance=667728`, codehash OK,
  `expected top-victim net ... $0.646256`, then `ABORT ... < $5`. With `MIN_PROFIT_USD=0.01`,
  Forge simulation shows two txs: deploy `PicnicAttacker` (gasLimit ~847k optimized in dry-run;
  measured fork 1.397M with separate contracts) and `attack(USDC,667728,EOA,minOut)` (gasLimit
  ~371k); `SIMULATION COMPLETE`. Fork trace `evidence/fork_live.log` shows final balances.
- **Abort conditions:** all in `run.sh` + `MIN_OUT_USDC` in `attack`; chain/codehash/victim gate;
  zero POL; missing `MIN_OUT_USDC`; expected profit below `MIN_PROFIT_USD`.
- **Simulation/fork evidence:** `evidence/fork_live.log` (fresh pin 99926447).
- **Private-mempool submission command:** `PRIVATE_RPC_URL=https://polygon.rpc.blxrbdn.com CONFIRM_BROADCAST=YES MIN_OUT_USDC=667000 ./run.sh`.
- **Rollback/exit:** one atomic exploit tx; if reverted, only gas lost. If landed, attacker EOA
  holds 667,061 USDC; NFT remains with victim; wallet emptied. Exit by keeping USDC on Polygon or
  bridging via CCTP V2 (see §2). No contract holds user funds post-attack.

## 10. Verdict and reasoning

**NO-GO (`no_go`) — confidence HIGH.** The vulnerability is real, reachable, and fork-proven, but
its maximum extractable value is **$0.6545** net at fresh block 99926447 (top-3 pairs; top victim
$0.6463; all-43 $0.4890; ETH-treasury all-in ~$0.61), **below the $5 GO floor**. The single
decisive blocker is economics: total live victim balances/allowances across all 43 pairs are only
$0.7099, of which the attacker receives 99.9% minus gas, and the dossier's gas number was 1000×
too low (true top-victim gas $0.016–0.021, not $0.0000163). What would change the verdict: new
live approvals/balances to DeFiBasket lifting stealable value above ~$5.1 after gas (monitor
Approval logs), or a protocol-held balance become sweepable via a new path (none at pin).
Residual caveat for parent: the "aggregate $0.71" dossier number is gross before gas; use
$0.6545 max net.

## 11. Evidence index

- `evidence/pinned_block.json` — Polygon pin 99926447 hash/timestamp 2026-12-30T01:46:46Z, RPC.
- `evidence/rpc_reads.json` — eth_getCode hashes, owner/tokenCounter, victim balance/allowance,
  basket balances, gas price, no-new-approval check.
- `evidence/live_allowances.json` — 7,520 pairs scanned, 43 live pairs raw + fresh valuation
  ($0.709896).
- `evidence/calculations.json` — exact gas/profit arithmetic, prefix options, bridge gas.
- `evidence/fork_live.log` — fresh fork test at 99926447 (PASS, full trace).
- `evidence/code_hashes.txt`, `dossier_reconciliation.md`, `cross_chain_routes.md`,
  `private_mempool.md`, `siblings_overlap.md`, `UNVERIFIED.md`.
- **UNVERIFIED:** CCTP fast-transfer live fee/attestation latency (standard 0 fee per docs; code
  verified); exact Polygon DEX quote for tiny USDC→POL swap; NZDS price (4 raw units = $0);
  bloXroute Protect latency (no tx sent); not recompiling Solidity 0.8.6 byte-for-byte.
