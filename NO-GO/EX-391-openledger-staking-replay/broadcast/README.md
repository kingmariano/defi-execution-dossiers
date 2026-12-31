# EX-391 — OpenLedger Staking EIP-712 replay — Ethereum mainnet

**Verdict:** NO-GO · **Category:** `no_go` (recipient/manager signature gate; no permissionless path for an external attacker)
**Pinned evidence block:** `26740774` (`0xedda5a19af23c64ceaa85df3a9a334248c5c524fcbb923c48ee95a80b8b3295a`, 2026-12-30T04:36:11Z)
**Conditional value if recipient key controlled:** ~$1,746.52 net on p1 max permit (23,926.98 OPEN); **expected net now for us: $0.**

## Why this package cannot be broadcast profitably by us

`Staking.requestUnstakeWithCommitment` builds its EIP-712 digest with `msg.sender` as `recipient` and requires `ECDSA.recover(digest, permit) == config.manager`. The replay bug is real (Solady `ECDSA.recover` accepts 64-byte EIP-2098 compact and 65-byte high-s variants, while `commitStake` keys `replayGuard` on raw signature bytes), but **only the signed recipient can call `requestUnstakeWithCommitment`**. All 4,616 historical recipients scanned are EOAs (4,613) or EIP-7702 MetaMask Delegator smart accounts (3, requiring owner/EntryPoint authorization); none is a permissionless contract. p1-p6 config 1 has `isPublic=false`, so no permissionless `stake()`; only the off-chain manager's signed EIP-712 permit creates stakes. An external attacker with a fresh key cannot obtain a permit on-chain, cannot pass the recipient digest check, and flashloans cannot forge a manager signature or change `msg.sender`. The fork proof shows attacker `0xBEEF` fails `Unauthorized` and Bank balance is unchanged.

The package is complete and auditable; default mode is read-only preflight/simulation. Broadcast is intentionally gated behind `CONFIRM_RECIPIENT_CONTROL=YES`, `PRIVATE_KEY` matching the signed recipient, and an EIP-712 manager-signature check inside the script.

## Files

- `run.sh` — default `--dry-run`: cast preflight + Solidity preflight simulation (no key/no broadcast). `--simulate`: local fork proof of recipient-only replay (uses `vm.prank(recipient)`, no key, no broadcast).
- `submit.sh` — default dry-run simulation; only `PHASE=replay --broadcast` with explicit env confirms can broadcast.
- `script/Preflight.s.sol` — checks chain id 1, p1 config manager/bank/token/isPublic=false, nextStakeId 894, bank 179,826.474760263559673645 OPEN, original signature replayGuard=true, logs `NO_GO_GATE` and `PREFLIGHT_OK`.
- `script/Replay.s.sol` — `PHASE=scan|simulate|replay`; reconstructs compact/high-s variants from `SIG_P1`; broadcast path verifies `vm.addr(PRIVATE_KEY)==RECIPIENT` and `ecrecover(digest)==config.manager` before sending two `commitStake` + two `requestUnstakeWithCommitment`.
- `unsigned_tx_plan.json` — unsigned calldata/intent for p1 id 894/895; includes variant hex and no keys.
- `lib/forge-std/` — vendored dependency (not listed in verdict.json).

## Env vars (names only; never write values in files)

`RPC_URL` (Ethereum mainnet RPC), `PRIVATE_RPC_URL` (Flashbots Protect `REDACTED` or MEV Blocker `https://rpc.mevblocker.io`), `PRIVATE_KEY` (env only; only for conditional broadcast), `RECIPIENT`, `CONFIG_ID` (default 1), `START_TIME` (default 1757709686), `NONCE` (default 8771863984739847580), `AMOUNT` (default 11963000000000000000000), `CONFIRM_BROADCAST=YES`, `CONFIRM_RECIPIENT_CONTROL=YES`.

## Exact commands

Dry-run / NO-GO preflight:
```bash
cd execution-campaign/reports/EX-391-openledger-staking-replay/broadcast
export RPC_URL="https://mainnet.gateway.tenderly.co"   # or any Ethereum archive RPC
./run.sh --dry-run
```
Expected: chain_id=1, head near 26740774+, `nextStakeId=894`, `bank_OPEN=179826474760263559673645`, `config1_isPublic=false`, `original_sig_replayGuard 1`, `PREFLIGHT_OK`, `NO-GO package ready`.

