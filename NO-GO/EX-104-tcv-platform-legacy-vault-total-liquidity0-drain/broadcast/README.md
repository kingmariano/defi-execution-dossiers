# EX-104 — TCV Platform legacy vault `totalLiquidity0=0` drain — guarded broadcast package

**Verdict context: NO-GO (`no_go`)** — the bug is live and fork-proven, but all-in extractable value is only **~$1.93 gross / ~$1.72 net now** (after gas/L1/bridge/funding), below the $5 GO floor. Package is complete and guarded for audit/reproduction.

## What the path does (Arbitrum One, chain id 42161)

Three legacy vaults from factory `0xCa2396933E02Fb7636126a914aE5f5512ab31077` still use legacy router `0xb02f47f326586a78c0a4b77762a068adF1aE12aD` and have `totalLiquidity0() == 0` after beacon `0x235f6b14AEea4cE81D382b8cFb48db9bC1F9A8c3` upgraded implementation to `0xCDD7dc1f4971E293ffdCDCD32125Bb95436806be`:

| id | vault | tokens | pre-existing assets @536384515 | seed needed (temporary) | fork net profit (returned) |
|---|---|---|---|---|---|
| 0 | `0xC0CD6C42Ab4535E012Ffa9BC98469073b20eC450` | ARB/USDC | 0.686348644091389021 ARB + 141327 USDC units | 0.01 ARB + 2059 USDC units | 0.686348644091389019 ARB + 141326 USDC units |
| 2 | `0x4491DBE73BCdabda37e7af060C5cA88A440aAc51` | WETH/ARB | 48194589437054 WETH wei + 2210777883610011196 ARB wei | desired 0.001 WETH + 1 ARB (uses 21799833350221 wei WETH + 1 ARB) | 48194589437053 WETH wei + 2210777883610011195 ARB wei |
| 4 | `0xDE28B7760bded7A8F3807e71A735Ed0eea6BAC59` | WBTC/WETH | 130 WBTC sats + 874380934911810 WETH wei | 148 WBTC sats + desired 0.001 WETH (uses 995449064361137 wei WETH) | 130 WBTC sats + 874380934911810 WETH wei |

Path: attacker approves `token0`/`token1` to legacy router, calls `addLiquidity((seed0,seed1,0,0,0,vault,recipient,0x0))`; because `totalLiquidity0 == 0`, the new implementation sets `totalLiquidity0 = current[attacker]`; attacker then calls `removeLiquidity((current,0,0,vault,attacker,0x0,false))`, burning 100% of the position liquidity and receiving all vault assets. Seed is returned inside the payout; net profit = pre-existing vault assets (modulo 1–2 wei rounding). Direct vault `mint()` is router-gated (`NR`); the seven v2 vaults have nonzero `totalLiquidity0` and use router `0x79A5ff6f838aBf6C1a54170242A53a733EfCB47a` (negative controls in fork test).

## Files

- `script/Ex104Exploit.s.sol` — Foundry script; reads `PRIVATE_KEY` from env only, uses `vm.startBroadcast`, preflight aborts on changed router/nonzero `totalLiquidity0`/zero NFT/zero assets/insufficient seed, supports `EX104_VAULT=all|0|2|4`.
- `test/Ex104Fork.t.sol` — fork test at pinned block 536384515 with `vm.prank`/whale seed tokens; positive all-three drain and negative controls (non-router `mint` reverts `NR`; v2 vault has nonzero `totalLiquidity0` and different router); no real key.
- `run.sh` — guarded wrapper: chain-id 42161 check, live preflight reads, dry-run default, confirmation env gate, sender balance checks, broadcast via supplied `RPC_URL`.
- `submit.sh` — broadcast-only wrapper requiring `CONFIRM_BROADCAST=YES_BROADCAST_EX104`.
- `unsigned_tx.json` — unsigned calldata/transaction template (no keys/nonces).
- `foundry.toml` + vendored `lib/forge-std/` (not part of verdict `files` list).

## Addresses and explorer links

- Factory: `0xCa2396933E02Fb7636126a914aE5f5512ab31077` — https://arbiscan.io/address/0xCa2396933E02Fb7636126a914aE5f5512ab31077
- Beacon: `0x235f6b14AEea4cE81D382b8cFb48db9bC1F9A8c3` — https://arbiscan.io/address/0x235f6b14AEea4cE81D382b8cFb48db9bC1F9A8c3
- Implementation: `0xCDD7dc1f4971E293ffdCDCD32125Bb95436806be` — https://arbiscan.io/address/0xCDD7dc1f4971E293ffdCDCD32125Bb95436806be
- Legacy router: `0xb02f47f326586a78c0a4b77762a068adF1aE12aD` — https://arbiscan.io/address/0xb02f47f326586a78c0a4b77762a068adF1aE12aD
- Vaults: `0xC0CD6C42Ab4535E012Ffa9BC98469073b20eC450`, `0x4491DBE73BCdabda37e7af060C5cA88A440aAc51`, `0xDE28B7760bded7A8F3807e71A735Ed0eea6BAC59` (all `https://arbiscan.io/address/<addr>`)
- Tokens: WETH `0x82aF49447D8a07e3bd95BD0d56f35241523fBab1`, ARB `0x912CE59144191C1204E64559FE8253a0e49E6548`, WBTC `0x2f2a2543B76A4166549F7aaB2e75Bef0aefC5B0f`, USDC `0xaf88d065e77c8cC2239327C5EDb3A432268e5831`.

