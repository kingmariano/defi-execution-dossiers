# EX-423 — Jade Protocol BSC `JadeRedeem` stale-price dust — guarded broadcast package

**NO-GO economically (hard cap $0.032 < $5).** Read `../REPORT.md` before doing anything.
Default mode is a **dry-run fork simulation** (no key, no broadcast). Broadcasting requires
`--broadcast` AND `CONFIRM_BROADCAST=YES` AND `PRIVATE_KEY` in the environment; keys are never
printed, logged or stored in this folder. Never put keys or key-bearing RPC URLs in files or
shell history.

## Target / live state at the verified pin

- Chain: **BSC mainnet, chain id 56**. Fresh verified pin: block **142,463,548**, hash
  `0xb448d699f384ec815f41618103974b81aac697c0f87507da767672fd8c33b4ab` (2026-12-31T00:27:34Z);
  dossier pin 142,435,000 state identical.
- `JadeRedeem` proxy: `0x169169A50d9a8fbF99EDacF9aA10297e2b3C92DD`
  - proxy code keccak `0x2a8ff25215bc559bff850acd857367c4e2d75039c060ecd605c4d1eb4b2f3141` (3,132 B)
  - EIP-1967 implementation `0x06F43796d0193C3949921CB904A26Bab558636DB`
    code keccak `0xf250ffc20d086003ae76a146d51ff863ef9ad5a62f7808a4f4dcb85139f838a1` (4,067 B)
  - config: `jade() = 0x7ad7242A99F21aa543F9650A56D141C57e4F6081` (9 dec),
    `stable() = 0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56` (BUSD 18 dec),
    `jadePriceInUsd() = 835`, `priceDecimals() = 2` ($8.35/JADE), `vaultPct() = 10000`,
    `burnVault() = 0x9448e099761da0253ef2fa9296d2ba77d322e28c`,
    `burnWallet() = 0x000000000000000000000000000000000000dEaD`.
  - live BUSD balance at pin: **32,011,997,384,412,537 wei** (`0.032011997384412537 BUSD`).
- PancakeSwap V2 Router `0x10ED43C718714eb63d5aA57B78B54704E256024E`;
  WBNB `0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c`;
  USDT `0x55d398326f99059fF775485246999027B3197955`;
  JADE/WBNB pair `0x73a348Ef3BBd14bDB98bE1f92891582251AC4f45`;
  BUSD/USDT pair `0x7efaef62fddcca950418312c6c91aef321375a00`.
- Exploit math: `jadeNeed = floor(balance*100/(835*1e9)) = 3,833,772` raw JADE;
  `expectedBUSD = 32,011,996,200,000,000` wei; residual `1,184,412,537` wei (< minimum unit payout
  8,350,000,000 wei → cannot redeem again); JADE cost `76,416,789,899` wei BNB;
  BUSD→USDT output `31,975,570,038,470,072` wei at fresh pin.

## Files

- `run.sh` — guarded runner: default dry-run (`DRY_RUN=1`, forks `RPC_URL` at latest, no key, no
  broadcast); preflight checks chain 56, proxy/impl code hashes, residual ≥ 0.032 BUSD; broadcast
  requires `--broadcast`, `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY` env; refuses key-bearing RPC URLs.
- `submit.sh` — guarded broadcast wrapper (`CONFIRM_BROADCAST=YES` + `PRIVATE_KEY` required).
- `script/JadeRedeemDust.s.sol` — Foundry script: `_preflightLive()` verifies deployment/config/
  residual; `_execute(actor)` buys exactly `jadeNeed` JADE with `swapETHForExactTokens`, approves
  `JadeRedeem`, calls `redeemJade(jadeNeed, 0)`, sells received BUSD on the BUSD/USDT pair.
- `unsigned_tx.json` — representative unsigned 4-call sequence and calldata examples (placeholder
  recipient `0x1111...`, max deadline) for auditability.
- `foundry.toml` — solc 0.8.20, via_ir, optimizer, no vendored libs.

## Commands (copy-pasteable)

