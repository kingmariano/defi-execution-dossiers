# EX-419 Zero1 Labs — DailyVesting v3 unfunded-yield carry — guarded broadcast package

**Verdict: GO (`maturity_gated`, confidence MEDIUM).** The bug is live at Ethereum mainnet block
**26746630** (`0x4bc1ad3a4239d926fbb0b2585e56a00f434e65be194348cd473180fbf7db6966`,
`1798676171` = 2026-12-31T00:16:11Z). `DailyVesting v3` (`DAILY3`
`0x8DBA1f564458dd46283ca3a4CDf6CA019963aB42`, impl `0x35aa68e3FFC13E5732fC6f03A1e1f2ddc35A8802`)
pays 25% APR (360-day formula) with no reward reserve; all interest comes out of the vault's
existing DEAI balance. A fresh fork reproduces the full cycle:

- Stake **0.3115 ETH** (all-in **$499.22** incl. conservative 1.2M gas) → buy **1,168,594.476 DEAI** → stake in DAILY3.
- Wait **23,667,687 s (273.93 days)** → claim **1,390,896.498 DEAI** (principal + 222,302.021 DEAI interest) → sell DEAI→WETH→ETH.
- Fork result: **0.356490637 ETH** out; gross gain **0.044990637 ETH**; after 1.2M gas at pin
  (0.3664 gwei) **net +0.044550931 ETH = $71.30** at Chainlink ETH/USD $1,600.36.
- `claim()` is linear over the lock: partial claims before maturity pay a pro-rata slice of principal + interest
  (same-block claim = 0), so exposure can be reduced during the 274-day wait.

> **Do not broadcast** unless you have read `../REPORT.md` and accept the owner-rescue / 274-day
> price-liquidity risk. Never put a private key in a file or on the command line. Use env only.

## Addresses (Ethereum mainnet, chain id 1)

| Role | Address | Codehash (keccak256 at pin) |
|---|---|---|
| DAILY3 proxy | `0x8DBA1f564458dd46283ca3a4CDf6CA019963aB42` | `0x4d9be648...5dd83e` (2227 B) |
| DailyVesting impl | `0x35aa68e3FFC13E5732fC6f03A1e1f2ddc35A8802` | `0x16eced29...59b5cb` (6229 B) |
| DEAI proxy/token | `0x1495bc9e44Af1F8BCB62278D2bEC4540cF0C05ea` | `0x4d9be648...5dd83e` (2227 B) |
| WETH | `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` | `0xd0a06b12...bb25e23` |
| Uniswap V3 SwapRouter | `0xE592427A0AEce92De3Edee1F18E0157C05861564` | `0xbb90113d...33e7ea` |
| Uniswap V3 DEAI/WETH pool (fee 3000) | `0x1385Fc1Fe0418ea0B4Fcf7Adc61FC7535AB7F80d` | `0x31db7d4c...6cd1b16` |
| Owner EOA (ProxyAdmin owner) | `0xFA330efFB7E7ee28eF11e4D0460391E9fc4409e2` | owner last tx 2026-08-07 |

Pinned vault state: `isVestingStop=false`, `isClaimStop=false`, `lockPeriod=23667687`,
`APY=25e25` (25%), `totalVesting=17094163.060166880383591950 DEAI`,
`DEAI.balanceOf(DAILY3)=5422482.722852778467418397 DEAI` (sufficient for our ~222,302 DEAI interest).
Uniswap V3 pool at pin: `21,298,462.516165048489724580 DEAI / 1.495852922201476838 WETH`, fee 3000, tick `-153412`.

## Files

- `src/EX419Cycle.s.sol` — Foundry script. `PHASE=dryrun` (default, no key): local fork simulation
  of wrap→swap→stake→warp lock→claim→swap→unwrap and asserts gross > 0.03 ETH. `PHASE=stake` and
  `PHASE=claim` use `vm.startBroadcast(pk)` with `PRIVATE_KEY` from env and require
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX419`. Slippage guards: `MIN_DEAI_OUT` default 1,050,000e18,
  `MIN_WETH_OUT` default 0.33 ETH (adjust if changing size or doing early partial claim).
- `test/EX419Fork.t.sol` — fresh-pin fork tests (7/7 PASS): vault comparison, size sweep, v4 365d,
  owner rescue negative/positive control, flashloan balance checks, same-block claim=0.
- `run.sh` — read-only preflight + dry-run default. Never reads a private key.
- `submit.sh` — explicit broadcast wrapper (requires `CONFIRM_BROADCAST`, `PRIVATE_KEY`,
  `BROADCAST_RPC_URL`; runs preflight first, then `forge script ... --broadcast`).
- `unsigned_txs.json` — unsigned stake/claim transaction templates (demo attacker; regenerate amounts after swap).
- `foundry.toml` — solc 0.8.28, optimizer, via_ir.

## Env vars (names only — never paste values into files)

| Env | Purpose |
|---|---|
| `READ_RPC_URL` | Archive/read Ethereum mainnet RPC (or set `INFURA_API_KEY`; script builds `https://mainnet.infura.io/v3/$INFURA_API_KEY`) |
| `BROADCAST_RPC_URL` | Private broadcast RPC: `REDACTED` or `https://rpc.mevblocker.io` |
| `PRIVATE_KEY` | Broadcast only; read from env by Foundry `vm.startBroadcast` |
| `STAKE_WEI` | Optional; default `311500000000000000` (0.3115 ETH) |
| `MIN_DEAI_OUT` | Optional; default `1050000000000000000000000` (1.05M DEAI) |
| `MIN_WETH_OUT` | Optional; default `330000000000000000` (0.33 ETH) |
| `CONFIRM_BROADCAST` | Must equal `YES_I_UNDERSTAND_EX419` for stake/claim broadcast |

