# MoonPie — permissionless `__initialize` takeover of Moonpie/SafeLaunch clones drains all token balances (EXTRACTABLE)

- **Protocol:** MoonPie (moonpie.fun), Launchpad on Asset Chain (chain id 42420)
- **Slug / target:** `moonpie` (wave 49, agent 11, queue rank 2420)
- **Verdict / confidence:** **EXTRACTABLE / HIGH**
- **Pinned state:** Asset Chain block **2258073** (RPC `https://mainnet-rpc.assetchain.org`)
- **No EX number assigned** (parent assigns from EX-01)

## Deployments and lineage

- V2 factory (verified): `0xac50ee7504C2609163C964dBE29933BefC54c056` (`MoonpieFactory`)
  - V2 exchange implementation (verified): `0xcF31fe9Fd2FaB5Dc0cC20Fa8BD5f616038B0E5c3`
  - V2 token implementation: `0x170e9214737C33668Fed9150e5412e90B4B6Fbf9`
  - 28 EIP-1167 exchange clones (`keccak 0x7e8a44ec...`, 45 bytes), 28 token clones (`keccak 0xb04923d3...`)
- Legacy factory (verified): `0x43264B907cE6A8214403F0a08Bb7Ee97ff7E0390` (`SafeLaunchFactoryV2`)
  - Legacy exchange implementation: `0x7e4064d6fC0961aa908C1f2EE9c605ab8ae26E40` (decompiled; unverified)
  - Legacy token implementation: `0x1a6c456Ac6130c2EB1D7Bc67D8d77A9c21376240`
  - 16 EIP-1167 exchange clones (`keccak 0xb6597675...`), 16 token clones (`keccak 0xcb7b00b8...`)
  - Older empty factory `0x52A8ff7816778a4f8236052c5BD16C56Adf1B914` (0 clones)
- Deployer of the full family: `0x0F276Ff907be20542c2F1eF913d7E4909b726601` (25 creation txs, blocks 123946–1244418)
- Payment token / oracle: xRWA `0x02afe9989D86a0357fbb238579FE035dc17BcAB0`; current `RwaUsdOracle` `0x67dFd90607711e98475e70f8B1B30A569d28D5Dc` (xRWA/USD = `0.012639393948786844`); legacy oracle `0xD708c5B2f159Aceb05629243D0FC6baF5aDFE483`.
- Cross-chain MoonPieV2 bridge proxies (Base/Arbitrum/Ethereum/BSC/Bitlayer) verified to share the same ABI and have zero native balance; not the drain path.

## Bug

Both exchange implementation families expose a **public, unguarded `__initialize`** that can be called again on already-deployed EIP-1167 clones. The clone storage `initialized` flag is not checked/set by this function (it is the legacy "init" entry point and remains callable after factory deployment).

1. **V2 clones (`__initialize` selector `0x388d5ca2`)** accept attacker-controlled `InitializeParams`:
   `token`, `paymentToken`, `feeReceiver`, `tradeFee`, `maxSupply`, `raiseTarget`, `initialBuyer`, `oracle`, `initialPurchaseAmount`, `teamAllocationCost`, `teamAllocationPercentage`, `uniswapV3Factory`, `nonfungiblePositionManager`, `owner`.
   Calling it sets `owner = attacker`, `feeReceiver = attacker`, `paymentToken = fake` and, with `teamAllocationPercentage = 100`, `teamAllocationCost = 1`, `maxSupply = clone xRWA balance`, `initialBuyer = attacker`, performs a team allocation that **transfers the clone's entire xRWA ERC-20 balance to the attacker**. A second call with `token = original launched token` and `maxSupply = token balance` drains that token balance too.
2. **Legacy clones (`__initialize` selector `0x4e1ed5b2`)** accept attacker-controlled `_token`, `_paymentToken`, `_feeReceiver`, `_tradeFee`, `_maxSupply`, `_marketCapThreshold`, `_initialBuyer`, `_oracle`, `_initialPurchaseAmount`. Supplying a fake payment token whose `transferFrom` always returns true, `_tradeFee = 0`, `_maxSupply = 1e27`, and a huge `_marketCapThreshold` makes the bonding curve quote the original token as effectively free; calling `buyTokens(uint256)` **selector `0x3610724e`** (or the buy function on the clone) then transfers the clone's token balance to the attacker for fake payment. `calculatePurchaseTokenOut(uint256)` selector `0xac762957` confirms positive output.

Neither path needs an owner key, signature, approval, or prior role: `__initialize` is callable by any external account.

## On-chain exploitation already occurred

The same path was already used on-chain by `0xD7F474186A4902083fA223608CF3fFf0F14d177d` in **35 transactions at blocks 2106715–2106800**, calling `__initialize` (`0x388d5ca2`) on many clones (e.g. tx `0xcf8c12534c8b727eebb73c664b64f25e204fa1830ad961ba7c127860a81247e6` at block 2106800 on `0xF044F3E94E8Eb8cAD60c3b7B4Cc648DF771E72ad`). The historical exploit drained most xRWA; residual value still sits in the 44 clones and remains freely drainable at the pinned block.

## Before / after state (pinned block 2258073)

