# EX-165 Quantum Unit self-referral + unfunded compounding drain — guarded broadcast package (BSC `56`)

**Status: GO — category `maturity_gated`.** The live UUPS staking proxy holds **0.049045194336038784 BNB**
and pays withdrawals from pooled BNB while `getBalance()` compounds at `347222222200 / 1e18` per
`3 s` without a solvency budget; `invest(referer)` pays 5% to `referer` with no self-referral check.
A 0.01 BNB self-referral deposit followed by withdrawal at **5,368,314 periods = 16,104,942 s =
186.3998 days** drains the entire contract: payout `0.058045194336038784 BNB`, gross profit
**`0.048545194336038784 BNB` = $22.200** at fresh Chainlink BNB/USD `$457.3056003`; after live
Relay funding + repatriation quotes and BSC gas, all-in net is **~$21.96**. Minimum capital is
**$7.67** via the 0.005 ETH funding quote (0.01 BNB + gas is $4.58 if BNB is already on BSC). Maturity
from the fresh pin is **`2027-06-29T05:32:19Z`**.

**NEVER sign/broadcast from this repo. No keys/mnemonics are stored in any file.**
Default mode is read-only local-fork simulation. Broadcast requires explicit env gates and
`PRIVATE_KEY` from env only.

## Live pinned state (BSC, block `141276394`, hash `0x87791475...22faf`, timestamp `1798142197` = `2026-12-24T19:56:37Z`)

Raw reads: `../evidence/rpc_raw.json`, `../evidence/calculations.json`, `../evidence/flashloan_liquidity.json`, `../evidence/siblings_check.json`, `../evidence/bridge_quotes.json`, fork log `../evidence/fork_test.log`.

| Role | Address / live value |
|---|---|
| `QuantumUnit` UUPS proxy (1,101 B, runtime hash `0x3699eede...badb4`) | `0x81889aeC6fDC400EC9786516c3adC14D59fc361E` |
| Implementation (13,207 B, hash `0x6c6ab407...955b`, impl slot verified) | `0x958c860C0195C0f66FBE46e3Bad2F416964C25e8` |
| `QU` token proxy / impl (1,101 B / 13,891 B) | `0x7641a5ea7dFaFe7462936dFA880E456F7E3b5f4d` / `0x5d00d813e452f6De6614Ef77E6f5A60013a5D2AE` |
| Owner EOA (no code, nonce 51 unchanged) | `0xf5B00836617791C8426818FED7021239694Aa177` |
| Contract native balance | `49,045,194,336,038,784 wei` = `0.049045194336038784 BNB` (~$22.43) |
| `minInvestSum` / `withdrawFee` / `refererFeePercent` | `1e16` (0.01 BNB) / `1e17` (10%) / `5e16` (5%) |
| `interestPerBlock` / `blockEverySecond` | `347222222200` / `3` (~1.005%/day compounded) |
| Totals | `totalInvested=3,241,808,032,773,376,320`, `totalWithdrawn=3,187,313,372,399,999,895`, `totalUsers=5`, `totalReferralPaided=162,090,401,638,668,815` |
| QU/USDT Pancake V2 pair (only market) | `0xC84Ec4b65b7BF2994592D7D3e13D18BEb5CA9e0F`: reserves `96 USDT / 3 QU`, last swap timestamp `1697920834` (2023-10-21); router quote for `0.003224733018668821 QU` = `0.102823228450501838 USDT` |
| Exact maturity from fresh pin | `5,368,314` periods = `16,104,942 s` = `186.3998 days` -> `maturity_timestamp 1814247139` = **`2027-06-29T05:32:19Z`** |
| Fork-proven drain | withdraw sum `64,494,660,373,376,426 wei`; payout `58,045,194,336,038,784 wei`; profit `48,545,194,336,038,784 wei`; contract left `0`; QU minted `3,224,733,018,668,821 wei` (`0.003224733 QU`) |

Explorer: https://bscscan.com/address/0x81889aeC6fDC400EC9786516c3adC14D59fc361E and https://bscscan.com/address/0x7641a5ea7dFaFe7462936dFA880E456F7E3b5f4d

## Files

| File | Purpose |
|---|---|
| `script/EX165.s.sol` | Foundry script: default read-only fork simulation at pin `141276394` (validates code hashes/impl slot/params/owner, computes exact maturity, simulates deposit+wearp+withdraw); broadcast branches `invest` (0.01 BNB self-referral) and `withdraw` (live max full-drain sum, aborts until maturity precondition holds). Reads `PRIVATE_KEY` and `RPC_URL` from env only. |
| `run.sh` | Guarded runner: default `--dry-run`; `invest`; `withdraw` additionally requires `CONFIRM_MATURITY=YES`. |
| `submit.sh` | Guarded `forge script --broadcast` wrapper; requires `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, and `CONFIRM_MATURITY=YES` for withdraw. |
| `unsigned_tx_invest.json` | Unsigned 0.01 BNB `invest(address)` template at fresh pin (replace referer with own address). |
| `unsigned_tx_withdraw_template.json` | Unsigned `withdraw(64494660373376426)` template from a fresh-pin deposit; script recomputes from your actual deposit timestamp/accounting. |
| `foundry.toml` | Local build config; artifacts directed to `/tmp/ex165-broadcast-*`. |
| `lib/forge-std/` | Vendored script library (unlisted in verdict files). |

## Exact commands (run from this `broadcast/` directory)

```bash
# 1) Default read-only dry-run: forks pin 141276394, validates live state, computes exact maturity, simulates
./run.sh --dry-run

