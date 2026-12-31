# EX-350 FlokiFi Locker / TokenFi Diamond — guarded broadcast package (BSC, chain id 56)

**Verdict: NO-GO (`no_go`).** `PaymentModuleFacet.processPayment` is live and unauthenticated
at BSC block `142299710` (fresh pin; `paymentId=439`): it pulls an arbitrary `input.user`'s
standing ERC20 allowance to the Diamond and pays `referrerBasisPoints` (25% on Locker, 20% on
LaunchPad Project) to an arbitrary referrer. **However**, all live funded+approved victim
balances are dust. Across the 126 historical payers, 27 still have allowances; the sum of
`min(balance, allowance)` is **0.030034 USDT** plus **6.387463 TOKEN (~$0.00657)**. The maximum
attacker share across every live victim is **$0.00915 gross** (25% upper bound). The best
single call (victim `0xC29d...`, LaunchPad Project 0.001 USDT x 24 units = 0.024 USDT; attacker
20% = **0.0048 USDT**) costs **~442,601 gas = ~$0.01008** at 0.05 gwei / BNB $455.47 — net
**−$0.00528**. The dossier's $1,249.996 attacker profit required topping the victim up with
5,000 USDT on the fork; those funds are not the victim's and topping up from a flashloan loses
75% of the loan. **Do not broadcast for profit.** This package is the guarded reproduction of
the live-dust NO-GO path.

## Pinned state

- Chain: **BNB Smart Chain**, chain ID **56**
- Pinned block: **142299710** (`0x5d1969ed532bfc3be4756a15e66453a18f8d5c4156578935ca42751275f8cbc7`, timestamp `1798603068` / 2026-12-30T03:57:48Z)
- Live code: Diamond `0xb8d8701589cE9cecbCEdc8DbDAdff30E987Ee0e8` 209 B `0x78cd7dc6…30fffe9`; active `PaymentModuleFacet` `0xeAcD0F384eFE97BddeB84B267cF44e6bAC6B955C` 20,634 B `0x5c32fc6a…347340835` (same hashes at dossier pin 142014970 and on Base 8453). `processPayment` selector `0xba09164a` present in `facets()`. `paused()==false`.
- Live config: `getPaymentId()==439`; `getAcceptedTokens()==[native, USDT, TOKEN]`; `getUsdToken()==USDT`; router `0x10ED43C718714eb63d5aA57B78B54704E256024E` (Pancake V2); Locker platform `0xca24…4725` referrer 2500 bps / burn 2500 bps; LaunchPad Project `0x000…38c58…` referrer 2000 bps / burn 2000 bps, service 0 `buyTokens` = `0.001e18 USDT`.
- Base sibling: block `77073874`, `paymentId=47`, 18 payers, **0 positive USDC allowances** — latent only.

## Addresses (BSC, chain id 56)

| Role | Address |
|---|---|
| FlokiFi Locker V3 / TokenFi App Diamond | `0xb8d8701589cE9cecbCEdc8DbDAdff30E987Ee0e8` |
| Vulnerable `PaymentModuleFacet` | `0xeAcD0F384eFE97BddeB84B267cF44e6bAC6B955C` |
| Accepted USD token (USDT, 18 dec) | `0x55d398326f99059fF775485246999027B3197955` |
| Accepted ALTCOIN (TOKEN, 9 dec) | `0x4507cEf57C46789eF8d1a19EA45f4216bae2B528` |
| Locker platform id (25% referrer) | `0xca24942edbff5bd296f8ac7598a3ce2d3800dfe757c5d6b7ff3583a699ed4725` |
| LaunchPad Project platform id (20% referrer, 0.001 USDT unit) | `0x000000000000000000000038c58ebcf6ac8a6c4f35402a96b58635da27d912d5` |
| Top live USDT dust victim (0.024277 USDT, 49.5 allowance, 0% discount) | `0xC29db73d066A65B24Cf90a4e375CD674eC5C476E` |
| TOKEN/USDT Pancake pair (21,775.92 TOKEN / 22.4555 USDT) | `0xb58f64f6950ab0f006090eba0b00c0ccdaff43d9` |
| WBNB/USDT Pancake pair | `0x16b9a82891338f9ba80e2d6970fdda79d1eb0dae` |

## Env vars (names only — never commit values)

