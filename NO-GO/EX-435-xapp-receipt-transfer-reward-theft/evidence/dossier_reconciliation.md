# EX-435 dossier reconciliation — xApp / CrossFi

Fresh read on **2026-12-31T00:26:03Z–00:33:36Z UTC** at Tendermint/ABCI height
**10,748,935** (`block_time 2026-09-15T22:00:11.471677161Z`), via keyless public endpoints
`https://rpc.crossfi.nodestake.org` and `https://api.crossfi.nodestake.org`.

## Dossier claim vs fresh live observation

| Item | Dossier claim (block 10,748,935) | Fresh observation (same height, 2026-12-31) | Difference / reconciliation |
|---|---|---|---|
| Latest chain height | 10,748,935, block time 2026-09-15T22:00:11Z; unchanged as of 2026-12-30 | 10,748,935, block time 2026-09-15T22:00:11.471677161Z; `catching_up=false`; stalled **106.1 days (9,167,604 s)** at check | **Confirmed**; chain still halted |
| EVM RPC / explorer | `rpc.mainnet.ms` 525; `xfiscan.com` 521 | `rpc.mainnet.ms` HTTP **525**; `xfiscan.com` HTTP **403**; thirdweb `4158.rpc.thirdweb.com` returns JSON-RPC error -32603; CrossFi official bridge hosts **521** | **Confirmed dead**; no EVM JSON-RPC/mempool |
| Target `StakingRewardsNative` | `0xBA9826C84304118bd444EFC6980753aA8083b4A4`, 7,927 B, code hash `0xec77897a...50a10` | LCD account code_hash identical; ABCI runtime 7,927 B, keccak256 identical `0xec77897a141bc0972765705e9b5c0141a1f89cfc052c2f977dd321cfbed50a10` | **Confirmed**; byte-identical |
| Target slots | supply 85,076,665,833,395; owner `0x840a...`; `_status=1`; `periodFinish=1753784611`; `rewardRate=8674688143004`; `rewardsDuration=1728000`; `lastUpdateTime=1753784611`; `rewardPerTokenStored=61729294993406982647924909` | All slots read via ABCI identical (`raw_abci_target_lpusd.json`) | **Confirmed**; exact |
| Target native XFI | 145.502950933785081638 XFI (145,502,950,933,785,081,638 wei) | LCD bank balance identical | **Confirmed**; exact |
| Max extraction | T = 2,357,113,441,022 LP; earned 145,502,950,933,771,649,672 wei; residual 13,431,966 wei | Exact integer recomputation + fresh forged runtime test: identical | **Confirmed**; exact |
| lpUSD pair | `0xae5BcC...`, supply 116,954,370,527,771; reserves 168,017,423 USDC / 90,625,599,069,969,055,674 token0 | Identical; token0 identified as **XUSD** `0x8BD5Fe...` (name/symbol via OZ namespaced ERC20 storage: `XUSD`/`XUSD`), not merely "minimal-proxy-8bd5" | Minor omission: token0 is XUSD; pair is USDC/XUSD |
| LP receipt transfer bug | Inherited OZ ERC20 transfer does not sync userRewardPerTokenPaid; fresh address `paid=0` claims historical RPT | Fresh harness with etched runtime: stake→transfer→fresh `earned` exact; `getReward` pays 145.502950933771649672 XFI; `withdraw` returns T; fuzz 1,000 runs pass; controls pass | **Confirmed**; code + state + simulation agree |
| Paused / owner gate | `_paused=0`, owner can pause stake only; owner cannot pause transfer/getReward/withdraw | slot7=0; runtime/selector analysis confirms `pause()`/`notifyRewardAmount()` onlyOwner; `withdraw`/`getReward` have no `whenNotPaused` but `stake` does | **Confirmed**; owner could pause stake before execution (currently not paused) |
| External XFI price | DefiLlama WXFI $0.004618989 on 2026-12-30; 145.503 XFI ≈ **$0.6718** | DefiLlama $0.004619554838360864 (ts 1798675684) and CoinGecko crossfi-2 $0.00461944 (ts 2026-12-31T00:20:54Z); gross mark **$0.672159** | Price confirmed; **dossier uses only spot mark and ignores DEX exit** |
| Exit / net USD | Dossier calls extraction "net positive in USD terms", says gas <$0.001; ~$0.6718 | On-chain xSwap pools at pin: direct USDC/WXFI pair `0x8d1a...` pays **3.972715 USDC ($3.971877)**; two-hop WXFI→XUSD→USDC pays **4.002337 USDC ($4.001493)**; optimized split pays **$4.030293**; WETH/WXFI pair mark $4.132 (bridge exit cost not realized); 3-way WETH-mark upper bound **$4.416662**; gas at fresh 500 gwei base fee ≈ **$0.003465** @1.5M gas | **Dossier omission/error:** it understates the stale-DEX exit ~6× but still <$5. Gas understated (actual ~$0.0035, still negligible). **No scenario reaches $5.** |
| Chain liveness caveat | Dossier states chain stalled/if permanently halted XFI stranded; "verdict records code/state-proven path at last readable height, not claim live mempool" | Fresh chain still halted; official bridge hosts 521; IBC clients/connections empty; no tx can be included | **Confirmed**; execution campaign must record `live=false` and **NO-GO** |
| v1/v2 sibling contracts | v1 `0x9650...` 13,853 B hash `0x1e5b...`; v2 `0x85ad...` 15,329 B hash `0xe1e7...`; native 404.9906 + 1.0 XFI; periods expired; compoundBP latent | Fresh LCD/ABCI code hashes and balances identical; fresh slots show v1 periodFinish 1753784617 (2025-07-29), v2 1763803401 (2025-11-22); source `Staking.sol` uses `userVariables[account].balanceLP`, not ERC20 balanceOf, so receipt transfer does NOT give fresh address reward claim | **Confirmed**; v1/v2 are NOT affected by the receipt-transfer bug; latent compoundBP not currently profitable |

