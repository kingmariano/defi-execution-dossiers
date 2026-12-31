# EX-406 — Loreum Chamber 1.3.0 one-block board takeover + weak `CHAMBER_ID` upgrade drain — guarded broadcast package (Ethereum mainnet, chain id 1)

**Verdict context: NO-GO (`no_go`)** — the exploit is live and fork-proven at fresh pin **26741652** (`VERSION()=1.3.0`, one-block `SEATING_DELAY=1`), but:
1. LORE has **no DEX/AMM pool, no price, no bid, no bridge market** at pin (24 UniswapV2/Sushi/Shiba/UniswapV3 getPair/getPool calls = 0; Dexscreener pairs=null; GeckoTerminal 404; DefiLlama coins empty); realizable value of the 369,999.999999999999999995 LORE token gain is **$0**.
2. The required working capital **1 LORE + 1 wei** (minimum strictly > incumbent 1e21 shares) cannot be acquired permissionlessly atomically: no DEX pair, and all 8 tested lenders/routers (Aave V2/V3, Balancer V2, Morpho, Maker DssFlash, Uni V2/V3 routers) hold 0 LORE. It requires an existing holder/OTC transaction (not permissionless).
3. All-in ETH outlay is ~$82.86 (0.05 ETH NFT mint + gas; $79.39 at live low priority) and the only token received is illiquid; executing realises **−$82.86** if marked at observable exit $0.

This package is a complete, guarded, fork-tested audit/reproduction harness. **Do not broadcast for profit**.

## Files

- `script/Ex406LoreumTakeover.s.sol` — Foundry script with two mandatory phases (`EX406_PHASE=phase1|phase2`). Reads `PRIVATE_KEY` from env only via `vm.envUint`, uses `vm.startBroadcast(pk)`, preflight aborts on changed VERSION/paused/quorum/asset/victim allowance/balance, and supports keyless read-only preflight (`EX406_PREFLIGHT_ONLY=1`).
- `test/Ex406Fork.t.sol` — fork test at pin 26741652: exact-minimum-capital exploit (1 LORE+1 wei, shares 1e21+1000), exact-1-LORE negative control (not top seat), non-director revert control. Uses `FORK_URL` env or default public RPC.
- `run.sh` — guarded wrapper: chain-id 1 check, live preflight reads, dry-run default, optional `--fork-sim`, broadcast requires `CONFIRM_BROADCAST=YES_BROADCAST_EX406`.
- `submit.sh` — broadcast-only wrapper requiring `CONFIRM_BROADCAST=YES_BROADCAST_EX406` and `PRIVATE_KEY` in env.
- `unsigned_tx.json` — unsigned phase1/phase2 transaction templates (no key, nonce or signature).
- `foundry.toml` + vendored `lib/forge-std/` (vendored, not listed in `verdict.files`).

## Addresses / explorer links (Ethereum mainnet)

- LORE token: `0x7756D245527F5f8925A537be509BF54feb2FdC99` — https://etherscan.io/address/0x7756D245527F5f8925A537be509BF54feb2FdC99
- LoreumNFT: `0xB99DEdbDe082B8Be86f06449f2fC7b9FED044E15` — https://etherscan.io/address/0xB99DEdbDe082B8Be86f06449f2fC7b9FED044E15
- Chamber proxy (Treasury A, `aLORE`): `0xe716690d6Ee06e83944B6eECE5ED7888c9dC692E` — https://etherscan.io/address/0xe716690d6Ee06e83944B6eECE5ED7888c9dC692E
- Chamber implementation 1.3.0: `0x49479286057636c820b6bEBcc048c17A79C59DB4` — https://etherscan.io/address/0x49479286057636c820b6bEBcc048c17A79C59DB4
- ProxyAdmin: `0x0a1595AD586a8E9A5031f12a3232D0A1F927d349` — https://etherscan.io/address/0x0a1595AD586a8E9A5031f12a3232D0A1F927d349
- Victim allowance holder: `0xE6fB99a9977E92d0608a7DD74795a7EFfb455611` — https://etherscan.io/address/0xE6fB99a9977E92d0608a7DD74795a7EFfb455611
- Team Safe (LORE/Factory owner): `0x5d45A213B2B6259F0b3c116a8907B56AB5E22095` — https://etherscan.io/address/0x5d45A213B2B6259F0b3c116a8907B56AB5E22095

## Environment variables (names only; never store values in this package)

`RPC_URL` (required; Ethereum mainnet chain id 1), `PRIVATE_KEY` (required only for broadcast/sender simulation; exported locally, never written to disk), `EX406_PHASE` (`phase1` or `phase2`; CLI `--phase 1|2` sets it), `CONFIRM_BROADCAST=YES_BROADCAST_EX406` (mandatory with `--broadcast`), `FORK_URL` (optional for `--fork-sim`; default public RPC).

## Exact commands (run from this `broadcast/` directory)

