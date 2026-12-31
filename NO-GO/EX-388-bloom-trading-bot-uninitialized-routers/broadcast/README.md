# EX-388 Bloom Trading Bot — uninitialized router ownership takeover (NO-GO package)

**Verdict: NO-GO / no_go.** The ownership takeover is real and fork-proven, but the live extractable value is dust:
**gross $0.05252657** across all 81 publicly-initializable owner-zero routers, and **~$0.0020 all-in net** after
ETH-treasury funding/repatriation via Across. That is ~2,500x below the $5 GO threshold. This package is complete and
auditable for reproducibility; do not broadcast it expecting profit.

## What the path does

Many historical Bloom router deployments have `owner() == address(0)` and an unguarded public initializer:
- Old style: `initialize()` selector `0x8129fc1c` (44 routers: Base 16, BSC 22, Ethereum 6).
- New style: `initialize(address,address,address)` selector `0xc0c53b8b` (37 routers: Base 5, BSC 9, Ethereum 4,
  Ink 3, Robinhood 6, Arc 10).
After initialization the caller is `owner`; owner-gated `withdrawFees(address token, uint256 amount)` selector
`0xad3b1b47` transfers the router's native balance (`token == address(0)`) or ERC-20 balance (`token != 0`) to
`msg.sender`. No role, signature, capital or wait is needed.

## Files

- `test/BloomFreshFork.t.sol` — fork proof at fresh pins with gas measurements and negative controls.
- `script/Exploit.s.sol` — immutable-preflight Forge script with `vm.startBroadcast(PRIVATE_KEY)`; abort checks.
- `tx_unsigned.json` — unsigned transaction templates for the 6 funded native routers + Base WETH dust router.
- `run.sh` — default `--dry-run` runs the fork test; `--broadcast` requires `CONFIRM_BROADCAST=YES` + env key.
- `submit.sh` — guarded wrapper (default dry-run; refuses broadcast without explicit env confirmation).
- `foundry.toml` — Foundry config (`solc 0.8.28`, no external imports).

## Exact commands

Dry-run (no key needed, no transaction sent; forks Base/BSC/Ethereum):

```bash
bash run.sh --dry-run
```

Expected: `3 passed; 0 failed` with `base_negative_controls: PASS`, `bsc_negative_controls: PASS`, all six native
balances drained and Base WETH dust drained. Optional env pins: `BASE_PIN`, `BSC_PIN`, `ETHEREUM_PIN` (defaults
77073436, 142304145, 26740746); public RPC defaults are `https://base-rpc.publicnode.com`,
`https://bsc-rpc.publicnode.com`, `https://ethereum-rpc.publicnode.com`.

Broadcast (only if you deliberately override NO-GO; keys from env only; never submit to a public mempool):

```bash
export CONFIRM_BROADCAST=YES
export PRIVATE_KEY=<from your secret env, never commit>
export TARGET_CHAIN_ID=8453                 # Base; or 56 for BSC
export TARGET_ROUTER=0xfbeb201ae6d1333bdca51d98a7444fb696269fdd   # use a router with live balance
export INIT_STYLE=old                       # funded routers are all old-style
export PRIVATE_RPC_URL=<Base sequencer RPC or BSC private-builder RPC>
bash submit.sh --broadcast
```

Forge script simulation without sending (requires CONFIRM_BROADCAST=YES and PRIVATE_KEY in env):
`forge script script/Exploit.s.sol:Exploit --rpc-url "$PRIVATE_RPC_URL" -vvvv` (omit `--broadcast`).

## Fresh live state at pinned blocks (2026-12-30)

| Chain | Pin block | Owner-zero | Publicly initializable | Native balance (wei) | USD |
|---|---:|---:|---:|---:|---:|
| Base | 77073436 | 26 | 21 (16 old+5 new) | 26,583,888,325,246 | $0.04091393 |
| BSC | 142304145 | 31 | 31 (22 old+9 new) | 23,896,807,618,394 | $0.01086135 |
| Ethereum | 26740746 | 10 | 10 (6 old+4 new) | 0 | $0 |
| Ink | 65106927 | 3 | 3 new | 0 | $0 |
| Robinhood | 149550354 | 8 | 6 new | 0 | $0 |
| Arc | 39024259 | 10 | 10 new | 0 | $0 |
| HyperEVM | 55253827 | 5 | 0 | 0 | $0 |
| Monad | 135210223 | 0 | 0 | 0 | $0 |

Funded routers:
- Base `0xfbeb201ae6d1333bdca51d98a7444fb696269fdd`: 23,583,888,325,246 wei (old-style).
- Base `0x2e8759e33116b0f101390ddd3d8ce9f6b0817db2`: 2,000,000,000,000 wei (old-style).
- Base `0x3964dfb31fc89e2616f7553ae02649c4058350eb`: 1,000,000,000,000 wei (old-style).
- Base `0xdd93c422bcc8b363e2510ef01030050d845b0fd5`: 488,149,739,395 wei WETH dust (same address also on BSC).
- BSC `0xdd93c422bcc8b363e2510ef01030050d845b0fd5`: 10,396,775,718,388 wei.
- BSC `0x28356428e67263d231293a8326bf362d2e840936`: 3,500,031,900,006 wei.
- BSC `0xd177d843caf06197dd297e9324ae55a1a3b6ddb5`: 10,000,000,000,000 wei.

