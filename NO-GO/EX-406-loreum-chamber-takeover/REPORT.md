# EX-406 — Loreum — Ethereum
**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T07:33:35Z (block 26741652, hash `0x21ab42d06709c2a51af1f0d202b3610485f27021e9b5e71cde403dff8e9bcf47`)
**Dossier:** `extractables/conditional/loreum-chamber-takeover.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Loreum's live mainnet Chamber proxy `0xe716690d6Ee06e83944B6eECE5ED7888c9dC692E` still runs implementation `0x49479286057636c820b6bEBcc048c17A79C59DB4` with `VERSION() == "1.3.0"`, `SEATING_DELAY = 1` block, quorum 1, and a single 1-LORE vault. The one-block board takeover + weak `CHAMBER_ID()` ProxyAdmin upgrade + existing victim max allowance is **still live and fork-proven** at fresh pin 26741652 (minimum working capital exactly `1 LORE + 1 wei` = `1000000000000000001` wei; deposited shares `1000000000000000001000` > incumbent `1000000000000000000000`; drain pulls vault 1 LORE + victim `369998999999999999999995` LORE). However, **NO-GO**: (1) LORE has **no DEX/AMM pair, no price, no bid, and no observable exit** (24 UniV2/Sushi/Shiba/UniV3 pair/pool reads all zero; Dexscreener `pairs:null`; GeckoTerminal 404; DefiLlama no coin), so realizable value is **$0**; (2) the required **1 LORE + 1 wei** cannot be acquired permissionlessly atomically (no DEX pool; all 8 tested lenders/routers hold 0 LORE; only an existing holder/OTC transfer can supply it). Executing costs **~$82.86** (0.05 ETH NFT mint + gas at conservative 1 gwei priority; ~$79.39 at live priority) and returns only illiquid LORE: **expected net now = −$82.86, max realizable = $0**.

## 1. Dossier re-derivation against live state

- Dossier pin **26737028**; fresh pin **26741652** (`+4,624` blocks; timestamp 2026-12-30T07:33:35Z). Endpoint label `public:blastapi`; full raw JSON-RPC calls in `evidence/raw_live_state.json`.
- Deployed bytecode is unchanged: fresh `sha256`/size exactly equals dossier `onchain_mainnet_code.json` for LORE (7105 B), LoreumNFT (12305 B), TeamSafe (171 B), Factory (4403 B), Chamber impl (21810 B), BoardLib (8742 B), WalletLib (4031 B); see `evidence/code_hash_comparison.json`. EIP-1967 implementation slot = `0x4947...`; admin slot = `0x0a15...`.
- Live state read at pin 26741652:
  - Chamber `VERSION() = 0x312e332e30...` = `"1.3.0"`; `paused() = false`; `asset() = LORE`; `nft() = LoreumNFT`; `getQuorum() = 1`; `totalAssets() = 1000000000000000000` (1 LORE); `totalSupply() = 1000000000000000000000` (1e21 shares); decimals 21.
  - `getTop(1)` = tokenId `2`, amount `1000000000000000000000`; `getSeatedAt(2) = 26383975`; `balanceOf(victim 0xE6fB…)=1000000000000000000000`; `balanceOf(attacker)=0`.
  - LORE: `balanceOf(Chamber)=1000000000000000000`; `balanceOf(victim)=369998999999999999999995`; `balanceOf(TeamSafe)=7000000000000000000000000` (7,000,000 LORE); `allowance(victim, Chamber)=2^256-1`; `totalSupply=9970000000000000000000000` (9,970,000 LORE); `decimals=18`; `owner=TeamSafe`.
  - LoreumNFT: `totalSupply=70`; `mintCost=50000000000000000` (0.05 ETH); owner `0x0c099101d43e9094e4ae9bc2fc38f8b9875c23c5`; name `Loreum Explorers`, symbol `LOREUM`.
  - Factory `implementation()=0x4947...`; `owner()=TeamSafe`; ProxyAdmin `owner()=Chamber`.
- Bug path in deployed 1.3.0 code (verified source in campaign evidence): `BoardTypes.SEATING_DELAY = 1` and `BoardLib.refreshSeating` sets `seatedAt = block.number + 1`; `insertNodeInOrder` uses `while (amount <= current.amount)` so equal weight goes behind incumbent; with `seats=1`, `getQuorum()=1`. `WalletLib.requireChamberUpgrade` accepts any deployed implementation whose `CHAMBER_ID()` staticcall returns `keccak256("loreum.chamber.implementation")`, with no code-hash equality check. `Chamber.deposit` is ERC-4626 with decimals offset 3: `convertToShares(1e18)=1e21` exactly; `deposit(1e18+1)` yields `1e21+1000` shares, strictly top. After next-block `delegate` matures, `submitTransaction(tokenId, ProxyAdmin, upgradeAndCall(Chamber, MaliciousImpl, drainCall))` auto-confirms (quorum 1) and `executeTransaction` runs the malicious implementation in Chamber context, calling `LORE.transferFrom(victim, attacker, balance)` (existing max allowance) and `LORE.transfer(attacker, vaultBalance)`.
- Fresh fork tests (`evidence/fork_test.log`, test source `broadcast/test/Ex406Fork.t.sol`) at pin 26741652: `test_exploit_minimum_capital` PASS (gas 2,064,448; shares 1e21+1000; final attacker LORE `370000999999999999999996`, net `369999999999999999999995`); `test_control_exact_1LORE_not_top` PASS (1 LORE mints exactly 1e21 shares, top remains tokenId 2); `test_control_nondirector_reverts` PASS.
- Fresh logs over dossier pin 26737028..fresh pin 26741652 (`evidence/lender_and_log_checks.json`) show **0 new Factory `ChamberCreated` events** and **0 new LORE `Approval` events to Chamber**; dossier historical evidence (`factory_chambercreated_mainnet.json`, `all_approvals_to_chamber.json`) shows exactly one ChamberCreated (block 26379881) and one victim max approval (tx 0xfbfebab7…, block 26383811).

| Dossier claim | Fresh live observation (block 26741652) | Difference / reconciliation |
|---|---|---|
| Pinned block 26737028 | Pin 26741652, hash `0x21ab42…` | +4,624 blocks; state unchanged |
| VERSION "1.3.0", quorum 1, vault 1 LORE, victim 369,998.999999999999999995 LORE, max allowance | Identical raw values | No change |
| Minimum capital ~1 LORE + 1 wei; PoC modeled 2 LORE | Exact: `1e18+1` wei → shares `1e21+1000`; 1 LORE exactly → 1e21 (not top) | Confirmed exact minimum; PoC over-modeled capital only |
| Fork PoC gas 2,148,882 | Fresh minimum-capital fork gas 2,064,448 (test-level) | Difference due PoC script/logging/2 LORE deposit; same path; we use 2,064,448 + 7×21,000 tx intrinsic = 2,211,448 for economics |
| LORE no DEX pool; net USD 0 | 24 V2/V3 getPair/getPool calls zero; Dexscreener pairs=null; Gecko 404; DefiLlama empty | Confirmed; no observable exit |
| ETH price $1,538.78, outlay ~$81.25 | Chainlink ETH/USD at pin `$1,568.76617215`; outlay `$79.39` (live priority) to `$82.86` (1 gwei priority) | ETH price +$29.99; gas priority assumption differs; both <$500 |

## 2. Cross-chain funding and repatriation (ETH treasury)

- Target is **Ethereum mainnet (chain id 1)**, which is the treasury chain. No bridge or cross-chain funding is needed; gas token is native ETH held in treasury.
- Profit asset LORE **cannot be repatriated or sold**: no Uniswap V2/Sushi/ShibaSwap pair (9 calls zero), no Uniswap V3 pool for WETH/USDC/USDT at 100/500/3000/10000 bps (12 calls zero), no AMM/pair found by Dexscreener (`pairs:null`), GeckoTerminal token pools 404, DefiLlama coins empty. There is no bridge listing for LORE and no on-chain buyer/bid. Realizable value = **$0**.
- Off-chain OTC/CEX sale is `UNVERIFIED` and is not permissionless or executable in the package; it would require a counterparty and legal/token-transfer due diligence. Break-even for the `$82.86` ETH outlay would require an OTC price ≥ `$0.000224/LORE` for 370,000 LORE (no observable market).

## 3. Private mempool / front-running

- Ethereum mainnet: exact private route **Flashbots Protect RPC `REDACTED`** (fallback **MEV Blocker `https://rpc.mevblocker.io`**). Commands: `forge script script/Ex406LoreumTakeover.s.sol:Ex406LoreumTakeover --rpc-url "$RPC_URL" --broadcast -vvvv` with `RPC_URL` set to the private RPC; or `cast send --rpc-url REDACTED ...` after signing locally. No public mempool submission.
- Copycat analysis: phase1 is permissionless once an attacker has LORE (the blocker). TokenId is dynamically selected via `tokenOfOwnerByIndex`, so a front-run mint cannot block it; a copycat who also holds LORE and sees phase1 could replicate deposit/delegate and race for top seat, but LORE is unavailable on DEXs and holders are known (TeamSafe/victim), so practical copycat cannot source 1 LORE+1 wei permissionlessly. Phase2 uses private builder submission; a builder seeing the upgrade calldata could reorder/copy only if it also owns the top-seat NFT, which it does not. Atomic phase2 submit+execute is possible via helper contract, but current script sends submit and execute sequentially (both from token owner); keep `--slow`/private RPC to avoid interleaving.
- Worst-case MEV loss is bounded by gas + mint (no principal sold on DEX).

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (LORE)**: impossible. There is no LORE lending market: fresh `balanceOf` at pin for Aave V3 Pool (`0x8787...`), Aave V2 LendingPool (`0x7d27...`), Balancer V2 Vault (`0xBA12...`), Morpho Blue (`0xBBBB...`), Maker DssFlash (`0x6074...`), and Uniswap V2/V3 SwapRouters (`0x7a25...`, `0xE592...`, `0x68b3...`) all returned **0** (`evidence/lender_and_log_checks.json`). No DEX pool exists to source LORE. Exact shortfall = full required `1,000,000,000,000,000,001` wei LORE; atomic flashloan supply = 0.
2. **Acquisition-only flashloan (borrow WETH/USDC, buy LORE, repay from drain)**: impossible because no DEX pool for LORE (24 factory calls zero); borrowed assets cannot be converted to LORE on-chain.
3. **LP/receipt/PT token flashloan**: not applicable — no LORE LP, receipt token, or Pendle PT exists (no pair/pool; no market). LORE is a plain ERC-20 with no vault wrapper.
4. **Flashloan + collateralized loop**: not applicable — no LORE lending/borrowing market or collateral venue; looping cannot produce LORE.
5. **Cross-chain / non-atomic variant**: LORE is not bridged/listed; no cross-chain liquidity. Best non-atomic source is an existing holder/OTC transfer (the dossier modeled 2 LORE from TeamSafe via `vm.prank`), which requires holder cooperation and is not permissionless; it also locks capital for 1 block (B→B+1).
- **Final determination: impossible (atomic); non-atomic requires holder/OTC cooperation**. `flashloan_feasible=false`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- Exact minimum working capital: **`1,000,000,000,000,000,001` wei LORE (`1 LORE + 1 wei`)**. `convertToShares(1e18)=1e21` equals incumbent; `1e18+1` → `1000000000000000001000` shares (strictly top). Deposit is returned inside the drain (vault ends with 2 LORE + 1 wei transferred to attacker, including the 1 LORE+1 wei deposit), so net attacker LORE gain = initial vault `1 LORE` + victim `369998999999999999999995` = `369999999999999999999995` LORE.
- ETH outlay: NFT mint `0.05 ETH` (`50,000,000,000,000,000` wei) = **$78.4383** at pinned Chainlink ETH/USD $1568.76617215. Gas estimate: fresh fork test 2,064,448 + 7 transaction intrinsic bases (mint, approve, deposit, delegate, deploy MaliciousImpl, submit, execute) × 21,000 = **2,211,448 gas**.
  - At pinned baseFee `275,270,890` wei + observed priority `11` wei: `0.00060875 ETH` = **$0.955**; all-in **0.05060875 ETH = $79.393**.
  - Conservative 1 gwei priority: `2,211,448 × 1,275,270,890 wei = 0.00282020 ETH` = **$4.424**; all-in **0.05282020 ETH = $82.863**.
