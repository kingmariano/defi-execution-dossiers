# EX-48 — Boxa V1 holder-reward capture — broadcast package (GUARDED / NO-GO)

Chain: Elysium, chainId **99901** (Arbitrum Orbit L3 settling on HyperEVM 999). Native gas token: HYPE (18 decimals).
Pinned live state: block **29117106** (2026-12-22T01:06:42Z), base fee 500,500,000 wei (0.5005 gwei). Explorer: `https://elysiumexplore.com/address/<address>`.

**This package is complete and guarded even though the campaign verdict is NO-GO.** Verified live exploit is atomic and universal (no role/capital beyond gas), but complete current extractable value across all Boxa V1 pools is only ~$5.38 gross (~$3.92 all-in after gas, wNVDAx exit, Elysium 2% instant exit and HyperEVM bridge) — below the $5 NO-GO threshold. See `../REPORT.md` and `../evidence/economics.json`.

## Env vars (names only — NEVER commit values)
- `PRIVATE_KEY` — EOA private key (`0x...`) used by Foundry `vm.startBroadcast` to deploy `BoxaRunner` (its constructor deploys `BoxaClaimer` and runs all 57 attacks atomically, sends proceeds to `RECIPIENT`).
- `RPC_URL` — Elysium RPC (`https://rpc.elysium.kinetiq.xyz`).
- `RECIPIENT` — address that receives native HYPE and currency0 ERC20 payouts (e.g., wNVDAx); must be an address you control that accepts HYPE and ERC20s.
- `CONFIRM_BROADCAST=YES` — required only to actually broadcast (default dry-run).

## Addresses (Elysium 99901)
- Boxa V4 own PoolManager: `0x06C63714fBf1F5753017123E2fcfdEDE4540B2c4` (codehash `0x7d6d330e...b59f`)
- BoxaV4Hook: `0xBCc1f22D137C1D98DFa5548E4d4261D7AeE06acC` (codehash `0x210aad55...54c2`)
- BoxaV4PairsHook: `0xB3E25cDF4a2F42e7F37Ab3ae43bFb90eE8052acc` (codehash `0x8241dd65...d7c3`)
- BoxaV4MemePairsHook: `0xD2F8e16ba85e9d160724e893b3ebce53d00e6Acc` (codehash `0x254a009a...15f8`)
- Official Uni v4 PoolManager (for sibling BoxaUniHookV1, not in top 57 script): `0xe2e105d3f7209a9da11f83ccf3e7398a753823f1`
- Fixed hooks (do not use): BoxaUniHookV2gen `0x10f11002...`, V3 `0x22d63856...`, audited BoxaUniHookV2 `0x5125be17...`
- Native HYPE proceeds recipient = `RECIPIENT`; wNVDAx `0x11265018bf2d5a99fb71efae73ad670203c1df44`; KNTQ `0xe45a355d9e9cad2ad85f2d03e3ee3102a036acf0`; BOXA `0xa3c1d6a8648df3978a38ce1478fbc284c75d95d7`; WORTH `0x3aE7f518342C134064cDe0F3E43F4a43603b2c45`; ETHEL `0x866BE81dC10971983737c6DEeA0C6d4294AE1CA6`; BDX `0xce8a43bdf3b854cfbf429406aea79c2cf4e6beb4`; PRATA `0xaf0e805c0d1e8ea1fa02ac8070303e5217ea14c6`.

