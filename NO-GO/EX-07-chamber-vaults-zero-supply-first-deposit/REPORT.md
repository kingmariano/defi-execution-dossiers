# EX-07 — Chamber Vaults (dHEDGE V2) — Optimism DNY5 first deposit into zero-supply vault

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:50:00Z / Optimism block **161150088** (ts 2026-12-22T00:23:37Z)
**Dossier:** `extractables/conditional/EX-07-chamber-vaults-zero-supply-first-deposit.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is real and still live.** Public Optimism vault DNY5 `0xA5d8…9a64` still has `totalSupply = 0`
  while holding `2,345,314,714,706` wei aWstETH worth **$0.004357263** (`totalFundValue = 4,357,263,049,169,950` 1e18-USD).
  A 1 micro-USDC first deposit mints ~`999,761,270,000` shares (ignoring pre-existing NAV), then after the
  **86,400 s (24 h) exit cooldown** a normal `withdraw` captures the entire pre-existing aWstETH position.
  Fork-proven on deployed Optimism bytecode at block 161150088 (PASS) with negative controls (zero-share
  withdraw reverts; withdraw at 86,399 s reverts; private vault deposit reverts).
- **The dossier's economics are wrong by 1,000× on gas.** OP gas price at pin is `1,003,807` wei
  (0.0010038 gwei). Measured gas (deposit 682,905 + withdraw 943,551 + approve ~50k + 3×21k intrinsic =
  1,739,456) = `1.7488e12` wei = `0.0000017488 ETH` = **$0.002600** at ETH $1,486.8244 — not `$0.0000034`.
  Net in-kind after OP gas is **+$0.001757**, and after a wstETH→USDC swap on OP **+$0.001488**.
- **All-in from the Ethereum treasury is negative.** Moving gas ETH to Optimism via the canonical
  OptimismPortal costs ~**$0.01733** (130,541 L1 gas × 0.08929 gwei); returning to L1 via the standard
  7-day bridge costs another ~**$0.03319**. End-to-end net from ETH treasury is **-$0.01584** one-way
  (keeping wstETH/USDC on OP) and **-$0.04903** round-trip. The profit asset cannot be repatriated
  economically.
- **NO-GO:** max extractable gross is **$0.004357** (≤ $5), one-shot (first deposit permanently sets
  `totalSupply > 0`), requires a 24 h wait, and every funding/repatriation path costs more than the asset.
  Public gross across all 4 chains is only `$0.022806`; Ethereum/Polygon instances are gas-negative; the
  $26.64 Arbitrum vault `0xb0db…` is private and inaccessible.

## 1. Dossier re-derivation against live state

### 1.1 Contracts, chain, pinned block

| Item | Value |
|---|---|
| Chain | Optimism mainnet, chain id **10** |
| Pinned block | **161150088** (`0x5b80f2b57395497c48dd509fca0895479d307a423960479ba7eb0f64f0c8f705`), ts `1797899017` = `2026-12-22T00:23:37Z`, baseFee 3,710 wei, eth_gasPrice 1,003,807 wei |
| Latest block seen | 161150389 (chain live; ~2 s blocks) |
| Dossier pin | 161112903, ts `1797567463` = `2026-12-18T04:17:43Z` |
| Vault proxy | `0xA5d8b370578f9E9EEb9Cf7B7fad6cd5Ab7D99a64` (DNY5), 893-byte proxy, runtime hash `0x8dca03bca6c345613a96f447c20b80b65380c436d079098af813bda10fc890ff` (same at old pin and live) |
| PoolManagerLogic | `0x1107d9c38f053bD3d4246b06A33Afca012216231` |
| PoolLogic implementation | `0x692e5fb516d24724884ca1719bcc379bb5c51b66`, 22,926 bytes, runtime hash `0x0d9579d39539f2131ba2b3fbe0322b24ac3b4b4e44386e005f964b4e43b7186b` (same at old pin and live) |
| Factory | `0x5e61a079A178f0E5784107a4963baAe0c5a680c6`, `isPool(vault)=true`, `getExitCooldown()=86400`, `valueManipulationCheck=0xfC8d50AAdcC21E9042c1fCD346E8f90E00a64C85` |
| Manager | `0x51150F973c2b0537642f5AE8911A49567598808f` ("Test") |
| Deposit asset | USDC `0x0b2C639c533813f4Aa9D7837CAf62653d097Ff85` (6 decimals) |
| Supported assets | Aave pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD`, `0x0`, wstETH `0x1F32b1c2345538c0c6f582fCB022739c4A194Ebb` |
| Fees | `getFee() = (0,0,0,0,10000)`; entry/exit = 0; `minDepositUSD=0`; `maxSupplyCap=0` |