- Budget: fits the $500 wallet budget (ETH outlay $79–83), but the missing LORE capital is not purchasable at any observable price; acquisition requires OTC/holder transfer and is the binding blocker. `min_capital_usd = 82.86` (conservative 1 gwei; live priority $79.39).
- Loopability: **false / 0 loops**. The attack is one-shot: after phase2 the vault is 0 and victim allowance is spent to 0; only one victim approval and one Chamber exist; fresh logs show no new approvals/Chambers. There is no stakable/miner/epoch stream, no repeatable permissionless action producing LORE, and no way to restore victim balance/allowance. Cumulative profit cannot grow over time; the single execution returns illiquid LORE with $0 realizable value.

## 6. Maximum profit and siblings

- Gross unprivileged extraction: **`369,999.999999999999999995` LORE** (vault 1 LORE + victim `369,998.999999999999999995` LORE; direct ERC-20 `transferFrom` using existing max allowance after installing `MaliciousImpl`). Nominal USD at hypothetical $0.001/LORE would be $370, but **not realizable**: observable DEX liquidity = $0, no bids, no bridge. Per brief, realizable exit value = **$0**; `max_profit_usd = 0`.
- Sibling table:

| Target | Chain | Address | TVL / liquidity | Estimated extractable (realizable) | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Chamber proxy "Treasury A" (target) | Ethereum | `0xe716690d6Ee06e83944B6eECE5ED7888c9dC692E` | 1 LORE vault; 369,998.999… LORE victim allowance; no DEX | 369,999.999… LORE token; **$0** USD | live 1.3.0; fork-proven | `raw_live_state.json`, `fork_test.log` |
| Old Factory `0x4fd7…` / old impl/libs | Ethereum | `0x4fd7836c…`, `0xAABc…` | 0 Chambers, 0 LORE | $0 | deprecated; no path | dossier evidence; no funds |
| Sepolia / Base Sepolia test Chambers | Sepolia / Base Sepolia | test deployments | testnet only | $0 | no mainnet value | dossier lineage evidence |
| Other LORE holders (TeamSafe 7M LORE) | Ethereum | `0x5d45A2…` | 7,000,000 LORE; no allowance to Chamber | $0 via this bug | holder not victim | `raw_live_state.json`; fresh approval logs 0 new |
| All other Chambers | all chains | — | none live on production mainnets | $0 | none created since dossier pin | fresh Factory logs 0 new |

