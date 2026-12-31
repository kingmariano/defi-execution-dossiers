# EX-146 — Arena of Faith FASP v2 native-METIS profit inflation — Metis broadcast package

**Verdict: GO · executable_within_budget · Metis Andromeda (chainId 1088) · pinned block 23593683 (2026-12-24T21:27:10Z)**
**Expected net now (all costs, on-chain route): $7.97 · max extractable at spot after gas: $8.25 · minimum capital: $8.35**
FASP v2 holds **4.83124 native METIS** (MVM_Coinbase 0xDead). Constructor atomically buys the free first share, injects A=B0+price2, buys one more share while 0xDead is absent from the auto-realize list, claims 2A (draining FASP to 0), and sweeps 9.6751675 METIS to the deployer.

## Files
- src/AofAtom.sol — atomic constructor-only executor; pre-checks 0xDead not listed, verifies realized height == 2A and residual FASP balance == 0, sweeps all proceeds to deployer; any mismatch reverts and returns msg.value.
- script/Exploit.s.sol — Foundry broadcast script; preflights chain id 1088, FASP code, B0, denominator, fees, auto-list; reads PRIVATE_KEY from env in memory only, never prints it.
- run.sh — default read-only live-node dry-run (eth_estimateGas, no key); broadcast gated by CONFIRM_BROADCAST=YES_BROADCAST_EX-146 + PRIVATE_KEY + --broadcast.
- submit.sh — optional submitter for an externally signed raw tx (does not sign or hold keys).
- unsigned_tx.json — unsigned contract-creation tx template (chainId 1088, value 4,844,052,500,000,000,000 wei, creation bytecode, gasLimit 500000, gasPrice 29045917287 wei; no from/nonce/signature).
- foundry.toml — solc 0.8.26, no external libs.

## Addresses (Metis, chainId 1088, pinned block 23593683)
| Role | Address |
|---|---|
| Vulnerable FASP v2 (codehash 0x3ac41ce144fef1b084153d1c1077e78646fdee871a858ecd702187b6dbba7602, 8465 bytes) | 0x55Bfdeafb30B54eeEa5783189df5F74268753007 |
| Native METIS ERC20 predeploy (MVM_Coinbase) | 0xDeadDeAddeAddEAddeadDEaDDEAdDeaDDeAD0000 |
| FASP owner | 0x546063d50190A2a00069Bbb184607C4E062817DE |
| protocolFeeDestination | 0x7c8B426fAbE5DA7F288CB24797DA3CE2b51ecEAd |
| Explorer | https://explorer.metis.io/address/0x55Bfdeafb30B54eeEa5783189df5F74268753007 |