## Files
- `script/BoxaClaimer.sol` — `BoxaClaimer` attacker contract + `BoxaRunner` single-tx wrapper. `BoxaClaimer.attackMany` (already-deployed contract so PM callback works) runs `PM.unlock` → `take(all token balance)` → `hook.releaseHolderRewards(poolId)` → return token + `sync/settle` → `hook.claimRewards(token, this)` for each target, forwarding native HYPE / currency0 to `RECIPIENT`. Attacker must be a contract so msg.sender is not PoolManager; exploit works because `releaseHolderRewards` has no isUnlocked guard and token excludes PoolManager from `earningSupply`.
- `script/Claim.s.sol` — Foundry script reading env; preflight checks chainId 99901, exact codehashes of PM + 3 hooks, recipient nonzero; `vm.startBroadcast(pk)` deploys `BoxaRunner` with 57 targets from pin 29117106; `BoxaRunner` deploys `BoxaClaimer` then calls `attackMany` in one tx.
- `targets.json` — the 57 optimal pools (57/124 nonzero pools with expected value > per-pool gas at 0.5 gwei; remaining 67 pools are dust below gas).
- `unsigned_txs.json` — unsigned atomic create-tx data (`BoxaRunner` initcode + ABI-encoded constructor args: owner/recipient placeholder `0x...0001`, 57 hooks/tokens/cur0s/pids; regenerate under `RECIPIENT` via `Claim.s.sol` or cast; no signature).
- `run.sh`, `submit.sh` — guarded runner: chain-id check, sender print (no key), forge dry-run simulation by default, requires `CONFIRM_BROADCAST=YES` to add `--broadcast`.
- `foundry.toml` + `lib/forge-std/` — vendored Foundry standard library (not listed in verdict files).

## Exact commands (copy-paste; never use a real key on a shared machine)
```bash
cd execution-campaign/reports/EX-48-boxa-v1-holder-rewards/broadcast
export PRIVATE_KEY=0x<your_eoa_key>
export RPC_URL=https://rpc.elysium.kinetiq.xyz
export RECIPIENT=0x<your_recipient_address>
# Dry-run simulation (no tx broadcast):
./run.sh
# Direct forge dry-run:
forge script script/Claim.s.sol --rpc-url "$RPC_URL" -vvvv
# Broadcast only after review; account needs HYPE gas; constructor executes attacks atomically:
CONFIRM_BROADCAST=YES ./submit.sh
```
A single type-2 transaction is sent (contract creation of `BoxaRunner`). `BoxaRunner` constructor deploys `BoxaClaimer` and calls `attackMany` in the same tx; if any target reverts, the whole tx reverts (gas spent, no partial loss). `BoxaClaimer` sends HYPE and currency0 tokens to `RECIPIENT` after each pool attack.

## Expected output (dry-run / fork at pin 29117106)
- Fork test of all 124 nonzero pools: **23,272,974 gas**, native HYPE gains **43,340,492,703,677,163 wei** (0.043340492703677163, excluding UNI_V1) + wNVDAx **16,754,096,007,944,677 wei**, KNTQ **2,270,862,027,954,580 wei**, BOXA **2,481,593,065,884,650,738 wei**. Top-57 optimized subset: native HYPE **41,945,269,229,778,739 wei (0.0419452692)** across 49 native pools and wNVDAx **16,754,096,007,944,683 wei (0.0167540960)** across 8 pools; see `../evidence/economics.json` and `targets.json`.
- Single top-pool checks at pin: WORTH credit/HYPE **19,360,968,785,225,168 wei**; ETHEL **167,465,911,706,997 wei**; BDX credit **2,481,593,065,884,650,738 BOXA wei** (payout is **BOXA**, NOT HYPE; ~$0.00013); PRATA on BoxaUniHookV1/official PM **23,583,691,654,792 HYPE wei**.
- Dry-run of `Claim.s.sol` at current state (2026-12-22T01:41Z) succeeded: `targets=57`, `gas_used_deploy_and_claim=12,733,100` (Forge estimated 13,181,816 incl. overhead at maxFee 1 gwei → 0.01318 HYPE; at base 0.5 gwei tx gas ≈0.00637 HYPE ≈$0.41), `runner` deployed, all 57 attacks executed in the constructor tx. `recipient_native_gain_wei` logged 0 in script context when sender==recipient; verify actual recipient balance/receipt logs post-broadcast.
- Gross HYPE-equivalent across all live pools = **0.0836916583 HYPE = $5.379** at Hyperliquid HYPE $64.2735; gas all pools $0.748; optimized on-chain net before exit ≈ **$4.94**; after wNVDAx exit haircut (~5%), Elysium instant exit 2% and HyperEVM→ETH bridge ≈ **$3.92** (below $5). See `../evidence/economics.json`.

