# EX-313 — MegaChad — MegaETH / off-chain API

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T01:28:31Z (MegaETH block 35,797,100)
**Dossier:** `extractables/conditional/EX-313-megachad-ipfs-mint.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`POST https://megachad.xyz/api/ipfs-mint` is a live, unauthenticated Next.js route whose source
(`megachadxyz/mega-chad@044aaf5`, `app/api/ipfs-mint/route.ts`) checks only that `burnerAddress`,
`burnTxHash` and `metadataUrl` are non-empty, does not verify any MEGACHAD burn/payment, and lets
the server's `MINTER_PRIVATE_KEY` wallet call the owner-gated `MEGACHADNFT.mint(burnerAddress,
metadataUrl)` and pay gas. Live read-only checks return GET 405 / POST 400 (no auth). **But the
finding is not economically extractable: net realizable value now is $0.** The NFT has no
observable marketplace floor or bids, and the only staking reward token (MEGAGOONER) has no WETH
pool; the sole MC/MG LP holds 840 MC + 42 MG (~$0.0025 TVL), capping all MG exit at < 840 MC ≈
**$0.00125**. A fresh-pin fork proves 25 free NFTs + 1,000 MC staked captures 8,197,880 MG over
7 days after permissionlessly distributing the 18.23M MG backlog — and selling *all* of it yields
839.9957 MC ≈ $0.00125, far below gas/bridge and the $5 threshold. Protocol contracts hold ≤
$0.003; the 77.8M MC treasury is in an EOA. The dossier's $0.3345 "avoided burn" is not cash.
Valid-POST production mint remains UNVERIFIED (withheld to avoid a mainnet state change).

## 1. Dossier re-derivation against live state

- Chain: MegaETH mainnet, chain id **4326**; fresh pin block **35,797,100**
  (`0xa34e7cd9973f4b5de076745ad516b1420cedae997df8c3f9ebfea775a0787d4d`, ts 1798594111;
  dossier pin 35,654,942). `eth_chainId = 0x10e6`.
- `MEGACHADNFT` `0x1f1eFd3476b95091B9332b2d36a24bDE12CC6296`: 5,059 bytes, keccak
  `0x12b3b1616722cb1fbe6275e580e07dca3263561fdd83f4e8320972dad4075d6a` (exact match to dossier);
  `owner() = 0x85bf9272DEA7dff1781F71473187b96c6f2f370C`; 29 tokens minted (ids 0..28;
  `ownerOf(29)` reverts; 39 Transfer logs = 29 mints + 10 secondary transfers). `mint` is
  `onlyOwner`, increments private `_nextTokenId`, no cap, no pause.
- `MEGACHAD` `0x374A...d888`: 6,218 bytes, keccak `0x128f79...40b5`, totalSupply 1,000,000,000,
  18 dp. `MEGAGOONER` proxy `0x11d8...F46`, totalSupply 3,162,245.000, 18 dp.
- Live endpoint (`evidence/api_live_readonly.txt`, 2026-12-30T02:26Z): `GET /api/ipfs-mint` HTTP
  405 (`x-matched-path: /api/ipfs-mint`, Cloudflare/Vercel); `POST {}` and partial-field POSTs
  HTTP 400 `{"error":"Missing required fields"}`; no 401/403 auth challenge. A valid 3-field
  POST was **not** sent (would cause the server key to mint a mainnet NFT).
- Source at repo main commit `044aaf5c5603cd49caf3b8171e794442f179d86c` (latest main; checked
  `git log origin/main`): route requires the 3 fields, checks `isTxUsed(burnTxHash)` (Redis key on
  caller-chosen string, errors swallowed), builds `MEGACHADNFT.mint(burnerAddress, metadataUrl)`
  with `MINTER_PRIVATE_KEY`, sends via `eth_sendRawTransactionSync`, then marks Redis. No receipt/
  log/amount/sender verification and no auth. Compare protected `/api/generate`: verifies burn +
  dev transfer receipts, `Transfer` logs to `0x...dEaD` and tren fund, amounts >= 112,500e18,
  `from == burnerAddress`, and atomic `claimTx` lock.
- Fresh on-chain economics at pin (`evidence/raw_rpc_megaeth_pin.json`, `calculations.json`):
  - Kumbaya V3 1% MC/WETH pool `0x1C08...a78D` (token0 MC, token1 WETH, sqrtPriceX96
    `0x0209f793522d329bf512ab`): 9.6793558e-10 WETH/MC × ETH $1,539.18 = **$1.489827e-6/MC**;
    pool holds 86,617,012.888 MC + 0.0836416567 WETH ≈ $128.7+$128.7 = **$257.78 TVL**.
  - MegaChadLP `0x437a...1fef`: reserves **840 MC / 42 MG** = **$0.00250 TVL**; MG implied price
    20 MC = $2.9797e-5. No MEGAGOONER/WETH Kumbaya pool at fee tiers 100/500/3000/10000 (getPool
    = 0x0); DexScreener returns 0 pairs for both tokens (not indexed/too small).
  - 225,000 MC burn avoided = **$0.335211/NFT** at live price (not cash).
- Fork at fresh pin (`evidence/MegaChadFreshFork.t.sol`, `fork_megachad_fresh.log`, 2/2 PASS):
  attacker direct `NFT.mint` reverts; owner-key mint of 25 NFTs to attacker succeeds; 25 NFTs →
  multiplier 11,500 (1.15x); stake 1,000 MC → totalStaked 1,001 MC / effective 1,151 MC;
  permissionless `distributeWeeklyRewards()` mints **18,233,354.484938271604938258 MG** backlog
  (live `lastProcessedWeek=1`, `currentWeek=32` confirms backlog undistributed on mainnet);
  over 7 days attacker earns **8,197,880.926112559127266250 MG**; selling **all** MG into the
  sole LP returns **839.995683521515285396 MC** (~$0.0012514), and the difficult MC→WETH swap
  yields ~8.03e-7 WETH (~$0.001236).
- Sibling routes checked in repo: `/api/generate` protected; `/api/x402/looksmaxx` verifies burn
  + x402 USDm payment; `/api/warren/deploy` lacks burn check but requires Warren payment and
  calls a non-existent `_nextTokenId()` getter (likely reverts; secondary UNVERIFIED);
  `/api/beta/mint-nft` is MegaETH **testnet** + whitelist + burn receipt check; `/api/gasless/burn`
  requires the burner's EIP-712 signature; `/api/beta/faucet` is testnet + whitelist. None is a
  second mainnet free-mint path.

### Dossier vs live difference table

| Item | Dossier said (block 35,654,942) | Live at 35,797,100 | Difference |
|---|---|---|---|
| NFT supply | 29 minted (ids 0..28) | 29 minted; owner unchanged | none |
| NFT codehash / owner | `0x12b3b161...`, `0x85bf...` | identical | none |
| MC price | ~$1.4867e-6 (WETH $1,535.94) | $1.4898e-6 (ETH $1,539.18) | +0.2%, immaterial |
| MG/MC LP | 840 MC / 42 MG cited | 840 MC / 42 MG fresh; TVL $0.0025 | none |
| Backlog | fork probe 18.23M MG | live lastProcessedWeek=1; fork reproduces 18,233,354.484938 MG | none |
| Value claim | net `$0.3345` avoided burn/call; calls EXTRACTABLE | realizable $0: NFT no market/bids, MG exit cap $0.001251; avoided burn is not cash | **dossier overstates value/exit** |
| Valid POST | not executed (read-only) | still not executed; live 405/400 only; UNVERIFIED | same caveat, confidence MEDIUM |
| Economics | "strictly positive from first call" | negative after gas/bridge; max dollar exit < $0.002 | **dossier wrong on realizable value** |

## 2. Cross-chain funding and repatriation (ETH treasury)

Ethereum is the treasury chain; MegaETH gas token is native **ETH**. Live Relay quotes
(`evidence/bridge/`):

| Route | Quote | Total impact | Time | Fallback |
|---|---|---|---|---|
| ETH → MegaETH | 0.01 ETH → **0.009881931341688142 ETH** (`relay_eth_to_megaeth.json`) | −$0.181793 (−1.18%) | ~seconds | Canonical OP Stack `L1StandardBridge` `0x0CA3A2FBC3D770b578223FBB6b062fa875a2eE75` (`depositETH`, L1 gas only, ~1–2 min, no protocol minimum); Rabbithole/LI.FI, Across, Stargate, deBridge, Portal |
| ETH → MegaETH small | 0.001 ETH → **0.000976426818066375 ETH** | −$0.036349 (−2.35%, fixed-cost dominated) | ~seconds | same |
| MegaETH → ETH | 0.005 ETH → **0.004979372792334678 ETH** (`relay_megaeth_to_eth.json`) | −$0.031760 (−0.41%) | ~seconds | Canonical OP Stack `L2StandardBridge` `0x4200000000000000000000000000000000000010` (7-day challenge + L1 prove/finalize); LI.FI/Rabbithole, Across, deBridge, Relay, CEX |

Gas-token acquisition: the same ETH bridge gives native ETH for gas; no wrapped token needed.
Funding floor from ETH treasury is the 0.001 ETH quote ($1.539; 2.35% impact = $0.036 fixed cost);
if already on MegaETH, on-chain gas is negligible (gas price 1,000,000 wei = 0.001 gwei; ~1.2M
attacker gas ≈ 1.2e-6 ETH ≈ $0.00185). Profit asset (if any) would be MC/WETH; exit is negative
before bridging: all MG sells for < 840 MC ($0.001251), the MC→WETH swap costs 1% and yields
~$0.001236, far below the $0.03–0.07 roundtrip bridge/fixed fees. If there were real value,
Relay ETH is canonical and fast; fallback canonical bridge has 7-day finality. Current net
repatriated value after all costs = **$0** (the position loses money before repatriation).

## 3. Private mempool / front-running

- The exploit action is an **off-chain HTTPS POST** to `https://megachad.xyz/api/ipfs-mint`
  (Cloudflare/Vercel), not a user-signed transaction; it cannot be sent through a private
  relay/builder. The server wallet sends the on-chain mint and pays gas. The route is publicly
  copyable by anyone (per-IP in-memory 120 req/min rate limit; Redis not atomic; unique fake
  `burnTxHash` passes). Copycat theft is not a risk because there is no positive value to steal;
  copycats merely inflate NFT supply (dilution) and share the rate limit.