Local fork recipient-only simulation (no broadcast):
```bash
./run.sh --simulate
```
Expected: `SIMULATED_PAYOUT_TWO 23926983280478227581380` and `RECIPIENT_GATE_ONLY_NO_UNAUTHORIZED_USE`. This proves the bug and that only the signed recipient can consume variants.

Conditional broadcast (ONLY if you are the signed recipient and control `0x10e9…aC70`; otherwise impossible):
```bash
export PRIVATE_KEY="<env-only recipient key>"; export RECIPIENT=0x10e987c11835BCd36975449BD45C8222e5a9aC70
export PRIVATE_RPC_URL="REDACTED"
export CONFIRM_BROADCAST=YES CONFIRM_RECIPIENT_CONTROL=YES
./submit.sh --phase replay --broadcast
```
On success p1 Bank decreases by 23,926.983280478227581380 OPEN into recipient wallet; sell via LayerZero OFT bridge to BSC + PancakeSwap V3 (see REPORT §2). Do not run for any other recipient.

## Addresses / explorer links

- Staking p1: `0x339c888C71605937661F58F6115B693f6a62057D` — https://etherscan.io/address/0x339c888C71605937661F58F6115B693f6a62057D
- Bank p1: `0xd12A277f2F0f66d187F6cEaf32654bBBeFFdb143` — https://etherscan.io/address/0xd12A277f2F0f66d187F6cEaf32654bBBeFFdb143
- OPEN token: `0xA227Cc36938f0c9E09CE0e64dfab226cad739447` — https://etherscan.io/address/0xA227Cc36938f0c9E09CE0e64dfab226cad739447
- OpenOFTAdapter: `0xb548A9D3E8A3fbd821BD52fB915d752BDc8Cf679` — https://etherscan.io/address/0xb548A9D3E8A3fbd821BD52fB915d752BDc8Cf679
- BSC OPEN/USDT PancakeSwap V3 pool: `0x419f8539c423D66dc42Bd80D6f0Bdd6fD4C21DCe` — https://bscscan.com/address/0x419f8539c423D66dc42Bd80D6f0Bdd6fD4C21DCe
- Manager p1: `0x4EF9bCfC4f5916ee3e610d04D563701e7e13F9Ba`

## Preflight abort conditions

Wrong chain id; p1 codehash mismatch; nextStakeId/bank/config manager changed unexpectedly; original signature not in replayGuard (would mean original still unspent); variant already consumed; `PRIVATE_KEY` address != `RECIPIENT`; ecrecover for variant != config.manager; `isPublic=true` or manager changed; missing env confirms; recipient is not `0x10e9…`. Broadcast script aborts on any condition before sending.

## Private mempool / ordering

Ethereum mainnet: use **Flashbots Protect** `REDACTED` or **MEV Blocker** `https://rpc.mevblocker.io` as `PRIVATE_RPC_URL`; exact command: `CONFIRM_BROADCAST=YES CONFIRM_RECIPIENT_CONTROL=YES ./submit.sh --phase replay --broadcast`. Copycats cannot steal the payout because `requestUnstakeWithCommitment` checks `msg.sender` against the signed recipient digest; a copycat could only pre-commit the variant (creating a stakingId) which the recipient can still consume. Keep the variant bytes/recipient key private and submit privately to avoid variant griefing.

## Rollback / exit plan

- `commitStake` succeeds but `requestUnstakeWithCommitment` fails: commitment remains in `stakeCommitments[id]`; recipient can retry with correct parameters or leave harmless storage; gas ~$0.5.
- If only one variant succeeds: recipient receives 11,963.49 OPEN; retry the second variant on the remaining stakingId; no principal at risk.
- After payout: OPEN cannot be sold on Ethereum (zero DEX liquidity); bridge via OpenOFTAdapter to BSC then sell on PancakeSwap V3; if bridge fails, hold OPEN (mark-to-market only, no cash) or retry with LayerZero options. Worst-case loss for recipient: Ethereum gas (~$0.93 at 0.70 gwei) + LayerZero fee (~$1.53) = ~$2.46 before proceeds; no principal.
