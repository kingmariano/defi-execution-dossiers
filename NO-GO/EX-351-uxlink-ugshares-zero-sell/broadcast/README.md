# EX-351 UXLINK/UXGroupShares — guarded broadcast package (Arbitrum One, chain id 42161)

**Verdict: NO-GO (`no_go`).** `UXGroupShares.sellShares(subject, 0)` is live and permissionless
at Arbitrum block `537942391` (fresh pin; `UXGroupShares` codehash unchanged vs dossier): a
zero-share caller receives 80% of `min(100e18, sharesCapitals[subject])` per call while supply
is unchanged. Complete Trade-log enumeration finds **1,469 active subjects**, **1,963,420 UXUY**
total capital, and **1,570,736 UXUY** drainable to the caller in **20,941 calls**. **But UXUY
has no observable exit:** GeckoTerminal `price_usd=null`, `total_reserve_in_usd=0`,
`top_pools=[]`; DexScreener `pairs=null`; every major Arbitrum and Ethereum V2/V3 factory
returns zero pairs (one Uniswap V3 pool exists with `liquidity()==0`). Worse, UXUY
`isUsingWhitelist()==true` and only superOperators can whitelist; a fresh attacker can receive
UXUY from whitelisted `UXGroupShares` but cannot transfer it to any unwhitelisted DEX/address
(fork negative control reverts). **Realizable USD value = $0.** Draining all subjects would
also cost ~**$90.25** in Arbitrum L2 gas at 20,000,000 wei and ETH $1,540.80. Do not broadcast
for profit. This package reproduces the NO-GO path under guards.

## Pinned state

- Chain: **Arbitrum One**, chain ID **42161**
- Pinned block: **537942391** (`0xacd8adb9d579419f3c8234cbe4fe00e47b6e98cc8d25287e194bb4afb5295b3f`, timestamp `1798604126` / 2026-12-30T04:15:26Z, `l1BlockNumber=26740669`)
- Live code: `UXGroupShares` `0x171Aeb58336aB8d51F0DA7d3fb97E1D886B85B4a` 19,247 B `0x06fb7ff4…03d6e615c`; `UXUY` `0xE2035f04040A135c4dA2f96AcA742143c57c79F9` 18,042 B `0x5eaf8bd1…6eb122d2` (identical at dossier pin 537464729).
- Live config: `protocolFeePercent=5`, `subjectFeePercent=15`, `protocolFeeDestination=0xec6c494FA5B2a9ae1e0a0Da48A474becbeEb12C5`, `settlementToken=UXUY`, `UXUY.paused()==false`, `UXUY.isUsingWhitelist()==true`, `UXUY._whitelist(UXGroupShares)==1`, `UXUY.balanceOf(UXGroupShares)==1,963,750e18`.
- Top subject `0xe94D1A17CD4Bf636aa3F22e03b40423bC586AF84`: supply 8,580; capital 120,001 UXUY; `getSellPrice(subject,0)=100e18`; `getSellPriceAfterFee=80e18`; 1,201 calls drain 96,000.8 UXUY to caller.

## Addresses (Arbitrum One, chain id 42161)

| Role | Address |
|---|---|
| Vulnerable `UXGroupShares` (non-proxy) | `0x171Aeb58336aB8d51F0DA7d3fb97E1D886B85B4a` |
| Settlement token `UXUY` (18 dec, whitelisted transfers) | `0xE2035f04040A135c4dA2f96AcA742143c57c79F9` |
| Protocol fee destination (Safe 1-of-1, owner `0x2EF4…7B87`) | `0xec6c494FA5B2a9ae1e0a0Da48A474becbeEb12C5` |
| Default top subject | `0xe94D1A17CD4Bf636aa3F22e03b40423bC586AF84` |
| Decorrelated zero-liquidity Uniswap V3 UXUY/WETH pool | `0xa61086ca6a5520a4c55d89baa9d263714bccd1b0` (`liquidity()==0`) |

## Env vars (names only — never commit values)

