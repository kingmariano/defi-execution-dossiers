# EX-412 RoyalBet / SuperBet WPOL LiquidityVault — guarded broadcast package

**Verdict: NO-GO** (real one-shot bug, gross only ~$0.054 < $5, one-shot, bridge minimum > gross).
This package is provided for audit/reproduction only. **Do not broadcast** unless you explicitly accept the loss/zero economic value.

## Addresses (Polygon PoS, chain id 137)

- Vault (ERC-1967 proxy): `0x4A4E4a65C9FF4cC7c6aAB6B0754731648615F6B5`
- Implementation: `0xdfc7877E6fF217EbE05dE1dc11c7b08557004aa4` (runtime codehash `0xc106e86d558befa7a07ed786908f3a7445049f5b3f49019fb542500454de9b6b`)
- WPOL: `0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270`
- Owner (single EOA): `0x30A47BF09600Cf3632bc94ef647968791d054EcF`
- QuickSwap V2 WPOL/USDC exit pair: `0x6D9e8dbB2779853db00418D4DcF96F3987CFC9D2`
- Pin used: Polygon block `99933883` (`0x548abd0c6ad19b1130114721031f3270d4731354ac2f20e8bdbee73af710cc0f`, 2026-12-30T04:52:40Z)

## Env vars (names only; never commit values)

- `POLYGON_RPC` — Polygon mainnet RPC URL (prefer private relay, see below)
- `POLYGON_PRIVATE_RPC` — optional bloXroute Polygon Protect/private relay RPC URL for `submit.sh`; falls back to `POLYGON_RPC`
- `PRIVATE_KEY` — sender key (only for broadcast; for dry-run any 32-byte hex dummy is accepted, no transaction is sent)
- `CONFIRM_BROADCAST` — must be exactly `YES` to broadcast; default `NO`
- `DEPOSIT_WEI` — optional, default `1000000000000000` (0.001 WPOL)

## Exact commands (from this `broadcast/` directory)

Dry-run / simulation (default, **no `--broadcast`**):

```bash
export POLYGON_RPC="https://polygon.drpc.org"
export PRIVATE_KEY="<32-byte-hex-dummy-or-your-key>"
./run.sh
```

Fork proof (already executed; log in `../evidence/fork_test.log`, test source `../evidence/ExploitFresh.t.sol`):

```text
POLYGON_RPC=https://polygon.drpc.org forge test --fork-url https://polygon.drpc.org -vv
# in a temporary Foundry project whose test/ExploitFresh.t.sol is copied from ../evidence/ExploitFresh.t.sol
```

Preflight-only raw-tx path (prints checks, sends nothing):

```bash
export POLYGON_RPC="https://polygon.drpc.org"
./submit.sh
```

Actual broadcast (explicit confirmation; **not economically viable**):

```bash
export POLYGON_RPC="https://polygon.drpc.org"          # or bloXroute Polygon private RPC
export POLYGON_PRIVATE_RPC="$POLYGON_RPC"
export PRIVATE_KEY="<funded-Polygon-EOA-key>"
export CONFIRM_BROADCAST=YES
./submit.sh        # or: CONFIRM_BROADCAST=YES ./run.sh
```

## Expected output (state at pin)

- Preflight: `asset=WPOL`, `totalShares=0`, `paused=false`, `vaultWPOL=1011536248873001299` wei WPOL (`1.011536248873001299 WPOL`).
- Deposit `1000000000000000` wei (0.001 WPOL) mints `999999999999000` shares.
- Withdraw returns `1012536248871988762` wei WPOL; net captured `1011536248871988762` wei WPOL (~$0.0544 gross; ~$0.0483 net after ~405k gas at 275 gwei).
- Vault residual: `1012537` wei WPOL locked to `1000` dead shares (`totalShares=1000`).

## Abort / preflight conditions (enforced in `Exploit.s.sol` and `submit.sh`)

1. `chainid != 137` → abort.
2. `asset() != WPOL` → abort.
3. `totalShares() != 0` → abort (already swept; first-depositor branch gone).
4. `paused() == true` → abort (owner can pause).
5. `market() != 0` or `deployed() != 0` → abort (vault linked to a market; state changed).
6. Vault WPOL balance or `totalAssets() != 1011536248873001299` → abort (donation changed).
7. `sender` holds WPOL already or insufficient POL for value+gas → tx reverts. Fund the EOA with ~0.15 POL for 5-tx gas (~0.11 POL at 275 gwei) plus 0.001 POL wrap.

## Private mempool / ordering

Polygon PoS has a public mempool and no Flashbots Protect/MEV Blocker mainnet endpoint. Use a private submission route such as **bloXroute Polygon Protect** (its private RPC URL is a credential-bearing env var; never put it in files), or your own Bor node / direct validator RPC. A copycat seeing step 3 (`deposit`) can front-run with its own deposit to capture the donation; private submission avoids this. Worst-case loss is gas (~$0.006) plus the 0.001 WPOL deposit.

## Explorer links

- Vault: https://polygonscan.com/address/0x4A4E4a65C9FF4cC7c6aAB6B0754731648615F6B5
- Implementation: https://polygonscan.com/address/0xdfc7877E6fF217EbE05dE1dc11c7b08557004aa4
- WPOL: https://polygonscan.com/token/0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270

## Rollback / exit plan

The sequence is not atomic across 5 EOA txs. If step 3 (deposit) succeeds but step 4 (withdraw) fails (e.g., RPC issue), the attacker holds vault shares; call `withdraw(shares)` again. If a copycat deposits first, abandon and do not send further txs (loss = wrap/approve gas only). After step 5, WPOL is unwrapped to POL; swap via QuickSwap V2 if desired (USDC output ~0.0544). **Do not bridge the USDC to Ethereum**: Relay rejects <0.2185 USDC and Across minimum is 0.500147 USDC, both above gross output.
