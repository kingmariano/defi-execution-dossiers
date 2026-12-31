# EX-51 fan.fun duplicate-subscriber `claim()` — NO-GO broadcast package

**Verdict: NO-GO (`no_go`), confidence HIGH.** Bug is real and still reachable on
live deployed bytecode, but the campaign $5 floor and HyperEVM exit/bridge minimums
cannot be cleared. Read `../REPORT.md` first.
**Pinned block:** HyperEVM (chain id **999**) block **54541115** (hash
`0xf29d31f6eacd95f617582c93975a99f48d213265a4917ee7e00888d1b45c91ca`,
2026-12-22T01:50:27Z, gasLimit **3,000,000**, baseFee 0.1 gwei).

## Fatal live blockers (numbers at pin)
1. **Profit below $5 and below exit costs.** Optimized top live creator
   `0x3905F9b4022fD9cF379807645b5A3487b4F96566` with 99 pending decayed keys,
   84 remaining keys, N=150 duplicates: claim gas 2,735,571 (fits current 3M block
   limit), gross subscriber share ≈0.01204 HYPE, net after buy key cost + gas
   ≈0.00948 HYPE ≈ **$0.611**. Total across all positive outstanding creators is
   ≈ **$0.98** (< $5). Even ignoring the 3M block gas cap, theoretical total is
   ≈$4.42.
2. **HyperEVM block gas limit collapse.** Live bot tx at block 54,504,488 used
   27.49M gas in a 30M-gas block. Current blocks have `gasLimit=3,000,000`
   (verified at pin and in 10 recent blocks); N=180 duplicates exceeds it and
   reverts in the fork test. Max claim copies ≈150–160.
3. **No economic repatriation.** Profit is native HYPE. Swapping 0.01 HYPE on
   HyperSwap V3 (0.3%, ~$0.64) then bridging HyperEVM→HyperCore→Arbitrum/Ethereum
   via CCTP / legacy Bridge2 (5 USDC minimum or ~0.2 USDC forwarding fee) and L1 gas
   costs more than the entire expected profit. Hold/accumulate fallback only.
4. **No private mempool on HyperEVM.** No Flashbots Protect/MEV Blocker; RPC/validator
   sees plaintext txs. Mitigation: atomic constructor executor + own/trusted RPC.

## Addresses
- Keys (deployed runtime 22,858 B, keccak `0xfc5cbb91f4ea6230f6701e67725990200adb54657c708ce5241a8b488c6d9a54`): `0x1Ce2521E11D1FF489BE872a4091fE423F4E4eA44`
- Owner / protocol fee destination: `0x25b652a90eE7DB85a021b25Cb4F663D7bC1Cdd0e`
- Top creator: `0x3905F9b4022fD9cF379807645b5A3487b4F96566` (decayed subscribers to list: creator, `0xfd113e7c1BC7A5424b376842645096287C92FC6a`)
- Historical live exploit tx (dossier evidence): block 54,504,488 tx `0xa8b6f478acf4a9f1f45c694aacde8b6270a0c493a209b29d49828da7a88849e7`
- HyperSwap V3 WHYPE/USDC pool: `0xe712D505572b3F84C1B4deB99E1BeAb9dd0E23c9`; WHYPE `0x5555555555555555555555555555555555555555`; HyperEVM USDC `0xb88339CB7199b77E23DB6E890353E22632Ba630f`
- HyperCore system HYPE address: `0x2222222222222222222222222222222222222222`; Circle CoreDepositWallet `0x6B9E773128f453f5c2C60935Ee2DE2CBc5390A24`; legacy Bridge2 on Arbitrum `0x2Df1c51E09aECF9cacB7bc98cB1742757f163dF7`
- Explorer: https://hyperevmscan.io/address/0x1Ce2521E11D1FF489BE872a4091fE423F4E4eA44

## Files
- `foundry.toml` — solc 0.8.28, cancun, optimizer off, via_ir true, no external libs.
- `src/FanFunAtomic.sol` — atomic constructor executor: buys 1 key, claims with N duplicate entries of itself, sends all HYPE to the key owner (beneficiary).
- `script/FanFunExploit.s.sol` — guarded Foundry script (`vm.startBroadcast(pk)`), preflight checks chain/hash/owner/fees/creator/pending decay/min-profit, deploys `FanFunAtomic`; reads `PRIVATE_KEY` and params from env.
- `test/FanFunFork.t.sol` — 7 fork tests at block 54541115 (live state, exploit, gas curve, atomic executor, 3 negative controls).
- `run.sh` — default `--dry-run` read-only preflight + fork tests; `--broadcast` requires `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES`, `CONFIRM_NO_GO_OVERRIDE=YES` + interactive `BROADCAST`.
- `submit.sh` — direct own/trusted HyperEVM RPC submission wrapper with the same gates + interactive `PRIVATE-BROADCAST`; no private mempool exists.
- `unsigned_tx.json` — unsigned calldata templates (`buyKeys` + `claim` with 100 duplicates) using placeholder EOA; no signatures/keys.