| Env | Purpose |
|---|---|
| `RPC_URL` | Arbitrum One RPC endpoint for reads/simulation (`cast chain-id` must be 42161) |
| `PRIVATE_KEY` | Sender key, read in env only by the Forge script; never printed |
| `CONFIRM_BROADCAST` | Must be exactly `YES_I_UNDERSTAND_EX351_NO_GO` for `submit.sh --broadcast` |
| `SUBJECT` (optional) | Subject address; default live top subject |
| `LOOPS` (optional) | 1..10 zero-amount sell calls; default 1 |

## Exact commands

```bash
cd execution-campaign/reports/EX-351-uxlink-ugshares-zero-sell/broadcast
set -a; . ../../../../.env; set +a
export RPC_URL="<Arbitrum One RPC endpoint>"   # env only; do not put URL/keys into files
# 1) Dry-run / simulation (default, no transaction broadcast):
./run.sh
# 2) Only to reproduce the NO-GO UXUY drain after reviewing output:
export PRIVATE_KEY="<sender key in env only>"
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX351_NO_GO
./submit.sh
```

## What the script does

`script/EX351SellShares.s.sol` is a standalone Foundry script. It checks chain id 42161,
`UXGroupShares` and `UXUY` runtime size + codehash, `UXUY.paused()==false`,
`isUsingWhitelist()==true`, fee percentages 5/15, settlement token UXUY, subject supply/capital
> 0, sender has zero shares, and `LOOPS` in 1..10. It logs `_whitelist(sender)` (false for a
fresh EOA) and calls `sellShares(subject, 0)` `LOOPS` times. `unsigned_tx.json` holds the
equivalent one-call unsigned calldata. No signature or key is stored.

## Expected dry-run output

```
EX-351 NO-GO preflight OK. Subject: 0xe94D1A17CD4Bf636aa3F22e03b40423bC586AF84
Subject sharesSupply: 8580
Subject sharesCapital (wei UXUY): 120001000000000000000000
Sender is UXUY-whitelisted (usually false for fresh EOA): false
UXGroupShares UXUY balance (wei): 1963750000000000000000000
DRY RUN - no broadcast unless CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX351_NO_GO + PRIVATE_KEY.
UXUY has no DEX/bridge exit; whitelist blocks transfers to unwhitelisted pools; realizable USD = $0. NO-GO.
```

## Abort conditions / preflight

- `cast chain-id` != 42161; code sizes/codehashes changed; paused; whitelist/fees/settlement changed.
- Subject supply/capital zero or below `LOOPS*100e18`; sender holds shares.
- Broadcast mode requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX351_NO_GO` and sender != subject.

## Private mempool / ordering / copycats

Arbitrum One has no public mempool: transactions are sent directly to the sequencer (RPC
submission; FCFS ordering by sequencer arrival). There is no Flashbots Protect-style public
bundle relay on Arbitrum One for this; submit via your own node/private RPC and avoid public
broadcast chatter. Mitigation: if any exit existed, batch calls in one helper tx and keep
slippage bounds; here copying is irrelevant because UXUY cannot be sold and a copycat loses
gas. No private relay is required for the NO-GO dry-run.

## Rollback / exit plan

Single direct call(s) to `UXGroupShares`; no helper deployment, no approval, no principal
locked. If a call reverts only gas is spent. If it lands, UXUY is delivered to the sender but
cannot be transferred to a non-whitelisted address and has no DEX/bridge exit; do not send
more transactions. Recoverable value from the received UXUY is $0; remaining Arbitrum ETH can
be returned to Ethereum via Across (LiFi quote in evidence) if desired.

## Explorer links

- UXGroupShares: https://arbiscan.io/address/0x171Aeb58336aB8d51F0DA7d3fb97E1D886B85B4a
- UXUY token: https://arbiscan.io/address/0xE2035f04040A135c4dA2f96AcA742143c57c79F9
- Top subject: https://arbiscan.io/address/0xe94D1A17CD4Bf636aa3F22e03b40423bC586AF84
- Fee destination Safe: https://arbiscan.io/address/0xec6c494FA5B2a9ae1e0a0Da48A474becbeEb12C5
