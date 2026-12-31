# EX-277 — DefiEdge legacy strategy first-depositor capture (Arbitrum / Optimism / Polygon)

**Verdict: NO-GO** — live 98–100% capture of stranded AUM works, but total gross across all nine strategies is only **$0.862**; optimal all-in ETH-treasury net (Arbitrum only, after gas + bridge round trip) is **~$0.34**, far below the $5 bar. This package is a complete, guarded, read-only-by-default reproduction.

## Vulnerable strategies (fresh pins: Arbitrum 537927916, Optimism 161500450, Polygon 99929461)

| Chain | Strategy | Token0 / Token1 | Stranded AUM (raw) |
|---|---|---|---|
| Arbitrum | `0x96daee2755cB2C22AB512c86235BdBaC65b68f50` | DAI / USDC.e | 68,627,871,198 / 0 |
| Arbitrum | `0x12a49F8D6C2E0Db118e3d008a2c30267df820E85` | DAI / USDT | 0 / 33,055 |
| Arbitrum | `0xa41aB045b4532a2509F35FB1Ac56Dac713A11915` | WETH / USDC.e | 43,330,812,578,494 / 119,629 |
| Arbitrum | `0xbAbBe79fe3b788df917D1393c799eAB9303eEb3b` | WBTC / WETH | 276 / 86,591,399,270,017 |
| Arbitrum | `0xa041d84BfF81E74f8a0201a86dA2F515B66FC22B` | WETH / USDC.e | 46,215,556,520,146 / 82,356 |
| Arbitrum | `0xfF3c220d9F487A850422375243Fce007860F6DB2` | WETH / USDC.e | 25,135,286,308,152 / 47,387 |
| Arbitrum | `0x871BE605412eC23C5bAeF983eCb38325Ab65F6f9` | WETH / USDC.e | 27,283,907,819,864 / 42,619 |
| Optimism | `0x4F2c58d6d93D480887Dc4307e883Dd64FCdEa395` | USDC.e / DAI | 27,507 / 20,634,882,069,051,018 |
| Polygon | `0x3FCA3c87C7F6D3Ef209dC4D0b9217dAf76AF5F83` | USDC.e / WETH | 5,249 / 2,985,410,454,639 |

All nine have `totalSupply() == 0` and the exact AUM above at fresh pins; `getAUMWithFees` call selector differs by legacy bytecode family (`0xdb8a9431` no-arg on ARB legacy/OP, `0xbc191148` bool on ARB 0x871B/Polygon). `mint(0xae3dfa28)` then `burn(0x05a10028)` from any unprivileged address captures the stranded AUM.

## Files

- `script/DustCapture.s.sol` — Foundry script: preflight `totalSupply()==0`, nonzero stranded AUM, seed balances; then per target `approve` both tokens → `mint(dep0, dep1, 0,0,0)` → read live `balanceOf(attacker)` shares → `burn(all shares,0,0)`. Detects chain id (42161/10/137).
- `run.sh` — dry-run by default (no key needed; script uses `vm.prank` + test-only token deals); `--broadcast` requires `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY` env, and real seed balances.
- `submit.sh` — guarded wrapper (`SIGNED_TX_FILE` via `cast publish`, or `run.sh --broadcast`).
- `unsigned_tx.json` — unsigned approval + mint templates for every target on each chain.
- `foundry.toml`, `lib/forge-std/` — build config + vendored forge-std (unlisted).

## Exact commands

```bash
cd execution-campaign/reports/EX-277-defiedge-first-deposit-dust/broadcast

# Dry-run each chain (default; no key needed)
./run.sh --dry-run arbitrum   # pin 537927916
./run.sh --dry-run optimism   # pin 161500450
./run.sh --dry-run polygon    # pin 99929461

# Equivalently:
# forge script script/DustCapture.s.sol:DustCapture --rpc-url "$ARBITRUM_RPC_URL" --fork-block-number 537927916 -vv
# Optional env overrides: ARBITRUM_RPC_URL, OPTIMISM_RPC_URL, POLYGON_RPC_URL (public defaults are in run.sh; no key-bearing URLs)

# Broadcast (ONLY after explicit confirmation; NO-GO economically)
export PRIVATE_KEY="<your key in env>"
export CONFIRM_BROADCAST=YES
./run.sh --broadcast arbitrum
# or ./submit.sh arbitrum with SIGNED_TX_FILE=/path/rawtx.hex
```

## Expected dry-run output (verified 2026-12-30)

- Arbitrum: `EX277 captured idx 0..6` (7 strategies) and final token0/token1 balances show profits (e.g. 68,627,871,196 DAI wei; 86,591,399,270,016 WETH wei on `0xbAbB`; etc.). Fresh fork test log in `../evidence/fork_test.log`: 7 strategies, gas 11,078,512 (`gas_all7`).
- Optimism: `captured idx 0 shares 1256971015639`, final USDC.e 27,053 (start 100 → profit 26,953 raw), DAI final 20,321,618,443,022,419 (start 1e14 → profit 20,221,618,443,022,419 raw). Fresh fork test log: profit 25,955 USDC.e / 19,939,192,096,705,304 DAI with the larger 0.05 seed.
- Polygon: `captured idx 0 shares 1623306993304`, final token0 5,348 (start 100 → profit 5,248 raw), final token1 102,985,410,454,638 (start 7.7e12 → profit 2,985,410,454,638 raw).