| Env | Purpose |
|---|---|
| `RPC_URL` | BSC RPC endpoint for reads/simulation (`cast chain-id` must be 56) |
| `PRIVATE_KEY` | Sender key, read in env only by the Forge script; never printed |
| `CONFIRM_BROADCAST` | Must be exactly `YES_I_UNDERSTAND_EX350_NO_GO` for `submit.sh --broadcast` |
| `VICTIM` (optional) | Override victim for audit reproduction; default live dust victim |
| `REFERRER` (optional) | Default = sender EOA in broadcast mode; must equal sender if armed |
| `SERVICE_AMOUNT` (optional) | Default 24; script hard-guards total charge `<= 0.024e18` |

## Exact commands

```bash
cd execution-campaign/reports/EX-350-flokifi-locker-process-payment-drain/broadcast
set -a; . ../../../../.env; set +a
export RPC_URL="<BSC RPC endpoint>"   # env only; do not put URL/keys into files
# 1) Dry-run / simulation (default, no transaction broadcast):
./run.sh
# 2) Only to reproduce the NO-GO dust path after reviewing output:
export PRIVATE_KEY="<sender key in env only>"
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX350_NO_GO
./submit.sh
```

## What the script does

`script/EX350ProcessPayment.s.sol` is a standalone Foundry script. It checks chain id 56,
Diamond/facet runtime size and facet codehash, `paused()==false`, that LaunchPad Project
service 0 is `buyTokens` at `0.001e18`, that the victim has `balance>=charge` and
`allowance>=charge`, and that the charge is at most `0.024e18`. It then calls
`processPayment({platformId: LaunchPad Project, services:[0], serviceAmounts:[24], referrer:
sender, user: victim, tokenAddress: USDT})`. `unsigned_tx.json` holds the equivalent unsigned
calldata template (replace referrer with your EOA). No signature or key is stored.

## Expected dry-run output

```
EX-350 NO-GO preflight OK. Live victim USDT balance: 24277226873701750
Victim USDT allowance: 49500000000000000000
Computed charge (USDT wei): 24000000000000000
Victim: 0xC29db73d066A65B24Cf90a4e375CD674eC5C476E
DRY RUN - no broadcast unless CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX350_NO_GO + PRIVATE_KEY.
Live dust max attacker gross 0.0048 USDT < ~0.0101 USD gas; verdict NO-GO.
```

## Abort conditions / preflight

- `cast chain-id` != 56.
- Diamond runtime != 209 B or facet != 20,634 B or facet codehash != `0x5c32fc6a…7340835`.
- Diamond `paused()==true`; LaunchPad Project service changed; victim balance/allowance below charge.
- `SERVICE_AMOUNT` resulting charge > `0.024e18`; zero-balance victim reverts (`test_negative_control_zero_balance`).
- Broadcast mode requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX350_NO_GO` and sender == referrer.

## Private mempool / ordering / copycats

BSC has no canonical permissionless Flashbots-style private mempool; `submit.sh` submits
directly to `RPC_URL`. Mitigation if reproducing: point `RPC_URL` at an authenticated bloXroute
BSC Protect or 48Club private relay (credentials in env only) if available; otherwise assume
public mempool. The call is atomic, costs ~$0.01 gas, and yields at most ~$0.0048 now; a
copycat can only capture the same dust and will lose gas. A fresh approval/funded victim is
front-runnable, but no such live victim exists.

## Rollback / exit plan

No helper contract or retained position: the tx is a single direct call; if it reverts, only
gas is spent and the victim's balance/allowance are untouched. If it lands, the attacker
receives ≤$0.0048 USDT to its EOA; no approvals/withdraw steps are needed and no principal is
locked. There is no profitable exit because gas already exceeds the extracted dust.

## Explorer links

- Diamond: https://bscscan.com/address/0xb8d8701589cE9cecbCEdc8DbDAdff30E987Ee0e8
- Facet: https://bscscan.com/address/0xeAcD0F384eFE97BddeB84B267cF44e6bAC6B955C
- Top dust victim: https://bscscan.com/address/0xC29db73d066A65B24Cf90a4e375CD674eC5C476E
- TOKEN/USDT pair: https://bscscan.com/address/0xb58f64f6950ab0f006090eba0b00c0ccdaff43d9

## Overlap note

**Duplicate target with EX-296** (`extractables/conditional/EX-296-tokenfi-allowance-drain.md`):
same Diamond, same `PaymentModuleFacet.processPayment`, same victim-allowance bug; EX-350
covers the Locker platform/Base sibling. Do not create a second GO for this target.