- Cap: real exit liquidity ($0) is the binding cap; even if an OTC buyer existed, 370k LORE is 3.7% of 9.97M supply and would need price discovery/counterparty. Duplicates/overlaps: `pocs/INDEX.csv` has only EX-406 for Loreum/LORE; prior EX-01..EX-223 reports contain no Loreum/LORE target (grep of `pocs/INDEX.csv` and all prior `execution-campaign/reports/*/REPORT.md` excluding this package confirmed no other matches). No duplicate GO.

## 7. Timing, locks and maturity

- Exact gate: 1-block seating delay only (`SEATING_DELAY = 1` in `BoardTypes.sol`; `seatedAt = block.number + 1` at delegation). No oracle/epoch/keeper/victim-triggered delay; `submitTransaction` auto-confirms with quorum 1 and no execution timelock.
- Dated calendar: **T0** (block B, ~12s): phase1 mint NFT (0.05 ETH) + approve + deposit `1e18+1` LORE + delegate to tokenId; **T0 + 1 block** (~12s, block B+1): phase2 deploy `MaliciousImpl`, `submitTransaction` to ProxyAdmin `upgradeAndCall`, `executeTransaction` drains vault + victim allowance; **T0 + ~24s**: attacker holds illiquid LORE, no on-chain exit. No lock >24h, no maturity date; `maturity_days=0`, `maturity_date="none"`.
- Gate manufacturability: seating delay is permissionless once LORE is held, but the LORE acquisition gate itself cannot be manufactured permissionlessly; no victim action is needed after acquisition because victim's max allowance is already live and the exploit uses only attacker-owned NFT/shares + quorum 1.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Chamber/ProxyAdmin upgraded to 1.4.0 or paused; `CHAMBER_ID` check strengthened | L | H | Preflight `VERSION()=="1.3.0"`, paused false, impl/admin slots/codehashes, quorum 1; abort on change | L |
| Market/exit: no DEX/bid for LORE; OTC fails or valuation zero | H | H | Treated realizable value $0; do not execute; require verified buyer/price before any spend | H (decisive NO-GO) |
| Execution: phase2 fails due seat not mature/top or gas spike; partial phase1 leaves NFT/shares | M | M | Check `getSeatedAt <= block.number`, `getTop(1)==tokenId`, retry execute with stored nonce; gas buffer; worst loss 0.05 ETH mint + gas | M |
| MEV/front-run: copycat with LORE races top seat or builder reorders phase2 | L (no permissionless LORE source) | M | Private Flashbots Protect/MEV Blocker; dynamic tokenId via ERC721Enumerable; atomic helper optional | L |
| Bridge: N/A target is Ethereum treasury; LORE not bridgeable | L | H | No bridge used; no fake bridge quote; do not attempt LORE bridge | L |
| Regulatory/legal: token transfer/OTC sale, securities/sanctions/allowlist questions | M | H | Do not execute; legal review before any OTC sale; no KYC/allowlist claims | M |
| Counterparty/admin: TeamSafe (2/7) can pause/upgrade/revoke victim allowance; LORE owner can mint/burn/blacklist? | M | H | Preflight live state; act only after verification; TeamSafe actions can invalidate path | M |
| Token behavior: LORE standard ERC20 (no fee-on-transfer observed); victim/safe balances could change; approval could be revoked | L | M | Preflight exact balances/allowance; abort if changed | L |

