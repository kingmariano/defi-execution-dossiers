# EX-200 broadcast package — RobinIndex rebateReserve drain (Robinhood Chain, chain 4663)

**NO-GO package kept complete/reproducible.** No key is stored in any file; scripts read `PRIVATE_KEY` / `RPC_URL` from env only.

## What this does

`src/ExploitHelper.sol` is deployed then called by the sender after one `NVDA.approve(helper, max)`:

1. `helper.run(12_973_000_000_000_000_000, 100_000_000_000_000)` computes `A = $12.973 / price(MSFT)` and `B = $0.0001 / price(NVDA)`, pulls `B` raw NVDA dust from the sender (`transferFrom`).
2. In the same transaction, `helper` calls `PoolManager.unlock(...)` at Uniswap v4 `0x8366a39CC670B4001A1121B8F6A443A643e40951`; `unlockCallback` takes `A` raw MSFT as a zero-fee flash borrow (`PoolManager.take`), repays exactly `A` MSFT before `settle()` at the end of unlock.
3. Inside that unlock the helper calls `RBDXVault.mint(MSFT, A, 0)`, `mint(NVDA, B, 0)`, transfers the minted RBDX to a fresh `Redeemer` contract (`lastMintTimestamp == 0`), and `Redeemer` calls `vault.redeem(MSFT, shares, 0)`. The weight-deviation rebate path transfers the vault's entire old MSFT backing (minus 0.1% dev fee) to the helper.
4. Helper repays `A` MSFT to PoolManager, leaving `profit ≈ 222,135,198,852,313` raw MSFT (~0.000222 MSFT, ~$0.1035 at oracle / $0.1030 at live DEX bid), then sends profit to the caller.

The exploit is atomic. Verified on a fork at block `145890649` (`test_exploit_helper_atomic` PASS; PoolManager MSFT balance unchanged `917,825,053,273,604,435,094` before/after, vault MSFT drains from `278,051,190,384,815` to `0`).

## Files

| File | Purpose |
|---|---|
| `src/ExploitHelper.sol` | Helper + fresh `Redeemer` (Uniswap v4 zero-fee MSFT flash borrow + vault exploit). |
| `script/Exploit.s.sol` | Guarded Foundry script; reads `PRIVATE_KEY` from env; deploys helper, approves NVDA dust, runs exploit. |
| `preflight.py` | Read-only live state / codehash / invariant / PoolManager-liquidity checks. No key needed. |
| `test/ExploitHelper.t.sol` | Fork proof at block `145890649` (`test_exploit_helper_atomic`), gas measurement, and negative control `test_control_no_dust_no_drain` (single-asset MSFT without second dust asset does not drain old NAV). |
| `unsigned_tx.json` | Unsigned 3-tx plan (deploy helper with compiled bytecode, approve NVDA, run), chainId 4663, gas limits, fee fields. |
| `run.sh` | Default `--dry-run`: preflight + fork test proof; no key/signing. `--broadcast` delegates to `submit.sh`. |
| `submit.sh` | Requires `CONFIRM_BROADCAST=YES_BROADCAST_EX-200`, `PRIVATE_KEY`, `RPC_URL`; re-runs preflight then `forge script ... --broadcast`. |
| `foundry.toml` | Build config with out/cache in `/tmp` (keeps report folder clean). |
| `lib/forge-std/` | Vendored Foundry library (not authored, not listed in verdict files). |

## Env vars (names only)

- `RPC_URL` (Robinhood Chain RPC; dry-run default `https://robinhood.drpc.org` for archive fork, or `https://rpc.mainnet.chain.robinhood.com` for latest preflight; broadcast should use your chosen direct/private RPC).
- `PRIVATE_KEY` (broadcast only; sender must hold ≥ `B` raw NVDA dust ~$0.0001, obtainable via DEX swap before running).
- `CONFIRM_BROADCAST=YES_BROADCAST_EX-200` (broadcast only).
- Optional `ATTACKER` dry-run address; `PIN_BLOCK` default `145890649`.

## Exact commands

```bash
cd execution-campaign/reports/EX-200-robinindex-rebate-reserve-drain/broadcast

# Dry-run (read-only preflight + fork proof at pin 145890649; no key needed):
bash run.sh --dry-run

# Guarded broadcast (only if you accept NO-GO; key + funded sender in env):
export RPC_URL="https://rpc.mainnet.chain.robinhood.com"  # or direct/private RPC
export PRIVATE_KEY                                        # EOA key from env; never in a file
export CONFIRM_BROADCAST=YES_BROADCAST_EX-200
bash run.sh --broadcast
```

Note: the sender EOA must hold at least `B` raw NVDA (`709,145,011,672` raw at pin ≈ $0.0001). Acquire dust via a small swap before broadcast (the test uses Foundry `deal` solely for simulation).

## Preflight / abort conditions

`preflight.py` aborts if any check fails at latest block:

