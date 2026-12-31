# EX-81 Pear DAO — guarded broadcast package (BSC, chain id 56)

**Warning: verdict is NO-GO (`no_go`).** The bug is live and the atomic helper is proven on a fork at BSC block **140744900**, but the required PEX inventory (1.14M–3.49M PEX) is not acquirable through a DEX/bridge at a sane price and the minimum viable capital (~$2,226 for ≥$5 net; ~$6,713 for max) exceeds the $500 budget. This package is complete so a qualified PEX holder/OTC executor can use it, or for reproduction/simulation only. Never broadcast from a public mempool.

## Addresses (live at block 140744900, 2026-12-22T01:28:40Z)

| Role | Address | Explorer |
|---|---|---|
| Vault proxy | `0x263e0910C8c1B77B80CB9947B0FAC3735a6FEf4C` | https://bscscan.com/address/0x263e0910C8c1B77B80CB9947B0FAC3735a6FEf4C |
| Vault impl | `0xdb7e22a47e90b41c1742b096c640419cc6b78472` | https://bscscan.com/address/0xdb7e22a47e90b41c1742b096c640419cc6b78472 |
| PEX token | `0x6a0b66710567b6beb81A71F7e9466450a91a384b` | https://bscscan.com/address/0x6a0b66710567b6beb81A71F7e9466450a91a384b |
| WBNB | `0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c` | https://bscscan.com/address/0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c |
| PEX/WBNB pair | `0x5ca96E8bDe0Bc587DaC9e02422Fd205b1102DAa4` | https://bscscan.com/address/0x5ca96E8bDe0Bc587DaC9e02422Fd205b1102DAa4 |
| Pancake V2 router | `0x10ED43C718714eb63d5aA57B78B54704E256024E` | https://bscscan.com/address/0x10ED43C718714eb63d5aA57B78B54704E256024E |
| Mine (PEX source) | `0xe85231a4Eaa69169c1DDE01dDDD933087aa0C272` | https://bscscan.com/address/0xe85231a4Eaa69169c1DDE01dDDD933087aa0C272 |

## Files

- `src/PearSandwich.sol` — atomic helper: `execute(uint256 pexAmount)` pulls PEX from caller, sells PEX→WBNB, calls `Vault.rebase()`, buys WBNB→PEX, requires `pexOut > pexAmount` (`NO_PROFIT` abort), transfers all PEX back to caller. No admin, no retained funds.
- `script/Execute.s.sol` — Foundry broadcast script (`vm.startBroadcast(pk)`), reads `PRIVATE_KEY` and `PEX_AMOUNT` from env, verifies chain id 56, caller PEX balance, stale `rebaseTime`; deploys helper, approves exact amount, executes.
- `run.sh` — guarded launcher (dry-run by default; chain-id/code-hash/rebase-time/balance preflight; `--broadcast` needs `CONFIRM_BROADCAST=YES` and `PRIVATE_RPC_URL`).
- `submit.sh` — alias wrapper to `run.sh`.
- `unsigned_txs.json` — unsigned transaction templates/calldata (deploy/approve/execute + standalone `rebase()` reference).

## Environment variables (names only; never put values in files)

- `RPC_URL` — BSC read/simulation RPC (chain id must be 56; e.g. public archive RPC `https://bsc-mainnet.public.blastapi.io`).
- `PRIVATE_KEY` — executor key (keep local; never commit/echo; derive PEX-holding address).
- `PEX_AMOUNT` — wei amount of PEX to sell; default max `3487284981892253910316606` (= 3,487,284.981892253910316606 PEX). Minimum for ≥$5 net after costs: `1156405792706894455622106`; break-even `852790293728200275226430`.
- `PRIVATE_RPC_URL` — required only for live broadcast: `https://bsc.rpc.blxrbdn.com` (bloXroute BSC Protect) or 48Club/Puissant private endpoint.
- `CONFIRM_BROADCAST` — must equal `YES` for live broadcast.

## Exact commands

```sh
cd execution-campaign/reports/EX-81-pear-dao-rebase-liquidity-sandwich/broadcast

# Set env vars in your shell (do not paste secrets into files/commands):
# export RPC_URL=...
# export PRIVATE_KEY=...          # executor private key
export PEX_AMOUNT=3487284981892253910316606

# 1) DRY-RUN (default; no transaction broadcast)
./run.sh

# 2) LIVE broadcast through private BSC route (requires PEX inventory and confirmation)
CONFIRM_BROADCAST=YES PRIVATE_RPC_URL=https://bsc.rpc.blxrbdn.com ./run.sh --broadcast
# Alternative private endpoint: PRIVATE_RPC_URL=<48Club/Puissant private endpoint>
```

The script refuses to run if `RPC_URL`/`PRIVATE_RPC_URL` chain id != 56, if Vault proxy/impl bytecode hashes changed (`0x17648579…6622` / `0xd7d8d01d…f105`), if `rebaseTime > now`, or if sender PEX balance < `PEX_AMOUNT`.