- Worst-case loss: **$82.86** (0.05 ETH mint + 2.21M gas at conservative 1 gwei priority; $79.39 at live priority) plus the cost of sourcing `1 LORE + 1 wei` OTC (unpriced; if bought at any positive price, additional loss). No ETH profit; LORE balance is non-cash.

## 9. Execution package

- `broadcast/script/Ex406LoreumTakeover.s.sol`: `EX406_PHASE=phase1|phase2`; reads `PRIVATE_KEY` from env only (`vm.envUint`) and uses `vm.startBroadcast(pk)`; `EX406_PREFLIGHT_ONLY=1` read-only preflight; checks VERSION/paused/quorum/vault/victim/allowance, phase1 checks attacker LORE >= `1e18+1` and no prior Chamber shares, phase2 checks NFT ownership/maturity/top seat.
- `broadcast/test/Ex406Fork.t.sol`: fork test at pin 26741652 (positive minimum-capital exploit, exact-1-LORE negative control, non-director revert).
- `broadcast/run.sh` (`./run.sh --dry-run`, `--fork-sim`, `--broadcast --phase 1|2`) and `broadcast/submit.sh`; `broadcast/unsigned_tx.json`; `broadcast/foundry.toml`; vendored `broadcast/lib/forge-std/`.
- Exact commands, env var names, preflight expectations, abort conditions, private-mempool command, and rollback/exit plan are in `broadcast/README.md`.
- Simulation evidence: `evidence/fork_test.log` (3/3 PASS at pin 26741652), `evidence/fresh_result.txt`, `evidence/control_1lore.txt`, `evidence/control_nondirector.txt`.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified blockers:
1. **No permissionless acquisition of the required LORE working capital**: exact minimum `1,000,000,000,000,000,001` wei LORE; 24 V2/V3 pair/pool reads zero; 8/8 lender/router LORE balances zero; no bridge/listing. The exploit cannot even start atomically or permissionlessly without a holder/OTC transfer.
2. **No observable exit / realizable value = $0**: Dexscreener `pairs:null`, GeckoTerminal 404, DefiLlama no price, no on-chain buyer/bid. Executing spends ~$82.86 ETH (0.05 ETH mint + gas at conservative 1 gwei priority; ~$79.39 at live priority) for illiquid LORE; expected net now = **−$82.86**, max realizable = **$0**.