| Item | Before | After (attacker PoC) |
|---|---:|---:|
| V2 clone `0x752B21A8280c121f52089B92a5c026775722d08b` xRWA balance | `1,682,685,485,759,220` raw (`0.001682685 xRWA`) | `0` (all sent to attacker) |
| V2 clone `0x95171D12D8271c67a2870F8d8ebf6EAD3Ab089fD` xRWA balance | `105,944,545,296,762` raw (`0.0001059445 xRWA`) | `0` (all sent to attacker) |
| Legacy clone `0x160fEB9F4cEe730a69D09806b7bB79D8f4C75eB1` xRWA balance | `982,426,200,000,000,000` raw (`0.9824262 xRWA`) | legacy whole-token buy path computes 0 whole tokens for a <1-token balance; not extracted in PoC (legacy original token balance is extracted in PoC) |
| All 44 clones — remaining xRWA | `6,831,832,530,031,055,982` raw (`6.83183253 xRWA`): V2 `0.001788630` + legacy `6.830043900` | **V2: 1,788,630,031,055,982 raw (`0.001788630 xRWA`) verified drainable** (≈ $0.00002261); legacy sub-1-token xRWA not claimed as extracted |
| All 44 clones — original launched tokens | `43,996,244,176,800,000,000,000,000,000` raw (`43.996B` tokens) | drainable to 0 via second V2 init / legacy fake-payment whole-token buy |
| v2 vs legacy xRWA split | v2 `0.001788630 xRWA`; legacy `6.830043900 xRWA` | V2 drainable (verified); legacy xRWA each below 1 whole token (legacy buy outputs 0 whole tokens) |

Other balances not in scope of this bug: old treasury EOA `0x86039d...` holds ~25,537 xRWA (~$323), FeeDistribution proxy `0x8de6...` holds 0.848 xRWA (`totalPending` likely 0, owner-only) — not drainable through `__initialize`.

## Economics

- At pinned block oracle price `0.012639393948786844 USD/xRWA`, the two live V2 clones hold `0.001788630 xRWA` = **~$0.00002261**, verified drained by `test_v2_reinit_drains_all_xrwa_via_team_allocation`. Legacy clones hold another `6.8300439 xRWA` in balances each below 1 whole token (legacy buy path rounds to 0 whole tokens). The much larger extractable pool is the `43.996B` original launched-token raw balances across all 44 clones (verified V2 dummy extra target and legacy fake-payment buy), which are not oracle-priced. Because the bug was already exploited historically, residual V2 xRWA is small; the finding is still a live unprivileged extraction (and any future ERC-20 sent to a clone becomes immediately drainable).
- The 43.996B original memecoin tokens have no oracle price and are mostly illiquid; they are drainable but not valued in the net USD figure.
- Gas on Asset Chain is negligible; no flash loan, capital lockup, oracle, or timing gate. The only cost is gas; the trigger is simply calling `__initialize` on a clone holding tokens.

## PoC and reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_49/work/moonpie/test/MoonpieReinit.t.sol`
- Config: `research/campaigns/remaining-defi-categories/waves/wave_49/work/moonpie/foundry.toml`
- Fork: Asset Chain `https://mainnet-rpc.assetchain.org` block `2258073`
- Tests (all pass):
  1. `test_v2_reinit_drains_all_xrwa_via_team_allocation` — drains both live V2 xRWA-holding clones to attacker.
  2. `test_v2_reinit_can_also_steal_original_token_balance` — reinit targeting original token drains its full balance.
  3. `test_legacy_reinit_and_buy_drains_whole_tokens` — legacy `__initialize` + quote + `buyTokens` drains the whole token balance with fake payment.
- CI evidence: `bash ci/ci_heavy.sh --wave 49 --slug moonpie --job poc ...` → **run_id 52391920456** (`completed/success`), artifact directory `research/campaigns/remaining-defi-categories/waves/wave_49/work/moonpie/ci-artifacts/run-52391920456/`, log `.../ci-run-poc.log`:
  `3 passed; 0 failed; 0 skipped`.
- To reproduce locally:
  `cd research/campaigns/remaining-defi-categories/waves/wave_49/work/moonpie && forge test -vvv`
- On-chain truth anchor: attacker `0xD7F474...` txs at blocks 2106715–2106800 (35 txs), e.g. `0xcf8c1253...`.

## Risks / limitations

- The historical attacker has already initialized/drained many clones; only clones still holding tokens at the pinned block or funded later are extractable. Pinning at block 2258073 gives the exact remaining balances above.
- The v2 and legacy token implementations are unverified; their `transfer` behavior was exercised in the PoC on the live deployed clones (real bytecode), not a model.
- The cross-chain bridge implementation is outside this bug and holds zero native balance; it was checked to ensure no second in-scope value path was missed.

## Artifacts

- PoC: `research/campaigns/remaining-defi-categories/waves/wave_49/work/moonpie/test/MoonpieReinit.t.sol`
- Recon: `.../work/moonpie/recon/{all_exchange_balances.json,token_states.json,factory_logs.json,deployer_creations.json}`
- Address set with lineage: `research/campaigns/remaining-defi-categories/addresses/moonpie.json`
- CI run: `.../work/moonpie/ci-artifacts/run-52391920456/audit-ci-w49-moonpie-poc/ci-run-poc.log`