- Any optional on-chain follow-up on MegaETH (approve MC, `stake`, `claimRewards`, `swap`) goes
  to MegaETH's **single centralized sequencer**: no public pending-tx mempool and no documented
  Flashbots Protect / MEV Blocker / bloXroute / Merkle / Titan endpoint. Submit via the official
  sequencer RPC `https://mainnet.megaeth.com/rpc` (env `RPC_URL`) or an own node; use single
  preflighted txs. Because the reward stream is copyable by anyone (stake MC + free NFTs), a
  copycat could dilute the attacker's share; this further caps value and is a blocker to any
  loop assumption. Worst-case loss from MEV/ordering = gas only (~$0.002–0.01), no funds stolen.

## 4. Flashloan feasibility

Required working capital is dust: exploit API call $0 (server pays mint gas); to test the only
reward path, 1,000 MC ≈ **$0.00149** + ~1.2M gas ≈ **$0.0019–0.009** (total ~$0.011 on MegaETH;
bridge minimum $1.54 if funding from ETH).

1. **Atomic flashloan of required asset**: not needed. Lenders checked at fresh pin
   (`evidence/flashloan_checks.json`): Aave V3 Pool MegaETH `0x7e324AbC5De01d112AfC03a584966ff199741C28`
   holds **0 MC / 0 MG** (no reserve); Balancer V2 Vault `0xBA12...2C8` code exists (2,109 B) but
   holds **0 MC / 0 MG**; Kumbaya V3 MC/WETH 1% pool `0x1C08...a78D` holds 86,617,012.888 MC and
   supports flash; a 1,000 MC flash would cost 1% = 10 MC ($0.0000149), dwarfed by gas and
   unnecessary vs $0.00149 capital. Native ETH gas cannot be flashloaned.
   Uniswap V3-style flash on Kumbaya is technically available but does not improve the negative
   exit and cannot unlock NFT market value.
