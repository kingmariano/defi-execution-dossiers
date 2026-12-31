# EX-417 — World Mobile Token legacy Base testnet-clock drain — Base (chain id 8453)

**Guarded broadcast package (NO-GO economics; read `../REPORT.md` first).**
Default mode is a read-only local fork simulation. Broadcast requires `--broadcast`
AND `CONFIRM_BROADCAST=YES` AND `PRIVATE_KEY` in env. Keys are never printed or stored.

## Target / addresses (fresh pin block 77432197, 2026-12-31T00:26:55Z)

- `WMTStakingContractTestnet`: `0x82cD8918aeB4FbCF859A0aBF18D9384DD3EFF429`
  (8,651 B, runtime keccak `0xff935934b30ef2d2ef7b37f5642b681ad1026d8799bb5dfdf968e70b8a2d0622`)
- WMTX token: `0x3e31966d4f81C72D2a55310A6365A56A4393E98D` (6 decimals; 13,854 B,
  keccak `0x97a923a5593da15eb8c3e316b40b96efedc8ce27225c4d613c4248d5501b0983`)
- Contract excess at pin: **5,492,368 base units = 5.492368 WMTX** (~$0.0823 at $0.014988/WMTX).
  `totalStake = 0`, `paused = false`, `stakingDeadline = 0`, `owner = 0x28aE...bd7DF`.
- Attack: approve 10,784,247 base units (10.784247 WMTX), `stake(10,784,247)`,
  `addSomeDays(2971)` (advance simulated clock to 99 complete months), `unstake()`.
  `unstake()` pays 10,784,247 principal + 5,492,368 reward = 16,276,615 base units; contract -> 0.

## Files

- `script/WorldMobileDrain.s.sol` — Foundry script. Preflight checks chain id, runtime
  code size/hashes, paused/deadline/totalStake, excess balance == 5,492,368. Live branch
  uses `vm.startBroadcast(PRIVATE_KEY)`; dry-run uses local prank + model funding (`vm.store`
  of 12 WMTX, simulation only) so no key or real WMTX is needed.
- `test/WorldMobileFreshFork.t.sol` — fresh fork evidence: pinned-state assertions, drain
  with model funding, negative controls (no clock advance => zero reward; unstake without
  stake reverts), and a Morpho Blue 0-fee WMTX flashloan proof.
- `run.sh` — default `--dry-run`; `--broadcast` guarded by `CONFIRM_BROADCAST=YES` + `PRIVATE_KEY`.
- `submit.sh` — guarded broadcast wrapper.
- `unsigned_txs.json` — unsigned reference 4-step EOA calldata at pin 77432197.
- `lib/forge-std/` — vendored Foundry test/script library (not authored; excluded from verdict.files).

## Commands (copy-pasteable)

```bash
cd execution-campaign/reports/EX-417-world-mobile-token-testnet-staking-drain/broadcast

# 1) Read-only dry-run on a fork (no key needed). Optional pin:
export BASE_RPC=https://base-rpc.publicnode.com
FORK_BLOCK=77432197 ./run.sh --dry-run
# Expected logs: excess 5492368; totalStake 0; getCurrentTimePublic 1788178397;
# DRY-RUN attacker WMTX after 17492368; testnet WMTX after 0.

# 2) Fork test suite (fresh pin evidence)
BASE_RPC=https://base-rpc.publicnode.com PINNED_BLOCK=77432197 \
  forge test --match-path test/WorldMobileFreshFork.t.sol -vv

# 3) Broadcast ONLY after an explicit decision (this package is NO-GO economically):
#    export PRIVATE_KEY=...            # env only, never in a file
#    export PRIVATE_MEMPOOL_RPC=https://base.rpc.blxrbdn.com   # optional override
#    attacker EOA must already hold >= 10.784247 WMTX + Base ETH gas
export CONFIRM_BROADCAST=YES
./run.sh --broadcast
# or: ./submit.sh
```

## Env vars (names only)

- `BASE_RPC` — Base RPC endpoint for dry-run/read (default public `https://base-rpc.publicnode.com`).
- `FORK_BLOCK` — optional block pin for dry-run (use `77432197` to reproduce evidence).
- `PRIVATE_KEY` — required only for `--broadcast`; read via Foundry `vm.envUint`, never printed.
- `PRIVATE_MEMPOOL_RPC` — optional broadcast RPC override (default `https://base.rpc.blxrbdn.com`).
- `CONFIRM_BROADCAST=YES` — required for `--broadcast` / `submit.sh`.
- `ATTACKER_ADDRESS` — optional dry-run address override (default `0xBEEF`).

## Preflight / abort conditions (enforced by script)

- Wrong chain id (`!= 8453`), testnet/WMTX code size or codehash mismatch -> abort.
- `paused() == true` or `stakingDeadline() != 0` or `totalStake() != 0` -> abort.
- Contract WMTX balance `!= 5,492,368` (already drained or changed) -> abort.
- Broadcast: attacker WMTX balance `< 10,784,247` -> abort before any tx.
- Reward after clock advance `!= 5,492,368`, or completeMonths `!= 99` -> revert.
- Dry-run: testnet WMTX after `!= 0` -> revert.

## Private mempool / ordering (Base)

Base is an OP Stack L2 with a single sequencer and no public pending-transaction
mempool; Base docs state nodes do not gossip pending transactions. There is no
keyless Flashbots Protect endpoint for Base (Flashbots Protect and MEV Blocker are
Ethereum mainnet only). The closest private/priority submission path is bloXroute's
Base Fast RPC `https://base.rpc.blxrbdn.com` (documented private submission path;
`PRIVATE_MEMPOOL_RPC` allows override). Fallback: submit atomically through the
standard Base RPC (`https://mainnet.base.org`), accepting that the RPC/sequencer
operator sees the tx first. Copycat risk: any observer can replicate the 3-call path
and drain the 5.492368 WMTX excess first; there is no private state secret. With
capital dust, execute as a single atomic contract/tx if ever attempted; worst-case
loss is gas (~$0.005) plus the recoverable $0.16 principal.

## Explorer links

- Contract: `https://basescan.org/address/0x82cD8918aeB4FbCF859A0aBF18D9384DD3EFF429`
- Token: `https://basescan.org/token/0x3e31966d4f81C72D2a55310A6365A56A4393E98D`

## Rollback / exit plan

The 4-step EOA route is not atomic. If `approve`/`stake` lands but `addSomeDays`/`unstake`
fails (pause, RPC, nonce), the stake is still recorded to the attacker: call
`addSomeDays` then `unstake()` later, or `unstakeWithoutRewards()`/`unstakeWithoutRewards2()`
to recover principal if the clock/reward path is blocked. If a copycat drained the
excess first, `stake`+`unstake` still returns principal (reward 0) but wastes gas.
Post-exploit WMTX exit is via the live Aerodrome WMTX/WETH volatile pool
`0x1DDa8b6469df243971381f1f3F4137814ca68722` (and Hydrex CLAMM pool
`0x18c772b1e324256d4eAe3D444AeD7E856a6D86e2`); ETH repatriation to L1 via Relay
(`https://api.relay.link/quote`, fixed fee ~$0.058) exceeds the entire $0.0823 gross.