## Env vars (names only; never store values in files)
- RPC_URL — Metis RPC (dry-run default https://andromeda.metis.io/?owner=1088; for broadcast use your own/private RPC).
- PIN_BLOCK — optional dry-run pin (default 23593683).
- SIM_FROM — optional read-only simulation sender for eth_estimateGas (default funded public holder 0xECf01D16C9E86F61417127692f190239F20b5065; no key needed).
- PRIVATE_KEY — broadcast only; read from env by the Foundry script, never echoed.
- CONFIRM_BROADCAST — must equal YES_BROADCAST_EX-146 for --broadcast.

## Commands (copy-pasteable)
Dry-run (default, read-only live-node simulation, no key):
```bash
cd execution-campaign/reports/EX-146-arena-of-faith-fasp-profit-inflation/broadcast
export RPC_URL="https://andromeda.metis.io/?owner=1088"
./run.sh --dry-run
```
Expected dry-run output:
- `chain=1088 fasp=0x55Bf... balance_wei=4831240000000000000 denominator=160 protocolFee=20000000000000000 subjectFee=30000000000000000`
- `profitsTokenList=[0x7dd..., 0xA3e6..., 0xc5c4..., 0x6EcD..., 0x75cb...]` (no 0xDead)
- `constructor eth_estimateGas=0x6d09f` (446,623 gas)
- `=== EX-146 DRY RUN COMPLETE: no transaction signed or broadcast ===`

Broadcast (single atomic creation tx; requires explicit confirmation and key from env):
```bash
cd execution-campaign/reports/EX-146-arena-of-faith-fasp-profit-inflation/broadcast
export RPC_URL="<your Metis RPC>"
export PRIVATE_KEY="<loaded from secret manager; never echo>"
export CONFIRM_BROADCAST=YES_BROADCAST_EX-146
./run.sh --broadcast
```
After inclusion, check the new AofAtom creation tx from your EOA and FASP:
- FASP native/0xDead balance: https://explorer.metis.io/address/0x55Bfdeafb30B54eeEa5783189df5F74268753007 -> expected 0 wei.
- Your EOA balance increases by net 4.831115 METIS before gas (you send 4.8440525 and receive 9.6751675).

## Abort conditions (run.sh + constructor revert)
- Chain id != 1088; FASP code missing; FASP balance != 4,831,240,000,000,000,000 wei; denominator != 160; protocolFee != 2% or subjectFee != 3%.
- 0xDead appears in getProfitsTokenList() (owner mitigated the bug; constructor also checks and reverts ProfitTokenListed).
- Sender balance < VALUE + 0.02 METIS gas buffer; constructor reverts UnexpectedPrice if msg.value < A + cost2.
- Any state change or failed realization/residual check reverts the entire deployment and returns msg.value; only gas is lost.
- Wrong chain/node; missing CONFIRM_BROADCAST or PRIVATE_KEY on broadcast.

## Private mempool / MEV route
Metis Andromeda is an optimistic L2 with a centralized sequencer and **no canonical Flashbots Protect / MEV Blocker / bloXroute / Merkle / Titan private relay for chainId 1088** (relay coverage not available). Transactions sent to the public RPC are visible to the sequencer/RPC provider before inclusion. Mitigation: this package submits a **single atomic constructor transaction** with no intermediate state; submit through your own/trusted Metis RPC or directly to the sequencer RPC, use a competitive gas price, avoid splitting into separate buy/inject/claim transactions. A copycat observing the pending tx could in principle replicate the entire exploit with higher gas, but there is no multi-tx window to grief realized height (griefing requires calling claimProfits between inject and second buy; atomicity eliminates that).

## Cross-chain funding / repatriation (ETH treasury)
- **Primary (on-chain):** Ethereum ETH -> Relay depository 0x4cd00e387622c35bddb9b4c962c136462338bc31 (quote 0.0054 ETH -> 0.005382356 WETH on Metis, fees ~0.0000195 ETH + gas, ~1-2 min; live quote in ../evidence/relay_eth_to_metis_0054.json) -> wrap/unwrap WMETIS at 0x75cb093E4D61d2A2e65D8e0BBb01DE8d89b53481 -> swap WETH to ~4.85703 WMETIS on Hercules V3 Algebra pool 0xbD718c67cD1e2f7FBe22d47bE21036cD647C7714 (fork quote 0.005375462122 WETH; pool holds 1.548 WETH + 4694.9 WMETIS) -> unwrap to native METIS. On exit wrap 9.6751675 METIS, swap to 0.010642583001 WETH on the same Algebra pool, Relay WETH->ETH at depository 0x59916da825d2d2ec1bf878d71c88826f6633ecca (0.010649477 WETH -> 0.010559199 ETH, relayer fee ~0.000096 WETH + 0.000639 METIS gas, ~1-2 min). Net after L1 deposit gas: $7.97; min capital 0.0054 ETH + L1 gas = $8.35.
- **Fallback (CEX):** Ethereum ETH -> Binance ETH deposit (21k gas = ~$0.0025) -> sell ETH/USDT -> buy ~4.8634 METIS/USDT at ask 1.72 (0.1% fee) -> withdraw METIS on Metis network (fee 0.0015 METIS, min 0.2, minConfirm 90, enabled, ~5 min) -> exploit -> deposit METIS on Metis network (deposit fee 0, minConfirm 90) -> sell at bid 1.71 (0.1%) -> buy ETH/USDT -> withdraw ETH on Ethereum (fee 0.00015 ETH, min 0.001, enabled). Net $7.90; min capital $8.37. Live network config in ../evidence/oracle_prices.json.
- **Fallback 2:** official Metis L1StandardBridge on Ethereum 0x3980c9ed79d2c191A89E02Fa3529C60eD6e9c04b (ETH/WETH deposit, L1 gas only, minutes; withdrawal has 7-day challenge so not economic for $4.83 profit).
- Gas token METIS is acquired by the WMETIS swap/unwrap or Binance METIS withdrawal above.

## Rollback / exit plan
- Atomic constructor: if any step fails, the whole creation reverts and the sender keeps msg.value; only gas (~0.013 METIS / $0.022) is spent.
- On success, the new helper contract holds no residual METIS or FASP balance (required 0 by constructor); the sender holds 9.6751675 METIS and can repatriate via Relay/Algebra or Binance as above.
- If front-run/state changed before inclusion, preflight/constructor reverts; re-derive the report before retrying.
