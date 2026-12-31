# EX-424 — Kronos DAO stale-emission backlog capture — Kaia (chain id 8217) — guarded package

**NO-GO economically (exit-pool hard cap $0.8146 < $5).** Read `../REPORT.md` before anything.
Default mode is a **dry-run fork simulation** (no key, no broadcast). Broadcasting requires
`--broadcast` AND `CONFIRM_BROADCAST=YES` AND `PRIVATE_KEY` in the environment; keys are never
printed, logged or stored here. Never put keys or key-bearing RPC URLs in files or shell history.

## Target / live state at the verified pin

- Chain: **Kaia mainnet, chain id 8217** (formerly Klaytn). Fresh verified pin: block **236,467,371**,
  hash `0xe8e5850c52b316f10135d225b6f7c538c4699e073762f1feb388d33748158e37`
  (2026-12-31T00:25:19Z); dossier pin 236,453,139 state/code identical.
- `KRNO` `0xD676e57Ca65b827fEb112AD81Ff738E7B6c1048d` (9 dec) keccak `0xa8f05cb5…eb781de` (5,239 B)
- `sKRNO` `0x6555F93f608980526B5cA79b3bE2d4EdadB5C562` (9 dec) keccak `0xc224dc3b…d25273e1` (6,212 B)
- `Staking` `0x39281362641Da798De3801B23BFBA19155B57f13` keccak `0x68cd0de1…489b268` (6,410 B)
  — `warmupPeriod() = 0`; holds `5,487,951.328945135` KRNO.
- `Distributor` `0x9DeA4aCBD3DAa3807BfAF27d75E1D91f0CABad70` keccak `0xdd2215bf…c101d89` (4,022 B)
  — `info(0) = (rate 2430, recipient Staking)`.
- `Treasury` `0x03c812eE50e244909efE72e8c729976ACc5C16bb` keccak `0x986e46d3…e76ded` (14,133 B)
  — `excessReserves() = 6,732,215.881159710 KRNO` (raw `6732215881159710`); `totalSupply = 5,995,190.403436826 KRNO`.
- Exit pool: KlaySwap pair `0x193CE4066AEBe1911FEb03425d4312A7B6514081` holds native KLAY
  `33.155148785507234814 KLAY` and `4,787.465933444 KRNO`; UniversalRouter
  `0xe0fbB27D0E7F3a397A67a9d4864D4f4DD7cF8cB9`; WKLAY `0x19Aac5f612f524B754CA7e7c41cbFa2E981A4432`.
- Exploit: attacker buys KRNO with KLAY on the pool, stakes KRNO (warmup=0), calls `distribute()`
  307 times then `rebase()` twice (+claim/unstake) exhausting the 310-mint backlog cap, and sells
  KRNO back for KLAY. At optimal 400 KLAY spend: 4,419.999205069 KRNO bought, 9,808.709685199 KRNO
  after unstake, 416.890071700828004204 KLAY sold; net after 27.5 gwei gas
  **16.731715893328004204 KLAY** ($0.4111); after gasZip bridge ~$0.387. Hard pool cap
  **33.155148785507234814 KLAY = $0.8146**. 311th `distribute()` reverts (nextReward 30,914.8 >
  excessReserves 5,266.46 KRNO).

## Files

- `run.sh` — guarded runner: default dry-run fork simulation (`DRY_RUN=1`, no key, no broadcast);
  preflight verifies chain 8217, 5 code hashes, warmup=0, totalSupply/stakingKRNO/excessReserves
  and exact pool balances; broadcast requires `--broadcast`, `CONFIRM_BROADCAST=YES`,
  `PRIVATE_KEY`; optional `SPEND_WEI` (default 400 KLAY); refuses key-bearing RPC URLs.
- `submit.sh` — guarded broadcast wrapper.
- `script/KronosEmission.s.sol` — Foundry script with `KronosAttacker` helper: buys KRNO via
  KlaySwap UniversalRouter, stakes, 307×`distribute()`, 2×`rebase()`, claim, unstake, sells KRNO
  to beneficiary; `_preflightLive()` enforces exact pinned state; dry-run funds/fakes `0xA11CE`;
  broadcast uses `vm.startBroadcast(pk)` with `PRIVATE_KEY` from env.
- `unsigned_tx.json` — 2-step reference (deploy `KronosAttacker` bytecode, then `attack(307,<beneficiary>)`
  with `value=400 KLAY`; calldata example included).
