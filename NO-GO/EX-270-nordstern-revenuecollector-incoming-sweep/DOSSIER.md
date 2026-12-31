# Nordstern RevenueCollector — unauthenticated `0x48d9eb36` incoming-token sweep

**Target:** `nordstern.finance` (Nordstern.Finance, DEX Aggregator, aggregators track)
**Verdict:** EXTRACTABLE (no EX number assigned; parent assigns from EX-01)
**Confidence:** HIGH
**Primary chain:** Ethereum (live exploit already executed); same selector live on 9+ EVM chains
**Pinned state:** Ethereum block `26724377`; live exploit at Ethereum block `26659371` (tx `0x4cde8941e5576156ed67bcf1f1a1ec883c2dc1247da3bdf4106fbd544d49db92`)

## Affected addresses

| Chain | Contract | Role | Code size / hash | Notes |
|---|---|---|---:|---|
| Ethereum | `0x28bf6006d87de7f44445905aa4f5cb8c0d8cba02` | RevenueCollector | 2,650 bytes / `0x90e583dba1e498cbae7ecb533c07034e20ecfd74c15b5fd0f1898e0a8ebdc8e4` | Primary finding; live exploit at block 26659371; PoC fork at 26724377 |
| Base | `0x9a972D8C3a8DD27E5811CbCB75EbdaC924FB53a1` | RevenueCollector (Base variant) | 4,663 bytes / `0x1ffe3b93858fc08eab5bc78fcadd6d235fc1e02a000a75d98d173cf75495e46d` | Same selector `0x48d9eb36`; decompiled same access-free sweep logic |
| Optimism, BSC, Polygon, Avalanche | `0x28bf6006d87de7f44445905aa4f5cb8c0d8cba02` | RevenueCollector (same 2,650-byte code) | 2,650 bytes, selector present | Verified by `eth_getCode` |
| Base, Arbitrum | `0xAe0562f6349e1b574a75248BD53848A3039751AA` | RevenueCollector | 2,650 bytes Base / 4,663 bytes Arbitrum; selector present | Verified by `eth_getCode` |
| HyperEVM | `0x9a972D8C3a8DD27E5811CbCB75EbdaC924FB53a1` | RevenueCollector | 2,650 bytes; selector present | Verified by `eth_getCode` |
| Robinhood | `0x48a097df16c7844a33b1c3d11ab353457846e13f` | RevenueCollector | 2,650 bytes; selector present | Verified by `eth_getCode` |

Family/lineage: Nordstern publishes 18 unique `AggregatorGuard` router addresses across 80 chains. Four deployer EOAs (`0xF574ff2bA1eF23bf751789aa14bf065DC81D46A9`, `0x0075c169d8887f902cf881fedc26ad0ebc7c8c19`, `0x80091c133DD8b69F08faB033E8AB10271fcE0903`, `0x8cFDE2f50c3CD6C65086d283Fc4dF62357aee2E0`) created 33 contracts by CREATE (no factory): Guard routers (selector `0x3f0bde25`), AggregatorExecutor variants, RevenueCollector instances, and helpers. See `addresses/nordstern.finance.json` and `work/nordstern.finance/evidence/nordstern_creation_lineage.json`.

## Bug

The RevenueCollector contract keeps a per-token baseline `balances[token]` representing tracked principal. The unlabelled four-argument function at selector **`0x48d9eb36`** (`(address token, uint256 amount, address destination, bool unwrap)`) has **no caller check, no owner check and no role check** in deployed bytecode. It computes:

```
incoming = token.balanceOf(address(this)) - balances[token]
```

- If `amount <= incoming`: it sets `balances[token] = actual - amount` and calls `token.transfer(destination, amount)`.
- If `amount > incoming`: it calls `token.transfer(destination, incoming)` (all unaccounted balance) and leaves the tracked baseline unchanged.
- If `incoming == 0`: reverts `"No incoming tokens"`.

Any external actor can therefore pass `destination = attacker` and sweep all unaccounted incoming token balance (integrator fees, accidental transfers, airdrops, refunds, etc.) without owning any role. Tracked principal in `balances[token]` is protected from this path: scanning top principal tokens across Ethereum/Base/Arbitrum/Polygon/Optimism/Avalanche showed `actual == balances[token]` for them, and owner-only `withdraw`/`withdrawBatch` remain gated. The vulnerability is the protocol's incoming/surplus revenue flow.

## Path / state change

1. Attacker EOA calls `0x28bf...` (Ethereum collector) with calldata `0x48d9eb36` + `(token, amount, attacker, false)`.
2. No access check executes. `incoming = balanceOf(collector) - balances[token]`.
3. Attacker sets `amount = incoming` (or larger to sweep all incoming). Collector transfers `amount` tokens to attacker.
4. `balances[token]` is reduced to `actual - amount` (so the collector still accounts for any tracked principal), and the attacker keeps the tokens.

