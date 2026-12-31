# EX-363 MarkIt — Base — NO-GO audit/broadcast package

**Verdict: NO-GO (`no_go`)** · confidence HIGH · fresh pinned Base block **77063942** (`0xe47e650af716ef7ef9da8e3627599883fed5586ed6513ad16928103f424c1709`, 2026-12-30T03:59:24Z) · dossier pin 76444485.

The LpVault bug is live, but the only trigger is **owner-only**: `LpVault.resolveAndCollect(0x7eE7..., outcome)` by vault owner EOA `0x3161B79244ca5E128EbfaAE7F4a0B56D35900884`. Market `0x7eE717a18900f7785a81BA7b65Ab0B8e3850292F` is still `Open` (`state=2`) with `4,407,333,959` micro-USDC, req #8 owes `4,035,009,580`, and `queueHead=8`. An unprivileged account cannot resolve, collect, or skip the queue. **Do not deposit/broadcast; capital would be locked 4 days and then indefinitely await owner action.**

## Addresses (Base mainnet, chain id 8453)

| Role | Address |
|---|---|
| LpVault (9,802 B, keccak `0xde9121...`) | `0x86F5f2753dAB9a97CCAE9b6F4480eE07cad257d6` |
| MarketFactory (21,776 B, keccak `0x2a9ba6...`) | `0xB86d5c873daaD15817b424f6d55d7641DAbb00E9` |
| Stale active MarketEngine (11,413 B, state=2) | `0x7eE717a18900f7785a81BA7b65Ab0B8e3850292F` |
| USDC (6 dec) | `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` |
| Vault owner EOA (only trigger) | `0x3161B79244ca5E128EbfaAE7F4a0B56D35900884` |
| ProtocolTreasury (not used by exploit) | `0xd2B2B53fAA19F0edb5e65DF243EE6A00DBA872FF` |

Explorer: `https://basescan.org/address/0x86F5f2753dAB9a97CCAE9b6F4480eE07cad257d6` · `https://basescan.org/address/0x7eE717a18900f7785a81BA7b65Ab0B8e3850292F`

## Files

- `run.sh` — default DRY-RUN preflight: chain id 8453, code sizes (vault 9802, factory 21776, market 11413), owner, blocked state; prints NO-GO and exits 0; refuses any deposit/transaction while blocked. `--broadcast` requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX363_NO_GO`, then still refuses (exit 2).
- `submit.sh` — broadcast wrapper; always refuses under NO-GO.
- `script/MarkItQueueDemo.s.sol` — Foundry preflight/demo; reads state, logs NO-GO; no broadcast while blocked; guarded `PRIVATE_KEY` template path exists only behind explicit env and reverts/reduces to no-op under NO-GO.
- `test/MarkItForkFresh.t.sol` — deployed-code fork suite at pin 77063942: pinned state assertions, attacker-cannot-resolve negative control, owner-pranked full exploit (profit = residual 374.881583 USDC), 1,000-run fuzz.
- `tx_unsigned.json` — illustrative unsigned calldata templates (deposit, 5 requests, blocked owner trigger).
- `foundry.toml`, `lib/forge-std/` — Foundry config; vendored forge-std (unlisted in verdict.files).

## Exact commands

```bash
cd execution-campaign/reports/EX-363-markit-queue-snapshot-inflation/broadcast
export RPC_URL="https://base-rpc.publicnode.com"     # or your Base RPC (env only)
./run.sh                                              # DRY-RUN preflight; expected NO-GO output; sends nothing
# Fork proof at fresh pin:
forge test --fork-url "$RPC_URL" --fork-block-number 77063942 -vv
# Fuzz:
forge test --fork-url "$RPC_URL" --fork-block-number 77063942 --match-test testFuzz_queueClaimInflation --fuzz-runs 1000 -vv
```

If a future state change or new bug is audited, broadcast would require `PRIVATE_KEY` and `RPC_URL` from env plus explicit confirmation; do **not** broadcast now.

## Expected output (dry-run)

`PREFLIGHT chain=8453 vault=0x86F5...57d6 state=2 queueHead=8 queueLen=9 nav=4409891163` then `VERDICT NO-GO: stale market 0x7eE7 Open; req8 queued; resolveAndCollect is onlyOwner (0x3161...). No permissionless trigger exists. Refusing deposit/broadcast.` and `DRY-RUN preflight OK; no transaction signed or broadcast.`

Fork output: 3 deterministic tests PASS and fuzz 1000 runs PASS (`../evidence/fork_fresh.log`, `../evidence/fork_fresh_fuzz.log`). Exploit under owner prank: deposit 2,500 USDC, 5 requests owe 2,965.911600 USDC; owner `resolveAndCollect` pays req8 4,035.009580 then attacker 2,874.881583; profit 374.881583 USDC; remaining 1,809.641e18 shares backed by 0 NAV.

## Abort conditions

- chain id != 8453; vault/factory/market code size or owner changed; `market.state()!=2` or `queueHead!=8` or `withdrawalQueueLength!=9` or `engineUsdc==0` -> state changed, re-audit (do not assume exploit still valid).
- `CONFIRM_BROADCAST` missing or not exact; missing RPC/key; any attempt to broadcast while owner trigger absent is refused.
- Do not deposit if owner has not resolved: 4-day holding period + indefinite queue + no cancel = locked capital.

## Private mempool / ordering

Base has no canonical Flashbots Protect/MEV Blocker endpoint (those are Ethereum mainnet); Base uses a centralized sequencer with first-come-first-served ordering. If a future re-audit yields a permissionless path, submit via a private/own RPC (bloXroute Base endpoint or direct sequencer/own node), keep the sequence atomic where possible, and use tight slippage. For the primary path, requests are `msg.sender`-bound and FIFO behind req8, so copycats cannot steal the deposit/claims; the secondary `placeBet` path could be front-run only when the owner's `resolveAndCollect` becomes visible.

## Rollback / exit plan

Nothing is broadcast under NO-GO; worst-case cost of dry-run is zero. If someone nonetheless deposited: funds are locked in the queue until the owner resolves; no `cancelWithdrawal` exists. If owner resolves, req8 is paid first, then attacker's requests FIFO; `processQueue` is permissionless after the owner's resolve/collect removes the active market (MAX_QUEUE_ITERATIONS=50; extra calls handle >49 requests). If owner calls `emergencyRemoveMarket` instead, NAV is written down to float (~2.56 USDC) and queued claims are short-paid; attacker loses most/all deposit. Do not attempt to recover by broadcasting further transactions.

## Cross-chain funding (for completeness; NO-GO)

ETH treasury → Base: Relay live quote Ethereum USDC→Base USDC 2,500 USDC → 2,499.729255 (fee $0.27, ~1 s); fallback official Base bridge (7-day challenge) or Circle CCTP (Base domain 6). Base→Ethereum: Relay Base USDC→Ethereum ETH 2,500 USDC → 1.616380 ETH (~$2,492; impact $6.81, ~4 s), or USDC→USDC 2,499.582003 (impact $0.42) then swap. Base gas 0.006 gwei (base fee 5,000,000 wei), six txs ~$0.01 L2 + ~$0.02 L1 data fee. These costs are only relevant if an owner trigger exists; max net then ≈$367.75.
