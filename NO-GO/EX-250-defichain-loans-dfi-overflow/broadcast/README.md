# EX-250 broadcast package — DeFiChain v4.2.5 `AccountToAccount` overflow (native chain)

**NO-GO audit package kept complete and reproducible.** No private key, mnemonic, or key-bearing URL is stored in any file. No signing/broadcast happens in dry-run; broadcast requires explicit env confirmation and reads `DEFICHAIN_PRIVATE_KEY` from env only. **Do not broadcast for profit: the consensus mint is live, but permissionless exit/repatriation is blocked/zero realizable value (see `../REPORT.md`).**

## Chain, addresses, pin

- Chain: **DeFiChain mainnet** (native Bitcoin-fork chain, **no EVM contract addresses**, no chain-id/EVM signing).
- Live node at evidence pin: `/DeFiChain:4.2.5/`, height **6,726,230**, best block hash `077bd51d2c47f4f5e1c38685b74fb2f499023ab1755c9eb928e48923e522156d` (header time `1798598848` = 2026-12-30T02:47:28Z; RPC `https://defichain-rpc.publicnode.com`).
- No post-exploit softfork: 21 buried softforks, max height **4,463,000** (`df24upgrade`); live node still v4.2.5. Planned v4.2.6/v4.2.7 rollback not activated at pin.
- Existing mainnet exploit tx: block **6,564,035** (hash `9561186a1ca841ee2bd56e6acab7c2f5082b23d8b43bd3a6a7ac4bae775bc5fc`, time `1793664798` = 2026-11-03T00:13:18Z), txid `c0248c396a0be9fe6122cab0c4f0c1ab4f8160bdde85893a9afd592732cfef0e`:
  - sender script `0014021980eaf85d90d88c0e634baa5ba6d9c7e519c9` (address `df1qqgvcp6hctkgd3rqwvd965kaxm8r72xwfzmfs6n`), debited 1 sat DFI;
  - small recipient script `00148b4c9ee6372a3f49fa6307566f2418af96f69617` (1 sat DFI);
  - large recipient script `0014cfce8aa2a9d68061fb0e7adf19584f3e24f2d19c` (`INT64_MAX` sat = **92,233,720,368.54775807 DFI**).
- Source bug (tag v4.2.5, commit `46064d06f61e4216a09cda5ce97ac80775a284d6`; saved under `../evidence/source_v4.2.5/`):
  - `src/dfi/balances.h:265-271` `SumAllTransfers()` calls `sum.AddBalances(kv.second.balances)` and **discards the `Res`**.
  - `src/amount.h:96-112` `SafeAdd()` returns `Res::Err("overflow")` on int64 overflow; `CBalances::Add` leaves accumulator unchanged.
  - `src/dfi/consensus/accounts.cpp:73-84` subtracts the truncated `SumAllTransfers(obj.to)` from `from`, then credits every recipient in full.
  - Same unchecked helper is used by `AnyAccountsToAccounts` (`src/dfi/consensus/accounts.cpp:88-109`).
  - DEX pools: `src/dfi/poolpairs.cpp:464` `if (!status) return Res::Err("Pool trading is turned off!")`; `src/dfi/consensus/poolpairs.cpp:104-156` requires gov/foundation auth to change pool `status`.
- Explorer links (community infrastructure degraded; RPC is source of truth): https://defiscan.live/transactions/c0248c396a0be9fe6122cab0c4f0c1ab4f8160bdde85893a9afd592732cfef0e (timeouts observed); https://defichain-rpc.publicnode.com is live.

## Files

| File | Purpose |
|---|---|
| `preflight.py` | Read-only RPC checks: node subversion `/DeFiChain:4.2.5/`, max softfork height <= 6,564,035, exploit tx/block present and OP_RETURN matches overflow payload, active/disabled DFI pools, oracle live count. No key. |
| `exploit_dfichain.py` | Chain-native tx builder. Default `--dry-run` verifies v4.2.5 + rebuilds the exact mainnet overflow payload with `build_payload.py`. `--broadcast` requires explicit env confirmation, `DEFICHAIN_PRIVATE_KEY` from env, sender/recipient scripts/addresses and one UTXO; builds payload, unsigned raw tx via `createrawtransaction`, signs via `signrawtransactionwithkey` (use only your own trusted node; never public RPC), broadcasts via `sendrawtransaction`. Never prints key. |
| `build_payload.py` | Pure-Python `DfTx`/`AccountToAccount` (type 0x42) payload builder (`from` script + two sorted recipient scripts, 1 sat then INT64_MAX sat). |
| `run.sh` | Default `--dry-run`: runs `preflight.py` + `exploit_dfichain.py --dry-run`. `--broadcast` requires `CONFIRM_BROADCAST=YES_BROADCAST_EX-250` and delegates to `exploit_dfichain.py --broadcast`. |

