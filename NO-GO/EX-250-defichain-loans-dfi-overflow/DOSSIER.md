# DefiChain Loans — live consensus overflow in AccountToAccount mints unbounded DFI, breaking loan collateral and synthetic backing

**Target:** `defichain-loans` (DefiChain Loans, Synthetics / `basis-options` track, queue rank 1647, wave 33 agent 25)
**Chain:** DeFiChain mainnet (native Bitcoin-fork chain; no EVM contract addresses)
**Verdict:** `EXTRACTABLE` — confidence `HIGH`
**No EX number assigned; parent assigns campaign EX IDs.**

## Summary

DeFiChain Loans is not a smart-contract protocol: it is the built-in over-collateralized vault/dToken loan module of the DeFiChain native chain (C++ node `DeFiCh/ain`). The live mainnet chain is running **DeFiChain v4.2.5** (`/DeFiChain:4.2.5/`, height **6,721,293** at 2026-12-28 00:16 UTC, 139 peers, public RPC `https://defichain-rpc.publicnode.com`). No post-exploit softfork is active (latest buried softfork `df24upgrade` at height 4,463,000).

v4.2.5 contains an unpatched consensus arithmetic-overflow bug in the core account transfer path that mints up to `INT64_MAX` sat DFI
(92,233,720,368.54775807 DFI) per `AccountToAccount` transaction at a cost of 1 sat DFI plus fee:

- `src/dfi/balances.h:265-271` — `inline CBalances SumAllTransfers(const CAccounts &to)` calls `sum.AddBalances(kv.second.balances)` but **discards the returned `Res`**.
- `src/dfi/balances.h:112-126` / `src/amount.h:147-161` — `CBalances::Add` -> `CTokenAmount::Add` -> `SafeAdd` returns an overflow error (`Res::Err("overflow")`), so an overflowing addition leaves the accumulator at its pre-overflow value.
- `src/dfi/consensus/accounts.cpp:73-84` — `CAccountsConsensus::operator()(const CAccountToAccountMessage &obj)` subtracts `SumAllTransfers(obj.to)` from `obj.from` and then credits every recipient in `obj.to` in full.

If `obj.to` has two entries whose `CScript` keys sort in ascending lexicographic order with the **small** amount first (e.g., 1 sat) and the **large** amount second (`INT64_MAX` sat), the overflowing second addition is dropped: `SumAllTransfers` returns only the 1-sat sum. The sender is debited 1 sat; the recipients are credited 1 sat and 92,233,720,368.54775807 DFI. The `AnyAccountsToAccounts` path has the same unchecked `SumAllTransfers` helper.

The exploit is **already present on mainnet**: block **6,564,035** (2026-11-03 00:13:18 UTC, hash `9561186a1ca841ee2bd56e6acab7c2f5082b23d8b43bd3a6a7ac4bae775bc5fc`), txid `c0248c396a0be9fe6122cab0c4f0c1ab4f8160bdde85893a9afd592732cfef0e`:
- from `df1qqgvcp6hctkgd3rqwvd965kaxm8r72xwfzmfs6n` (sender debited 1 sat)
- to `df1q3dxfae3h9gl5n7nrqatx7fqc47t0d9sh8r0cue` = **0.00000001 DFI** (1 sat; script `00148b4c...` sorts first)
- to `df1qel8g4g4f66qxr7cw0t03jkz08cj095vup2jhuy` = **92,233,720,368.54775807 DFI** (`INT64_MAX` sat; script `0014cfce...` sorts second)
- decoded `DfTx` payload: `4466547842 16 0014021980...e519c9 02 16 00148b4c...69617 01 00000000 0100000000000000 16 0014cfce...2d19c 01 00000000 ffffffffffffff7f`

The public DeFiChain post-mortem attributes two exploit addresses to ~184.47 billion DFI created from this vulnerability; the first address matches the decoded recipient above. The community's planned rollback/patch release (**v4.2.7**, hard fork at block 6,564,035) had not been activated as of 2026-12-28: public mainnet RPC nodes still report v4.2.5 and height 6,721,293 with the pre-fork chain, and no post-exploit softfork is active on-chain. The vulnerability is therefore **still live and repeatable now**.

## Impact on DefiChain Loans