Total gross = $0.05252657 at Chainlink ETH $1539.05 / BNB $454.51046344. Note the Robinhood owner-set router
`0xda4522a59f45bb263a4942a309b1aa3cd4b8f8f8` holds 0.00356101 ETH (~$5.48) but has owner
`0x51fd71313b273fe24be8a83b054367c2ee53fc20`, no callable initializer, and non-owner `withdrawFees` reverts `OWNER`.

## Explorer links

- Base: `https://basescan.org/address/<router>`
- BSC: `https://bscscan.com/address/<router>`
- Ethereum: `https://etherscan.io/address/<router>`
- Ink: `https://explorer.inkonchain.com/address/<router>`
- Arc: `https://explorer.arc.io/address/<router>`
- Robinhood / HyperEVM: use chain explorer for the listed addresses in `../evidence/fresh_live_state_other_chains.json`.

## Expected output and abort conditions

- `initialize()` emits `OwnershipTransferred(address(0), attacker)`; old-style also `Initialized(1)` (or reverts
  with an already-initialized custom error). `owner()` must equal attacker before calling `withdrawFees`.
- `withdrawFees(address(0), balance)` reduces router balance to 0 and increases attacker balance by exactly balance.
- Abort if: `owner() != address(0)`; native balance is 0 or different from the saved value; chain id mismatch;
  `CONFIRM_BROADCAST != YES`; gas price/ETH-BNB price makes the target router negative after gas; bridge quote or
  L1 gas changes make all-in net non-positive; private RPC rejects the transaction or nonce is stale.
- Worst-case loss: gas only (~$0.0015-$0.0036 per router) plus any bridge cost if funded from ETH (~$0.03); no
  principal is transferred to the router by the attacker.

## Cross-chain funding and repatriation (ETH treasury)

- **ETH -> Base:** Across SpokePool deposit (offset via app.across.to API; quote at 2026-12-30): totalRelayFee
  2,863,534,160,834 wei = $0.00441 on 0.01 ETH, minDeposit 324,359,390,204,346 wei = 0.000324359 ETH ($0.4992),
  instant relayer (~seconds-minutes). Source L1 send gas via LiFi SEND estimate = 9,266,951,408,715 wei
  ($0.01426). Fallback: official Base Bridge (OptimismPortal2 deposit; withdrawal 7-day challenge) or LiFi
  gasZipBridge (fixed $0.0386 + $0.0143 L1 gas). **Base -> ETH:** Across Base SpokePool totalRelayFee for 0.00035 ETH
  = 9,455,760,527,603 wei ($0.01455) + Base send gas ~$0.00119, instant relayer; fallback official Bridge 7-day or
  CEX (Coinbase/Binance Base ETH withdrawal fee UNVERIFIED).
- **ETH -> BSC / BSC -> ETH:** LiFi quote for 0.01 ETH -> BSC via LayerSwap: fixed LIFI $0.0386 + LayerSwap 0.11%
  $0.01673 + $0.0198 source gas = ~$0.075 > BSC gross $0.01086. Fallback CEX BNB withdrawal (fee/min UNVERIFIED)
  or other bridge; BSC is uneconomic cross-chain. Move BSC native dust only if you already hold BNB on BSC.
- Gas token acquisition: only native ETH/BNB is required; no target token purchase. WETH dust router
  `0xdd93...` on Base is net-negative after gas and swap, so skip.

## Private mempool / ordering route

- **Base:** Coinbase centralized sequencer; there is no public pending-transaction gossip mempool like Ethereum,
  and Flashbots Protect / MEV Blocker (Ethereum mainnet) do not serve Base. Submit directly to the Base sequencer
  via `PRIVATE_RPC_URL` (e.g. official Base RPC or own node); ordering is sequencer first-come. Command is
  `bash submit.sh --broadcast` above.
- **BSC:** public validator mempool; a copycat could see `initialize()` calldata and front-run. Use a private
  route such as bloXroute Protect (BSC), 48Club, or NodeReal MegaFuel private RPC configured as `PRIVATE_RPC_URL`;
  endpoint availability must be checked with the provider (not embedded here). Command:
  `PRIVATE_RPC_URL=<private BSC endpoint> TARGET_CHAIN_ID=56 TARGET_ROUTER=<router> CONFIRM_BROADCAST=YES PRIVATE_KEY=<env> bash submit.sh --broadcast`.
- **Copycat analysis:** The call sequence is atomic per router and value is dust; a copier can only steal dust
  (your loss is gas ~$0.002). Base's lack of a public mempool limits exposure; BSC needs a private RPC.

## Rollback / exit

- If `initialize()` lands but `withdrawFees` fails (e.g., gas estimate too low or RPC drop), you remain owner:
  simply resend `withdrawFees(address(0), <current balance>)` at a fresh nonce/gas. Optionally
  `transferOwnership`/`renounceOwnership` (owner-gated) afterwards.
- If a transaction reverts, no state changes except gas. There is no token/LP/bridge position to unwind; bridge
  funds can be returned via Across/official bridge/CEX.
- Do not broadcast this package for profit: the decisive result is NO-GO because max all-in net is ~$0.002 << $5.