## Key live calls (saved in `raw_*.json`)

- `GET https://rpc.crossfi.nodestake.org/status` → `latest_block_height = "10748935"`,
  `latest_block_time = "2026-09-15T22:00:11.471677161Z"`, `catching_up = false`,
  `network = "crossfi-mainnet-1"`.
- `GET https://api.crossfi.nodestake.org/cosmos/auth/v1beta1/accounts/mx1h2vzdjzrqsgch4zyalrfsp6n42qg8d9ypvj7u2`
  → `code_hash = 0xec77897a141bc0972765705e9b5c0141a1f89cfc052c2f977dd321cfbed50a10`.
- `GET .../cosmos/bank/v1beta1/balances/mx1h2vzdjzrqsgch4zyalrfsp6n42qg8d9ypvj7u2`
  → `[{"denom":"xfi","amount":"145502950933785081638"}]`.
- ABCI `abci_query path="/store/evm/key" data=0x01||0xec7789... height=10748935` → 7,927-byte
  runtime whose keccak256 equals the code hash.
- ABCI storage `02||0xba98...||slot12` → raw word
  `0x000000000000000000000000000000000000000000330fafc971c9cbbd9748ad` (`61729294993406982647924909`),
  exact in `raw_abci_target_lpusd.json`.

## Source / behavior check

- Fetched public source `https://raw.githubusercontent.com/crossfichain/staking-xfi/audit/fixes/contracts/StakingRewardsNative.sol`
  and `contracts/Staking.sol`; logic matches our fresh etched-runtime tests (source saved as
  `source_StakingRewardsNative.sol` and `source_Staking.sol`).
- `earned(account) = balanceOf(account)*(rewardPerToken()-userRewardPerTokenPaid[account])/1e18 + rewards[account]`;
  no `_beforeTokenTransfer`/`_afterTokenTransfer` override; `stake`/`withdraw`/`getReward` use
  `updateReward`, inherited ERC20 `transfer`/`transferFrom` do not.
