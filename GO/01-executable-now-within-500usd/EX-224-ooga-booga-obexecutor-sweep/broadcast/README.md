# EX-224 Ooga Booga OBExecutor sweep + rswETH LayerZero bridge — broadcast package

**Verdict: GO (`executable_within_budget`)**, confidence MEDIUM. Unauthenticated
`OBExecutor.executePath(abi.encodePacked(token))` (`0x3e9a2161`) sweeps an executor's full token
balance to `msg.sender`. At Berachain block 30789254 the live extractable balances are:
`0.025967953823087152 rswETH` (`0x062a2B0eeA575f659a1aaf18c1DF5D93E0528245`),
`52449` raw pumpBTC.bera units (`0x12622Dae56eC7A25F6cfeB96DB88651c5BF7861d` + `0x8430e3574EEb85b39B053b4022CfA27f951f48c7`),
`2.893086551059724048 MIM` + `0.005955807349986802 EUL` (`0x27F66bA3fDa600239F48526Bb26A1F8D5700ccf7`),
`56` raw LBTC units (`0x415744995e9D35A00189C216c37546e9139F5C2c`), plus PENDLE/AIBERA dust.
The profit comes from bridging rswETH via LayerZero v2 OFT to Ethereum and selling on Curve:
expected net ≈ **$40.51** after pinned LZ fee (39.855 BERA), funding/gas and BERA return; max
≈ **$41.08** including side tokens. Min capital ≈ **$2.82**.

## Addresses (Berachain 80094 / Ethereum 1)
- OBExecutors: see list above; rswETH executor code size 15,621 B; current executor 23,292 B.
- Tokens (Berachain): rswETH `0x850CDF416668210ED0c36bfFF5d21921C7adA3b8` (OFT, sharedDecimals 6);
  pumpBTC.bera `0x1fCca65fb6Ae3b2758b9b2b394CB227eAE404e1E`; MIM `0x5B82028cfc477C4E7ddA7FF33d59A23FA7Be002a`;
  EUL `0xEb9b5f4EB023aE754fF59A04c9C038D58606DAC6`; LBTC `0xecAc9C5F704e954931349Da37F60E39f515c11c1`;
  PENDLE `0xFf9c599D51C407A45D631c6e89cB047Efb88AeF6`; AIBERA `0xCc6A16bcFda7D0ebE168F69Ef7b946e96A90E67F`.
- LayerZero endpoint Bera `0x6F475642a6e85809B1c36Fa62763669b1b48DD5B`; Ethereum EID `30101` peer adapter
  `0x1486D39646cdee84619bd05997319545A8575079` (holds 61.634711 rswETH inventory); Ethereum rswETH
  `0xFAe103DC9cf190eD75350761e95403b7b8aFa6c0`; Curve stable-ng pool
  `0xeE04382c4cA6c450213923fE0f0daB19b0ff3939`; WETH `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2`.
- Explorer: https://berascan.com/address/0x062a2B0eeA575f659a1aaf18c1DF5D93E0528245 and
  https://etherscan.io/address/0xeE04382c4cA6c450213923fE0f0daB19b0ff3939 (Curve exit pool).

## Files
- `script/OogaSweepBridge.s.sol` — Berachain preflight; dry-run by default; when armed sweeps 8
  token positions and sends rswETH via OFT with the live quoted fee.
- `script/SwapRswEthCurve.s.sol` — Ethereum exit: quotes Curve, approves, `exchange(1,0,bal,minOut,user)`,
  unwraps WETH. Run only after LayerZero delivery.
- `foundry.toml` — solc 0.8.27, no dependencies.
- `run.sh` — Berachain preflight (chain, code sizes, OFT peer 30101, rswETH balance) + dry-run/guarded broadcast.
- `submit.sh` — refuses unless `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX224_BROADCAST`, `PRIVATE_KEY`, `RPC_URL` are set.
- `tx_unsigned.json` — unsigned illustrative first sweep transaction.

