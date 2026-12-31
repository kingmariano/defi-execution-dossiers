# EX-375 RobinFlow / FlowPad `sellFor` — broadcast package (GO, executable_within_budget)

**Verdict: GO (`executable_within_budget`)** at Robinhood Chain block **149,575,963** (timestamp 1798608302 = 2026-12-30T05:25:02Z), chain id **4663**, native gas token ETH.
The FlowPad synthetic factory `0x7807df63d4f31410aE420fD117b805d43CBe3262` exposes `sellFor(token,amount,minOut,deadline,from,to)` without `from == msg.sender`, so any caller can pull approved holders' ERC-20 balances and route the curve ETH to any `to`. Live state has exactly **3 approved holders** with max allowances and the factory has **0.007190680760022595 ETH** extractable (net ~**$11.10** after all bridge/gas costs). Min capital ~$0.40. Do not broadcast blindly: read `REPORT.md`.

## Addresses (chain 4663; explorer https://robinhoodchain.blockscout.com)
| Role | Address |
|---|---|
| Vulnerable FlowPad synthetic factory | `0x7807df63d4f31410aE420fD117b805d43CBe3262` (21,728 B; codehash `0x7404ff3be79ecaa6b64633fd4cee044c5346d851552a86b2d686ce69dbdc4786`) |
| Victim token 1 / holder | FLOWKY `0x22D2E5C0e6C8E4524A93Edd1b891829f64B5e7e7` / `0x1F380E72C86Cc7E58f60452f215D8C1470b58a55` — 145,056,117,751,061,116,870,414, max allowance |
| Victim token 2 / holder | CHIMPOW `0x244986726BAf02A944Ef7965d0b937F145fE9B65` / `0xB2C523cc890Bec1EbEf807Ffc17ee0C49d5c3fA1` — 4,817,184,276,454,186,448,639,629, max allowance |
| Victim token 3 / holder | FLOW `0x9335390D60Fe3A31413EdAc57bdf7072A2cbf643` / `0x583eF05F07d0D28eF7850De08dE0C69Fc7388B70` — 82,297,455,126,173,399,222,972, max allowance |
| WETH / USDG | WETH `0x0Bd7D308f8E1639FAb988df18A8011f41EAcAD73` / USDG `0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168` |
| Relay depository (Ethereum & RH) | `0x4cd00e387622c35bddb9b4c962c136462338bc31` |
| FlowPad v4 fixed router (contrast) | `0x458B9aD63f1B96A2CCc6a2f0c715cD326352Eac8` (has `from != msg.sender` guard) |

## Files
- `script/SellForExecute.s.sol` — read-only `preflight()` and guarded `run()` (reads `PRIVATE_KEY`, broadcasts 3 `sellFor` calls to the signer address).
- `run.sh` — bash + Forge preflight, chain/codehash/balance/allowance checks, eth_call dry-run simulation of all three `sellFor` calls; **default is dry-run/no broadcast**.
- `submit.sh` — refuses unless `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX375_RISK`, `PRIVATE_KEY`, and `RPC_URL` are set in env.
- `foundry.toml` — solc 0.8.28, build/cache redirected to `/tmp/ex375-broadcast-*` (keeps output folder clean).
- `tx_unsigned.json` — unsigned calldata template (not signed, placeholder recipient/sender; replace with your address).
- `evidence/` — raw reads (pin), full 20-token holder+allowance scan, fork test + log, Relay/canonical bridge quotes, flashloan analysis, calculations, sibling/overlap scan.

## Exact commands
```bash
cd execution-campaign/reports/EX-375-robinflow-flowpad-sellfor/broadcast
export RPC_URL="https://rpc.mainnet.chain.robinhood.com"   # or your own/private Robinhood Chain RPC
bash run.sh                                                # DRY-RUN preflight + 3 eth_call simulations; sends nothing

# Broadcast (only after reading REPORT.md and confirming you accept the risk):
# export PRIVATE_KEY="<from your own secured environment; never commit or paste into files>"
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX375_RISK RPC_URL="$RPC_URL" PRIVATE_KEY="$PRIVATE_KEY" bash submit.sh
```
Env names only: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`. Never put keys/secrets in this folder.

## Expected output
- Preflight: `Preflight: chain=4663`, `factory_size=21728`, `codehash=0x7404...4786`, `factory_eth=135900328829281181`, victim balances/allowances exact, then `simulated sellFor victim0/1/2 OK`.
- Broadcast: 3 sequential `sellFor` transactions from your signer; total gain **7,190,680,760,022,595 wei = 0.007190680760022595 ETH** to your signer; factory balance becomes ~128,709,648,069,258,586 wei.
- All-in economics at live Relay quote: gross **$11.32** (ETH $1,573.66); funding $0.109 (0.0002 ETH deposit + source L1 gas quote), exploit gas ~$0.010, repatriation fee ~$0.100 -> **net ~$11.10**; min capital ~**$0.40** (no lock).

## Abort conditions (enforced)
1. `RPC_URL` chain id must be 4663.
2. Factory code size 21,728 and codehash `0x7404...4786` must match; factory ETH >= 0.007190680760022595.
3. All three victim balances must equal the pinned amounts and each allowance to factory must cover the balance; any change aborts (prevents burning gas on already-drained holders).
4. Any dry-run `cast call sellFor` simulation must succeed.
5. Broadcast requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX375_RISK`, non-empty `PRIVATE_KEY`, and explicit `RPC_URL`; no key is printed.
6. Never broadcast if `run.sh` preflight fails.