2. **Acquisition-only flashloan**: borrow 1,000 MC, stake, distribute, claim, sell MG, repay
   1,010 MC in the same tx? Selling all MG returns 839.9957 MC < 1,000 MC principal → cannot
   repay; infeasible. Non-atomic own capital nets negative after gas/bridge.
3. **LP/receipt/PT token flashloan**: MegaChadLP `0x437a...` itself holds 840 MC/42 MG; borrowing
   LP tokens gives pro-rata claim on those same reserves ($0.00125 each) but staking LP (Jester)
   requires wrapping; total LP value $0.0025 and all 187.83 LP is staked by one holder, so no
   liquid LP to flash-borrow profitably. No receipt/PT token exists.
4. **Flashloan + collateralized loop**: no MC/MG lending market with collateral value
   (Aave/Balancer 0 balances); looping MG into LP cannot exceed 840 MC out; no positive net loop.
5. **Cross-chain / non-atomic variant**: exploit is off-chain HTTP only on megachad.xyz; no
   on-chain contract path to mint without owner key (direct `mint` onlyOwner reverts); no
   cross-chain sibling deployment (deployer nonce 0 on Ethereum/Arbitrum/Optimism/Polygon,
   nonce 2 on Base, no MegaChad NFT). Any realization requires non-atomic server action + staking
   over 7 days; still capped at $0.00125.
