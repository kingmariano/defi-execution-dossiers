# EX-393 — CreateDAO v1 double-vote presale drain package (NO-GO at current state)

**Safety:** this package NEVER signs or sends by default. `PRIVATE_KEY` is read only from the
environment and only when `CONFIRM_BROADCAST=1`; it is never printed or passed on the CLI.
No key or key-bearing RPC URL is stored here.

## What this does (phase 1 + phase 2)

- **Phase 1 (`CreateDAOExploit.s.sol`)**: deploys `CreateDAOExploit` and calls `attack()`.
  `attack()` takes a zero-fee Balancer V2 flashloan of WETH from `0xBA12222222228d8Ba445958a75a0704d566BF2C8`,
  unwraps to ETH, buys DFT from the live Base presale `0x2aA298C4CEe1f388228372a74675E242A570d236`
  (minimum 1.270221594142851660 ETH buys 446,287.75 DFT, enough for 50% quorum after two
  recycled votes), stakes/votes/unstakes, transfers DFT to a helper `Voter2` which stakes/votes
  again, sells the DFT back to the presale, wraps ETH and repays the exact WETH loan (fee = 0).
  It creates two proposals: `proposePresaleWithdraw(PRESALE)` and
  `proposeTransfer(address(0), recipient, expectedTreasuryEth)`.
- **Wait**: proposals end after `votingPeriod() = 3 days` (259,200 s).
- **Phase 2 (`ExecuteProposals.s.sol`)**: anyone calls `DAO.execute(pid1)` then
  `DAO.execute(pid2)`; `withdrawToTreasury()` sends the presale ETH to treasury and
  `transferETH(recipient, amount)` sends it to the recipient set in phase 1.

**Current live state is NO-GO:** presale holds `450,000,000,000,000 wei = 0.00045 ETH`, worth
`$0.6934` at live Base Chainlink ETH/USD `$1,540.95` (pinned block 77,078,364). Exploit gas is
~$0.028 and repatriation L1 gas est. ~$0.37, leaving ~$0.29 net — far below $5. The script's
default preflight therefore aborts with `gross profit below $5 threshold`.

## Addresses (Base, chain id 8453)

| Role | Address |
|---|---|
| DAO v1 (DAOForum) | `0x2FE3973e226269a83aC17bEeE782af7AfEf05407` |
| Presale proxy | `0x2aA298C4CEe1f388228372a74675E242A570d236` |
| Presale impl | `0x2A19401B1586173766F6E9bb8E186519c23b7bC8` |
| Staking | `0x2479ae09301D6e31538A45EF5126d8A5fE0E45bc` |
| DFT token | `0xde076c66eAd84c962248E19CD0099cE36B9B5b38` |
| Treasury | `0xbd8DFA2Aa2EC5C9b452569cF0F9a76069ADaFAa3` |
| Balancer V2 Vault | `0xBA12222222228d8Ba445958a75a0704d566BF2C8` |
| WETH (Base) | `0x4200000000000000000000000000000000000006` |
| Chainlink ETH/USD | `0x71041dddad3595F9CEd3DcCFBe3D1F4b0a16Bb70` |

Explorer: `https://basescan.org/address/0x2aA298C4CEe1f388228372a74675E242A570d236`

## Files

- `CreateDAOExploit.s.sol` — phase-1 Foundry script + exploit helper contracts.
- `ExecuteProposals.s.sol` — phase-2 permissionless execute script.
- `run.sh` — guarded phase-1 runner (dry-run default).
- `submit.sh` — guarded phase-2 runner (requires `CONFIRM_BROADCAST=1` and proposal IDs).
- `unsigned_tx.json` — parameter/call templates (not a signed tx).
- `foundry.toml` — no external libs.

## Commands (env names only)

Phase 1 dry-run (default; no key):
```bash
export RPC_URL="https://mainnet.base.org"
export RECIPIENT="0x000000000000000000000000000000000000dEaD"
export CONFIRM_BROADCAST=0
./run.sh
```
Expected at current state: `presale_eth_wei: 450000000000000`, `gross_usd_cents: 70`, then revert
`ABORT: gross profit below $5 threshold (NO-GO at live state)`. See
`../evidence/preflight_dryrun.log`.

Phase 1 broadcast (only if you accept sub-$5 dust / want technical execution):
```bash
export RPC_URL="https://mainnet.base.org"     # or private RPC
export PRIVATE_KEY="0x..."                    # env only
export RECIPIENT="0xYourAddress"              # must equal vm.addr(PRIVATE_KEY)
export CONFIRM_BROADCAST=1
export BORROW_WEI=1270221594142851660         # optional; default = live quorum minimum
export ALLOW_SUB_THRESHOLD=1                  # required to bypass <$5 abort
./run.sh
```
Record `PROPOSAL_ID_1`, `PROPOSAL_ID_2` and `maturity_timestamp` from the script/tx logs.

Phase 2 (after maturity, permissionless):
```bash
export RPC_URL="https://mainnet.base.org"
export PRIVATE_KEY="0x..."
export PROPOSAL_ID_1="<from phase 1>"
export PROPOSAL_ID_2="<from phase 1>"
export CONFIRM_BROADCAST=1
./submit.sh
```

## Preflight / abort conditions

- chain id must be 8453; Chainlink ETH/USD must be fresh (<1 day old).
- Presale ETH balance > 0; borrow >= 1.270221594142851660 ETH; borrow <= 10 ETH sanity cap.
- Gross USD < $5 aborts unless `ALLOW_SUB_THRESHOLD=1`.
- Broadcast requires `RECIPIENT == vm.addr(PRIVATE_KEY)`.
- Phase 2 aborts if proposals already executed or `block.timestamp < endTime` for either.

## Private mempool / ordering

Base uses the Coinbase-operated FCFS sequencer; there is no canonical permissionless Flashbots-
style builder relay. Submit via the Base sequencer RPC directly (`https://mainnet.base.org`), or
a commercial protected RPC (bloXroute Protect / other) via `PRIVATE_RPC_URL` if available.
Phase 1 is a single atomic tx with flashloan; a copycat could submit the same calls only from its
own address, creating its own proposals (recipient = copycat), so it cannot steal your proposal's
funds. Phase 2 execution is permissionless but the transfer recipient is fixed in proposal 2, so
someone executing first only pays gas for you. Worst-case loss is gas (~$0.02) plus any failed tx.

## Rollback / exit plan

- Phase 1 reverts atomically if any step fails; flashloan is repaid inside the same tx, so no debt remains.
- Proposals are separate from your capital; if you decide not to execute, they simply expire unexecuted (no funds locked).
- After phase 2, treasury/presale ETH is 0; DFT remains in presale/staking/treasury with zero DEX liquidity.
- If phase 1 lands but phase 2 is not executed, nothing is lost beyond gas; anyone can execute later.

## Evidence

`../evidence/live_state_probe.json`, `../evidence/providers_base.json`,
`../evidence/historical_fork_test.log` (historical 3/3 tests including fuzz 1000),
`../evidence/flashloan_fork_test.log` (live fresh-block Balancer 0-fee flashloan exploit at both
1.4 ETH and min 1.270221594142851660 ETH; profit 450,000,000,000,000 wei), and
`../evidence/preflight_dryrun.log`.