## Private mempool / ordering (Robinhood Chain)
Official docs (`docs.robinhood.com/chain/priority-gas-auction` and `/gas-and-fees`): the sequencer mempool is **private** (no public pending-tx visibility or general access to others' pending txs); ordering is a **Priority Gas Auction** by EIP-1559 `maxPriorityFeePerGas` (higher tip first; ties by arrival; 100 ms blocks; txs without tip included as space clears; 12 s queue timeout -> resend if dropped; **no revert protection**, reverts pay gas+tip). There is no Flashbots/MEV Blocker for chain 4663. Submit directly to the official sequencer RPC `https://rpc.mainnet.chain.robinhood.com` or your own/trusted RPC with a small tip (e.g. `maxPriorityFeePerGas=0.05-0.1 gwei`; base fee 0.02 gwei) and preflight simulation. The three calls are separate txs; a copycat who sees the first landed tx can attempt to call `sellFor` for remaining holders with a higher tip, so precompute/simulate first, keep tip competitive, and execute promptly. Worst-case copycat/front-run loss = gas spent + unrecovered funding fee (~$0.03-0.11; initial deposit output remains in your RH ETH balance), bounded by min capital ~$0.40.

## Cross-chain funding and repatriation (ETH treasury)
- **ETH -> Robinhood Chain:** Relay quote at pin: 0.0002 ETH -> 0.000186308368637985 ETH on RH (fees: relayer 0.0000136916 ETH=$0.0215 + source L1 gas quote 0.0000557749 ETH=$0.0878; tx to Relay depository `0x4cd00e...8bc31` on Ethereum; ~1 estimate/s). Recommended buffer: 0.001 ETH -> 0.0009858334 ETH. Fallback: canonical Arbitrum bridge — Ethereum Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D` `depositEth()` (selector `0x439370b1`) -> RH L2, ~10 min, retryable ticket; failed L2 leg manually redeemable within 7 days (docs).
- **Gas token:** RH native ETH; acquired by the same bridge deposit.
- **Robinhood Chain -> Ethereum:** Relay quote at pin for 0.0072 ETH -> 0.007136718773670432 ETH (fee 0.0000632812 ETH=$0.0996; 4-6 s; tx to same Relay depository on RH). Send the post-exploit ETH balance (~0.00737 ETH) via Relay for ~$0.100 fee -> ~0.007307 ETH on Ethereum. Fallback: Across ETH/WETH routes may have low liquidity at this size (at-pin 0.0072 ETH quote `LOW_BRIDGE_LIQUIDITY`), so convert to WETH/USDG on RH (deep WETH/USDG metric pool ~$545k liquidity, e.g. `0x702fa9B2Fe92dcA514857F99b904CC1c6e2F698A`) and use Across USDG->USDC Ethereum route; canonical withdrawal via `ArbSys 0x64 withdrawEth` waits **7 days** challenge then L1 Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` claim (~L1 gas) — uneconomic for $11. No DEX swap of the profit is required on the primary route (native ETH out).
- **Repatriation net:** ~0.007307 ETH = $11.50 gross returned; subtract initial outlay $0.4025 => net **$11.096** (costs $0.219).

## Rollback / exit plan
- Each `sellFor` sends ETH directly to your signer; no ERC-20 or ETH is held by any helper contract and no allowance is created by you, so there is nothing to revoke.
- If tx 1 succeeds and tx 2/3 fail (gas, RPC, tip too low): simply re-run `run.sh`/submit remaining holder calls; factory/victim state for remaining holders is unchanged. If a copycat drains remaining holders first, stop; you keep ETH already received and lose only gas.
- If funding deposit succeeds but exploit is front-run: you still hold the deposited ETH on RH; use Relay ETH RH->Ethereum to recover ~deposit minus ~$0.10 fee (or wait/execute on a later opportunity).