Explorers: `https://arbiscan.io/address/<strategy>`, `https://optimistic.etherscan.io/address/0x4F2c58d6d93D480887Dc4307e883Dd64FCdEa395`, `https://polygonscan.com/address/0x3FCA3c87C7F6D3Ef209dC4D0b9217dAf76AF5F83`.

## Preflight / abort conditions (enforced)

- `block.chainid` must be 42161, 10 or 137.
- Every target `totalSupply()` must be 0 (already-captured strategy aborts the run).
- At least one token balance of each strategy must be nonzero.
- Broadcast mode: attacker must hold `10**decimals/10000` of both tokens per target (max 0.0001 WBTC ≈ $4.83 + 0.0001 WETH ≈ $0.15 + tiny stables). Abort if insufficient seed.
- Mint must return success and mint > 0 shares; burn must succeed. (If mint succeeds and burn fails, shares stay with attacker and can be burned later.)

## Private mempool / ordering

- **Arbitrum / Optimism:** centralized sequencer, no public mempool; transactions are ordered on receipt by the sequencer (Arbitrum uses priority gas ordering / Timeboost lane). Flashbots Protect is Ethereum-mainnet only; bloXroute Protect RPC is documented for Ethereum/BSC only. Submit directly through a trusted Arbitrum/Optimism RPC (`eth_sendRawTransaction`); no public mempool copycat window. Residual risk: sequencer itself sees the tx and could reorder; value is only ~$0.80 gross.
- **Polygon PoS:** public mempool exists. bloXroute Polygon private tx endpoint (`polygon_private_tx`, `api.blxrbdn.com`, paid/auth) or Polygon's registered Private Mempool endpoint can hide the tx; fallback is direct RPC with atomic single-strategy mint+burn (two txs) and tiny size. No Flashbots on Polygon.
- Copycat analysis: a searcher seeing the mint would need to also call `burn` before the attacker's burn; shares belong to the minter, so a copycat cannot take the shares, only front-run the mint to dilute the first-minter capture. On a public mempool the mint is visible; on Arb/OP sequencer ordering it is not. Because all values are dust (<$1), worst-case loss is gas.

## Cross-chain funding and repatriation (ETH treasury)

Raw live Relay quotes in `../evidence/`:
- **ETH → Arbitrum:** 0.01 ETH ($15.4379) → 0.00998148 ETH ($15.4093), fee $0.0286 + gas $0.0067 = **$0.0353**; canonical Arbitrum bridge fallback (minutes, lower fee).
- **ETH → Optimism:** 0.01 ETH → 0.00998204 ETH ($15.4102), fee $0.0277 + gas $0.0067 = **$0.0344**; Across/Optimism portal fallback.
- **ETH → Polygon (POL gas):** 0.01 ETH ($15.4379) → 284.094 POL ($15.3642), fee $0.0737 + gas $0.0067 = **$0.0804**; fallback LayerSwap/other bridge or CEX POL.
- **Repatriation (USDC.e → ETH):** Arbitrum 2 USDC quote cost $0.0445 (1.4% relayer + $0.016 source gas); Optimism cost $0.0283 (1.4%); Polygon cost $0.0326. Fixed overhead exceeds the tiny per-chain profits; execute **Arbitrum-only optimal** standalone:
  - Arbitrum gross $0.8063 − gas $0.3818 − funding $0.0353 − return $0.0445 ≈ **$0.3447 all-in**.
  - Optimism standalone: gross $0.0459 − gas $0.0117 − funding $0.0344 − return $0.0283 = **−$0.0285** (skip).
  - Polygon standalone: gross $0.0098 − gas $0.0245 − funding $0.0804 − return $0.0326 = **−$0.1276** (skip).
- Total gross all 9 = **$0.8620**; on-chain net if already funded on L2s (Arb+OP) = **$0.4587**; all-in optimal from ETH treasury = **$0.3447**.
- **Minimum capital:** seed max ~$5.0 (0.0001 WBTC+0.0001 WETH for `0xbAbB`), returned in the same strategy tx; plus gas ~$0.38 Arb / $0.01 OP / $0.025 Poly; under $500.

## Exit / rollback plan

After burn, attacker holds the underlying tokens (DAI/USDC.e/USDT/WETH/WBTC on Arb; USDC.e/DAI on OP; USDC.e/WETH on Poly). Exit via Uniswap V3 Quoter/Router quotes in `../evidence/dex_exit_quotes.json` (all quoted to USDC/USDC.e; USDC.e→native USDC pools at 100 fee). For dust values, bridge USDC.e/USDC via Relay/LI.FI or hold. If a mint lands but its immediate burn tx fails, attacker owns the newly minted shares; call `burn(shares,0,0)` on the strategy directly (public, no role) to recover ~98–100% of AUM. Each strategy is independent; stopping after any failure preserves already-captured tokens minus gas. No admin action or locked funds.
