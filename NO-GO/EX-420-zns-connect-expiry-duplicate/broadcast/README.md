# EX-420 ZNS Connect exact-expiry duplicate registration — guarded broadcast package

**Verdict: NO-GO (`no_go`, confidence MEDIUM).** The bug is live on Base mainnet (chain id 8453)
at block **77432694** (`0x3bfd965d6f32c3b1aeb138e5a4ae11637a38f2c06dc6390728b6fbec9add4a42`,
`1798676914` = 2026-12-31T00:28:34Z). `ZNSRegistry.checkDomainStatus` has no branch for
`expirationDate == block.timestamp`, so at the exact expiry second it returns `AVAILABLE` (enum 0);
`registerDomains` then mints a duplicate token id and overwrites `domainLookup[name]` while the
victim keeps the old ERC-721. A fresh fork reproduces the takeover of `t` (token 3085) at expiry
`1803242789` (2027-02-21T20:46:29Z): new token id 3492 to attacker, canonical owner overwritten;
`exp-1` and `exp+1` revert; duplicate survives victim renewal in grace.

**Why NO-GO:** there is **no observable exit / bid / volume** for `.boss` name control. Element's
collection page (`https://element.market/collections/zns-connect-base`) shows only a live floor
**listing ask 0.002 ETH** (~$3.23), `0.2% listed` (~7 items), **24h sales "-"**, **24h volume "-"**,
**total volume "-"**, 3,489 items / 2,306 owners. Registration costs
**0.001763341067285382 ETH** = **$2.846** at live Base Chainlink ETH/USD $1,614.05 (ZNS's own oracle
is stale at $2,155/ETH → $3.80) plus ~$0.02–0.03 gas. Even an instant sale at the 0.002 ETH ask
after 7% fees (2% Element Base + 5% royalty) nets only **~$0.124 per name**; all four active
1-char names at separate expiries net ~$0.49 < $5. Required sale price for $5 net after 7% fees is
**~0.00525 ETH (~$8.47)**, ~2.6× the floor ask, with no observed buyer. Do not broadcast without an
independent verified buyer.

## Addresses / live state at pin 77432694

| Role | Address | Codehash (keccak256) |
|---|---|---|
| Active ZNSRegistry (`.boss`) | `0x55B867a955e4384bcAc03eF7F2E492F68016C152` | `0x444965db...da4fc10` (24,072 B) |
| ZNSOracle | `0xc11eE6C94A86e18481d9206c29ECDd3B40C59898` | `0xb9aa094d...b138f69` (2,330 B) |
| ZNSGiftCard | `0xFb2Cd41a8aeC89EFBb19575C6c48d872cE97A0A5` | `0x8dc91411...6ab2401` (12,217 B) |
| Deployer/admin/maintainer EOA | `0x2C020c499FE84438724A028EA937D55C159A4990` | EOA; has DEFAULT_ADMIN_ROLE + MAINTAINER_ROLE |
| Legacy Base registry (not active) | `0x59b9ac688e39a14b938ac8c3269db66d8adb9af6` | same family, excluded |

- `name="ZNS Connect"`, `symbol=".boss"`, `tld="boss"`, `tokenID=3492`, `paused=false`,
  `oracle=0xc11e…9898`, `giftCard=0xFb2C…0A5`, `priceToRegister(1)=1763341067285382 wei`
  (flat for all lengths 1–5+), `priceToRenew(1)=0x00a335e423d80be1 = 45,?` wei, ZNS oracle price `2155e18`.
  Registry ETH balance `0.000867749419953596 ETH`.
- Active 1-char targets (all REGISTERED, status 1):
  - `j` token 2845 owner `0x12b581d51C95aD0Bb8824e31cE588df0429a5c0c` exp `1803169099` = **2027-02-21T00:18:19Z**
  - `t` token 3085 owner `0x7d477EA91aBc560c1E5f36821C140B96cADa766e` exp `1803242789` = **2027-02-21T20:46:29Z**
  - `h` token 3190 owner `0x63A3BB359Ec36656B0D1c242099483110CAAC839` exp `1803390175` = **2027-02-23T13:42:55Z**
  - `7` token 3230 owner `0x286438884Aadabd18058edA12EFE3FDFf840eFf3` exp `1803470441` = **2027-02-24T12:00:41Z**
- Other 17 historical 1-char tokens are EXPIRED (status 2; cannot register until maintainer burns after 30-day grace); 15 of 36 labels never registered.

## Files