# 2) Broadcast deposit now (small capital: 0.01 BNB + gas; keep key/env local):
export RPC_URL="https://bsc.rpc.blxrbdn.com"       # bloXroute BSC Protect private RPC (or own node)
export PRIVATE_KEY="<your key from env>"           # read from env only; NEVER commit into files
CONFIRM_BROADCAST=YES ./run.sh invest
# equivalent: CONFIRM_BROADCAST=YES ./submit.sh invest

# 3) At/after maturity (2027-06-29T05:32:19Z from fresh pin; script enforces full-drain precondition):
CONFIRM_BROADCAST=YES CONFIRM_MATURITY=YES ./run.sh withdraw
# equivalent: CONFIRM_BROADCAST=YES CONFIRM_MATURITY=YES ./submit.sh withdraw
```

Record your deposit transaction timestamp; do not call `withdraw` before accounting reaches the
full-drain requirement. The withdraw script recomputes `getBalance(attacker)` and
`address(PROXY).balance` live, binary-searches `maxWithdrawSum`, and aborts with
`ABORT: maturity not reached` if the 90% payout does not equal the contract balance.

## Expected dry-run output (verified; saved in `../evidence/broadcast_dryrun.log`)

```
fork timestamp 1798142197
contract balance wei 49045194336038784
totalInvested wei 3241808032773376320
totalUsers 5
min periods 5368314
min seconds 16104942
projected maturity timestamp 1814247139
SIMULATION accounting wei 64494676527006275
SIMULATION withdraw sum wei 64494660373376426
SIMULATION payout wei 58045194336038784
SIMULATION profit wei 48545194336038784
```

## Abort conditions (script/runner enforced)

- Wrong chain id (must be `56`), changed proxy/impl/token/token-impl runtime hash, or changed impl slot.
- `owner()`, `tokenAddress()`, any fee/minimum/rate parameter differs from the pinned values.
- Live contract balance `< 49,045,194,336,038,784 wei` (guard; someone/owner has drained or upgraded).
- Broadcast without `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, or (for withdraw) `CONFIRM_MATURITY=YES`.
- `invest`: signer balance `< 0.01 BNB + 0.0001 BNB` gas buffer.
- `withdraw`: accounting below full-drain requirement (`payout != contract balance`), or below
  `minWithdrawSum`; never broadcasts a partial/uneconomic withdrawal.
- Optional preflight state drift: if the implementation/owner/fees change, abort and re-audit.

## Private mempool / ordering

BSC has a public mempool. Use **bloXroute BSC Protect** (`https://bsc.rpc.blxrbdn.com`, chain id `56`
verified live) as `RPC_URL` for both transactions; alternatives: 48 Club Privacy RPC
`https://rpc.48.club`, PancakeSwap MEV Guard `https://bscrpc.pancakeswap.finance`, BlockRazor
`https://bsc.blockrazor.xyz`. Deposit timing is not secret-critical (it does not move existing
funds), but the withdrawal is the sensitive transaction because 5 existing users can withdraw
pooled BNB and the owner can upgrade; submit privately and monitor the balance/impl slot before
withdrawing. The withdrawal itself is a single atomic `withdraw(sum)`; a copycat cannot withdraw
your accounting, but can drain pre-existing pooled BNB with its own claim or front-run your tx if
it is public. Private mempool + exact full-drain condition mitigate.

## Rollback / exit plan

- **Deposit tx**: single `invest{value: 0.01 BNB}(attacker)`; if it reverts no state except gas
  (`~0.000005 BNB`). If it succeeds, accounting `0.01 BNB`, `lastInvest=block.timestamp`; 0.0005 BNB
  referer fee returned to attacker immediately, owner gets 0.0005 BNB, contract gets 0.009 BNB.
- **Exit after maturity**: single `withdraw(sum)` sends 0.058045194336038784 BNB payout, leaves 0 BNB
  in contract and strands remaining accounting; no second transaction. Repatriate final BNB wallet
  via Relay BSC->Ethereum quote (live: 0.048545194336038784 BNB -> 0.014401595842498791 ETH,
  ~4 min estimate; full-wallet linear estimate 0.065131 BNB -> ~0.019322 ETH = ~$29.62 after
  funding cost ~$7.67 -> net ~$21.96) or fallback Binance BEP20 BNB deposit -> sell -> ETH withdraw.
- **Early exit / rollback**: depositor can call `withdraw(getBalance)` any time, but before the
  break-even (~5.4 days) and especially same-block it loses 5% of principal; at 31 days with
  0.15 BNB alternative profit is ~0.041545 BNB ($19.00), at 60 days with 0.1 BNB ~0.044045 BNB
  ($20.14), at 30 days with 0.01 BNB ~0.002649 BNB ($1.21). If another user withdraws first or the
  owner upgrades, the balance/guard aborts; worst-case loss is the 0.01 BNB deposit + gas (~$4.58).