6. **Final determination: unnecessary (capital is dust, $0.0015 << $500) and economically
   impossible to profit.** `flashloan_feasible=false`, provider note records exact zero
   balances and dust arithmetic, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- All-in minimum: on MegaETH **~$0.011** (1,000 MC $0.00149 + attacker gas ~$0.0019–0.009; zero
  principal for the API call itself) or **~$1.56** if funding from the ETH treasury via the
  Relay 0.001 ETH quote ($1.539) plus gas/roundtrip (~$0.06–0.07). Well under the $500 budget.
  `min_capital_usd = 1.56` in verdict.json (ETH-funded route; dust if already on MegaETH).
- Loopability: the mechanism is repeatable in *token units* (unlimited free NFTs; `stake` is
  permissionless with an NFT; `distributeWeeklyRewards` is permissionless; 225-week quadratic
  emissions decay, week 32 of 225). **But the USD profit curve is capped by exit liquidity, not
  by emissions.** For any number of NFTs/loops, MG can only be sold into MegaChadLP with 840 MC
  reserve: outflow = 840·0.997x/(42+0.997x) MC, asymptote **840 MC = $0.001251** (verified on
  fork: 8.198M MG → 839.9957 MC = $0.0012514; then 1% Kumbaya swap → $0.001236). Even with
  infinite MG, cumulative realizable USD never exceeds ~$0.0013; after ~$0.005 gas and ~$0.03
  bridge it is negative. Break-even to $5 is impossible at any time horizon (requires ~$5/1.25e-3
  ≈ 4,000× the entire LP MC reserve). Additional loops only add MG worth $0 (price → 0 as LP MG
  reserve grows); stop condition is never reach $5. Weekly emissions decay quadratically and are
  diluted by any copycat staking MC. Not loopable to profit: `loopable=false`, `loops=0`.

## 6. Maximum profit and siblings

Maximum realizable now = **$0** (`expected_profit_now_usd=0`, `max_profit_usd=0`). Documented
ceilings: gross MG exit cap $0.001251 (before gas/bridge), notional avoided burn $0.3352/NFT
(not cash; no market/bids), protocol contract balances total ≤ 1 MC + 187.83 LP ($0.0025) + dust.
The $257.8 Kumbaya pool is external AMM liquidity, not protocol value and not reachable by any
MegaChad bug; the deployer EOA `0x85bf` holds 77,814,375.28 MC ($115.93) and 99,336.75 MG, not
contract-controlled and no role we can forge.

| Sibling target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Same `/api/ipfs-mint` | off-chain (MegaETH) | megachad.xyz | n/a | $0 realizable (avoided burn $0.335/NFT not cash) | NO-GO economics | live 405/400, source `044aaf5`, fork |
| `/api/warren/deploy` missing burn check | off-chain | megachad.xyz | requires Warren payment; reads `_nextTokenId()` (no getter) | $0; likely 500 before mint | secondary UNVERIFIED, not profitable | repo source |
| `/api/generate` / `/api/x402/looksmaxx` | off-chain | megachad.xyz | protected by receipt/log/x402 checks | $0 | not vulnerable | repo source |
| `/api/beta/mint-nft`, `/api/beta/faucet` | testnet + whitelist | megachad.xyz | testnet only | $0 | out of scope | repo source |
| `/api/gasless/burn` | off-chain relayer | megachad.xyz | needs burner EIP-712 signature | $0 | safe | repo source |
| Same NFT/code on other chains | ETH/Base/Arb/OP/Polygon | `0x1f1e...6296` | deployer nonces 0/2/0/0/0; no contract | $0 | none | RPC nonce checks |
| MEGAGOONER/WETH pools | MegaETH | Kumbaya fees 100/500/3000/10000 | all `0x0` | $0 | no exit | fresh RPC |
| NFT secondary transfers | MegaETH | `0x1f1e...6296` logs | 10 secondary (9 deployer distributions, 1 user) | $0 sales observed | no market | `nft_transfer_logs.json` |

