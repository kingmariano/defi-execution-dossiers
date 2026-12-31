# EX-340 broadcast package — Delphi LMSR terminal-price liquidation (Gensyn)

**Verdict: GO (`maturity_gated`, confidence MEDIUM).** Buy outcome-0 ("Yes", Kansas City
Chiefs) before `tradingDeadline`, wait until `earliestResolveTime` (Super Bowl LXI has not
been played at that UTC timestamp), call the permissionless `resolveMarket`, let the oracle
relayer mark the market `FAILED` (historical relayer pattern), then `liquidate` at the frozen
final marginal price. On-chain max at pin block **19,943,033** is **+34.272376 USDC** on
**86.445129 USDC** principal (121 shares); all-in net after ETH bridges/gas is about
**$33.47**. Funds are locked until **2027-02-14 16:00 UTC** (~46 days from the pinned state).

## What this package does

- `script/Broadcast.s.sol` — buy leg: quotes `buyExactOut(MARKET, 0, SHARES)`, approves exact
  USDC, submits with `maxTokensIn = quote * (1 + SLIPPAGE_BPS/10000)`. Supports `SIMULATE=true`
  (default; forks state, no key, no tx sent) and broadcast (`SIMULATE=false` + `PRIVATE_KEY`).
- `script/Settle.s.sol` — `ACTION=resolve` calls `resolveMarket(MARKET)` at/after
  `earliestResolveTime`; `ACTION=liquidate` requires `marketStatus == 4 (FAILED)` and calls
  `liquidate(MARKET,[0])`. In simulation it reproduces the complete buy -> resolve ->
  relayer-fail -> liquidate path.
- `run.sh` — dry-run default; broadcast only when `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY`
  is exported in the shell. `submit.sh` is the guarded broadcast wrapper.
- `unsigned_txs.json` — exact calldata, addresses and expected outputs for manual/offline use.
- `lib/forge-std/` — vendored test/script standard library (unlisted in `verdict.files`).

## Live addresses (Gensyn Mainnet, chain id 685689, pinned block 19,943,033)

| Item | Address |
|---|---|
| USDC.e (Stargate bridged, 6 decimals) | `0x5b32c997211621d55a89Cc5abAF1cC21F3A6ddF5` |
| LMSR gateway (owner: 3-day timelock) | `0x7fd914D05D1FE4Fa3EC84E2Cd1D81be6CBe03747` |
| LMSR factory | `0x1819a2aeEb96DA9BA1C5262A5c82B6F9c347f99c` |
| Market ("Will the Kansas City Chiefs win Super Bowl LXI?") | `0xd8AEa125276F27CeB868962E55dF6cEDf83D36ac` |
| Oracle relayer proxy | `0x2c21571036426aB6e333a1f4abD4aa986e855ac2` |
| GM watchtower | `0x91313C352BdB8f6527Eda20110a0EB5C77459c4A` |
| Market metadata | `https://storage.googleapis.com/0298c8f8d2ed4d06-delphi-mainnet-market-metadata/0x718A00Eab576BBF98350ebDB86DC2314CA2EE3aa` (hash `0xd1ec7d7e…`) |

Explorer: `https://explorer-gensyn-mainnet.t.conduit.xyz/address/0xd8AEa125276F27CeB868962E55dF6cEDf83D36ac`
· gateway: `https://explorer-gensyn-mainnet.t.conduit.xyz/address/0x7fd914D05D1FE4Fa3EC84E2Cd1D81be6CBe03747`.

Live state at pin: status `0 (OPEN)`, market USDC balance `37.143645`, `pool=36.316891`,
`tradingFees=0.540754`, `b=14.167265301529621e18`, `tradingFee=2%`,
`tradingDeadline=1802592000` (2027-02-14 08:00 UTC),
`earliestResolveTime=1802620800` (2027-02-14 16:00 UTC),
`settlementDeadline=1803225600` (2027-02-21 16:00 UTC), spot prices outcome0/1 =
`0.077039` / `0.922960` (1e6 scale), `oracleRelayer=0x2c215...`, `KEEPER_FEE=0`.