What would flip the verdict: a live DEX/OTC market with verifiable liquidity allowing permissionless acquisition of ≥1 LORE+1 wei and exit of ~370k LORE at a net price high enough to cover the ~$83 ETH outlay + $5 margin (roughly ≥$0.000238/LORE for all-in $5 net), plus fresh liquidity/allowance checks; or a holder willing to supply LORE permissionlessly (not likely). Confidence **HIGH** on the no-go; residual uncertainty is only unverified off-chain OTC/CEX demand (not a permissionless on-chain path).

## 11. Evidence index

- `evidence/raw_live_state.json` — raw JSON-RPC calls at pin 26741652: block header, code/balances, EIP-1967 slots, Chamber/LORE/NFT/Factory/ProxyAdmin reads, 24 DEX factory getPair/getPool calls.
- `evidence/code_hash_comparison.json` — fresh vs dossier SHA-256/size comparison (all 7 deployed contracts unchanged).
- `evidence/lender_and_log_checks.json` — fresh LORE balances at 8 lenders/routers (all 0) and fresh logs 26737028..26741652 (0 new ChamberCreated, 0 new approvals to Chamber).
- `evidence/market_prices_and_pairs.json` — fresh DefiLlama/Dexscreener/GeckoTerminal LORE queries and Chainlink ETH/USD at pin.
- `evidence/fork_test.log`, `fresh_result.txt`, `control_1lore.txt`, `control_nondirector.txt` — Foundry fork tests at pin 26741652.
- `evidence/calculations.json` — exact arithmetic for minimum capital, gas, USD values, break-even OTC price.
- Overlap check: `pocs/INDEX.csv` contains only EX-406 for Loreum/LORE; prior EX-01..EX-223 reports contain no Loreum/LORE target (grep of all `execution-campaign/reports/*/REPORT.md` excluding self returned none).