- `src/EX420Expiry.s.sol` — Foundry script. `PHASE=dryrun` (default, no key): fork simulation at
  pinned block, warps to expiry, registers duplicate, asserts canonical takeover. `PHASE=register`
  broadcasts with `vm.startBroadcast(pk)` from `PRIVATE_KEY` env; requires
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX420` **and** `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX420_NO_MARKET`,
  and requires `0 <= expiry - block.timestamp <= BOUNDARY_WINDOW` (default 5 s).
- `test/EX420Fork.t.sol` — fresh-pin fork tests 6/6 PASS: pinned state, exact-expiry takeover,
  exp-1/exp+1 negative controls, victim renewal persistence, unprivileged admin reverts + lender balances.
- `run.sh` — read-only preflight + dry-run default (no key).
- `submit.sh` — explicit broadcast wrapper with NO-GO ack; checks boundary window before broadcast.
- `unsigned_txs.json` — unsigned registerDomains calldata for `t` at expiry.
- `foundry.toml` — solc 0.8.28, optimizer, via_ir.

## Env vars (names only)

| Env | Purpose |
|---|---|
| `BASE_RPC_URL` / `READ_RPC_URL` | Base mainnet RPC (default `https://base-rpc.publicnode.com`) |
| `BROADCAST_RPC_URL` | Broadcast Base RPC / private/direct sequencer route |
| `PRIVATE_KEY` | Broadcast only; read from env by Foundry |
| `LABEL` / `TARGET_TOKEN_ID` | Target label/token, defaults `t` / `3085` |
| `CONFIRM_BROADCAST` | Must equal `YES_I_UNDERSTAND_EX420` |
| `ACKNOWLEDGE_NO_GO` | Must equal `YES_I_UNDERSTAND_EX420_NO_MARKET` (NO-GO guard) |
| `BOUNDARY_WINDOW` | Optional max seconds before expiry allowed for broadcast (default 5) |

## Exact commands

```bash
cd execution-campaign/reports/EX-420-zns-connect-expiry-duplicate/broadcast

# 1) Read-only preflight (no key, no tx)
BASE_RPC_URL="<Base RPC>" ./run.sh --preflight

# 2) Dry-run fork simulation at pinned block 77432694 (no key, no tx)
BASE_RPC_URL="<Base RPC>" ./run.sh --dry-run

# 3) Broadcast (NO-GO: do NOT run without an independent verified buyer paying > cost+$5)
export PRIVATE_KEY="<from secure env/keystore; never paste into files>"
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX420
export ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX420_NO_MARKET
export BROADCAST_RPC_URL="<Base RPC/private route>"
# run only when latest Base block timestamp is within a few seconds before target expiry
# (j: 1803169099, t: 1803242789, h: 1803390175, 7: 1803470441)
BASE_RPC_URL="<Base RPC>" LABEL=t TARGET_TOKEN_ID=3085 ./submit.sh
```

Direct Forge simulation:
```bash
PHASE=dryrun LABEL=t TARGET_TOKEN_ID=3085 \
  forge script src/EX420Expiry.s.sol:EX420Expiry --fork-url "$BASE_RPC_URL" --fork-block-number 77432694 -vv
```

## Preflight / abort conditions

1. `eth_chainId == 8453`; codehashes of registry, oracle, gift card must equal pin values.
2. `paused == false`; target `checkDomainStatus(tokenId) == 1` (REGISTERED); `priceToRegister(1)` unchanged.
3. `submit.sh` requires both `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX420` and
   `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX420_NO_MARKET`, plus `PRIVATE_KEY` and `BROADCAST_RPC_URL`.
4. Script requires current timestamp ≤ expiry and within `BOUNDARY_WINDOW` (default 5 s) before
   expiry; if sent in a block with timestamp != expiry, the contract itself reverts `AlreadyRegistered`
   (if before) or `DomainExpiredButNotBurned` (if after) — gas-only loss.
5. Never broadcast based on this package unless an observable buyer/exit exists above the required
   price (~0.00525 ETH after fees per name for $5 net).

## Private mempool / ordering

Base is an OP-stack L2 with a centralized sequencer; there is no public Ethereum-style pending-tx
mempool. Submit directly to the official sequencer via `BASE_RPC_URL`/`BROADCAST_RPC_URL`, or use a
private route such as `https://base.merkle.io` / own node. Exact-second timestamp is reachable
because sampled Base blocks repeat timestamps ~4.83 blocks/sec (5 blocks per second observed), giving
~5 candidate blocks for the expiry timestamp. Copycats see the label only when your tx is included;
because the name control has no cash exit, racing is economically pointless; if a buyer existed,
priority fee/private submission is advised.

## Rollback / exit plan

- If the tx misses the timestamp window it reverts (gas only, <$0.05). Wait for a victim renewal or
  another target's expiry; do not spam.
- If registration succeeds, you own the duplicate ERC-721 and canonical `domainLookup` name. There is
  no observable buyer; list on Element at/above required price or hold; do not expect cash.
- **Worst-case loss:** registration fee + gas **~$2.88 per name** (~$11.5 for all four, though each
  is a separate expiry tx); no principal/locked funds beyond the paid fee.
