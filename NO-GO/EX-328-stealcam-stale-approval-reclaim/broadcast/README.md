# EX-328 Stealcam stale-approval reclaim — broadcast package (NO-GO; guarded reproduction)

**Verdict: NO-GO (`no_go`)**. `steal(id)` writes `_ownerOf[id]` directly without clearing
`getApproved[id]` or updating `_balanceOf`, so an owner who pre-approves an alt keeps a stale
per-token approval after a buyer pays `steal()`, and the alt can reclaim the NFT with
`transferFrom(buyer, alt, id)` (Solmate unchecked balance underflow). This is **not** permissionless:
the seller must already own the token and a **victim buyer** must call `steal()` in a later tx.
No live stale approval exists at pin, the last `Stolen` event was ~325 days before pin, and
self-steal loses 0.0065549971 ETH (~$10.07). Expected net now = **$0.00**; even a fresh attacker who
acquires token 19280 at the current min and gets a min-price victim nets only ~$9.04 after gas/bridge.

## Live addresses / state (Arbitrum One, chain id 42161, pin block 537939499)
- Stealcam: `0x2F60c9Cee6450a8090E17a79E3dd2615a1c419EB` (7,404 B, keccak
  `0xc960c218ffa0294154c843ab5aa2026ae3c1862c509f0c133a25ad70f2d205e4`)
- Owner: `0x1d97d5c7d68e03bae6fbb1ec6e5887d6eaaaaa7d`; contract ETH balance
  `22548970597314995` wei (0.02254897 ETH, owner-withdrawable only)
- Token 19280: owner `0xb146a64D0650A195dBFf4aF35e0753A2400a4F83`, creator
  `0x91eD722E42D3BF37786cE3F583fa8F26caf7B213`, `previousStealPrice = 109181765377272086` wei,
  `getApproved = 0`, `balanceOf(owner) = 0`
- Token 39802: only historical `Approval` event; `getApproved(39802) = 0` at pin
- Min `steal(19280)` payment: `121099941914999294` wei = $186.13 at ETH/USD $1536.98
- Explorer: https://arbiscan.io/address/0x2F60c9Cee6450a8090E17a79E3dd2615a1c419EB

## Files
- `script/StealcamTrap.s.sol` — Foundry script. Dry-run prints preflight and aborts cleanly when the
  sender is not the token owner. Only broadcasts `approve(alt, tokenId)` in broadcast mode.
- `foundry.toml` / `remappings.txt` — solc 0.8.26, forge-std vendored under `lib/` (unlisted).
- `run.sh` — chain/code-size/owner preflight; default dry-run simulation; explicit `--broadcast`
  path. Optional `FORK_BLOCK` for dry-run.
- `submit.sh` — refuses broadcast unless `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX328_NO_GO`,
  `PRIVATE_KEY`, and `RPC_URL` are set.
- `unsigned_txs.json` — unsigned templates for approve / victim steal / alt `transferFrom`.

## Exact commands (env names only; never put keys in files)
```bash
cd execution-campaign/reports/EX-328-stealcam-stale-approval-reclaim/broadcast
export RPC_URL="https://arb1.arbitrum.io/rpc"          # or your trusted/private RPC
export PRIVATE_KEY="<your key from env>"               # only needed for script; never echo
bash run.sh --dry-run                                  # default simulation; no broadcast
# Broadcast is NOT recommended (NO-GO). It is gated:
# CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX328_NO_GO bash submit.sh --broadcast
```
Env names: `RPC_URL`, `PRIVATE_KEY`, `TOKEN_ID` (default 19280), `ALT_ADDRESS` (default sender),
`DRY_RUN_ONLY`, `FORK_BLOCK`, `CONFIRM_BROADCAST`.

## Expected dry-run output
Preflight line: `chain=42161 code_bytes=7404 tokenId=19280 owner=0xb146... previousStealPriceWei=109181765377272086 getApproved=0x000...`.
Script logs `PREFLIGHT_ABORT: sender is NOT the current token owner`, `EX-328 verdict NO-GO ...`,
`No transaction broadcast.` and exits 0 in dry-run. If run by the current owner, dry-run simulates
`approve(alt,19280)` only; it never calls `steal()` and never sends ETH.

## Abort conditions
- chain id != 42161; Stealcam code size != 7404; `ownerOf(19280) != sender` (outside dry-run);
  `ALT_ADDRESS == 0`; unexpected existing approval; missing `CONFIRM_BROADCAST` in broadcast mode;
  missing key/RPC; any RPC/decode failure. The script has no buyer/victim control and cannot force
  `steal()`.

## Private mempool / ordering
- Arbitrum One is a centralized-sequencer Nitro L2 with **no public pending-tx mempool**; no
  documented Flashbots-Protect/MEV-Blocker builder relay for this app. Submit through a trusted RPC
  or your own node; ordering is sequencer priority/FCFS.
- Mitigation / copycat analysis: this is a **victim-dependent** two-party trap. The seller's
  `approve(alt,id)` is public state (`getApproved`); an informed buyer can inspect it and refuse to
  steal. A copycat cannot redirect the stale approval to their own address (getApproved is a fixed
  alt). The buyer's `steal()` tx is a separate transaction; a searcher cannot profit by front-running
  it (copying the steal makes the victim tx revert on stale value and leaves the searcher holding
  the NFT). No atomic bundle exists for the full path.

## Rollback / exit plan
- If the seller approves alt and no buyer acts, no ETH is lost at that step; the token remains
  owned by the seller and the seller can clear the approval with `approve(0, tokenId)` or transfer.
- If a buyer calls `steal()` and the alt does not immediately call `transferFrom`, the buyer owns
  the NFT (and the seller has received ETH). Alt must call `transferFrom(buyer, alt, tokenId)`
  promptly; this relies on the stale approval remaining set.
- If broadcast dries up/reverts: no state change. Never send ETH to `steal()` yourself: self-steal
  loses 0.0065549971 ETH (~$10.07) before gas and is fork-proven negative EV.

## Cross-chain / treasury note
Profit asset is native ETH on Arbitrum. ETH → Arbitrum funding via Across (live quote 0.122 ETH:
fee `16030861181791` wei, fill ~2 s, minDeposit ~0.000325 ETH) or canonical Arbitrum bridge (7-day
withdrawal fallback). Arbitrum → Ethereum profit repatriation via Across (0.0059 ETH: fee
`13272820242371` wei, fill ~6 s) or canonical bridge/CEX fallback. Gas token is ETH on Arbitrum.