## Exact commands

```bash
cd execution-campaign/reports/EX-419-zero1-labs-unfunded-yield-insolvency/broadcast

# 1) Read-only preflight (no key, no tx)
READ_RPC_URL="<your archive Ethereum RPC>" ./run.sh --preflight

# 2) Dry-run fork simulation at pinned block 26746630 (no key, no tx)
READ_RPC_URL="<your archive Ethereum RPC>" ./run.sh --dry-run

# 3) Broadcast STAKE phase once, from your own wallet (private RPC)
export PRIVATE_KEY="<from secure env/keystore; never paste into files>"
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX419
export BROADCAST_RPC_URL=REDACTED
READ_RPC_URL="<your archive Ethereum RPC>" ./submit.sh stake
# record maturity = stake block timestamp + 23,667,687 s (for a 2026-12-31T00:16:11Z stake: 2027-09-30T22:37:38Z)
# optionally run PHASE=claim early for a linear partial claim with a lower MIN_WETH_OUT

# 4) Broadcast CLAIM+EXIT after lockPeriod elapsed
READ_RPC_URL="<your archive Ethereum RPC>" ./submit.sh claim
```

Direct Forge equivalent (simulation only, no `--broadcast`):

```bash
PHASE=dryrun STAKE_WEI=311500000000000000 forge script src/EX419Cycle.s.sol:EX419Cycle \
  --fork-url "$READ_RPC_URL" --fork-block-number 26746630 -vv
```

## Preflight / abort conditions (hard-coded in `run.sh` and script)

1. `eth_chainId == 1` and all six code hashes match pin; DAILY3 EIP-1967 impl slot must still be
   `0x35aa68e3FFC13E5732fC6f03A1e1f2ddc35A8802` with codehash `0x16eced29...`.
2. `isVestingStop == false`, `lockPeriod == 23667687`, `APY == 25e25`; DAILY3 DEAI balance ≥ 300,000 DEAI;
   Uniswap V3 pool WETH balance ≥ 0.5 WETH.
3. Script checks `MIN_DEAI_OUT` / `MIN_WETH_OUT`; claim checks `getContractInfo(who).amountToWithdraw > 0`
   and DAILY3 DEAI balance ≥ amount due (claim reverts if the vault is short).
4. Broadcast requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX419`; `submit.sh` runs preflight first.
5. Dry-run must show positive gross > 0.03 ETH and log expected claims.

## Private mempool

Ethereum mainnet has a public mempool. Set `BROADCAST_RPC_URL` to **Flashbots Protect**
`REDACTED` or **MEV Blocker** `https://rpc.mevblocker.io`; submit with
`./submit.sh stake|claim`. Stake is time-locked (a copycat cannot steal your position), but the
exit claim+sell reveals a ~$572 swap; a public withdrawal could be sandwiched, so use the private RPC
or a Flashbots bundle for the claim/exit. Do not submit the exit to the public mempool.

## Rollback / exit plan

- If `stake` tx reverts: no position opened; only gas lost (~$0.1). Retry after preflight.
- If `claim` tx reverts (vault insufficient / paused / owner rescue): do **not** keep retrying blindly;
  check `isVestingStop` and vault DEAI balance. Partial earlier claims reduce exposure; worst case is
  the unclaimed principal (~$498.51) locked in DAILY3.
- If the swap reverts after a successful claim, the DEAI is in your wallet; retry swap/sell with fresh
  `MIN_WETH_OUT`, split size, or use 1inch/0x. If vault is paused after stake, owner must unpause to
  let `claim()` through (`isVestingStop` blocks both stake and claim).