The native loan module is part of the same consensus state:
- Vaults are over-collateralized in DFI / dTokens / DUSD; the mandatory DFI collateral rule and liquidation/oracle system assume DFI supply is bounded by the 1.2B–1.3B protocol cap.
- Unlimited free DFI breaks the primary collateral asset: an attacker can open vaults with arbitrary DFI collateral, mint dTokens (DUSD, dBTC, dETH, dTSLA, etc.) against free collateral, and sell them into the DeFiChain DEX pools, draining non-DFI reserves; they can also dump unlimited DFI into every DFI-quoted pool to extract the valuable side.
- Live `getloaninfo` at height 6,721,293 reports **11,278 open vaults**, 6 schemes, 7 collateral tokens, **77 loan tokens**, `collateralValue=1,775,583.26604997`, `loanValue=887.37952823`, 0 open auctions. DFI's fixed-interval oracle is already invalid (`activePrice=0.00099323`, `nextPrice=-0.00000001`, `isLive=false`), freezing price-dependent vault operations.
- At the same time the DeFiChain DEX held 191 pools, including `DUSD-DFI` 339,332.7762 DUSD / 2,743,780.8111 DFI, `USDT-DFI` 35,708.5059 USDT, `USDC-DFI` 8,387.6472 USDC, `BTC-DFI` 10.6090 BTC, `ETH-DFI` 38.5340 ETH, plus dozens of `DUSD`-paired dToken pools (MSTR/TSLA/NVDA/etc.). CoinGecko reported DeFiChain TVL **$931,342** at 2026-12-28 00:31Z (DFI price $0.00115156). This is the spending counterparty for free DFI/dTokens; the attack is net-positive for any nonzero pool liquidity, while the first mint costs only one sat DFI plus a transaction fee (the EBC/overflow analysis estimates the original exploit cost on the order of a few DFI; at current prices < $0.01).

## Path / reproduction

PoC (no mainnet broadcast; local regtest):
- `waves/wave_33/work/defichain-loans/poc/poc_defichain_overflow.sh`
- `waves/wave_33/work/defichain-loans/poc/build_payload.py`
- CI run **52196848331** (`[local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_33/work/defichain-loans/ci-artifacts/run-52196848331/`), job `poc`, success.
- Local evidence: `waves/wave_33/work/defichain-loans/evidence/local_poc_output.txt`

The PoC downloads the official `defichain-4.2.5-x86_64-pc-linux-gnu.tar.gz` release (SHA256 `bd20b2111a62810473d595af68b6f3da6972d37c80380f868558890e115ab5bc`), starts a regtest node with `-dummypos=1 -txnotokens=0 -amkheight=50 -eunosheight=101`, mines 110 blocks, converts 10 DFI to account balance on sender `A`, then broadcasts a handcrafted raw v4 transaction whose OP_RETURN carries `DfTx | 0x42 AccountToAccount` with from=`A` P2WPKH script and two recipients (1 sat + `INT64_MAX` sat; recipient scripts sorted so 1-sat script is first). It signs the input with the wallet and calls `sendrawtransaction`.

Observed regtest result (identical in CI):
- sender account before: `10.00000000@DFI`
- recipient small after: `0.00000001@DFI`
- recipient large after: `92233720368.54775807@DFI`
- sender account after: `9.99999999@DFI` (only 1 sat debited; 0.00000001 DFI plus UTXO fee)
- negative control: a normal `accounttoaccount` of 20 DFI from the remaining 9.99999999 DFI account reverts `Test AccountToAccountTx execution failed: not enough balance on owner's account ... amount 9.99999999 is less than 20.00000000`, proving the balance check works absent the overflow.

Mainnet reproduction evidence (read-only): `waves/wave_33/work/defichain-loans/evidence/mainnet_exploit_tx.json`, `evidence/chain_snapshot.json` (RPC `getblock` at 6564035, `getblockchaininfo`, `getnetworkinfo`, `getloaninfo`, `listpoolpairs`).

Fix direction: make `SumAllTransfers` return `ResVal<CBalances>` / propagate `AddBalances` error and abort consensus on overflow (the v4.2.7 patch/rollback direction announced by the community).

## Risks / caveats

- Chain is community-run and a hard-fork rollback to block 6,564,035 with v4.2.7 is planned; extractability is time-limited until masternodes activate the new software. As of the audit pin, the old v4.2.5 chain is what public nodes serve.
- DEX exit liquidity is thin after the exploit (24h DEX volume ~$40 on external markets; ~$0.9M TVL reported); actual realised profit is bounded by on-chain DEX reserves and slippage, not the notional 92B DFI per mint. The 92B DFI mint is unbounded/repeatable.
- No mainnet broadcast or private keys were used by this audit; the finding is proven by the existing mainnet exploit transaction plus a deterministic regtest re-execution against the exact official v4.2.5 binary.
- The public DeFiChain documentation/infrastructure is degraded (defichain.com / defiscan.live time out; explorer and Ocean have outages), but the publicnode RPC serves the live mainnet chain.

## Evidence files

- `addresses/defichain-loans.json`
- `waves/wave_33/work/defichain-loans/evidence/mainnet_exploit_tx.json`
- `waves/wave_33/work/defichain-loans/evidence/chain_snapshot.json`
- `waves/wave_33/work/defichain-loans/evidence/local_poc_output.txt`
- `waves/wave_33/work/defichain-loans/poc/poc_defichain_overflow.sh`
- `waves/wave_33/work/defichain-loans/poc/build_payload.py`
- CI artifacts: `waves/wave_33/work/defichain-loans/ci-artifacts/run-52196848331/`
