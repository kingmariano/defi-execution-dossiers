# EX-296 — TokenFi PaymentModuleFacet allowance drain (BSC) — guarded broadcast package

**Verdict: NO-GO (category no_go, HIGH confidence). Expected net now: $0 (current one-call dust is net negative after gas).**
This package is provided so the live path, gas numbers and abort conditions are auditable and reproducible.
**Do not broadcast unless you intentionally accept a loss and have a funded victim allowance; see `../REPORT.md`.**

## Bug reproduced

`PaymentModuleFacet.processPayment(ProcessPaymentInput)` at the TokenFi App Diamond
`0xb8d8701589cE9cecbCEdc8DbDAdff30E987Ee0e8` (BSC chain id **56**) trusts caller-supplied
`input.user` as the ERC-20 payer and `input.referrer` as the referral recipient. There is no
`msg.sender == input.user` check / permit binding. Active facet:
`0xeAcD0F384eFE97BddeB84B267cF44e6bAC6B955C` (codehash
`0x5c32fc6a1c3a79c415edca94c2e2086eec1111e258e7d25e9613703647340835`,
selector `0xba09164a` = `processPayment(...)`).

The platform `LaunchPad Project` (`0x000000000000000000000038c58ebcf6ac8a6c4f35402a96b58635da27d912d5`)
has service 0 price `0.001 USDT` (`1e15` wei) and `referrerBasisPoints=2000` (20% referrer share).
The attacker-controlled platform route (`createErc721` with `referrerBasisPoints=10000`,
`treasury=attacker`) costs the 50 USDT TokenLauncher ERC-721 creation fee
(`TokenLauncher` platform `0xca16e772...` service 1 `TokenLauncher` price `50e18`).

## Live state at pinned block

- BSC pinned block **142294411** (`0x47874a67...`, timestamp 1798600683 = 2026-12-30T03:18:03Z)
- `paused = false`, `paymentId = 439`, diamond USDT/TOKEN balances = 0
- Historical payers scanned: 126; live allowances: 27; total USDT allowance 10,927.988331821945 USDT
- **Sum min(balance, allowance) = 0.03003418934882839 USDT + 6.387463398 TOKEN**
  (TOKEN ≈ $0.0010247 → ~$0.006545 USDT total)
- Top USDT victim: `0xC29db73d066A65B24Cf90a4e375CD674eC5C476E` with **0.024277226873701752 USDT** balance and 49.5 USDT allowance.
- `eth_estimateGas` for one `processPayment` dust call = **446,821 gas**; BSC gas price = **0.05 gwei**; BNB = $456.135 → **~$0.01019 per call**.
- One no-setup call on the top victim pays `0.024 USDT` (24 × 0.001) from the victim; attacker referrer receives **0.0048 USDT**; net after gas ≈ **-$0.00539**.
- Token route max gross referrer share ≈ 20% of 0.006545 USDT ≈ **$0.0013**; net after gas negative. Aggregating all 27 approved wallets still yields ≤ ~$0.0072 gross vs ≥$0.27 gas for separate calls.
- Setup route: $50 creation fee + platform drain of 0.024 USDT → net ≈ **-$49.99** now. The conditional funded-whale case (+4,949.98 USDT if a victim holds 4,999.98 USDT while keeping the 4,999.986 USDT allowance) requires a victim funding/approval event and cannot be manufactured permissionlessly.

## Addresses

| Contract | BSC address |
|---|---|
| TokenFi App Diamond | `0xb8d8701589cE9cecbCEdc8DbDAdff30E987Ee0e8` |
| PaymentModuleFacet (active) | `0xeAcD0F384eFE97BddeB84B267cF44e6bAC6B955C` |
| LaunchPad Project platform id | `0x000000000000000000000038c58ebcf6ac8a6c4f35402a96b58635da27d912d5` |
| TokenLauncher product platform id | `0xca16e7727e34eddfd016efc2c74be18308b7e9d9c361f0e67d4167ec00bcb635` |
| USDT (Binance-Peg BSC-USD, 18 dec) | `0x55d398326f99059fF775485246999027B3197955` |
| TOKEN (9 dec) | `0x4507cEf57C46789eF8d1a19EA45f4216bae2b528` |
| Device/explorer | `https://bscscan.com/address/0xb8d8701589cE9cecbCEdc8DbDAdff30E987Ee0e8` |

## Env vars (names only; never commit values)

