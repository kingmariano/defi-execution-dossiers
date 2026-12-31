# EX-132 PFWA Markets legacy market 0 — Robinhood Chain (4663) broadcast package

**Verdict: NO-GO (`no_go`)**. Pinned state Robinhood L2 block **145911552** (2026-12-24T20:50:03Z).
The zero-cost mint is live (buy 1 wei NO for 0 wei; claim 0.000941718365738548 ETH after resolution),
but `resolveMarket(0,1)` is callable **only by owner `0x4209...` or relayer `0x4f77...`** (random
callers revert; unresolved ~112 days past grace), and even if resolved to NO the net after gas and
Robinhood→Ethereum bridge is **≈$1.42 < $5 GO floor**. Package is complete for audit/reproducibility;
broadcast additionally requires explicit `CONFIRM_NO_GO_OVERRIDE=YES`.

## Addresses (Robinhood Chain, chain id 4663)

| Role | Address |
|---|---|
| Legacy factory (not proxied) | `0xFd8c213013144922Ed0f9Bc29195DE20a1Fd0D57` |
| Legacy BondingCurveToken implementation | `0x5d7280c76D1497af55dAf71D48C84fA429Bc3aaa` |
| Market 0 YES clone (0.000941718365738548 ETH) | `0x86F1895b12211F2385F128c5F99E46d2223C057F` |
| Market 0 NO clone (supply 0) | `0x507C5052E5493746Fac99b2b8E74371B02d50800` |
| Owner (authorized resolver) | `0x420944b441715E34Dd672AE0Eb4526A7AD7d1EEF` |
| Relayer (authorized resolver) | `0x4f77C413e6B2c6463812EFAa2033373c075cd7d9` |
| Platform | `0xA0a6e5c0F17Da5E5337C9CD5BF353C61ba375C0D` |
| Across Robinhood SpokePool | `0xD29C85F15DF544bA632C9E25829fd29d767d7978` |
| Across Ethereum SpokePool | `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` |
| Explorer | https://robinhoodchain.blockscout.com/address/0xFd8c213013144922Ed0f9Bc29195DE20a1Fd0D57 |

Market 0: type 2 CUSTOM, expiry 1788303260 (2026-09-01 22:54:20 UTC), grace 172800 s, resolved=false,
marketBonusPot=0; YES supply 249,563,812,994,953,333,332 / ETH 941,718,365,738,548; NO supply 0 /
ETH 0; `costToBuy(1)=costToBuyWithFee(1)=0`.

## Files

- `src/PfwaClaim.sol` — interfaces.
- `script/Execute.s.sol` — live state/codehash assertions; actions `status|buy|claim`; reads
  `PRIVATE_KEY`/`RPC_URL` from env only; broadcast requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX132`
  **and** `CONFIRM_NO_GO_OVERRIDE=YES`.
- `test/PfwaFork.t.sol` — 3 tests at live state: zero-cost 1 wei NO mint, unprivileged resolve revert,
  claim-before-resolve revert, relayer/owner resolve, full payout, 1,000-run fuzz.
- `run.sh`, `submit.sh` — dry-run default; preflight checks; chain-id/codehash/state/gas/balance/confirm gates.
- `unsigned_tx.json`, `calldata.txt` — unsigned buy/resolve/claim templates (resolve is privileged and
  not callable by attacker; included for completeness).
- `foundry.toml` — temp `/tmp` out/cache/broadcast; vendored `lib/forge-std` unlisted.

## Env variables (names only; never values in files/logs)

`RPC_URL` (required Robinhood read RPC), `PRIVATE_KEY` (broadcast only), `BROADCAST_RPC_URL` (optional),
`CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX132`, `CONFIRM_NO_GO_OVERRIDE=YES`, `ACTION=buy|claim`,
`MAX_GAS_PRICE_WEI` (default 1 gwei), `MIN_BALANCE_WEI` (default 0.0001 ETH), `SENDER_ADDRESS`.

## Exact commands

```bash
cd execution-campaign/reports/EX-132-pfwa-markets-legacy-zero-cost-no/broadcast
export RPC_URL="https://rpc.mainnet.chain.robinhood.com"   # or trusted RPC; env only