**Live production proof:** tx `0x4cde8941e5576156ed67bcf1f1a1ec883c2dc1247da3bdf4106fbd544d49db92` at Ethereum block `26659371`:
- caller `0x4fc070292253ae17fc91d12099b6521e22877bc8` (unrelated EOA; no Nordstern role)
- to `0x28bf6006d87de7f44445905aa4f5cb8c0d8cba02`
- input starts `0x48d9eb36` with token `0x07150e919b4de5fd6a63de1f9384828396f25fdc` (BASE, 9 decimals), amount `18701970493200`, destination `0x4fc070...`, bool `false`
- receipt: status `0x1`, one `Transfer` log from collector to caller for `18701970493200` raw BASE = **18,701.9704932 BASE**.

**Before/after at live exploit (BASE token):**
- Collector BASE balance: `−18,701.9704932 BASE` (raw `−18701970493200`)
- Attacker BASE balance: `+18,701.9704932 BASE` (raw `+18701970493200`)
- Attacker ETH gas: `−69,642 × 0.276923780 gwei = −0.00001928552588676 ETH` (`−$0.03057` at ETH ~$1,585)

**Pinned fork demonstration (Ethereum block `26724377`, iDoge `0xf25c...`):**
- actual collector balance: `92095911611314525965860` raw (92,095.91161131453 iDoge)
- tracked `balances[iDoge]`: `0`
- unaccounted: `92095911611314525965860` raw
- attacker calls `0x48d9eb36` with `amount=92095911611314525965860`, `destination=attacker`, `unwrap=false`
- attacker iDoge delta: `+92095911611314525965860` raw; collector balance becomes `0`; tracked balance remains `0`
- additional snapshot unaccounted: STRCX diff `1258814726430349` raw (0.0012588147 STRCX ≈ `$0.125` at Llama `$99.3137`); priced unaccounted totals Ethereum `$0.175157` + Base `$0.103324` = `$0.278481` (13 priced tokens each), plus iDoge mark ~`$1.27` in ~`$4.74`-liquidity Uniswap v4 pair and Base/ETH spam/meme tokens.

## Economics / gate

- Capital required: **none** beyond gas; no flash loan, no signature, no allowance, no role, no timing/oracle condition.
- Live exploit: **+$2.331232** (18,701.9704932 BASE at Llama `$0.00012465170335959586`; at exploit time value may differ) minus **$0.030571** gas = **~+$2.300661 net** in one call.
- Responsive input: gas is ~69.6k gas; any fresh incoming fee/airdrop/refund above ~$0.03 is profitable to sweep. Actual current priced Eth+Base surplus is ~$0.278 + iDoge thin-pool mark ~$1.27 (not fully realizable) + negligible spam; the recurring revenue stream is structurally exposed and the live exploit demonstrates positive net economics on real flow.
- Gate: none. Trigger is a single direct call to any live collector instance with `actual > balances[token]`.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_31/work/nordstern.finance/poc/test/CollectorSweep.t.sol`
- Output: `work/nordstern.finance/evidence/poc_forge_output.txt`
- Run:
```
cd research/campaigns/remaining-defi-categories/waves/wave_31/work/nordstern.finance/poc
forge test -vv --fuzz-runs 1000
```
- Result: `3 passed` in 1.60s: `testUnauthenticatedCollectorSweep` (deterministic iDoge sweep), `testFuzz_UnauthenticatedCollectorSweep` (1,000/1,000 random amounts 1..incoming), `testOwnerWithdrawRevertsForAttacker` (negative control: owner-only `withdraw` reverts for attacker).
- The fork executes actual deployed bytecode at block `26724377`; `eth_getCode` equals `work/nordstern.finance/evidence/collector_eth_28bf_code.hex`. Panoramix decompilation: `collector_eth_28bf_panoramix.txt`; Base variant: `collector_base_9a97_panoramix.txt`; live tx receipt/logs: `live_exploit_tx.json`.

## Risks / scope notes

- **Not a user-approval drain.** Collector has no `transferFrom`/approval spending; tracked principal equals actual for top tokens and owner-only withdraw is gated. Only unaccounted incoming/surplus is extractable. The owner (`0x2Bfd...`) is EIP-7702 delegated to a standard `EIP7702StatelessDeleGator` (signature-gated), and owner withdrawal is not unprivileged.
- **Same-selector instances remain live on multiple chains** (Ethereum/Optimism/BSC/Polygon/Avalanche/Base/Arbitrum/HyperEVM/Robinhood verified). Any chain's unaccounted incoming is independently sweepable by any EOA.
- **Fork PoC uses iDoge** because it is a standard ERC-20 with a large unaccounted balance in the pinned state; its ~$1.27 mark is illiquid, so the stronger economics evidence is the live BASE exploit (~$2.30 net).
- **Fix direction:** restrict `0x48d9eb36` to owner/keeper or credit sweeps to a fixed owner recipient; never accept an arbitrary `destination` from an unauthenticated caller.
- Address discovery is `partial` only for 55 additional docs/API chains not individually RPC-verified; the extraction is proven on Ethereum and confirmed by selector presence on 9+ live chains.
