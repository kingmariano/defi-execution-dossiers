# EX-129 — UniVoucher (Base + 6 sibling chains) — broadcast package

**Verdict: NO-GO** (category `no_go`). The bug is real and fork-proven against the
deployed bytecode, but it requires a **victim-signed pending `redeemCard` transaction**
whose signature the attacker copies; no such pending transaction or signature exists on
chain or in any observable public mempool at the pinned state, and the attacker cannot
manufacture a valid `slotId` signature. This package is provided so the path is auditable
and executable only if a victim transaction is actually observed.

## Live state (pinned Base block 74,767,949, timestamp 2026-12-24T20:26:05Z)

- Contract `0x51553818203e38ce0E78e4dA05C07ac779ec5b58` on Base (and same runtime on
  Ethereum, BSC, Polygon, Arbitrum, Optimism, Avalanche).
- Runtime size 14,448 bytes; SHA-256
  `0x720d5a2f0e9b9a38684dbd8a7977ae32a3694e11ef9ebe58b36f30fd8a7e3ec8` (matches dossier).
- `feePercentage()=100` (1% bps), `nextCardNumber()=2828`, `owner()=0x0898B609C1AEFF4dd53F0548d42780Fb297534A1`.
- Live Base TVL: 0.000620220100035201 ETH + 158.5544 USDC + 0.286279 USDT = **$159.77**.
  Total across all 7 chains = **$196.00**; maximum 1% partner skim from an entire chain's
  TVL (Base) is **$1.598**, below the $5 GO floor. Sample active cards `1022823`–`1022827`
  hold only 1 wei ETH each (partner fee min 1 wei, below gas).
- No `CardRedeemed`/contract logs in the last 10,000 Base blocks; no pending victim tx.
- Fork proof at block 74,767,949: deployed contract, 10 ETH synthetic victim card, attacker
  copies signature and sets `partner=attacker`; attacker gain `0.1 ETH`, victim `to`
  receives `9.9 ETH`; `redeemCardGas=151,433`; 5/5 tests pass (`evidence/forge_live_fork.log`,
  `evidence/UniVoucherLiveFork.t.sol`).
- Negative controls: attacker cannot redeem live active dust card without valid signature
  (`Invalid signature`), cannot call `withdrawFees`; Balancer V2 flashloan of 0.01 WETH
  repaid same tx with 0 fee (flashloan unnecessary: gas-only capital ~$0.0016).

## Files

- `script/BroadcastFrontrun.s.sol` — Foundry script; dry-runs by default and returns with
  NO-GO if victim env is absent; only calls `vm.startBroadcast` when `CONFIRM_BROADCAST=YES`.
- `run.sh` — default dry-run (`forge script` without `--broadcast`); `--broadcast` requires
  `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY`; chain-id checked == 8453.
- `submit.sh` — explicit broadcast wrapper (requires env confirmation, key, victim calldata).
- `build_unsigned_tx.py` — builds unsigned Base tx JSON from observed victim calldata env.
- `unsigned_tx_template.json` — valid unsigned tx structure against live 1-wei card
  `1022827` with a dummy signature (reverts Invalid signature); **template only**.
- `foundry.toml`, `remappings.txt`, `lib/forge-std/` — vendored Foundry test framework
  (`lib/` is not listed in `verdict.json.files` per campaign rules).

## Commands (copy-paste; env variable names only, never paste keys into files)

```bash
cd execution-campaign/reports/EX-129-univoucher-unbound-partner/broadcast
export BASE_RPC_URL="https://mainnet.base.org"   # or your private/public Base RPC
./run.sh --dry-run

# Only if a real victim-signed pending redeemCard is observed:
export VICTIM_CARD_ID="<cardId from pending tx>"
export VICTIM_TO="<to address from pending tx>"
export VICTIM_SIG="0x<65-byte signature from pending tx>"
export ATTACKER_ADDRESS="<your attacker address>"
python3 build_unsigned_tx.py > unsigned_tx.json

# Simulation with the live fork (no broadcast):
PRIVATE_KEY="0x<your-key>" ./run.sh --dry-run

# Broadcast (explicit confirmation; only after reviewing unsigned_tx.json):
export CONFIRM_BROADCAST=YES
export PRIVATE_KEY="0x<your-key>"
export PRIVATE_RPC_URL="<private/protected Base RPC>"
./submit.sh
```

`PRIVATE_KEY` is read only from env by the Foundry script; it is never printed or stored.
Expected current dry-run output (missing victim env): prints
`NO-GO preflight: no victim-signed pending redeemCard calldata env ...` and exits 0 without
signing/sending. Expected broadcast refusal: exits 2 unless confirmation + key + victim env
are present; even with them, `getCardData` reverts if card inactive/already used.

## Preflight checks and abort conditions

- Chain id must be 8453; `feePercentage()==100`.
- Victim `cardId` must be active (`getCardData(cardId).active == true`), `redeemedBy` and
  `partnerAddress` both zero; 65-byte signature required; script does not check off-chain
  signature before the call — simulation reverts `Invalid signature` if wrong.
- Abort if no observable pending `redeemCard`; do not send speculative transactions (each
  failed tx costs ~$0.0016 gas at pinned basefee/priority).
- Abort if card inactive, signature length != 65, chain id != 8453, or simulation reverts.

## Private mempool / ordering route

Base is an EVM L2 with a centralized Coinbase sequencer and **no public mempool** like
Ethereum mainnet; transactions go directly to the sequencer. The attack therefore cannot be
triggered from Base state alone: it requires observing a victim's signed `redeemCard` in a
public mempool/RPC relay on a chain where the victim exposes it (Ethereum mainnet, BSC,
Polygon, etc.) or by front-running within a shared ordering channel before inclusion.
For sibling Ethereum mainnet submission, use a private route: **Flashbots Protect**
`REDACTED` or **MEV Blocker** `https://rpc.mevblocker.io`:
`forge script script/BroadcastFrontrun.s.sol:BroadcastFrontrun --rpc-url $PRIVATE_RPC_URL --broadcast -vvv`.
For Base, submit through a protected/private RPC or sequencer path (`PRIVATE_RPC_URL`), never
a public pending tx feed if copycats can observe it; the attacker's tx itself is atomic and
small (gas ~$0.0016), so worst-case copycat loss is gas only. Mitigation for the victim is
private submission, which eliminates the attack entirely.

## Explorer / rollback

- Contract: `https://basescan.org/address/0x51553818203e38ce0E78e4dA05C07ac779ec5b58`
- Transaction template: submit via your own RPC; no tx hash exists (no broadcast performed).

Rollback: the attacker sends no principal, locks no funds, and buys no token; if front-run
loses the race or the card is already redeemed, only the ~$0.0016 gas is lost. No approval
or token balance is left behind. The only "exit" is the partner transfer that occurs inside
the same atomic `redeemCard` call (native ETH or ERC-20 to attacker), so there is no second
transaction or bridge leg for the profit on Base; bridging to ETH treasury costs a fixed fee
(~$0.077 on 0.001 ETH via deBridge) which alone consumes ~5% of the $1.60 theoretical cap.

## Abort conditions (do not broadcast)

- No live victim-signed pending `redeemCard` calldata, or card already inactive/redeemed.
- `CONFIRM_BROADCAST != YES`, missing `PRIVATE_KEY`, chain id != 8453.
- Any deployment bytecode/code-hash change, fee change, or contract upgrade (none: immutable
  singleton, but re-check at run time).
- If the theoretical profit is below gas + bridge costs (always true at current live TVL:
  1% of $159.77 = $1.598; net after $0.0016 gas and ~$0.077 Base->ETH fixed fee < $5).