- `eth_chainId == 4663`.
- Runtime codehash unchanged: vault `0x76e8fb0b...`, registry `0x82b7ecf1...`, RBDX `0xf606b836...`.
- Vault `paused() == 0`, `nav() > 0`, `MSFT.balanceOf(vault) > 0`, `rebateReserve() > nav()` (at pin nav `129,600,574,415,459,732` USD-wei; reserve `1,048,537,236,056,618,289` = 8.09× NAV).
- Uniswap v4 PoolManager `MSFT.balanceOf(PM) >= A` (at pin `917,825,053,273,604,435,094` raw vs `A = 27,832,886,614,366,085` raw).
- Sender has NVDA dust if `PRIVATE_KEY` is set.

Abort if state changed, feeds stale (>3 days; `maxOracleStaleness` live 259,200s), or gas price > 0.1 gwei.

## Expected output at pinned block 145890649 (hash `0x3ac8d5b6...`, 2026-12-24T20:08:51Z)

- `A = 27,832,886,614,366,085` raw MSFT (0.0278328866 MSFT = $12.973 at oracle $466.1033).
- `B = 709,145,011,672` raw NVDA (0.0000007091 NVDA = $0.0001 at oracle $141.0149).
- Profit in MSFT: `222,135,198,852,313` raw MSFT = $0.103538 at oracle; live QuoterV2 sell quote to USDG = `103,023` raw USDG ($0.103023; pool `0xeb60bCD1D920ad6E102690CCFC6fB488899E1510`, fee 3000).
- Gas measured at pin (internal + intrinsic + calldata + NodeInterface L1): deploy helper `1,069,537`, approve NVDA `88,848`, run `2,152,438` = `3,310,823` gas × `20,020,000 wei` × ETH $1537.62 = **$0.10192**. Best-case prepared attacker (already holds NVDA dust) net ≈ **+$0.0010** after dust opportunity cost; fresh attacker needs two extra swaps (buy NVDA dust + sell MSFT) costing ~$0.0078 gas → net ≈ **-$0.0068** (negative). Dossier claimed +$0.05–0.08 using 0.6–0.9M gas; live mint/redeem cost is ~3.3–3.8M gas because `AssetRegistry.targetWeightOf` loops all 27 assets.
- After exploit: vault MSFT = 0, vault NAV ≈ $0.0001 (NVDA dust); PoolManager MSFT unchanged (flash borrow repaid, zero fee). Not repeatable.

## Explorer links

- Vault: https://robinhoodchain.blockscout.com/address/0xc3ce9C84E9E012A32dFf7B7B0E2d44A30A96477e
- AssetRegistry: https://robinhoodchain.blockscout.com/address/0x6b61Aa9576Eb6Cbb19ac6aB350519Ac37f9CCE79
- RBDX: https://robinhoodchain.blockscout.com/address/0x1914C83bc4E8bB36EB8eaA36f866969Fd2252030
- Uniswap v4 PoolManager: https://robinhoodchain.blockscout.com/address/0x8366a39CC670B4001A1121B8F6A443A643e40951
- MSFT/USDG v3 pool: https://robinhoodchain.blockscout.com/address/0xeb60bCD1D920ad6E102690CCFC6fB488899E1510

## Private mempool / ordering / copycat

- Robinhood Chain is an Arbitrum Nitro chain with a **sequencer FIFO and no public mempool** (Arbitrum docs/Chainstack: no mempool; only sequencer ordering). There is no Flashbots Protect bundle support; submit directly to the official sequencer RPC (`https://rpc.mainnet.chain.robinhood.com`) or a direct/private provider.
- The exploit is one atomic transaction (`run`), so there is no intermediate state for a copycat to steal within the transaction. The only ordering risk is sequencer reordering/censorship or another actor executing the same public call first; if the vault is already drained, `mint`/`redeem` state changes and preflight aborts (vault MSFT 0 or reserve/NAV changed). Worst-case loss = gas of failed run (~$0.06–$0.10) + dust; no principal at risk (MSFT flash-borrowed and repaid within unlock; if the tx reverts nothing moves except gas).
- L1 forced inclusion fallback: Arbitrum Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D` can force inclusion after delay, not atomic here and not warranted for ~$0.001.

## Rollback / exit plan

- If deploy/approve succeed but `run` reverts: helper holds no MSFT/NVDA beyond the tiny approved dust; loss is gas only. No funds locked; helper/Redeemer can be abandoned (Redeemer has no balance/ownership value).
- If `run` succeeds: caller receives ~`222,135,198,852,313` raw MSFT. Exit via Uniswap v3 MSFT/USDG pool `0xeb60bCD1D920ad6E102690CCFC6fB488899E1510` (fee 0.3%; QuoterV2 exact quote `103,023` raw USDG) or v4 MSFT/SPY 0.03% + SPY/USDG 0.01% route. To repatriate to Ethereum ETH treasury: canonical Arbitrum bridge withdrawal has 7-day challenge period + L1 claim; Across min deposit 0.000325 ETH (~$0.50) and 0.0002 ETH returns "Sent amount is too low relative to fees"; profit is far below bridge minimum. Leave dust/profile on chain or use CEX only if already bridging larger treasury. Route details in `../REPORT.md` §2.