**Code hash discrepancy from dossier:** the dossier cites PoolLogic code hash `0xb226af6e…` for `0x692e…`.
The actual keccak256 of the deployed runtime bytecode (verified with both `cast keccak` and Python
keccak at old pin 161112903 and live pin 161150088) is `0x0d9579d3…`. Byte length matches (22,926), and
the fork execution against the deployed proxy passes, so the bug is confirmed; the dossier's hash
citation appears erroneous/unreproducible. See `evidence/code_hashes.json`.

### 1.2 Bug path in deployed code

From the verified `PoolLogicLib._buildLiquidityMintTo` used by the deployed PoolLogic implementation:

```solidity
liquidityMintTo.recipient = _totalSupply > 0
    ? _depositValue.mul(_totalSupply).div(_totalValue)
    : _depositValue;
```

When `_totalSupply == 0`, the result is the 18-decimal USD deposit value (`~999,761,270,000` for
1 micro-USDC at the live USDC aggregator answer `99,976,127`) without accounting for the vault's
pre-existing `_totalValue` (`$0.004357`). `_mintManagerFee` returns 0 for zero supply, so the
pre-existing NAV is not fee-diluted; `ValueManipulationCheck` is skipped for fund value ≤ 1e18.
The depositor becomes sole holder and can call the normal `withdraw` after the 86,400 s cooldown
(and after `getExitRemainingCooldown(attacker)==0`). The Aave guard withdraws the vault's aWstETH
collateral to the recipient and the ERC20 guard returns the 1 micro-USDC principal.

### 1.3 Live state reads (raw, at pinned block)

| Call | Result |
|---|---|
| `vault.totalSupply()` | `0` |
| `vault.poolManagerLogic()` | `0x1107d9c38f053bD3d4246b06A33Afca012216231` |
| `PML.totalFundValue()` | `4,357,263,049,169,950` (= $0.00435726304916995) |
| `vault.privatePool()` | `false` |
| `vault.getExitRemainingCooldown(0xdEaD)` | `0` |
| `aToken(aWstETH) balanceOf(vault)` | `2,345,314,714,706` |
| `wstETH balanceOf(vault)` | `0` |
| `USDC balanceOf(vault)` | `0` |
| `wstETH aggregator latest` | answer `185,785,857,303` (8d) = **$1,857.85857303**, updatedAt `1797892245` |
| `USDC aggregator latest` | answer `99,976,127` (8d) = $0.99976127, updatedAt `1797883157` |
| Aave user account data (vault) | collateralBase `435302`, debtBase `0`, liquidationThreshold `7500` |
| `aToken.UNDERLYING_ASSET_ADDRESS()` | wstETH `0x1F32…4Ebb` |

The vault is **still vulnerable**: public, totalSupply 0, non-zero Aave aWstETH position, no debt,
zero fees, 86,400 s cooldown, no pause observed (fork withdraw succeeds).

### 1.4 Difference table: dossier vs live

