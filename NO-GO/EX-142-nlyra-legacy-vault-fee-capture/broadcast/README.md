# EX-142 broadcast package — NLYRA LYRA Liquidity Vault v1 (Robinhood Chain 4663)

**Verdict in repository:** NO-GO (expected all-in net ≈ $0.020, far below the $5 minimum; see `../REPORT.md`). This package is kept complete and auditable so the path can be reproduced or re-evaluated.

## What it does

1. Calls `LYRA Liquidity Vault v1` (`0x277Db43abE111744b1Fb7C2683c9244268ed24a6`) `deposit()` with `0.002 ETH`.
   - `nav()` omits accrued uncollected Uniswap V3 LP fees, so the new depositor mints shares at an understated NAV.
2. Immediately calls `withdraw(shares, 0)`, which sweeps the pending LP fees into the vault and pays the depositor their enlarged share fraction, net of the vault exit/performance fees.
3. At the pinned state the dry-run gross delta is `57,477,073,124,782 wei` (~$0.0885 at $1,540.48/ETH). After L2 gas (~$0.0291 before bridge/repatriation) it is ~$0.0595; canonical L1 bridge/claim gas (~$0.039) reduces all-in net to ~$0.020.

## Files

- `script/Exploit142.s.sol` — Foundry script using `vm.startBroadcast(uint256)` in live mode only. Reads `PRIVATE_KEY`, `RPC_URL`, `CONFIRM_BROADCAST`, optional `FORK_BLOCK`, `DEPOSIT_WEI`, `MIN_ETH_OUT_WEI` from the environment. No key or key-bearing URL is stored in any file.
- `foundry.toml` — solc 0.8.24 configuration (no external libs needed).
- `run.sh` — default `--dry-run` (no transactions sent, no private key required); `--broadcast` requires `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY`.
- `submit.sh` — explicit guarded broadcast wrapper.
- `unsigned_txs.json` — unsigned transaction templates and example calldata at pin 145905275.

## Exact commands

```bash
cd execution-campaign/reports/EX-142-nlyra-legacy-vault-fee-capture/broadcast

# 1) Provide an RPC URL for Robinhood Chain (chainId 4663) from your environment. Do not embed keys in files.
export RPC_URL="<your Robinhood Chain RPC URL>"
# optional reproducible pin (needs an archive-capable RPC):
# export FORK_BLOCK=145905275

# 2) Dry-run (default; simulates on a local fork, sends nothing, prints no keys):
./run.sh --dry-run

# 3) Broadcast only after reviewing the dry-run and the unsigned templates:
export CONFIRM_BROADCAST=YES
export PRIVATE_KEY="<your EOA private key from your secret manager>"
./submit.sh
```

The script derives the sender from `PRIVATE_KEY` with `vm.addr`; it never writes or prints the key. Do not put a key in shell history or files.

## Expected output

- Dry-run at pin 145905275 (archive fork):
  - `Preflight("navBefore", 345910590541055)`
  - `Preflight("totalSharesBefore", 300000000000000)`
  - `Preflight("mintedShares", 1734552269884283)`
  - `ProfitDelta(+57477073124782)` (gross before gas)
- Live broadcast sends two transactions from the derived EOA:
  - `deposit()` with `value=2000000000000000 wei`
  - `withdraw(shares, minEthOut)` with runtime shares
- Post-state check: `V1.shares(sender) == 0` and ETH balance increased by the measured delta minus gas.

## Preflight / abort conditions

Abort (do not broadcast) if any of these is true:

- `V1.nav() == 0`, `totalShares() == 0`, `positionCount() != 2`, or `seasonCap()` below the deposit.
- `address(V1).code.length == 0` or the code hash/size changed from `0xa65c276a...` / 13,142 bytes.
- The dry-run `ProfitDelta` is not positive, or `mintedShares == 0`.
- `sender.balance` is below the deposit value plus gas (send ~0.00205 ETH to cover 0.002 ETH deposit + L2 gas).
- L2 `baseFeePerGas` is above ~0.04 gwei (the break-even base fee is `57,477,073,124,782 / 942,431 ≈ 0.061 gwei`; leave margin for priority fee and state variation).
- Wrong chain: `chainId` must be 4663. Sending to the wrong chain or wrong contract loses gas only if it reverts, but never send to an unverified address.

If the deposit lands but the withdraw fails (for example gas too low), the EOA simply holds V1 shares; call `withdraw(shares, 0)` again from the same EOA. No admin or third party is needed, and the position is not locked by time.

## Explorer / references

- Explorer: `https://robinhoodchain.blockscout.com/address/0x277Db43abE111744b1Fb7C2683c9244268ed24a6`
- Related same-bug vault V2 (not net-positive at pin): `0xAa633E2Ed66A90d39a58cF183df01B7EC3d6756A`
- NLYRA token: `0xB9d3824149aD8ac984153CcEc91D5a2405d1FB95`
- WETH: `0x0Bd7D308f8E1639FAb988df18A8011f41EAcAD73`
- NLYRA/WETH 1% pool: `0x483C24d1e36Df01b650F1E9BEEB2a1c31C005C39`

## Cross-chain funding / repatriation (ETH treasury)

- **ETH → Robinhood Chain:** canonical Arbitrum Delayed Inbox on Ethereum mainnet `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D`, function `depositEth()` selector `0x439370b1` (docs.robinhood.com/chain/bridging; protocol contracts page). Estimated 92,957 gas on L1; at current L1 base fee ~0.1045 gwei ≈ $0.015. Credit to the same EOA on chain 4663 in ~10 minutes. Fallback: third-party intents bridge (Across/Relay) or CEX withdrawal to chain 4663 (check support before using).
- **Robinhood Chain → ETH:** L2 withdrawal via ArbSys precompile `0x0000000000000000000000000000000000000064` to the Ethereum Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9`; 7-day challenge period, then claim on Ethereum paying L1 gas (estimated ~130k gas ≈ $0.020 at current L1 base fee). Fallback: keep the tiny ETH balance on Robinhood Chain as future gas, or use a third-party bridge if it supports ETH and is cheaper than the $0.06 profit (none was cheaper at quote time).
- **Net effect on verdict:** repatriation costs (~$0.039) consume most of the $0.059 on-chain net; all-in net ~$0.020, below the $5 GO floor and requiring ~7 days to move ETH back. Do not broadcast economically.

## Private mempool / ordering

- Robinhood Chain is an Arbitrum Nitro Orbit L2 with a single sequencer (`miner 0xA4b000000000000000000073657175656e636572`; sequencer endpoint documented at `https://sequencer.mainnet.chain.robinhood.com`). There is no public Flashbots-style relay or public mempool for this chain.
- Submit directly to the sequencer/RPC endpoint; the two calls are deterministic and atomicity-sensitive only for ordering. Because the gross profit is ~$0.088, a copycat would have to pay the same L1 bridge cost and L2 gas; still, avoid publishing the raw tx before landing, do not use a public pending-tx aggregator, and use a single EOA with adequate gas so both calls land sequentially.
- No private bundle service was found for chain 4663; this is recorded as a residual MEV/ordering risk, not a reason to spend capital.

## Rollback / exit plan

- Original capital (0.002 ETH) is returned by `withdraw` on the same chain; if the first tx fails nothing is locked; if the second fails, retry `withdraw(shares, 0)` with the same EOA.
- Worst-case loss if gas spikes or withdraw reverts: L1 deposit gas (~$0.015) + L2 gas (~$0.029) + any price move on the tiny 0.002 ETH while unwinding (~$0.088 max gross variation). Principal itself is not at risk of theft by third parties beyond the vault's existing code and normal withdrawal fees.
