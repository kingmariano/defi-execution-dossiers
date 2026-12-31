# EX-376 — ScorePlay.xyz old Base V1 hub — guarded broadcast package (NO-GO)

**Verdict: NO-GO (`no_go`).** The rounding bug is real and live on Base, but the maximum
extractable value is **0.00011851125 ETH (~$0.18 gross at $1,555.72/ETH)**, which is below the
$5 minimum even with zero gas/bridge cost. After measured Base L2 gas (~$0.053), L1 data fee
(~$0.00004) and Relay round-trip fixed fees (~$0.061) the all-in net is **~$0.07** (or ~$0.13
if gas is already funded on Base). This package is for audit reproducibility only; do not
broadcast expecting profit.

## Addresses (Base chain id 8453)

| Role | Address |
|---|---|
| Vulnerable old V1 LBC hub | `0x8aCe76Ce99032d3F74a12b1258aa645D889fBD0D` (21,888 B, codehash `0x4cc633878e0d...`) |
| Withdrawable LBC token `kasd2` | `0x73a373609e0E74cF01CbA0071e89dF86C3254f28` (5,550 B) |
| Pricing delegate library | `0x88962780c28F04ac9442A4C33910C99afAfBFec1` (3,023 B) |
| WETH | `0x4200000000000000000000000000000000000006` |
| Tax wallet (2.5% WETH fee sink) | `0x2b9eBaedE84f9C3F56327905b2e9189721cEe11f` |
| Explorer | https://basescan.org/address/0x8aCe76Ce99032d3F74a12b1258aa645D889fBD0D |

## Files

- `script/ScorePlayExploit.s.sol` — Foundry script. Preflight verifies chain id 8453, exact
  runtime codehashes (hub/kasd2/delegate library), hub not paused, 2 LBCs, kasd2
  `ethBalance >= 124e12`, hub WETH `>= 408,402,250,089,996`. Broadcast loop runs 17 cycles
  (2 x `buyTokens(kasd2, 5e17)` with `msg.value = 0`, then `sellTokens(kasd2, 1e18)`).
- `run.sh` — dry-run default (no key needed; if `PRIVATE_KEY` is unset the script uses dummy
  key 1 and only performs preflight; exact exploit loop is proven by the fork test). Broadcast
  requires `CONFIRM_BROADCAST=YES`, `ACK_DUST_ONLY=YES`, `PRIVATE_KEY`.
- `submit.sh` — dry-run unless `--broadcast` AND both confirmations are set; preflights chain id
  and hub codehash before calling `run.sh --broadcast`.
- `unsigned_txs.json` — 51 unsigned tx templates (17 cycles) with chainId 8453, placeholder
  sender, exact calldata.
- `foundry.toml`, `remappings.txt`, vendored `lib/forge-std/` (vendored, unlisted).

## Exact commands

```bash
cd execution-campaign/reports/EX-376-scoreplay.xyz-old-v1-hub-rounding/broadcast
export RPC_URL="https://base-rpc.publicnode.com"       # or your Base RPC env var
./run.sh                                               # dry-run preflight only, no tx sent
./submit.sh                                            # same dry-run default
# NOT RECOMMENDED (NO-GO dust path; sends 51 txs):
# CONFIRM_BROADCAST=YES ACK_DUST_ONLY=YES PRIVATE_KEY="${PRIVATE_KEY}" ./submit.sh --broadcast
```

Never put a key-bearing RPC URL or a private key in any file. Keys are read only from the
environment by the script (`vm.envUint("PRIVATE_KEY")` only when `CONFIRM_BROADCAST=YES`).

## Expected dry-run output

```
DRY-RUN (simulation only, no transactions sent). Dummy key 1 is used when PRIVATE_KEY is not set.
Script ran successfully.
  chainid 8453
  hub WETH balance 408402250089996
  kasd2 ethBalance 124000000000000
  kasd2 initMcap/boughtBack 1 20000000000000000000
  lbc liquidityDeployed/eliminated/paused false false false
  kasd2 balance held by hub 0
  sender 0x7E5F4552091A69125d5DfCb7b8C2659029395Bdf
  confirmed broadcast 0
  NO-GO NOTE: gross ceiling 0.00011851125 ETH (~$0.18) < $5; gas ~$0.053
  DRY-RUN preflight OK. Exact 17-cycle exploit is proven in evidence/fork_test.log (PASS at pin 77073274).
```

Fork proof: `evidence/fork_test.log` — `test_exploit_old_v1_hub_zero_cost_buy_rounding` PASS at
Base block `77073274` (block hash `0x160e49b9...`), 17 cycles, attacker net
`118511250000000` wei; hub WETH `408402250089996 -> 286852250089996`, lbc `ethBalance`
`124000000000000 -> 2450000000000`.

## Abort conditions (script + shell)

- wrong chain id (`!= 8453`); any codehash changed; hub paused; LBC count != 2; kasd2
  `liquidityDeployed/eliminated/paused` true; `lbc.ethBalance < 124e12`; hub WETH
  `< 408402250089996`; missing `CONFIRM_BROADCAST=YES` or `ACK_DUST_ONLY=YES`; missing
  `PRIVATE_KEY` in broadcast. If any preflight fails the script reverts before broadcasting.

## Private mempool / ordering

Base is an OP Stack L2 with a centralized sequencer and no public pending-transaction mempool.
Use the direct official RPC `https://mainnet.base.org` (or your own Base node) and do not use a
third-party public broadcaster. No Flashbots Protect / bloXroute / Merkle / Titan private relay
was verified for Base. The script sends 17 sequential cycles (51 txs); a sequencer/MEV observer
could copy later cycles once the first `sellTokens` lands. Mitigation if this were ever worth
doing: wrap all cycles in one atomic contract call (single transaction). Because the path is
NO-GO dust, no private-mempool submission is recommended.

## Cross-chain funding and repatriation (ETH treasury)

- **ETH -> Base:** Relay live quote (2026-12-30): 0.01 ETH -> 0.009979961338559926 ETH on Base,
  relayer fee 0.000020038661440074 ETH (~$0.031), time estimate ~1s. Deposit contract
  `0x4cd00e387622C35bdDB9B4c962c136462338BC31` on Ethereum. Fallback: official Base L1 Standard
  Bridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` / OptimismPortal
  `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` (Ethereum) to Base L2 Bridge
  `0x4200000000000000000000000000000000000010` (~10 min deposit, canonical 7-day withdrawal).
- **Base -> ETH:** Relay live quote: 0.0001 ETH -> 0.00008098471324591 ETH on Ethereum,
  relayer fee 0.00001901528675409 ETH (~$0.030), time estimate ~4s. Fallback: canonical
  withdrawal via Base L2 bridge/portal (7-day challenge).
- **Gas token:** Base native ETH. No separate gas-token acquisition needed beyond bridging ETH.
- **Net repatriated value:** gross $0.184 - L2 gas $0.053 - L1 fee $0.00004 - Relay round-trip
  fixed fees $0.061 = **~$0.07 all-in** (or ~$0.13 with gas already on Base). Fixed bridge fees
  alone are 33% of gross; the path cannot reach $5.

## Rollback / exit plan

Each cycle is self-contained: two free buys mint 1e18 kasd2 and the sell burns it for native
ETH. If a sell fails after buys, the sender simply holds 1e18 kasd2 (no lock, no approval) and
can call `sellTokens(kasd2, 1e18)` later or abandon; worst-case loss is gas only (~$0.053).
There are no allowances to revoke. Do not broadcast; this is a dust NO-GO.