## Exact commands (copy-pasteable)

```bash
cd execution-campaign/reports/EX-250-defichain-loans-dfi-overflow/broadcast

# Dry-run (default; no key, no signing, no broadcast):
bash run.sh --dry-run

# Guarded broadcast (NOT RECOMMENDED; NO-GO).
# Requires a trusted/private DeFiChain node RPC (public nodes reject signing/send methods) and env:
#   CONFIRM_BROADCAST=YES_BROADCAST_EX-250
#   DEFICHAIN_RPC_URL=<your own defid RPC>
#   DEFICHAIN_PRIVATE_KEY=<sender P2WPKH private key; env only>
#   DEFICHAIN_SENDER_ADDRESS=<sender df1... address or 0014 script hex>
#   DEFICHAIN_SMALL_RECIPIENT=<first recipient df1... address or 0014 script hex, script must sort first>
#   DEFICHAIN_LARGE_RECIPIENT=<second recipient df1... address or 0014 script hex>
#   DEFICHAIN_UTXO_TXID=... DEFICHAIN_UTXO_VOUT=... DEFICHAIN_UTXO_AMOUNT=... DEFICHAIN_CHANGE_ADDRESS=...
#   DEFICHAIN_FEE=0.01  (optional; dust/seed + fee only)
export CONFIRM_BROADCAST=YES_BROADCAST_EX-250
bash run.sh --broadcast
```

Env var names only (no values in files): `DEFICHAIN_RPC_URL`, `DEFICHAIN_PRIVATE_KEY`, `DEFICHAIN_SENDER_ADDRESS`, `DEFICHAIN_SMALL_RECIPIENT`, `DEFICHAIN_LARGE_RECIPIENT`, `DEFICHAIN_UTXO_TXID`, `DEFICHAIN_UTXO_VOUT`, `DEFICHAIN_UTXO_AMOUNT`, `DEFICHAIN_CHANGE_ADDRESS`, `DEFICHAIN_FEE`, `CONFIRM_BROADCAST`.

## Expected output (dry-run, pin 6,726,230 / 2026-12-30)

- `preflight.py`: `subversion=/DeFiChain:4.2.5/`, `blocks=6726230` (or current), `softforks_count=21 max_softfork_height=4463000`, `exploit_tx_present ... block_height 6564035 ... op_return_len 208`, `active_DFI_pools ['DUSD-DFI']`, `disabled_valuable_DFI_pools 9 ['ETH-DFI','BTC-DFI','USDT-DFI','DOGE-DFI','LTC-DFI','BCH-DFI','USDC-DFI','SOL-DFI', ...]`, `oracle_live_count 0`, `PREFLIGHT OK ... NO-GO`.
- `exploit_dfichain.py --dry-run`: prints decoded `from_script 00140219...`, `small_script 00148b4c... amount_sat 1`, `large_script 0014cfce... amount_sat 9223372036854775807`, `token_id 0`, `rebuilt_matches_mainnet_payload True`, `DRY-RUN OK`.
- Regtest PoC output (re-run fresh against official v4.2.5 release binary, saved in `../evidence/regtest_poc_output.txt`): sender account `10.00000000@DFI -> 9.99999999@DFI`; small recipient `0.00000001@DFI`; large recipient `92233720368.54775807@DFI`; negative control normal overspend of 20 DFI reverts `not enough balance ... 9.99999999 is less than 20.00000000`.
- Economics: max realizable value **$0.00**; nominal active DUSD-DFI pool DFI side $1,178.65 even if a DFI exit existed (no verified exit), disabled valuable DFI pools hold ~$630,554.56 spot but `status=false` cannot be swapped. Do not broadcast.

## Preflight / abort conditions

Abort if any of:
- live `subversion != "/DeFiChain:4.2.5/"` (patch/upgrade/rollback changed consensus);
- any buried softfork height > 6,564,035 (post-exploit fork active);
- exploit block hash/height or OP_RETURN payload missing/unexpected;
- node RPC is public/trusted-less when signing (use own `defid`; never send private key to a public RPC);
- sender account does not hold at least 1 sat DFI or the UTXO/change/fee setup is wrong (normal overspend reverts `not enough balance`);
- recipient scripts not sorted with the 1-sat script lexicographically first (`build_payload.py` refuses otherwise).