## Environment variables (names only — never put values in files)

- `RPC_URL` — Gensyn mainnet RPC (e.g. the public Conduit endpoint, no key required).
- `PRIVATE_KEY` — EVM key for broadcast only; export it in your shell. Never commit or echo.
- `CONFIRM_BROADCAST` — must equal `YES` for `run.sh`/`submit.sh` to pass `--broadcast`.
- `ACTION` — `buy` (default), `resolve` or `liquidate`.
- `SHARES` — optional, default `121000000000000000000` (121 shares, 18 decimals).
- `SLIPPAGE_BPS` — optional, default `50` (maxTokensIn = quote * 1.005).
- `SIMULATE` — set by `run.sh`; `true` = fork simulation, `false` = live broadcast.

## Funding (ETH treasury → Gensyn)

Threshold for this position is **86.445129 USDC** plus a little ETH for L2 gas. Relay
(`api.relay.link`, quote 2026-12-30) supports Gensyn:
- **USDC**: bridge/swap **0.06 ETH → 92.035856 USDC** (min 90.195139; input $92.381,
  total impact 0.39%, ~2 s). 0.07 ETH → 107.397826 USDC if a larger buffer is desired.
- **Gas ETH**: **0.002 ETH → 0.001960805 ETH** on Gensyn (fee ~0.000039 ETH + L1 gas,
  total impact 1.96%, ~2 s). L2 gas at pin is ~250 wei base fee plus negligible OP Stack
  L1 data fee (GasPriceOracle `getL1Fee` for 32 bytes = 317,326,698 wei).
- **Fallbacks**: canonical OP Stack L1StandardBridge `0x611718beda147c549bdfddf7b92d74da4407d63f`
  `depositETH` (ETH, ~minutes, L1 gas only; withdrawals 7-day challenge); Stargate V2
  (LayerZero) for native Ethereum USDC → Gensyn USDC.e; Delphi UI deposit/withdraw (Relay).
- **Return**: Relay Gensyn USDC.e → Ethereum ETH. Live quote: 120 USDC → 0.077696226 ETH
  (~$119.63, impact -0.29%, ~4 s); 50 USDC → 0.032364193 ETH. Alternative: Relay USDC.e →
  Base/Arbitrum/Ethereum USDC, or Stargate V2 to Ethereum USDC, then swap/bridge to ETH.
  No minimum was hit at 50-120 USDC; for dust amounts check the quote.

## Exact commands

```bash
cd broadcast
export RPC_URL="https://rpc-gensyn-mainnet.t.conduit.xyz"

# 1) Dry-run/simulation (read-only, no key needed, no tx sent) — buy leg
./run.sh
# equivalent: SIMULATE=true forge script script/Broadcast.s.sol -vvvv

# 2) Dry-run full lifecycle (buy -> warp -> resolve -> relayer fail -> liquidate)
ACTION=liquidate ./run.sh

# 3) Later, dry-run just resolve or liquidate
ACTION=resolve ./run.sh
ACTION=liquidate ./run.sh

# 4) Live broadcast (ONLY after funding and reading the abort list)
export PRIVATE_KEY="<exported from your secure shell, never stored here>"
CONFIRM_BROADCAST=YES ACTION=buy ./run.sh        # sends approve + buyExactOut
# wait until 2027-02-14 16:00 UTC:
CONFIRM_BROADCAST=YES ACTION=resolve ./run.sh    # permissionless resolveMarket
# wait until marketStatus() == 4 (FAILED), then:
CONFIRM_BROADCAST=YES ACTION=liquidate ./run.sh  # liquidate outcome 0
```

`submit.sh` is an equivalent guard: it refuses unless `CONFIRM_BROADCAST=YES` and both
`RPC_URL` and `PRIVATE_KEY` are exported. For manual submission use `cast send` with the
same calldata in `unsigned_txs.json`; `cast call` for preflight reads. Never pass a key on
the command line or write it to a file.

## Expected output (simulation at pin 19,943,033)

