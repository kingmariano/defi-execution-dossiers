# EX-345 — ElysPump V2 zero-float holder-reward capture — broadcast package (GUARDED / NO-GO)

Chain: **Elysium**, chainId **99901** (Arbitrum Orbit L3 on HyperEVM 999, native gas HYPE 18 decimals).
Pinned state: block **33376030** (`0x1bf869b0...b9fae`, 2026-12-30T03:17:41Z, base fee `500,050,000` wei = 0.50005 gwei).
Explorer: `https://elysiumexplore.com/address/<address>`.

**Verdict: NO-GO (`no_go`)** — the 12-token zero-float capture is live and permissionless, but
live on-chain net after the required contract deployment is only **0.001734 HYPE = $0.114** at
HYPE $65.75 (and **$0.00 realizable** after the Synthra exit minimum/bridge fixed cost), far below
the $5 floor. See `../REPORT.md` and `../evidence/economics.json`. This complete guarded package
is retained so the path is auditable/reproducible.

## Env vars (names only — NEVER commit, echo or paste values)
- `PRIVATE_KEY` — EOA key (`0x...`) used by Foundry `vm.startBroadcast` (env only). Only needed
  for the dry-run signing/sender derivation and for actual broadcast on your machine.
- `RPC_URL` — Elysium RPC (e.g. `https://rpc.elysium.kinetiq.xyz`).
- `RECIPIENT` — address that receives native HYPE proceeds (must be non-zero; use an address you control).
- `CONFIRM_BROADCAST=YES` — required only to actually broadcast (default dry-run).

## Addresses (Elysium 99901)
- ElysPump V2 hook + factory: `0xe11CaFA5901B0aaB51eB78251488400f9e4320Cc`
  (22,083 B, codehash `0xe092fe7f04001d4a23e8a3d50b1afbde84ea3abfc2d48da2e96d3cd4f947fee3`).
- Uniswap v4 PoolManager used by V2: `0x5fb015a49f5b35073f9Ce01C2aDb287A75F89600`
  (24,009 B, codehash `0xaac49acb10c57097b4926825b0cdf465f3c4037f9b20fe321924d19f89ac5a0c`).
- V2 native-quote launch token runtime codehash: `0x750629301c7b5b6c009fedc6ad38e87c809949938f757786bc806a4600dee32c`.
- 12 target tokens (all `eligibleSupply()==0`; Puff has `undistributed()=417200000000000`):
  `0xe8B8E63ACb8a3BaD459369Ced22920397280F82f`, `0x34177E03347b27e6B5ba9B9F0d73e64eEBaa03C4`,
  `0x1b1322f849C6AE967e79AA242DD90C10f19470A2`, `0xd3A8E0Cc10a94A9151E3A64534680A96c4FE9154`,
  `0xDc4df3870c6EffFa4F2F3e78A0D25A7171093B72`, `0x093a2648292FE01FF686b41225409Ad4Dcc577D4`,
  `0x44407B1A8A71dA5C1c4Ade4BaFB2F47227e557eB`, `0xecb39067E004B8cB5227424842582F65947e8479`,
  `0x3152b7b95912FC04ADCD04D157cC31ab32D02d72`, `0x5AbBc689F5236533D00a7e06C2cfdC2796eC54b8`,
  `0x6757Ae0841EC7679A8f6439f5aa45C9F10Aa79c0`, `0x289133070f08A3E8a2b164edC80148258518db05`.
- Official Synthra ElysiumExitGateway: `0x84169F9aDF4F5F0e483BfC350498a85b1d7eC638` (Elysium code exists, 7,067 B).
- HyperEVM official Inbox: `0xce59f8b65ad41c9dae4c07a0571a39824bd92cff` (HyperEVM chain 999 code exists, 2,242 B).

## Files
- `src/ElyspumpExploit.sol` — `ElyspumpAttacker` (v4 unlockCallback, exact-out buy of 1e18 raw
  tokens, `token.claim()`, batched) and `ElyspumpRunner` (constructor deploys attacker, runs the
  12-token batch, forwards all native balance to `recipient`). Single atomic deployment tx.
- `script/Attack.s.sol` — Foundry script: verifies chain 99901, hook/PM/token codehashes,
  `eligibleSupply()<1e18`, pending floors; reads `PRIVATE_KEY` and `RECIPIENT` from env;
  `vm.startBroadcast` deploys `ElyspumpRunner{value: 0.000001 ether}`.
- `test/Fork.t.sol` — fork test at pin 33376030; re-verifies batch and measures deployment gas.
- `targets.json`, `unsigned_txs.json` — target list and unsigned creation tx (placeholder
  recipient `0x...dEaD`, placeholder nonce; regenerate with real recipient/nonce).
- `foundry.toml`, `lib/forge-std/` — vendored Foundry std (not listed in verdict files).
- `run.sh`, `submit.sh` — guarded runner: chain-id check, sender print (no key), dry-run by
  default, broadcast only with `CONFIRM_BROADCAST=YES`.