# 1. Dry-run (default, no key, no broadcast): preflight + 3 fork tests + simulated buy(1)
./run.sh --dry-run

# 2. Broadcast is NOT recommended (NO-GO). Audit path only:
export PRIVATE_KEY="<your key, env only>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND_EX132"
export CONFIRM_NO_GO_OVERRIDE="YES"
export BROADCAST_RPC_URL="https://rpc.mainnet.chain.robinhood.com"
ACTION=buy ./run.sh --broadcast      # NO.buy(1) with msg.value=0; reverts if NO supply already >0

# After a permissioned owner/relayer resolves market 0 to NO (we cannot do this):
ACTION=claim ./run.sh --broadcast    # reverts unless marketResolved=true and sender has NO >= 1 wei
```

## Expected dry-run output (evidence/broadcast_dryrun.log)

`EX132-market-resolved false`, `EX132-expiry 1788303260`, `EX132-yes-pool-wei 941718365738548`,
`EX132-no-supply 0`, `EX132-no-costToBuy1 0`, `EX132-no-costToBuyWithFee1 0`, `EX132-STATUS_OK`;
3/3 fork tests PASS (1,000 fuzz runs) with `attacker_gain_wei 941718365738548`,
`unprivileged_resolve REVERTED`, `claim_before_resolve REVERTED`; simulated buy logs
`EX132-buy-minted-1wei-NO`.

## Preflight / abort conditions

Chain id must be 4663; head age <=600 s; gas price <=1 gwei; factory/impl/token clone codehashes
match pinned; owner/relayer/grace/market 0/options/token state/pools/costToBuy all exact; market past
grace; for `buy` NO supply must still be 0 and sender balance 0; for `claim` market must be resolved
and sender hold ≥1 wei NO; broadcast requires `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `CONFIRM_NO_GO_OVERRIDE=YES`,
matching signer and balance >=0.0001 ETH. Any mismatch aborts.

## Private mempool / ordering

Robinhood Chain (Arbitrum Nitro) has a single sequencer and **no public pending-tx mempool / no known
private relay** (Flashbots Protect/MEV Blocker are Ethereum-only). Submit via official sequencer RPC
`https://rpc.mainnet.chain.robinhood.com/` or a trusted private RPC; FIFO ordering. A copycat/copy
of the pending buy can mint 1 wei NO first and dilute winningSupply; the privileged resolver also
dominates the outcome (resolver/relayer or whale can mint NO before resolution). No mitigation can
remove resolver risk.

## Funding / repatriation

- **ETH → Robinhood:** Across native ETH (zero token) Ethereum `0x5c7BCd...35C5` → Robinhood
  `0xD29C85F15DF544bA632C9E25829fd29d767d7978`; live 0.0005 ETH quote fee 0.00000462908 ETH
  (0.926%), output 0.000495371 ETH, ~2 s, min deposit 0.000323497 ETH. Fallback canonical Arbitrum
  Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D` `depositEth()` (~10 min, L1 gas;
  L1 Bridge `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`).
- **Robinhood → ETH:** Across native ETH reverse quote 0.000941718365738548 ETH: fee
  0.000015057679 ETH (1.599%), output 0.000926660687 ETH, ~6 s, min deposit 0.000323497 ETH.
  Fallback canonical Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` (7-day challenge + L1
  claim gas); Across USDG→USDC only if swapped first.
- Net after gas and bridge **≈$1.42**; min capital **≈$0.51** (gas float + min bridge deposit).

## Rollback / exit plan

`buy(1)` risks 0 principal (only ~$0.007 gas). If market resolves YES, `claimWinnings()` reverts and
attacker abandons the dust NO (no loss beyond gas). If bridge fails, gas float stays on Robinhood/
Ethereum and remains recoverable; no approvals or third-party funds involved. Do not execute:
NO-GO.