```
simulated buy shares 121000000000000000000
simulated buy cost micro-USDC 86445129
actor 0x00000000000000000000000000000000000A11cE
sharesBefore 121000000000000000000
sharesLiquidated 121000000000000000000
payout_micro_USDC 120717505
```

Buy leg only: `quotedIn=86445129`, `maxTokensIn=86877354`, `outcomeNewExp=5119517958876393589415`,
`newExpSum=5131498310068875114381`, `sharesHeld=121e18`.

## Preflight checks and abort conditions

- `eth_chainId` must equal `685689`; `RPC_URL` must be a Gensyn endpoint.
- Code hashes must match pinned: gateway `0x68d56b2bf0771cc0ca32b69cc6973f8c2dcca44f1495002c9ab9c62820cc71a3`
  (15,630 bytes), market impl `0xa6f86d896917f352478be62a9119d03088991e346da8ce33a415b7cd677dfa7b`
  (18,522 bytes), factory `0xa63cc981368e6af5461294e35cc8f643b89de0d4ebd04e223dad86932e80ab70`
  (3,032 bytes). Abort if changed.
- Market must be `marketStatus()==0 (OPEN)`, `settlementLocked==false`, USDC balance and
  `getMarket()` must still give quote/solvency consistent with the expected net (abort if
  `quoteBuyExactOut(MARKET,0,SHARES)` exceeds `maxTokensIn` budget or if expected payout
  minus cost < 5 USDC after updating pool `getMarket().pool`).
- Buy leg must land **before** `tradingDeadline` (`1802592000` = 2027-02-14 08:00 UTC);
  `resolveMarket` must be at/after `earliestResolveTime` (`1802620800` = 2027-02-14 16:00 UTC)
  and **before** `settlementDeadline` (`1803225600`). Abort if the Super Bowl LXI game has
  already concluded when you call resolve (then the oracle may settle normally instead of
  failing and the position becomes an outcome bet with ~86.45 USDC at risk).
- Abort if `marketStatus` is not `4 (FAILED)` before `liquidate` (do not call liquidate on a
  SETTLED market; liquidation reverts/does not apply). If the market expires instead
  (`status 3`, after settlementDeadline) the same `liquidate` path applies; verify status.
- Private key must never be printed; check `tx.origin`/address derived from your key.

## Private mempool / ordering

Gensyn is an OP Stack L2 hosted by Conduit with a single sequencer
(`0x4200000000000000000000000000000000000011`). No Flashbots Protect, MEV Blocker,
bloXroute, Merkle or Titan private relay is documented/available on chain id 685689; the
Conduit public RPC also has no MEV-protected endpoint (only a keyed RPC for rate limits).
Mitigation: (1) submit the buy as one atomic transaction from a dedicated RPC close to the
sequencer; (2) do not pre-announce the market/size; (3) the position is small (~86 USDC) and
the key informational edge is the deterministic Super Bowl timing misalignment, which a
copycat can also see on-chain after the buy; (4) splitting approve and buy exposes one tx of
delay — approve first, then send buy immediately; (5) for exit, liquidate is callable by the
shareholder only (shares are ERC-6909 in your address), so a copycat cannot steal your
position; front-running the buy only moves price against you (bounded by SLIPPAGE_BPS).

## Rollback / exit plan

- If the buy lands but `resolveMarket` fails/reverts: wait for `earliestResolveTime`, then
  retry via `cast send`/script; it is permissionless. Do not sell on-chain unless a buyer for
  ERC-6909 outcome shares exists (there is no DEX; no exit besides settlement/liquidation).
- If the oracle settles the market normally (status `2 SETTLED`) instead of `FAILED`: the
  position pays 1 USDC/share only if outcome 0 wins (worst case loss = full 86.445129 USDC
  + bridge/gas); there is no refund. Abort before buy if you are not willing to bear that
  outcome risk; monitor `marketStatus`.
- If `liquidate` fails due to a changed code/upgrade: stop and use the explorer/verified
  source to re-evaluate; max loss is the locked principal plus gas/bridge (~$87).