- `RPC_URL` — BSC RPC endpoint
- `PRIVATE_KEY` — caller key (never printed; read via `vm.envUint`)
- `MODE` — `dust` (default, existing LaunchPad Project 20% referrer) or `setup` (create 100% attacker platform for $50 fee)
- `VICTIM` — optional victim address; default `0xC29db73d066A65B24Cf90a4e375CD674eC5C476E`
- `PAY_TOKEN` — optional payment token; default USDT (`0x55d3...`)
- `SERVICE_AMOUNT` — optional uint32 multiplier of the 0.001 USDT LaunchPad Project service; default 24
- `SETUP_FEE_WEI` — for `MODE=setup`, msg.value for `createErc721` covering the 50 USDT fee; default `0.12 ether`
- `CONFIRM_BROADCAST=YES` **and** `ACKNOWLEDGE_NO_GO=YES` — both required by `submit.sh` for a broadcast

## Commands (dry-run default; sends nothing)

```bash
cd broadcast
export RPC_URL="https://<bsc-rpc-host>"      # keep out of files
export PRIVATE_KEY="<caller-key>"            # never echo
export MODE=dust
./run.sh                                     # forge script simulation without --broadcast
# -> see simulation output; expected tiny attacker gain 0.0048 USDT and net negative after gas

# The guarded broadcast path exists for reproducibility but is intentionally NO-GO:
# export CONFIRM_BROADCAST=YES ACKNOWLEDGE_NO_GO=YES MODE=dust
# ./run.sh --broadcast
```

`MODE=setup` dry-run (costs ~$50 in the creation fee if broadcast):
```bash
export MODE=setup
export SETUP_FEE_WEI=120000000000000000      # 0.12 BNB (~$54.7); use ~0.11 BNB at live BNB price to cover 50 USDT
export VICTIM=0xC29db73d066A65B24Cf90a4e375CD674eC5C476E
./run.sh
```

## Preflight / abort conditions

- Check diamond `paused() == false`, `getPaymentId() == 439` baseline, USDT allowance of `VICTIM` to diamond and victim balance.
- Abort if expected attacker gain ≤ one-call gas cost (~0.00002234 BNB / $0.0102 at 0.05 gwei and BNB $456). In `MODE=setup`, abort whenever victim balance < $50 + gas (it is $0.024 now).
- Do not broadcast `MODE=setup` without checking `TokenLauncher` service price is still 50 USDT and that `createErc721` refunds excess BNB.
- This is a NO-GO; the only legitimate broadcast path is after a victim approval/funding event visible in the mempool/front-run window; even then, use `MODE=setup` only if victim balance > $50 and you pre-created the platform.

## Cross-chain funding/repatriation and private mempool

- ETH → BSC: Stargate V2 USDT pool on Ethereum `0x933597a323Eb81cAe705C5bC29985172fd5A3973` → BSC eid 30102 pool `0x138EB30f73BC423c6455C53df6D89CB01d9eBc63` (TokenMessaging `0x6e3d884c96d640526f273c61dfcf08915ebd7e2b`), pool fee 0.06%; live 20 USDT quote native fee 0.00033557 ETH (~$0.52); fallback Binance CEX USDT BEP20.
- BSC → ETH: Stargate V2 BSC USDT pool `0x138EB30f...` → Ethereum eid 30101; live 20 USDT quote native fee 0.003631 BNB (~$1.66) + 0.06% pool fee; fallback Binance CEX.
- Gas token BNB: swap USDT → WBNB on PancakeSwap V2 router `0x10ED43C718714eb63d5aA57B78B54704E256024E` then unwrap; fallback CEX BNB withdrawal.
- Private mempool (BSC): bloXroute BSC Protect / Merkle (`bsc.merkle.io`) / BlockRazor; never submit to public mempool for a live-allowance pull because a copycat can substitute their own `referrer` and steal the 20–25% share. For NO-GO there is nothing to broadcast; dry-run only.

## Files

- `src/` (empty reserve; main code in `script/Run.s.sol`)
- `script/Run.s.sol` — guarded Foundry script (`MODE=dust|setup`, `vm.startBroadcast` reading `PRIVATE_KEY`/`RPC_URL` from env via `run.sh`)
- `foundry.toml` — standalone config (`via_ir = true`)
- `run.sh` — dry-run default runner
- `submit.sh` — explicit-confirmation-only broadcast wrapper (`CONFIRM_BROADCAST=YES` + `ACKNOWLEDGE_NO_GO=YES`)
- `unsigned_tx.json` — unsigned legacy transaction JSON for the current top-victim dust `processPayment` call (chain id 56, gas 446,821, gasPrice 0.05 gwei)
- `README.md`