## Funding route
Fund Berachain gas + LZ fee from the Ethereum treasury. Live LiFi quote: **0.0018 ETH → 41.4327 BERA**
(fees ~$0.044 incl source gas; fallback GasZip 0.002 ETH → 46.3075 BERA). Acquire at least ~40 BERA
before sending; `OogaSweepBridge` requires ~39.85 BERA (pin quote; live quote was ~40.14 BERA at a
later head) plus ~0.005 BERA gas. Side-token sales (~9 BERA) can reduce the required bridge size.

## Exact commands
```bash
cd execution-campaign/reports/EX-224-ooga-booga-obexecutor-sweep/broadcast
export RPC_URL="https://rpc.berachain.com"     # or trusted/private Berachain RPC
bash run.sh                                    # DRY-RUN preflight; sends NOTHING

# Only after reviewing REPORT.md and funding the sender with ~40+ BERA:
export PRIVATE_KEY="<from your env>"           # never commit/echo
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX224_BROADCAST bash submit.sh

# Wait for LayerZero delivery (monitor the source tx GUID on LayerZero scan / adapter balance).
export RPC_URL="https://ethereum.publicnode.com"   # or Flashbots Protect RPC for broadcast
forge script script/SwapRswEthCurve.s.sol:SwapRswEthCurve --rpc-url "$RPC_URL" -vv   # dry-run
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX224_BROADCAST PRIVATE_KEY="<env>" \
  forge script script/SwapRswEthCurve.s.sol:SwapRswEthCurve --rpc-url "$RPC_URL" --broadcast -vvvv
```
Env names only: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, optional `RECIPIENT`.

## Expected output (dry-run)
Berachain: `EX-224 preflight OK: chain 80094, executor code sizes unchanged, OFT peer verified`,
raw balances (rswETH 25967953823087152, pumpBTC 52449, MIM 2893086551059724048, EUL 5955807349986802,
LBTC 56), live LayerZero fee (`~4.0e19` wei BERA) and `DRY_RUN: no transaction sent`.
Ethereum exit (with `RECIPIENT` or after delivery): rswETH balance, quoted WETH out, and dry-run log.

## Abort conditions
- Berachain chain id != 80094; any executor/token code size changed; OFT peer 30101 != `0x1486...5079`;
  any main balance zero or rswETH balance < 25967000000000000 wei; quoteSend fee zero or lzTokenFee != 0;
  `CONFIRM_BROADCAST`/`PRIVATE_KEY` missing on broadcast; sender BERA balance insufficient for fee.
- Ethereum chain id != 1; Curve pool code missing; sender rswETH balance 0; `get_dy` quote 0; minOut fails.
- Do not broadcast from a public Berachain mempool if a private/trusted route is available.

## Private mempool / ordering
- **Berachain:** no documented public Flashbots/MEV-Blocker/builder private relay; geth execution
  mempool is public (CometBFT mempool `nop`). Use your own node or a trusted/private RPC and submit
  directly (`RPC_URL=<trusted>`). Mitigation: preflight immediately before send, competitive priority
  fee, execute sweeps quickly, abort if balances changed. Copycat risk is high if submitted publicly
  because `executePath(abi.encodePacked(token))` reveals the target token.
- **Ethereum exit:** use Flashbots Protect `REDACTED` or MEV Blocker
  `https://rpc.mevblocker.io` for the Curve swap; minOut 0.1% built into the script.

## Rollback / exit plan
- If a sweep call reverts, only that call reverts; executor balance remains; retry or stop.
- If the OFT `send` reverts, rswETH remains at the recipient EOA; retry after refreshing quote; local
  Berachain sale is a poor ~$0.97 fallback.
- If LayerZero delivery is delayed/fails after source burn, track GUID and destination packet;
  worst-case loss is the swept rswETH (~$43.24 gross) + $2.63 fee, no extra treasury principal.
- If Ethereum Curve swap reverts (minOut), rswETH remains in the wallet; re-quote and retry; residual
  WETH dust after the 0.1% withdrawal buffer can be unwrapped manually with `WETH.withdraw(balance)`.
- Side tokens (pumpBTC/MIM/EUL/LBTC/PENDLE/AIBERA) land at the recipient on Berachain; optional to
  swap on Kodiak/Kyber for ~$0.55 (not included in the $40.51 headline).