## Env (names only; never commit values)
```
RPC_URL=<HyperEVM archive/standard RPC, chain 999>       # or HYPEREVM_RPC_URL
PRIVATE_KEY=<EOA private key, only for --broadcast/submit.sh; env only>
PRIVATE_RPC_URL=<own/trusted HyperEVM RPC for submit.sh; defaults to RPC_URL>
CREATOR=0x3905F9b4022fD9cF379807645b5A3487b4F96566        # optional; fixed verified target
DUPLICATE_COUNT=100                                     # optional default; keep <= ~160 for 3M gas
MIN_PROFIT_WEI=0                                       # optional script guard
PIN_BLOCK=54541115                                     # dry-run fork pin
CONFIRM_BROADCAST=YES
CONFIRM_NO_GO_OVERRIDE=YES
```

## Exact commands
```bash
cd execution-campaign/reports/EX-51-fan.fun-duplicate-claim/broadcast
export RPC_URL="<HyperEVM RPC URL>"    # env only; never put key-bearing URL in files
./run.sh --dry-run
# expected: preflight prints chain_id=999, Keys codehash/owner OK, creator supply=183,
# subscriberInfo 182/1789398380 and 1/1789453680, buy1 ~2.2678e15 wei, gasLimit 3000000,
# then 7/7 tests pass (see ../evidence/fork_verify.log and ../evidence/dry_run.log).
# Measured pin results: N=100 claim gas 1,933,763; N=150 gas 2,735,571; N=180 reverts;
# single entry net -2,046,894,117,647,058 wei; no-pending-decay net -1,193,400,000,000,000 wei;
# N=100 fee received 0.0102048913043478 HYPE, net before gas 0.007937091304347801 HYPE.

# NO-GO: do NOT broadcast. Only if you deliberately override:
export PRIVATE_KEY="<your EOA key, env only>"
CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES ./run.sh --broadcast
CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES ./submit.sh   # own/trusted RPC
```

## Preflight / abort conditions (run.sh, submit.sh and script)
- chain id must be 999; head block timestamp age ≤ 600 s
- Keys runtime code size 22,858 and keccak `0xfc5cbb91...c6d9a54`
- `owner()` must remain `0x25b652a90eE7DB85a021b25Cb4F663D7bC1Cdd0e`; fees 200/1000/1000; period 86400
- `unlockedBuys(creator)==true`; creator totalSupply 183; both decayed subscribers nonzero; pending decay >0
- script requires `maxShare > buyCost + MIN_PROFIT_WEI`; deploy aborts on wrong chain/key/value/list length >180
- abort if any state/code/owner/fee change or no pending decay; current HyperEVM gasLimit 3M makes large copy lists revert

## Funding ETH treasury → HyperEVM (gas + key acquisition)
1. ETH treasury → USDC (Ethereum/Arbitrum via Uniswap/Across/CCTP; fees ~0.05–0.2% + gas).
2. USDC → HyperEVM/HyperCore: Circle CCTP to HyperEVM (USDC `0xb883...630f`, domain 19) or legacy Arbitrum Bridge2 `0x2Df1c...dF7` (native Arbitrum USDC, **min 5 USDC**) to HyperCore; then transfer/link USDC to HyperEVM via Circle `CoreDepositWallet` `0x6B9E...0A24` (`deposit`/`depositFor`). Fallbacks: Stargate/deBridge HyperEVM route or CEX USDC/HYPE withdrawal (support UNVERIFIED).
3. Buy native HYPE gas with USDC on HyperSwap V3 WHYPE/USDC `0xe712...23c9` (fee 0.3%, pool ~$822k) or buy HYPE spot on HyperCore and move HYPE to HyperEVM via `sendAsset` / system address `0x2222...2222`.
Costs are ~$0.5–$5 depending on route and bridge minimums, which alone exceed the ~$0.9 extractable profit.

## Repatriation HyperEVM → Ethereum (ETH treasury)
1. Profit is native HYPE (~0.01 HYPE per creator). Wrap to WHYPE `0x5555...5555` and swap to USDC on HyperSwap V3 pool `0xe712...23c9` (0.3% fee; 0.01 HYPE ≈ $0.64 gross). Fallback swap via HyperSwap V2 router `0xb4a9C4e6Ea8E2191d2FA5B380452a634Fb21240A`.
2. Move USDC HyperEVM → HyperCore via `CoreDepositWallet.deposit/depositFor` (plain transfer is stuck); then withdraw USDC to Arbitrum/Ethereum via CCTP (docs quote ~0.20 USDC forwarding fee) or legacy Bridge2 on Arbitrum (min 5 USDC; validators ~3–4 min). Fallback CEX deposit.
3. **Net after exit is negative at current profit** (~$0.6–$1.0); exact CCTP/HyperCore fees and quotes are UNVERIFIED (not executed). Do not broadcast.

## Private mempool / rollback
- HyperEVM has no public P2P mempool/Flashbots Protect; txs reach Hyperliquid validators/sequencer in plaintext. Use your own/trusted RPC, execute atomically via `FanFunAtomic` constructor (no gap between buy and claim to sandwich/copycat), and submit immediately. A copycat who sees the tx before inclusion could order its own buy+claim first; risk is moderate/large relative to <$5 profit.
- If the atomic constructor reverts, no key is minted and only gas is lost. If it succeeds, proceeds are sent to `vm.addr(PRIVATE_KEY)`; the fresh key remains with the executor/EOA and decays after 1 day (no same-day sell due `MidPeriodLimitExceeded` for 1 key), so treat key cost as sunk. Do not retry if pending decay was consumed or state changed.