- `foundry.toml` — solc 0.8.25, via_ir, optimizer, no vendored libs.

## Commands (copy-pasteable)

```bash
cd execution-campaign/reports/EX-424-kronos-dao-emission-backlog/broadcast

# 1) DEFAULT: dry-run fork simulation, read-only, no key needed
export RPC_URL=https://archive-en.node.kaia.io
./run.sh
# optional size: SPEND_WEI=400000000000000000000 ./run.sh

# 2) Broadcast ONLY after an explicit decision (NO-GO economically):
#    export PRIVATE_KEY   # value from your own secret env/secret manager (never paste in files/history)
#    export CONFIRM_BROADCAST=YES
#    PRIVATE_RPC_URL=<own/direct Kaia endpoint> ./run.sh --broadcast
# or: PRIVATE_RPC_URL=<...> ./submit.sh
```

Environment variable **names only**: `RPC_URL`, `PRIVATE_RPC_URL`, `PRIVATE_KEY`,
`CONFIRM_BROADCAST`, `SPEND_WEI`.

## Expected output (fresh dry-run, `../evidence/broadcast_dryrun.log`)

```
preflight: chain=8217 warmup=0 totalSupply=5995190403436826 stakingKRNO=5487951328945135 excessReserves=6732215881159710 poolKLAY=33155148785507234814 poolKRNO=4787465933444
mode: DRY_RUN_FORK_SIMULATION_ONLY_NO_BROADCAST
chain_id: 8217
spend_wei: 400000000000000000000
KRNO_bought_raw: 4419999205069
KRNO_after_unstake_raw: 9808709685199
KLAY_sold_wei: 416890071700828004204
net_before_gas_wei: 16890071700828004204
KRNO_totalSupply_post: 12722139823372238
Treasury_excessReserves_post: 5266461224298
```

## Preflight / abort conditions (enforced)

- Wrong chain id (must be 8217) → abort.
- Any of the 5 code hashes mismatch → abort.
- `warmupPeriod != 0`, `info(0)` rate/recipient mismatch, or live totalSupply/staking KRNO/
  excessReserves/pool KLAY/pool KRNO differ from the pinned values → abort (backlog claimed or
  state changed).
- Broadcast without `CONFIRM_BROADCAST=YES` or `PRIVATE_KEY`; sender balance < spend + 0.2 KLAY →
  abort. Key-bearing RPC URL refused. Dry-run fork failure → abort.

## Private mempool / ordering

- Kaia is an EVM L1 with a public mempool; there is **no known Flashbots Protect / MEV Blocker /
  bloXroute private relay for Kaia**. Mitigation: send the single atomic exploit tx through your
  own/direct RPC endpoint (`PRIVATE_RPC_URL`), low latency, fresh nonce; avoid public broadcasters.
  Command: `PRIVATE_RPC_URL=<own/direct Kaia endpoint> ./run.sh --broadcast`.
- Copycat analysis: a searcher can copy `attack(307, beneficiary)` and consume the 310-mint backlog
  first; your tx then reverts inside `distribute()` (atomic) losing only gas (~0.158 KLAY =
  $0.0039), not principal. Low value (~$0.4) makes competition unlikely; copycats must hold
  400 KLAY and deploy the same helper.

## Rollback / exit plan

- If deploy succeeds but attack tx reverts: helper contract holds 0 tokens; only deployment gas
  (~$0.002–0.003) spent; re-run preflight aborts if backlog state changed.
- If attack tx lands, it is atomic: KLAY sale proceeds are sent to beneficiary; if any step reverts
  the whole tx reverts (no half state). If you hold KLAY, bridge via gasZip (16.7317 KLAY →
  0.000237974 ETH, ~17 s, min 0.000235594 ETH) or CEX/alternate bridge; do not expect >$0.81 total
  ever because the pool holds only 33.155 KLAY.
- If a copycat lands first, preflight detects changed totalSupply/excessReserves and aborts.

## Explorer

- Staking: https://kaiascan.io/address/0x39281362641Da798De3801B23BFBA19155B57f13
- Exit pool: https://kaiascan.io/address/0x193CE4066AEBe1911FEb03425d4312A7B6514081
- Treasury: https://kaiascan.io/address/0x03c812eE50e244909efE72e8c729976ACc5C16bb