Cap on total: LP exit ($0.00125), NFT no bid/market, contract-controlled value ≤ $0.003,
32-week backlog MG worth ≤ $0.00125 to sell. Overlap: `pocs/INDEX.csv` lists only EX-313 for
MegaChad; no EX-01…EX-223 report targets MegaChad; not a duplicate of EX-51/EX-400/401 or
EX-371/EX-150.

## 7. Timing, locks and maturity

- No timing gate to mint: the API is live now (subject to valid-POST UNVERIFIED) and the server
  pays gas. No lock on NFT receipt. If pursuing the reward path: `stake()` requires ≥1 NFT and
  locks staked MC until `unstake()` (no lock period in deployed MOGGER; `unstake` works), but
  `distributeWeeklyRewards()` streams emissions over `REWARDS_DURATION = 604,800 s` (7 days)
  starting when called; attacker in fork earned 8.198M MG after 7 days and sold for 839.996 MC
  ($0.00125). There is no 24h+ maturity path to ≥$5; cumulative USD caps at $0.0013 from minute
  one forever.
- Governance path (tested analytically): Framemogger current week 32 top3 are all zero, so
  anyone with 1 NFT + 4 MC + 1 MG (~$0.000036) can burn dust to become top-3 proposer; Jestermogger
  has votingDelay 86,400s, votingPeriod 259,200s, timelock 172,800s, quorum 50% of MG totalSupply,
  and arbitrary-call execute. However voting requires MG (only obtainable via multi-day staking),
  and every protocol contract holds ≤ 1 MC + $0.0025 LP; the 77.8M MC "treasury" is in EOA
  `0x85bf`, not a contract, and admin/roles are all that EOA. No governance action can move >$5.
- Dated calendar for hypothetical attempt: T0 POST mint (server tx ~seconds); T0+minutes buy/stake
  1,000 MC and call `distributeWeeklyRewards`; T0+7 days claim 8.198M MG; T0+7 days sell all MG →
  839.996 MC → ~$0.00125; net negative after gas/bridge. No path to $5.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract (NFT onlyOwner mint, no upgrade/pause, owner can burn? no) | L | M | Fresh codehash `0x12b3...`, owner checked; direct attacker mint reverts on fork; no proxy | owner can rotate minter/ownership; no attacker contract exploit |
| Market (no NFT bids/floor; MG LP $0.0025 caps exit at $0.00125) | H | H | Exit capped by 840 MC reserve; compute constant-product max; never count avoided burn as cash | decisive economic blocker |
| Execution (third-party API 500/429/rate limit 120/min/IP, Redis/env unset, valid POST unverified) | H | M | Live 405/400 preflight; source commit confirmed; rate limit; read-only check; withhold broadcast; guard env gates | API can change/break at any time |
| MEV/front-running (copycats can call API and stake MC, diluting MG) | H | L | No positive value to steal; copycats only dilute worthless MG; single-tx follow-ups via sequencer RPC | stream is permissionless/copyable, no moat |
| Bridge (Relay 0.4–2.35% + fixed cost; canonical 7-day challenge; failure) | M | L | Live Relay quotes; canonical bridge fallback; gas ETH native | fixed fees exceed all exit value |
| Regulatory/legal (unauthorized third-party API abuse/ToS, gaming token/NFT, no KYC) | M | M | Do not broadcast; no profit motive; document read-only; ordinary jurisdiction awareness | API operator may treat abuse as ToS violation |
| Counterparty/admin (server `MINTER_PRIVATE_KEY`, deployer owns NFT/all roles, can disable/fix) | H | M | Treat as external dependency; source review; no capital at risk from mint; owner can halt any time | centralized service trust; no guarantee |
| Token behaviour (MC FireToken transfer mechanics, MG illiquid; LP fee/slippage) | M | L | Fresh on-chain reserve/price reads; fork swap simulation; LP 0.3%/Kumbaya 1% accounted | selling any size moves price to ~0; exit remains dust |

Worst-case loss: **gas only**. API call costs $0; optional stake path risks 1,000 MC ($0.00149)
plus ~$0.002–0.009 gas; if bridging from ETH, roundtrip fixed cost ~$0.06–0.07 plus gas; total
worst-case loss < $2 (mostly bridge fixed cost), no lock, no approvals needed for the mint itself.
If someone mints and stakes, unstake returns principal (no lock), but any transaction gas is sunk.