```bash
# 1) READ-ONLY PREFLIGHT + DRY-RUN (default; no key needed)
export RPC_URL="https://eth.drpc.org"   # or your own Ethereum mainnet RPC (never commit a key-bearing URL)
export EX406_PHASE=phase1
./run.sh --dry-run
export EX406_PHASE=phase2
./run.sh --dry-run

# 2) LOCAL FORK SIMULATION (no signing/broadcast; pins block 26741652; uses modeled SAFE whale for LORE only)
export FORK_URL="https://eth-mainnet.public.blastapi.io"
./run.sh --fork-sim

# 3) OPTIONAL SENDER SIMULATION WITHOUT BROADCAST (key stays local env only)
export PRIVATE_KEY="0x..."   # local only
export EX406_PHASE=phase1
./run.sh --dry-run

# 4) BROADCAST — explicit confirmation required; TWO PHASES IN SEPARATE BLOCKS
export RPC_URL="REDACTED"   # private submission route, see below
export PRIVATE_KEY="0x..."                   # export locally only
export CONFIRM_BROADCAST="YES_BROADCAST_EX406"
export EX406_PHASE=phase1
./run.sh --broadcast
# WAIT >= 1 BLOCK (12s; require getSeatedAt(tokenId) <= current block)
export EX406_PHASE=phase2
./run.sh --broadcast
# or: EX406_PHASE=phase1 ./submit.sh  then  EX406_PHASE=phase2 ./submit.sh
```

## Preflight checks / expected output / abort conditions

- Chain id must be `1`; Chamber `VERSION()` must be `0x312e332e30...` (`"1.3.0"`); `paused() == false`; `getQuorum() == 1`; `asset() == LORE`; `nft() == LoreumNFT`.
- Vault `LORE.balanceOf(Chamber) >= 1e18`; victim `LORE.balanceOf` > 0 and `allowance(victim, Chamber) >= victim balance` (live: max uint256).
- Phase 1: attacker must ALREADY hold >= `1000000000000000001` wei LORE (1 LORE + 1 wei) and no Chamber shares; attacker needs >= 0.05 ETH + gas if minting tokenId (live totalSupply 70, next tokenId 71). Expected log: `shares=1000000000000000001000`, `seatedAt = phase1 block + 1`, `top(1)[0] == tokenId`.
- Phase 2: attacker must own the NFT tokenId, `getSeatedAt(tokenId) != 0` and `block.number >= seatedAt`, and tokenId must still be `getTop(1)[0]`. Expected after execute: `LORE.balanceOf(Chamber)==0`, `LORE.balanceOf(victim)==0`, attacker LORE balance = `2e18 + 1 + 369998999999999999999995` = `370000999999999999999996` (including returned deposit).
- Abort immediately if any state above changed; never run phase2 in the same block as phase1 (seat not mature).
- **No LORE/ETH exit**: after phase2 the attacker holds 370,000.999... LORE; on-chain exit liquidity is $0. Do not broadcast unless you have a verified off-chain OTC buyer and accept the holder/liquidity/legal risks.

## Private mempool / ordering route

Ethereum mainnet has public mempool front-running risk. Use **Flashbots Protect** RPC `REDACTED` (or MEV Blocker `https://rpc.mevblocker.io`) with the signed transaction submitted directly via `forge script --broadcast --rpc-url "$RPC_URL"` (no bundle required for phase1; phase2 upgrade+drain is atomic per tx if combine? Phase2 deploy/submit/execute are separate txs: flashbots private RPC hides them from public mempool but a builder could see; mitigation: submit phase2 txs via Flashbots Protect, keep priority fee appropriate, and execute immediately after seat maturity; phase1 is harmless except gas; copycat could try to outbid/mint tokenId? TokenId sequence: publicMint increments totalSupply; a front-runner could mint tokenId 71 before phase1, but phase1 uses `tokenOfOwnerByIndex` so still works; they could copy phase1 deposit/delegate only if they hold LORE, which is the blocker). No public mempool is required; use private RPC.

## Rollback / exit plan

- Phase1 partial failure: inspect receipt/state. If NFT minted but deposit/delegate failed, attacker owns NFT tokenId; run phase1 again only after verifying `Chamber.balanceOf(attacker)==0`; if shares already deposited but not delegated, call `delegate(tokenId, shares)` manually; if delegated, proceed to phase2 next block.
- Phase2 partial failure: if `submitTransaction` landed but `executeTransaction` failed, read `getTransactionCount()-1` and retry `executeTransaction(tokenId, nonce, upgradeCall)` with same calldata (stored for ProxyAdmin, but pass original calldata); if seat displaced, re-delegate or abort. If upgrade succeeds but drain call fails, malicious impl is installed; do not attempt further unless inspected; attacker's LORE deposit may be stuck in vault, loss bounded to ~1 LORE (illiquid, acquisition cost) + 0.05 ETH mint + gas.
- Worst-case loss: 0.05 ETH mint + ~2.2M gas (~$4.42 conservative 1 gwei priority; ~$0.96 live priority at pin baseFee 0.275 gwei) + 1 LORE+1 wei working capital (must be sourced OTC; no observable USD price, mark $0) = **$79.4–$82.9 ETH outlay**; no ETH profit from LORE exit on-chain.

## Cross-chain / funding

Target chain is Ethereum mainnet (the treasury chain): no bridge needed; gas token is native ETH from treasury. LORE cannot be bridged/sold because no DEX pair/bridge market exists; realizable value $0.

## Evidence

See `../evidence/` (`raw_live_state.json`, `code_hash_comparison.json`, `lender_and_log_checks.json`, `market_prices_and_pairs.json`, `fork_test.log`, `fresh_result.txt`, `control_1lore.txt`, `control_nondirector.txt`, `calculations.json`).