| Claim | Dossier (block 161112903) | Live (block 161150088) | Difference / explanation |
|---|---:|---:|---|
| `totalSupply` | 0 | 0 | unchanged; no one captured it |
| `totalFundValue` (1e18 USD) | 4,431,161,024,667,075 | 4,357,263,049,169,950 | **-1.667%**, exactly wstETH oracle price move (`$1889.36734 → $1857.85857`) |
| aWstETH balance | 2,345,314,714,706 | 2,345,314,714,706 | unchanged |
| USDC aggregator answer | 99,988,522 | 99,976,127 | -0.0124% |
| Shares minted for 1 micro-USDC | 999,885,220,000 | 999,761,270,000 | -0.0124% |
| `privatePool` / cooldown / fees | false / 86400 / all 0 | false / 86400 / all 0 | unchanged |
| PoolLogic hash | cites `0xb226af6e…` | `0x0d9579d3…` (also at old pin) | **dossier hash citation wrong**; size 22,926 matches; path fork-proven |
| Gas cost | `$0.0000034` from ~2.3e12 wei | **$0.002600** measured | dossier off by **1,000×** (2.3e12 wei = 0.0000023 ETH × $1505 = $0.00346) |
| Net after gas | ~+$0.0043 | **+$0.001757 in-kind** | after gas; +$0.001488 after swap; negative all-in from ETH |
| Other chains | ETH/Polygon gas-negative, Arb private $26.73 | ETH 0x5563 $0.004513; Polygon 0x1300 $0.013086 / 0x2a42 $0.001199; Arb private 0xb0db $26.638 | all supply 0; same status, values slightly drifted |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Optimism:** canonical `OptimismPortalProxy 0xbEb5Fc579115071764c7423A4f12eDde41f106Ed.depositTransaction`
  on L1. `cast estimate` at ETH block 26682328 (gasPrice `89,289,809` wei, ETH `$1,486.8244`):
  **130,541 L1 gas = 0.000011656 ETH = $0.01733** (plus ~$0.00015 L2 execution gas). Time ~1–3 min
  (L1 inclusion + L2 execution). No protocol minimum; the fixed L1 gas is the real minimum. Fallback:
  Across/Stargate fast bridge (seconds; relayer fee ≥ cents, > gross), or CEX withdrawal to OP (KYC,
  withdrawal fee).
- **Gas-token / token acquisition:** you need ETH on OP for gas (~$0.0026) and 1 micro-USDC on OP
  ($0.000001). If already on OP these are dust; from the ETH treasury you must bridge ETH (and either
  bridge/get 1 micro-USDC, or swap OP ETH→USDC costing ~$0.0003 gas). Minimum all-in from ETH treasury
  = **$0.0202** (bridge $0.01733 + OP gas/swap $0.00287 + principal $0.000001).
- **Optimism → ETH:** exit wstETH via Uniswap V3 `wstETH/WETH` fee=100 pool
  `0x04F6C85A1B00F6D9B75f91FD23835974Cc07E65c` (liquidity `2.10998e22`) → WETH → ETH on OP; swap gas
  ~180k = $0.000269. Then L2StandardBridge → L1OptimismPortal `proveWithdrawalTransaction` after the
  **7-day** challenge period and `finalizeWithdrawalTransaction`; estimate ~250k L1 gas = **$0.03319**
  plus L2 initiation gas. Fallback: Across/Stargate fast bridge (minutes; relayer fee/minimum > gross),
  or CEX deposit (fee). **No economical repatriation exists for a $0.00436 asset.**
- **Net repatriated value (end-to-end from ETH treasury):** gross $0.004357 − OP gas $0.002600 − swap
  $0.000269 − deposit bridge $0.017330 = **-$0.015842** (keep USDC on OP); − withdrawal $0.033190 =
  **-$0.049032** (USDC on Ethereum). Even if you already have OP ETH and USDC, the best in-kind net is
  **+$0.001488**, still < $5 and one-shot.