## 9. Execution package

Files in `broadcast/`: `README.md`, `run.sh`, `submit.sh`, `ipfs_mint_client.py`,
`request_template.json`, `foundry.toml`, `script/MegaChadPreflight.s.sol`. Dry-run default:
`run.sh` checks chain id 4326, NFT codehash `0x12b3...5d6a`, owner `0x85bf...370C`, live LP
reserves 840 MC/42 MG, Kumbaya pool balances, gas price; Python does GET 405 / POST 400 preflight
and reads live reserves; Forge preflight checks codehashes and emits state. No valid POST is sent
in dry-run. Broadcast (`submit.sh` / `run.sh --broadcast`) requires
`CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX313_NO_GO`, `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX313_NO_GO`
and public `BURNER_ADDRESS`; it generates a fresh unique `burnTxHash` and sends the HTTP POST;
no keys are read or needed (server's key signs the mint). Env names only: `RPC_URL`,
`BURNER_ADDRESS`, `METADATA_URL`, `BURN_TX_HASH`, `CONFIRM_BROADCAST`, `ACKNOWLEDGE_NO_GO`.
Evidence: `evidence/broadcast_dryrun.log` (preflight success; no POST/tx). Private route: not
applicable to HTTPS POST; on-chain follow-ups via MegaETH sequencer RPC only. Rollback: NFT mint
is irreversible on-chain once server mines it; no approvals were created; staked MC can be
unstaked (no lock); MG can be sold only at catastrophic slippage. Do not broadcast for profit.

## 10. Verdict and reasoning

**NO-GO (`no_go`)**, confidence **MEDIUM** (NO-GO economics is proven; production mint response
for a valid payload remains UNVERIFIED because sending it would cause a mainnet state change).
Decisive blockers: (1) no realizable exit for MEGACHADNFT — no observable market/bids, avoided
225,000 MC burn ($0.3352) is not cash; (2) only reward token MEGAGOONER has no WETH pool and
its sole MC/MG LP holds 840 MC/42 MG (~$0.0025), capping all MG exit at < 840 MC ≈ $0.00125 —
even after capturing 8,197,881 MG from the 18.23M backlog (fork) the sale returns 839.9957 MC
($0.00125), below gas/bridge and $5; (3) cumulative realizable profit never reaches $5 at any
horizon (fixed LP cap, decaying emissions, copyable stream); (4) governance has no valuable
contract-controlled target (protocol contracts ≤ $0.003; 77.8M MC treasury sits in EOA
`0x85bf`); (5) third-party API dependency/centralized key plus UNVERIFIED valid POST. What would
change the verdict: a real secondary market/bids for MEGACHADNFT valued > $5 per NFT net of fees,
or a deep (≥$5) liquid pool for MEGAGOONER plus verified valid-POST minting, or protocol-owned
contract treasury holding value reachable by governance. None exists at fresh pin.

## 11. Evidence index

- `evidence/raw_rpc_megaeth_pin.json` — block 35,797,100 header, all code sizes/hashes, owner,
  total supplies, LP reserves/balances, Kumbaya slot0/liquidity/balances, 29 mint logs, gas price.
- `evidence/raw_rpc_megaeth_extra.json` — MOGGER/JESTER reward state, balances, multipliers,
  Kumbaya getPool lookups for MG/WETH and MC/WETH.
- `evidence/address_set_balances.json`, `nft_transfer_logs.json` — protocol contract balances and
  all NFT transfers (39 logs; 10 secondary).
- `evidence/api_live_readonly.txt`, `source_ipfs_mint_route.ts`, `source_contracts.ts`,
  `source_redis.ts` — live read-only endpoint checks and exact source snapshot.
- `evidence/dexscreener_megachad.json`, `dexscreener_megagooner.json`, `gt_mc.json`,
  `eth_price.json` — market/price data showing no indexed DEX pairs.
- `evidence/flashloan_checks.json` — Aave/Balancer/Kumbaya MC/MG balances.
- `evidence/MegaChadFreshFork.t.sol`, `fork_megachad_fresh.log` — 2/2 fork tests at fresh pin.
- `evidence/bridge/relay_*.json` — Relay ETH↔MegaETH live quotes.
- `evidence/calculations.json`, `calculations.md`, `state_summary.json`, `UNVERIFIED.md`.
- `evidence/broadcast_dryrun.log` — dry-run preflight (no valid POST, no tx).
