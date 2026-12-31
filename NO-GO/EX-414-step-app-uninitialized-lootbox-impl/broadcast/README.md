# EX-414 — Step App uninitialized Lootbox implementation — Avalanche C-Chain

**Guarded broadcast package (NO-GO economics; read `../REPORT.md` first).**
No transaction is sent in the default dry-run mode. Broadcast requires
`CONFIRM_BROADCAST=YES`, `--broadcast`, and `PRIVATE_KEY` from env. Keys are never
printed or stored in any file.

## Target / chain

- Chain: Avalanche C-Chain, chain id **43114**
- Vulnerable implementation: `0x3760aDa83600ee9D3A59F92F0362EBD9116e3236`
  (runtime 9,206 bytes; codehash `0x2dafb932c56901e861c01078e122672041786f743993e6a3ed2788fa00017954`)
- Lootbox proxy (already initialized, do not attack): `0x2Df7ac4F161c948960A1eECCc6aB51562200b2bf`
- FITFI: `0x714f020C54cc9D104B6F4f6998C63ce2a31D1888` (18 decimals; live balance at
  implementation pin 104,430,302 = `11,505,673,000,000,000,000,000` wei = 11,505.673 FITFI)
- Implementation storage slot `0x00` = `0x00` (uninitialized); `lootbox()` = zero;
  `initialize(address(0))` is callable by anyone and grants `DEFAULT_ADMIN_ROLE` plus
  operator role to `msg.sender`; `withdraw(address,uint256)` (selector `0xf3fef3a3`)
  transfers any ERC-20 held by the implementation to `msg.sender`.

## Files

- `script/StepAppExploit.s.sol` — `LootboxDrainer` atomic deployer + `StepAppExploit`
  Foundry script. Constructor calls `initialize(address(0))`, verifies role, calls
  `withdraw(FITFI, fullBalance)` and forwards FITFI to the deploying EOA in ONE tx.
  Preflights chainid, code size/codehash, slot0, lootbox(), and balance.
- `test/StepAppExploit.t.sol` — 6 fork tests including negative controls and a fuzz test.
- `foundry.toml`, `remappings.txt`, vendored `lib/forge-std/` (unlisted).
- `run.sh` — default dry-run simulation; `--broadcast` guarded by CONFIRM_BROADCAST=YES.
- `submit.sh` — guarded broadcast submission wrapper.
- `unsigned_txs.json` — reference unsigned two-step tx data (not preferred; atomic
  deployer script is preferred).

## Commands (copy-pasteable)

```bash
cd execution-campaign/reports/EX-414-step-app-uninitialized-lootbox-impl/broadcast

# 1) Dry-run simulation (default; no key needed)
export AVAX_RPC_URL=https://avalanche-c-chain-rpc.publicnode.com
./run.sh --dry-run
# Expected log: impl FITFI balance 11505673000000000000000; DRY-RUN attacker FITFI gain
# 11505673000000000000000; impl FITFI remaining 0; SIMULATION COMPLETE.

# 2) Fresh fork proof at a pinned block (read-only, no key)
AVAX_RPC=$AVAX_RPC_URL PINNED_BLOCK=104430302 forge test -vv --fuzz-runs 256
# Expected: 6 passed; 0 failed.

# 3) Broadcast ONLY after an explicit decision (this package is NO-GO economically):
#    export PRIVATE_KEY from your secret store (do not paste it into files)
#    export AVAX_RPC_URL=<direct/low-latency Avalanche C-Chain RPC>
export CONFIRM_BROADCAST=YES
./run.sh --broadcast
# or:
# ./submit.sh
```

## Env vars (names only)

- `AVAX_RPC_URL` (preferred) or `AVAX_RPC` — Avalanche C-Chain RPC. Public fallback is
  `https://avalanche-c-chain-rpc.publicnode.com`. Never put key-bearing URLs in files.
- `PRIVATE_KEY` — attacker EOA private key, read only from env in broadcast mode.
- `CONFIRM_BROADCAST=YES` — required for `--broadcast`/`submit.sh`.
- Optional dry-run sender: `ATTACKER_ADDRESS` (default `0x00000000000000000000000000000000000A11cE`).
- `PINNED_BLOCK` — optional pin for `forge test`.

## Preflight / abort conditions (enforced by script)

- `block.chainid == 43114`
- `IMPL.code.length == 9206` and `keccak256(IMPL.code) == 0x2dafb932...00017954`
- storage slot `0x00 == 0` and `lootbox() == address(0)`; if already initialized, script aborts
- FITFI balance of implementation `> 0`
- Constructor reverts if `hasRole(DEFAULT_ADMIN_ROLE, drainer)` is not true after
  initialize, if `withdraw` yields less than the full pre-call balance, or if transfer fails.

## Private mempool / ordering / front-running

Avalanche C-Chain has **no canonical public pending-transaction mempool or private relay**
like Flashbots Protect/MEV Blocker (Ethereum mainnet only). C-Chain submissions enter a
validator transaction queue with first-come-first-served ordering (no gas-price auction),
and transactions gossip between validators. Mitigation: submit the single atomic
`LootboxDrainer` deployment directly to a low-latency/proximate RPC or validator endpoint
(`AVAX_RPC_URL`), not via public explorers or bots; do not split into two public txs. A
copycat who sees gossip can call `initialize(address(0))` first and kill the path; the live
value is only ~$0.01 (below gas), so rational MEV incentive is ~zero. Worst-case loss is
the gas fee (~0.00415–0.00536 AVAX, $0.023–$0.030 direct/atomic at 20 nAVAX and AVAX $5.576).

## Expected output (dry-run)

```
chainid 43114
implementation 0x3760aDa83600ee9D3A59F92F0362EBD9116e3236
FITFI 0x714f020C54cc9D104B6F4f6998C63ce2a31D1888
impl FITFI balance (wei) 11505673000000000000000
impl slot0 0
DRY-RUN attacker 0x00000000000000000000000000000000000A11cE
attacker FITFI gain (wei) 11505673000000000000000
impl FITFI remaining (wei) 0
Estimated total gas used for script: 279883
```

## Explorer links

- Implementation: https://snowscan.xyz/address/0x3760aDa83600ee9D3A59F92F0362EBD9116e3236
- FITFI: https://snowscan.xyz/token/0x714f020C54cc9D104B6F4f6998C63ce2a31D1888
- Proxy: https://snowscan.xyz/address/0x2Df7ac4F161c948960A1eECCc6aB51562200b2bf

## Rollback / exit plan

- Atomic `LootboxDrainer` tx: if any step reverts, the whole deployment+constructor reverts
  and no role/balance changes persist; loss is only gas.
- If front-run: `initialize` has already set slot 0 = 1 and granted roles to the front-runner;
  the preflight aborts and no tx is sent. Path is permanently dead; do not retry.
- If the legacy two-step direct path is used manually and step 1 succeeds but step 2 fails,
  the attacker retains `DEFAULT_ADMIN_ROLE` and can call `withdraw(FITFI, balance)` later;
  do not send step 1 without an immediate step 2.
- Exit: FITFI is effectively unsellable at a profitable price (Pangolin deepest pool returns
  0.001802 WAVAX = $0.01005 vs gas >$0.023; CoinGecko/DefiLlama marks have no market).
  This is a NO-GO; do not broadcast. If a new >$5 exit appears, sell on the deepest verified
  pool/CEX and bridge AVAX back via deBridge DLN or CEX.