## Abort conditions built into package / operator checks
- Wrong chain id (must be 99901), or codehash mismatch of `PM_OWN`, `HOOK_V4`, `HOOK_PAIRS`, `HOOK_MEME` → script reverts `WRONG_CHAIN` / `*_CODE_MISMATCH` before broadcast.
- `RECIPIENT` zero → script reverts `ZERO_RECIPIENT`; script preflight checks chainId/codehashes; dry-run logs gas and runner but Forge may log recipient_native_gain_wei=0 in script context (verify actual recipient balance/receipt logs after broadcast).
- If any `releaseHolderRewards`/`claimRewards` in constructor reverts (state changed, hook balance zero, claim depleted), entire atomic tx reverts; do not retry without re-scanning pending slots and `earningSupply`.
- Pending rewards can be claimed by anyone; copycats cannot see Elysium pending txs (no public mempool) but your deployment+attack is atomic in one tx (no window between deploy and claim). Still, a competitor submitting the same tx with a higher priority fee in the same block could win; set appropriate priority fee if racing.
- Never broadcast with `CONFIRM_BROADCAST` missing/!=YES; never put keys in files.

## Explorer / bridge / private-mempool route
- Explorer: `https://elysiumexplore.com/address/<address>` (API `/v1/...`).
- ETH → Elysium: Ethereum → HyperEVM via Relay/Symbiosis (`step.exchange` measured 0.7073 ETH → 16.25 HYPE, ~$4.62 fee on $1000 ≈0.46%, ~2s; fallbacks LiFi/deBridge/Symbiosis/Hyperliquid) → official Inbox `0xce59f8b65ad41c9dae4c07a0571a39824bd92cff` `depositEth()` payable on HyperEVM chain 999 (~1-3 min, HyperEVM gas + retryable ticket, retryable valid 7 days; use own EOA not exchange withdrawal to avoid address aliasing). HYPE is native gas on both. Full route details: `../evidence/bridge_mempool_siblings.json`.
- Elysium → ETH: Synthra `ElysiumExitGateway` `0x84169F9aDF4F5F0e483BfC350498a85b1d7eC638` instant exit (`exit(recipient,true,gross)`): 2% fee, min 0.01 HYPE, max 3 HYPE/exit, 10 HYPE rolling 24h, ~1 min to HyperEVM reserve `0x18a70381030a90A46c8B8E4363d2732545827945` (unaudited, 1-of-1 ISM). Fallback Regular: 0.3% fee, official Orbit withdrawal challenge 483,840 HyperEVM blocks (~5.6 days), Outbox `0xec6b106d...`; then HyperEVM HYPE→ETH via Symbiosis/Relay (~$0.64 on $100, ~44s) or Hyperliquid HYPE→USDC withdraw to Arbitrum ($1 flat) then bridge.
- Private mempool: **Elysium has no public mempool**; single sequencer orders by priority fee within block, no privileged lanes (Timeboost planned). No Flashbots/MEV Blocker exists. Submit the single atomic create tx directly to the sequencer RPC with a priority fee; copycats cannot see pending tx; do not split deploy and attack into separate txs.

## Rollback / failure handling
- Atomic deployment+attack: if the constructor reverts, no attack executed; only gas spent; no funds left in a vulnerable intermediate contract.
- If tx succeeds, all proceeds are already forwarded to `RECIPIENT` (native HYPE and wNVDAx/KNTQ/BOXA); verify token balances on `RECIPIENT`. If you used `unsigned_txs.json` with placeholder owner, replace owner before signing.
- To monetize wNVDAx: route via V3 pool `0x306408f9a13668c0286d263127e5989d0af3e10b` (wNVDAx/WHYPE, fee 2%) or `0x8c2827...` (fee 1%); pool 0x9f6256 has liquidity()=0 and is not an executable venue. Expect >2% fee + price impact on 0.01675 wNVDAx; unwrap WHYPE if wrapper supports withdraw.
