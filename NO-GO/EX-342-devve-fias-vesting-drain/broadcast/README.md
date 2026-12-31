# EX-342 broadcast package — DevvE / Fias vesting proxies (Ethereum)

**Verdict: NO-GO (`no_go`). Do not broadcast without understanding both blockers**
(1) the drain can only be received by a msg.sender that is an existing whitelisted
investor address (e.g. historical ALICE `0x83A7cb0f21F68Aa0c8ae01EE7D404042F1d06608`)
— a fresh helper EOA cannot withdraw; (2) even if such a key is held, draining
1,256.079446 FIAS realizes only `0.000004481824847168` WETH (`$0.0069`) against
`~$0.19` gas at 2026-12-30 state (net `~-$0.18`).

## Files
- `script/FiasVestDrain.s.sol` — Foundry script. Default `EXEC_MODE=dryrun` is a
  read-only fork simulation (pranks a historical investor + fresh helper; no keys
  used, no broadcast). `EXEC_MODE=broadcast` requires the explicit env gates below
  and reads keys only from env (`PRIVATE_KEY` = fresh helper key, `INVESTOR_PRIVATE_KEY`
  = key of historical investor `0x83A7...`).
- `test/FiasFresh.t.sol` — fresh-pin fork test at block 26740698: positive
  existing-investor drain on `0x2e76...` + fresh-EOA negative control.
- `unsigned_tx.json` — unsigned calldata templates for all 6 calls (add + withdraw
  for the 3 funded proxies).
- `run.sh` — preflight + dry-run only (no key required).
- `submit.sh` — broadcast wrapper; refuses unless all confirmation gates equal `YES`.

## Addresses (Ethereum mainnet, chain id 1, pinned block 26740698)
- FIAS token: `0x1d64231E179f074BAA3f22d44a6Ca3a2670b2709` (18 dec)
- FiasPrivateVestingProxy: `0x2e76e0B3bb0A71EC913e12a99e5B8CC2F71207Fd` (impl `0xE53B5021D5d3864F811d6b2d982D5c099238056A`) — 223.169185050960000119 FIAS
- FiasSAFTVestingProxy: `0x7A9ECcc3ED80bd0f028044e1fdEA05ee5655A4C8` (impl `0x7c701512FFC8C912bE92A4f054d93cf5AD87e452`) — 1025.586049883640000357 FIAS
- FiasDevvDropVestingProxy: `0xC2A0dB4d8dd48db343CFe4Ae151AC975F5A08a75` (impl `0xfd24629ebd30F82F8c4a1a6bC098fd2321b44BDb`) — 7.324211111111112170 FIAS
- Zero-balance family: FiasPublicVestingProxy `0xbd6202be3a7618F48b912b0f2f0e226005A81Dc1`, old DevvDrop `0xCc439b2DdDA74591d8f0779e6AC4d8Fd033f4B3A`
- DODO DVM FIAS/WETH exit pool: `0xde599d33b23231fcd144e53b87612d20ac6cca9e`
- Signer recovered from historical signatures: `0xeee499c5691439cd88d0419EC216D1c4bAc942f7`
- Historical investor used by templates: `0x83A7cb0f21F68Aa0c8ae01EE7D404042F1d06608`

Explorer links: `https://etherscan.io/address/0x2e76e0B3bb0A71EC913e12a99e5B8CC2F71207Fd`,
`https://etherscan.io/address/0x7A9ECcc3ED80bd0f028044e1fdEA05ee5655A4C8`,
`https://etherscan.io/address/0xC2A0dB4d8dd48db343CFe4Ae151AC975F5A08a75`,
`https://etherscan.io/address/0xde599d33b23231fcd144e53b87612d20ac6cca9e`.

## Commands (env var names only; never commit keys or key-bearing URLs)
```bash
cd execution-campaign/reports/EX-342-devve-fias-vesting-drain/broadcast
export RPC_URL="https://ethereum-rpc.publicnode.com"   # or your archive RPC
./run.sh --dry-run
# Fork test (needs archive state at 26740698):
ETH_RPC="$RPC_URL" forge test -vv --match-contract FiasFreshTest
```
Dry-run expected output (at fork block 26740698): `Script ran successfully` and logs
showing `private_before=223169185050960000119`, `saft_before=1025586049883640000357`,
`drop_before=7324211111111112170`, then after values `1`/`1`/`0` and
`alice_gain≈1256079446045711112646`. The fork test logs
`private_before: 223169185050960000119`, `private_after: 1` for the positive test and
PASS for `test_freshEOBCannotWithdraw` (fresh EOA `transfer` / withdraw attempt cannot
receive because `Investors[BOB]` is zero and forged signer recovery fails).

## Guarded broadcast (NOT recommended — NO-GO)
Do not run unless you actually control the historical investor key and accept a
guaranteed net loss of ~$0.18. Required env: `RPC_URL`, `PRIVATE_KEY` (fresh helper
EOA with ETH for gas), `INVESTOR_PRIVATE_KEY` (must derive to `0x83A7...`),
`CONFIRM_BROADCAST=YES`, `CONFIRM_INVESTOR_ROLE=YES`, `ACKNOWLEDGE_NEGATIVE_NET=YES`.
```bash
# Optional private-mempool relay (Ethereum mainnet): Flashbots Protect
export PRIVATE_RPC_URL="REDACTED"   # or https://rpc.mevblocker.io
./submit.sh
```
Ordering/front-running: the two-step sequence writes `Investors[ALICE]` in the add
tx then withdraws to ALICE in the withdraw tx; a searcher seeing the add tx can try
to front-run the withdraw from ALICE only if they control ALICE (they do not), so
use Flashbots Protect/MEV Blocker for both txs. Abort conditions enforced by script:
chain id 1; helper not already added; helper nonce unused; investor nonce for the
other-user timestamp unused; historical signatures recover `0xeee499...`; all three
balances > 0. If any check fails, stop.

Rollback/exit: transactions are irreversible; after withdraw the FIAS sits at the
investor EOA and the only observable exit is DODO DVM `sellQuote` (quoted
`0.00000448` WETH for the full 1,256.079446 FIAS, far below gas). No bridge needed
(mainnet is the treasury chain). Keep funds on Ethereum; do not execute for profit.