- **Dated calendar (if one insisted):** T0 = earliest deposit block (pin timestamp 2026-12-22T00:23:37Z)
  → deposit+approve; T0+86,400 s = **2026-12-23T00:23:37Z** earliest withdraw (use next block, 86,401 s)
  → swap/redeem; T+7 days = **2026-12-30T00:23:37Z** earliest standard-bridge L1 finalize if repatriating
  (or minutes via fast bridge at higher fee).

## 3. Private mempool / front-running

- **Optimism has no public P2P mempool** (OP Stack sequencer orderflow). Submit directly to the
  sequencer RPC (`RPC_URL`); there is no Flashbots Protect/MEV Blocker endpoint on Optimism. The
  package uses `RPC_URL` for both simulation and broadcast and clearly labels it as sequencer submission.
- **Copycat analysis:** the only stealable step is the first deposit. If a searcher sees a pending
  `deposit(USDC,1)` and front-runs it with their own 1 micro-USDC deposit, they become first depositor
  and capture the $0.004357 (they still wait 24 h and pay ~$0.0026 gas → ~$0.0018 net). At this value
  no rational searcher spends gas to copy it; a private orderflow channel is unavailable on OP, so the
  mitigation is low value + submit directly to the sequencer and monitor `totalSupply` in preflight.
  Worst case if front-run: you lose only gas/principal dust (principal is returned as a normal
  non-zero-supply deposit; no share theft).

## 4. Flashloan feasibility

- **Hypothesis: atomic/any flashloan of 1 micro-USDC.** **Unnecessary (capital is dust).** Principal is
  1 raw USDC unit (0.000001 USDC, returned in the same withdrawal); flashloan fees and gas would exceed
  the principal by orders of magnitude. No Aave/Balancer/Uniswap/Morpho interface is used.
- **Atomicity is impossible** because of the 24 h exit cooldown in the vault; the only feasible path is
  two ordinary EOA transactions separated by ≥86,400 s. There is no atomic variant, no LP/receipt token
  flashloan, no collateralized loop (supply becomes non-zero after the first deposit). **Verdict:
  flashloan unnecessary; non-atomic 2-tx path only.**

## 5. Minimum capital and loopability

- **All-in minimum from ETH treasury:** **$0.0202** (standard-bridge deposit $0.01733 + OP gas $0.00260
  + swap $0.000269 + 1 micro-USDC principal $0.000001). If the wallet already holds OP ETH/USDC dust:
  **$0.002601** (gas + principal). Either way it fits far inside the $500 budget; the problem is not
  budget, it is that the extracted asset is worth $0.004357 and cannot be repatriated.
- **Loopability: NO (0 loops, one-shot per vault).** The first deposit mints shares and permanently sets
  `totalSupply > 0`; subsequent deposits/redeems are at fair NAV. No repeat on the same vault. There are
  4 public zero-supply vaults total, gross `$0.022806`; 3 are gas-negative; only DNY5 is marginally
  positive in-kind. Binding constraint: gas + funding/repatriation cost, then the $5 economic floor.

## 6. Maximum profit and siblings

**Arithmetic (live):** gross = `2,345,314,714,706 wei aWstETH = 2.345314714706e-6 wstETH`
× `$1,857.85857303` = **$0.004357263**. Gas = `1,739,456 gas × 1,003,807 wei = 1,746,078,108,992 wei`
+ `3 × 899,145,830` L1 fee = `1,748,775,546,482 wei = 0.000001748776 ETH` × `$1,486.8244` = **$0.002600**.
In-kind net = **$0.001757**; after swap = **$0.001488**; all-in treasury = **-$0.01584 / -$0.04903**.
The vault's TVL and its Aave balance cap max extraction at exactly the $0.004357; there is nothing more
to optimize.

**Sibling table (all zero-supply positive-value Chamber V2 vaults; live supply still 0 everywhere):**