## Environment variables (names only)

`RPC_URL` (required; chain id 42161), `PRIVATE_KEY` (required only for `--broadcast`; optional for dry-run simulation; never stored in package), `CONFIRM_BROADCAST=YES_BROADCAST_EX104`, `EX104_VAULT` (`all` default, or `0`/`2`/`4`), `FORK_URL` (optional for `--fork-sim`). Never put a real key or key-bearing RPC URL in any file.

## Exact commands

Run from this `broadcast/` directory:

```bash
# 1) READ-ONLY PREFLIGHT + DRY-RUN (default, no key needed)
export RPC_URL="https://arbitrum.drpc.org"   # or your own Arbitrum One RPC
./run.sh --dry-run

# 2) OPTIONAL local fork test (no signing/broadcast; fixes pin 536384515)
./run.sh --fork-sim

# 3) DRY-RUN forge simulation from sender (no --broadcast sent)
export PRIVATE_KEY="0x..."   # export locally only
./run.sh --dry-run

# 4) BROADCAST (only after reviewing preflight; explicit confirmation required)
export RPC_URL="https://arbitrum.drpc.org"   # direct sequencer RPC; see private route below
export PRIVATE_KEY="0x..."                   # exported locally; never written to disk
export CONFIRM_BROADCAST="YES_BROADCAST_EX104"
export EX104_VAULT="all"
./run.sh --broadcast
# or: ./submit.sh
```

### Private mempool / ordering route

Arbitrum One has a centralized sequencer and **no public gossip mempool**; there is no canonical Flashbots Protect relay on Arbitrum. Transactions submitted to the sequencer RPC (`https://arb1.arbitrum.io/rpc` or a private provider endpoint such as dRPC/QuickNode/Alchemy) are ordered FIFO by the sequencer and are not broadcast to a public mempool, but the sequencer/RPC provider sees pending txs. Mitigations: (a) submit via your own/private RPC endpoint, not a shared public endpoint; (b) the two calls per vault can be made atomic within one transaction by a helper contract (recording a keeper/copycat cannot insert between `addLiquidity` and `removeLiquidity`); (c) on `--slow` each tx is awaited serially. A copycat who sees the first tx after inclusion could call `addLiquidity` (now `totalLiquidity0 != 0`) and burn their own pro-rata share, diluting the attacker's rescue — atomic batching is the safe mitigation, otherwise land the `removeLiquidity` tx immediately after `addLiquidity` with high priority fee. No canonical private relay exists here (UNVERIFIED third-party protected endpoints require accounts/keys).

## Preflight checks / expected output / abort conditions

- `cast chain-id` must equal 42161.
- For each vault: `router() == 0xb02f...12aD`, `totalLiquidity0() == 0`, `totalLiquidityNFT() > 0`, and `getVaultAmounts()` nonzero. Any change aborts.
- Sender must hold at least 0.001001 WETH, 1.01 ARB, 148 sats WBTC, 2059 USDC units (seed floats are returned in the same vault cycle) and enough ETH for gas (~1.2M gas per vault at ~0.02–0.03 gwei; ~$0.05–0.15 total plus L1 data fee).
- Expected script logs: `pre-existing assets` matching table above; `seeded current/totalLiquidity0` equal (2059, 21799833350221, 148); `vault assets after drain` `(0, 0)`.
- Abort immediately if any vault `totalLiquidity0 != 0` or `totalLiquidityNFT == 0` (already swept by another actor).
- Rollback/exit: if `addLiquidity` lands but `removeLiquidity` fails, the attacker holds `vault.current(attacker)` shares; retry `removeLiquidity(current,...)` (current is unchanged until burned). If another actor mints in between, `totalLiquidity0` becomes nonzero and the attacker can still burn their `current` pro-rata share; remaining value is lost to the interloper. If seed tokens cannot be acquired or gas spikes, skip — max profit is <$5.

## Evidence

- `../evidence/live_state.json` — pinned block 536384515 (hash `0x1e3b944e5929fef165f4e7d7370440f126d12b73e511c654df880c551666d771`), code hashes, all 10 factory vaults.
- `../evidence/fork_test.log` — forge fork test at pinned block (all 3 vaults drained + negative controls).
- `../evidence/valuation_live.json`, `exit_liquidity.json`, `bridge_quotes.json`, `flashloan_lender_reads.json`, `calculations.json`.