```bash
cd execution-campaign/reports/EX-423-jade-protocol-jade-redeem-stale-price/broadcast

# 1) DEFAULT: dry-run fork simulation, read-only, no key needed
export RPC_URL=https://bsc-rpc.publicnode.com      # keyless RPC; archive optional
./run.sh
# optional size/pin evidence:
# RPC_URL=https://bsc-mainnet.public.blastapi.io ./run.sh

# 2) Broadcast ONLY after an explicit decision (this target is NO-GO economically):
#    export PRIVATE_KEY   # value from your own secret env/secret manager (never paste in files/history)
#    export CONFIRM_BROADCAST=YES
#    PRIVATE_RPC_URL=<private/direct BSC endpoint> ./run.sh --broadcast
# or: PRIVATE_RPC_URL=<...> ./submit.sh
```

Environment variable **names only**: `RPC_URL`, `PRIVATE_RPC_URL`, `PRIVATE_KEY`,
`CONFIRM_BROADCAST`.

## Expected output (fresh dry-run, `../evidence/broadcast_dryrun.log`)

```
preflight: chain=56 JadeRedeem=0x1691... BUSD_residual_raw=32011997384412537 (hard cap < $0.032; NO-GO economically)
mode: DRY_RUN_FORK_SIMULATION_ONLY_NO_BROADCAST
chain_id: 56
fork_block: 142465866
jade_need_raw: 3833772
expected_busd_out_wei: 32011996200000000
jade_bnb_cost_wei: 76416789899
usdt_out_wei: 31975570038470072
residual_after_wei: 1184412537
```

## Preflight / abort conditions (enforced)

- Wrong chain id (must be 56) → abort.
- Proxy code hash != `0x2a8f…3141`, impl code hash != `0xf250…38a1`, EIP-1967 impl slot changed,
  or config (`jade/stable/835/2/10000`) changed → abort.
- Live residual < `32,000,000,000,000,000` wei → abort (already drained).
- Any shortfall/revert in fork simulation → abort.
- Key-bearing RPC URL in env → refused; broadcast without `CONFIRM_BROADCAST=YES` or `PRIVATE_KEY`
  → refused.
- After broadcast, if a later tx fails: see rollback below; re-running uses live residual and aborts
  safely if 0.

## Private mempool / ordering

- No Flashbots Protect / MEV Blocker on BSC. Use a private/direct BSC endpoint via `PRIVATE_RPC_URL`
  (e.g. bloXroute BSC private tx endpoint or your own node) and avoid public broadcasters for the
  approve/redeem sequence. Command: `PRIVATE_RPC_URL=<endpoint> ./run.sh --broadcast`.
- Front-running risk: a copycat can call `redeemJade` with their own JADE first and take the
  $0.032 residual; your tx then reverts. Loss bounded to gas (~$0.009–0.012) + $0.000036 JADE.
  This is dust; do not spend bridge/MEV costs on it.

## Rollback / exit plan

- Tx1 (buy JADE) succeeds, tx2/tx3 fail: you hold 0.003833772 JADE (~$0.000036); sell it back on
  the JADE/WBNB or JADE/BUSD pair or abandon.
- Tx3 (redeem) succeeds, tx4 (BUSD→USDT sell) fails: you hold 0.0320119962 BUSD; swap later on
  the BUSD/USDT pair or keep.
- If residual is taken by someone else, `redeemJade` reverts; re-run aborts at preflight. Never
  bridge $0.032 to Ethereum: live LI.FI has no route below minimum and a 1 USDT route costs ~$0.06
  > gross profit (net to ETH treasury ≤ $0).

## Explorer

- Proxy: https://bscscan.com/address/0x169169A50d9a8fbF99EDacF9aA10297e2b3C92DD
- Implementation: https://bscscan.com/address/0x06F43796d0193C3949921CB904A26Bab558636DB
- BUSD at proxy: https://bscscan.com/token/0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56?a=0x169169A50d9a8fbF99EDacF9aA10297e2b3C92DD