| Target | Chain | Address | TVL gross | Est. extractable | Status / evidence |
|---|---|---|---:|---:|---|
| DNY5 | Optimism | `0xa5d8b370…9a64` | $0.004357 | $0.004357 gross / $0.00176 in-kind | public; live fork PASS; gas ~$0.0026; NO-GO dust; evidence `siblings_live.json` |
| OMRDWTest | Ethereum | `0x55633958…1e5e` | $0.004513 | <$0 (gas) | public; supply 0; ETH gas ~$0.23 >> value |
| Gainer by Snow Capital | Polygon | `0x13009223…3447` | $0.013086 | <$0 (gas + 10% perf fee) | public; supply 0; Polygon gas 276 gwei (~0.48 POL) |
| Voyager Galactic Fund | Polygon | `0x2a42d162…6830` | $0.001199 | <$0 (gas) | public; supply 0 |
| ADMIRAL HATO | Arbitrum | `0xb0db2aa2…a9be` | $26.638 | $0 (inaccessible) | private; `privatePool=true`, membership 0, no unprivileged deposit |
| OP private | Optimism | `0x9f70d938…5dce` | $0.001804 | $0 | private; live fork deposit reverts (`dh7`) |
| ETH private ×2 | Ethereum | `0x57636a45…d4c7`, `0x9f647b85…6279` | $0.007167 / $0.003147 | $0 | private |
| Arb private test | Arbitrum | `0xbc2326cf…ef63` | $0.000082 | $0 | private |

**Cap:** total public gross $0.022806; accessible net for the only in-kind-positive vault is $0.0018.
Requested `evidence/siblings_live.json` has exact block heights and values.
**Duplicate/overlap check:** no other EX targets Chamber/dHEDGE; same bug class appears in other protocols
(EX-12 ICHI, EX-29 Infinite Trading, EX-39 Fractional Art, EX-52 Bunni, EX-74 Firebird) but they are
different contracts/chains, no duplicate. EX-41 mentions "createChamber" (Arch TradeIssuer) — unrelated.

## 7. Timing, locks and maturity

- **Gate:** permissionless `deposit(USDC,1)` when `totalSupply==0` and `privatePool==false`; then
  **cooldown gate** `block.timestamp ≥ lastDeposit + 86400` (we verified 86,399 s reverts and 86,401 s
  succeeds; exact equality returns remaining 0 but use next block). No oracle/manufactured gate other
  than normal feed heartbeat freshness; chainlinkTimeout is 90,000 s and feeds update live.
- **Lock:** 86,400 s = **1.0 day**. Assuming deposit at pinned-block time `2026-12-22T00:23:37Z`,
  maturity = **2026-12-23T00:23:37Z** (use +86,401 s). Ways to shorten: none (cooldown is fixed by
  factory; `depositForWithCustomCooldown` is whitelisted-only; transfer before cooldown blocked in
  `_beforeTokenTransfer`, and receiverWhitelist is not attacker-controlled).
- **Can the gate be manufactured?** Only by waiting 24 h; cannot bypass. Wait is uneconomic at $0.0018
  net.
- **Dated calendar:** `T0 2026-12-22T00:23:37Z` deposit → `T0+24h 2026-12-23T00:23:37Z` withdraw/capture
  → same block swap to USDC/ETH on OP (if desired) → `T0+7d 2026-12-30T00:23:37Z` earliest standard-bridge
  finalize to L1 (fast bridge minutes, fee > value).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract (Aave reserve frozen/withdraw revert, hidden guard, proxy upgrade) | M | M | Live fork PASS at block 161150088; preflight Aave user data (debt 0) and `totalSupply==0`; abort if withdraw simulation reverts | L-M |