## Exact commands (copy-paste; never put a real key in a file or command history)
```bash
cd execution-campaign/reports/EX-345-elyspump-v2-zero-float-holder-reward-capture/broadcast
export RPC_URL=https://rpc.elysium.kinetiq.xyz
export RECIPIENT=0x<your_recipient>
# key is read from env only (never commit values):
set -a; . ../../../../.env; set +a
# Dry-run (no tx broadcast):
./run.sh
# Direct forge dry-run:
forge script script/Attack.s.sol --rpc-url "$RPC_URL" -vvv
# Broadcast only after review; requires the deploy tx (~5.31M gas) and HYPE balance:
CONFIRM_BROADCAST=YES ./submit.sh
```
`run.sh` simulates the deployment + batch via Foundry (no `--broadcast`), then exits. It only adds
`--broadcast` when `CONFIRM_BROADCAST=YES`. The tx is a single contract-creation type-2 tx; if any
token reverts, the whole tx reverts (only gas spent).

## Expected output (fresh fork at pin 33376030; `evidence/fork_test_deploy_and_batch.log`)
- `claimed` = **4,389,535,047,855,818 wei** (0.004389535047855818 HYPE).
- Buy spend = **367,254,051,628 wei** (0.000000367254051628 HYPE); net before gas =
  **4,389,167,793,804,190 wei** (0.00438916779380419 HYPE).
- `ElyspumpRunner` deploy+attack execution gas = **5,203,190**; adding intrinsic 21,000 +
  calldata/initcode 85,228 = **5,309,418 gas** for the full deployment tx. At pinned base fee
  500,050,000 wei: gas cost **0.0026549744709 HYPE** → net **0.00173419332290419 HYPE = $0.114**
  at HYPE $65.75 (`evidence/economics.json`). At 1 gwei net is negative (−$0.06).
- Post-state checks in the test: every token `eligibleSupply()>=1e18`, helper holds `1e18` raw
  of each token (token dust is not sold; not counted as value); helper/runner HYPE forwarded to
  `RECIPIENT`. Exact per-token table in `../evidence/v2_scan_summary.json`.

## Abort conditions built into package / operator checks
- Wrong chain id (must be 99901), hook/PM/token codehash mismatch, zero recipient, any target
  with `eligibleSupply()>=1e18` (already claimed/eligible), or any pending+undistributed below
  `250000000000000` wei → script reverts before broadcast.
- Re-scan all 326 tokens immediately before broadcasting: pending values/launch count and codehash
  must match the pinned scan; if another actor already captured the 12-token batch, abort.
- Gas spike: at basefee ≥ ~1 gwei the attack is already net negative; abort if basefee/fee cap
  yields net ≤ 0. Check `cast gas-price --rpc-url "$RPC_URL"`.

## Bridge / exit route (ETH treasury) and why exit is uneconomic
- **ETH → Elysium:** Ethereum -> HyperEVM (chain 999) via Relay/Symbiosis (`step.exchange`
  measured in EX-48: 0.7073 ETH -> 16.25 HYPE, ~0.46%, ~2s; fallbacks LiFi/deBridge/Symbiosis/
  Hyperliquid) → HyperEVM official Inbox `0xce59f8b65ad41c9dae4c07a0571a39824bd92cff`
  `depositEth()` payable (~1–3 min, retryable valid 7 days; recipient same address unless
  contract alias). HYPE is native gas on both HyperEVM and Elysium. Practical funding minimum
  ~$0.5–2, which exceeds the $0.114 gross-onchain profit.
- **Elysium → ETH:** Synthra `ElysiumExitGateway` `0x84169F9aDF4F5F0e483BfC350498a85b1d7eC638`
  instant exit: **2% fee, minimum 0.01 HYPE**, max 3 HYPE/exit, 10 HYPE rolling 24h, ~1 min to
  HyperEVM reserve, 1-of-1 ISM (unaudited); regular 0.3% Orbit withdrawal has 483,840 HyperEVM
  blocks (~5.6 days) challenge. Our net 0.001734 HYPE is **below the 0.01 HYPE instant minimum**
  and below fixed HyperEVM→Ethereum bridge/gas costs, so **realizable value is $0.00**. Fallback:
  hold HYPE and accumulate across future launches (no current stream), or CEX Hyperliquid
  HYPE→USDC ($1 flat) — still below minimum/fixed cost.

## Private mempool / ordering / rollback
- Elysium has a single sequencer and **no public mempool** (no Flashbots/MEV Blocker/relay);
  ordering is priority-fee within a block, no privileged lanes. Submit the single atomic
  deployment+attack tx directly to the sequencer RPC with a priority tip; pending tx is not
  visible to copycats, but a competitor/sequencer can still order a same-payload tx ahead.
- The exploit is atomic: if the constructor reverts, no state changes, only gas spent
  (~0.00265 HYPE = $0.17 at base fee). Worst-case loss is the funding amount (~$1) + gas; there
  is no principal beyond gas. After success all HYPE proceeds are already forwarded to
  `RECIPIENT`; the 12×1e18 raw token dust stays in the helper and is not worth selling.