## Expected output

- Preflight: `Preflight OK: chain=56 vault_impl_hash=0xd7d8…f105 rebaseTime=1680393600 now=<timestamp> sender=<addr> pexBalance=<wei> required=<PEX_AMOUNT>`.
- Forge simulation/live: helper deployment, `PEX.approve(helper, PEX_AMOUNT)`, `PearSandwich.execute(PEX_AMOUNT)` atomic tx emitting `Executed(pexAmount, wbnbGot, pexOut, profitPex)`; at live pinned state with X=3,487,284.981892253910316606 PEX, fork logs `profitPex = 90880147392781482824541` (90,880.147392781482824541 PEX), Vault WBNB spent `11.842861224118586996`, Mine PEX spent `3,985,604.750259591296805911`.
- With zero PEX balance, dry-run aborts at `INSUFFICIENT_PEX` (expected on the live pin for this campaign's $500 treasury).

## Abort conditions (any one → stop; do not force-broadcast)

- `RPC_URL` or `PRIVATE_RPC_URL` chain id is not **56**.
- Vault proxy bytecode hash != `0x176485793f40092648fb991f7d45554db35ba9dec9c81f745f44e80423816622` or impl hash != `0xd7d8d01da46a4b99878cf40158eb7236a2f509f643c70ff42a6e8cd0b572f105`.
- `Vault.getConfig("rebaseTime") > block.timestamp`.
- Sender PEX balance < `PEX_AMOUNT` (capital/inventory gate).
- Forge dry-run simulation reverts (`NO_PROFIT`, `PEX_TRANSFER_FROM`, `NO_WBNB_OUT`, `INSUFFICIENT_PEX`, or router/rebase revert).
- Any preflight state change vs block 140744900: pair/Vault/Mine allowance changed, or another tx consumed `rebase()`.
- `CONFIRM_BROADCAST` is not `YES` or `PRIVATE_RPC_URL` is unset for broadcast mode.

## Private mempool / front-running route

BSC has a public mempool and builder/validator ordering. Use **bloXroute BSC Protect** (`https://bsc.rpc.blxrbdn.com`; private to block proposers/builders; auth may be required — verify account entitlement) or **48Club/Puissant** private endpoint as `PRIVATE_RPC_URL`. Do not submit `execute` to a public RPC/mempool: a watcher with PEX inventory could replicate the sandwich or call `Vault.rebase()` first (consuming ~1.27M PEX allowance). The helper is atomic (no intermediate state to steal), but the opportunity itself is raceable. If another tx lands first, `execute` reverts `NO_PROFIT` atomically; only gas is lost (PEX stays with caller).

## Cross-chain funding / repatriation (ETH treasury)

- **ETH→BSC gas funding:** Relay intent bridge (live quote 2026-12-22: `0.01 ETH ($14.782) → 0.033355920884617597 BNB ($14.672)`, fee `$0.1101`, ~1 s, minOut `0.0326888 BNB`; route deposit contract `0x4cd00e387622c35bddb9b4c962c136462338bc31`). Fallback: Binance CEX BEP20 BNB withdrawal (KYC/fees) or Stargate V2 (UNVERIFIED quote). Keep BNB for gas (~0.000056 BNB at 0.05 gwei for ~1.13M gas).
- **BSC→ETH profit:** after executing, sell only the profit slice PEX→WBNB on same router, unwrap WBNB→BNB, Relay BNB→ETH (live quote: `0.371722222219643499 BNB ($163.506) → 0.110037605359645408 ETH ($162.658)`, fee ~$0.37, ~4 s, minOut `0.1078368532524525 ETH`). Fallback: Binance CEX BNB BEP20→ETH ERC20, or hold BNB/USDT on BSC.
- Net at max optimized size ≈ **$162.50** to ETH treasury after gas/funding/exit costs (assuming PEX principal is already held; principal is not liquidated).

## Rollback / exit

- Helper retains no funds between transactions; if helper deploy or approval lands but `execute` reverts, PEX remains with caller. Revoke allowance to helper (`PEX.approve(helper, 0)`) and retry only after re-preflight.
- If `execute` lands, profit PEX is transferred to caller in the same tx; proceed to profit-slice exit/bridge. If bridge refund fails, fallback CEX or hold BNB/WBNB.
- Never retry after another `rebase()` consumes allowance or if pair reserves changed; re-simulate on a fork at current state first.

## Fork evidence

See `../evidence/` (`PearLive.t.sol`, `fork_test_output.log`, `BroadcastContractFork.t.sol`, `broadcast_contract_fork.log`, `bsc_live_rpc_reads.json`, `calculations.json`, `unverified_blockers.md`). All fork tests at block 140744900; no keys/secrets in any file.