| Market (wstETH/ETH price drift) | H (small drift) | L | Value is dust; price drift cannot create material loss | L |
| Execution (OP gas spike, L1 data fee, RPC failure) | M | M | Preflight gas price/L1 fee; abort if gas > gross; measured total gas $0.0026 at pin; even 2× gas makes in-kind net ~$0.0001 | M |
| MEV/front-run (copycat first deposit) | L | M | OP sequencer-only (no public mempool); dust profit after gas ~$0.0018 makes copycat irrational; preflight `totalSupply==0` | L |
| Bridge/repatriation (standard bridge cost > asset, 7-day delay, fast-bridge fee) | H | M | Do not bridge; but then asset is stranded on OP; report as NO-GO; fallback CEX/other bridge still > value | H |
| Regulatory/legal (KYC/sanctions/securities) | L | L | Permissionless DeFi, no KYC, dust; no sanctions interaction; no legal blocker | L |
| Counterparty (manager/factory admin pause or capture first) | L | M | Public vault, no manager role in deposit; check factory `isPool`/privatePool and `tradingPaused`; execute promptly; manager could deposit first but has no incentive at $0.004 | L |
| Token behavior / exit liquidity (wstETH dust below practical swap/bridge minimums) | H | L | Uniswap V3 wstETH/WETH pool is deep ($2.1e22 liquidity) but $0.004 is dust; cannot economically exit | M |

**Worst-case loss including gas/bridge:** if executing from ETH treasury via the standard bridge and the
first deposit is front-run or withdraw reverts: spent bridge $0.01733 + OP gas $0.00260 = **~$0.01993**
(plus any app-level approve/deposit gas); if also attempting round-trip bridge, **~$0.053**. If already on
OP, worst case is just OP gas **~$0.0026**. No principal loss beyond 1 micro-USDC dust.

## 9. Execution package

Files under `broadcast/`:

- `README.md` — commands, env names, addresses, expected output, abort conditions, explorer links,
  private-mempool/sequencer note.
- `run.sh` — guarded runner: preflight `cast` reads, chain-id check (10), default dry-run (`forge script`
  without `--broadcast`), broadcast requires `--broadcast` AND `CONFIRM_BROADCAST=YES`, reads `RPC_URL`/
  `PRIVATE_KEY`/`ACTION`/`DEPOSIT_UNITS` from env only.
- `submit.sh` — guarded `cast send` alternative (same gates; default dry-run).
- `script/Exploit.s.sol` — Foundry script using `vm.startBroadcast(pk)`; deposit branch does approve +
  deposit after checking supply/private/cooldown/value/balance; withdraw branch checks share balance and
  cooldown.
- `test/ForkProof.t.sol` — standalone fork test at block 161150088 with 2 negative controls.
- `unsigned_txs.json` — unsigned approve/deposit/withdraw calldata templates (chainId 10, no keys).
- `foundry.toml` — solc 0.8.24; no vendored libs required.

**Exact commands (names only; never inline secrets):**

```bash
cd broadcast
export RPC_URL="https://mainnet.optimism.io"
export PRIVATE_KEY=...        # env only
ACTION=deposit ./run.sh                                      # default preflight + dry-run
CONFIRM_BROADCAST=YES ACTION=deposit ./run.sh --broadcast    # broadcast step 1 (NO-GO; not recommended)
# wait >=86401s / 24h after deposit block
CONFIRM_BROADCAST=YES ACTION=withdraw ./run.sh --broadcast   # broadcast step 2
forge test --match-path test/ForkProof.t.sol -vv             # local fork proof + negative controls
```

**Expected output:** dry-run preflight shows `chain=10`, `supply=0`, `totalFundValue=4357263049169950`,
`private=false`, `cooldown=86400`, sender USDC ≥1. Deposit mints ~`999761270000` shares. After cooldown,
withdraw returns `2,345,314,714,706` wei wstETH and 1 micro-USDC. See `evidence/fork_poc_latest.log`
and `evidence/fork_gas_controls.log`.