## Private mempool / ordering / copycat

- **DeFiChain is a non-EVM Bitcoin-fork chain: there is no Flashbots/MEV-Blocker private mempool or private bundle relay.** Transactions gossip over the P2P network / public RPC. Mitigation: run your own `defid` node and submit directly to it (`sendrawtransaction`), use a single atomic transaction (the overflow is one consensus tx), keep the seed UTXO already mature, and avoid public RPC broadcast. No sandwich/MEV searcher can steal the mint from your tx; a copycat can only submit its own independent overflow tx after seeing yours, which does not reduce your already-minted account balance. The bigger risk is a chain rollback/patch invalidating the minted DFI, not ordering.
- Copycat/value risk: the exploit is already public (184.47B DFI minted Nov 3), anyone can repeat it; the constraint is **exit liquidity**, not ordering. Worst-case loss is the small UTXO fee/seed (~0.01 DFI, < $0.00001) plus any chain-reorg loss if the planned rollback activates.

## Cross-chain funding/repatriation (why NO-GO)

- **ETH → native DFI:** no verified permissionless route. DeFiChain MetaChain EVM RPC endpoints (`dmc.mydefichain.com`, `dmc01...`, thirdweb 1130) are DNS-dead/403/429/timeout in fresh evidence; the official Quantum Ethereum bridge proxy `0x54346d39976629b65ba54eac1c9ef0af3be1921b` / BridgeV1 / Queue / Timelock hold **0 ETH and 0 DFI/WETH/USDT/USDC/WBTC/EUROC**; CoinGecko lists DFI only on 3 DEX tickers (Uniswap V2 Ethereum, PancakeSwap BSC) for separate ERC-20/BEP-20 tokens with no CEX ticker; Bitrue suspended DFI deposits and DFI/USDT (public notice). Only an OTC/CEX or custodial Cake/Bake withdrawal (KYC, not permissionless) might seed native DFI — **UNVERIFIED/unavailable**; a fresh attacker cannot even acquire the 1 sat seed on the open market. For the package, assume a pre-held seed UTXO/account (dust <$0.00002).
- **Native DFI → ETH:** same dead bridges; DUSD-DFI is the only active DFI pool; DUSD has no external ticker/liquidity (CoinGecko `decentralized-usd` price $0.00382 but tickers empty), dToken-DUSD pools cannot be redeemed (all 100 oracle prices return `no live oracles for specified request`; loan module frozen); all valuable DFI pools (`BTC-DFI`, `ETH-DFI`, `USDT-DFI`, `USDC-DFI`, `BCH-DFI`, `LTC-DFI`, `SOL-DFI`, `DOT-DFI`, `DOGE-DFI`, etc.) have `status=false` and `poolswap` reverts `Pool trading is turned off!`. Disabled pools hold ~$630,554.56 spot value (BTC 10.609, ETH 38.534, USDT 35,708, USDC 8,387, BCH 23.34, LTC 77.64, SOL 45.43, DOT 322.64, DOGE 5,588) but cannot be swapped; boundary/LP-token overflow cannot seed a disabled pool's LP token because both underlying tokens must be acquired first and none of the valuable tokens is obtainable from any active pool. Active pools: 78 total = DUSD-DFI + 76 dToken-DUSD + csETH-ETH; total active DUSD reserve 1,315,133 nominal ($5,025 at CoinGecko DUSD $0.00382) but DUSD has no external exit and csETH has no DFI/DUSD pool.
- **Fallback:** CEX/OTC sale of native DFI at any positive bid (UNVERIFIED; Bitrue suspended, no CoinGecko CEX ticker) or wait for community bridge/rollback; neither is permissionless/verifiable, so realizable value is **$0**.

## Rollback / exit plan

- Broadcast is a single consensus transaction. If it is rejected (e.g., UTXO/auth/fee error), nothing changes on-chain; only the pre-existing UTXO remains (no loss except any node-side fee if mined but failed — check preflight). If it lands, recipients are credited `INT64_MAX` sat DFI per recipient in one block; sender account loses 1 sat DFI + tx fee. There is no contract to call back/rollback; if the community later activates v4.2.6/v4.2.7 rollback/replay-protected fork, minted balances may be invalidated. Do not broadcast this NO-GO package.