**Abort conditions:** wrong chain id; deposit when `totalSupply != 0`, `privatePool==true`,
`cooldown != 86400`, `totalFundValue==0`, or sender lacks USDC; withdraw with zero shares or nonzero
cooldown; missing `CONFIRM_BROADCAST=YES`; gas/funding makes net negative (always here).
**Rollback/exit:** after the deposit tx lands you are the sole shareholder; if you decide not to wait or
withdraw fails, your only exposure is 1 micro-USDC + gas (no other capital). You cannot unwind the first
deposit before 86,400 s because `_beforeTokenTransfer` enforces cooldown; wait out cooldown and withdraw
principal+asset, or abandon dust. There is no approval/allowance left beyond the vault spending 1 raw
USDC.

## 10. Verdict and reasoning

**NO-GO · category `no_go` · confidence HIGH.**

- Expected net now (end-to-end ETH treasury round-trip): **-$0.04903**; one-way keep-on-OP: **-$0.01584**;
  best-case in-kind if already on OP: **+$0.001488**.
- Gross max extractable: **$0.004357** (2.345314714706e-6 wstETH), one-shot, 1.0-day cooldown.
- Minimum all-in capital from ETH treasury: **$0.0202** (in-chain if already on OP: **$0.002601**);
  fits $500 but economically unviable.
- **Decisive blockers:** dust below the $5 floor; not loopable; 24 h wait; all-in funding/repatriation
  costs exceed gross value (negative end-to-end); private $26.64 Arbitrum vault inaccessible.
- **What flips a NO-GO:** (a) a public zero-supply vault with pre-existing value > ~$5 (and > gas/bridge
  cost), (b) a private vault (Arbitrum 0xb0db $26.64) becomes public or whitelists the attacker and
  value > ~$5, or (c) a zero-fee way to fund/exit OP (e.g., user already has OP ETH/USDC) plus a vault
  with >$5 stranded value. Value alone <$5 remains NO-GO per brief.
- **Residual caveats for parent:** dossier hash citation `0xb226af6e…` is wrong (actual `0x0d9579d3…`);
  dossier gas cost is off 1000× ($0.0000034 vs $0.00260); dossier net `~$0.003–0.004` is really
  `+$0.00176` in-kind before swap and negative all-in from ETH. Bug mechanics and fork proof remain valid.

## 11. Evidence index

- `evidence/pinned_state.json` — exact pinned block/header/timestamp, raw call values (vault/PML/factory/
  oracles/Aave), post-dossier deltas.
- `evidence/code_hashes.json` — vault proxy, PoolLogic impl, factory, VMC bytecode sizes/hashes at old
  pin and live pin; dossier hash mismatch documented.
- `evidence/siblings_live.json` — all 9 zero-supply positive-value vaults across 4 chains with live
  block/supply/TVL/private status and gas/economic status.
- `evidence/fork_poc_latest.log` — Forge fork at OP block 161150088: `test_zeroSupplyCapture` PASS
  (totalFundValue `4357263049169950`, shares `999761270000`, wstETH gained `2345314714706`, supply after 0).
- `evidence/fork_gas_controls.log` — measured deposit gas `682905`, withdraw gas `943551`; controls:
  zero-share withdraw reverts, 86,399 s withdraw reverts, private vault deposit reverts.
- `evidence/negative_controls.json` — control summary.
- `evidence/economics_calculations.json` — full gas/bridge/swap arithmetic and all-in net numbers.
- `evidence/exit_liquidity_and_bridges.json` — Uniswap V3 wstETH/WETH pool, standard bridge routes,
  fees/time/minimum/fallbacks.
- `evidence/unverified.json` — **UNVERIFIED:** exact Across/Stargate quote for $0.004 (blocker: API
  route/minimum; estimate already shows cost > gross >3×); future oracle prints at maturity (blocker:
  future state; fork mocks same answer with refreshed `updatedAt` to simulate heartbeat); user's
  pre-existing OP dust (blocker: wallet state unknown; if present net still +$0.0018 in-kind);
  exact future L1 finalize gas (blocker: future state; current estimate 250k gas); provenance of dossier
  hash `0xb226af6e…` (blocker: not reproducible from deployed bytecode).
