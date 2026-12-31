# EX-409 Request Network ERC20CommerceEscrowWrapper front-run — guarded broadcast package

**Verdict: NO-GO (`no_go`).** At Base block **77079925** (hash
`0x2ee833ff686fe8be0f73a419bae9e6999d802d972ac881a037b36f5649afd15d`, 2026-12-30T04:52:40Z)
the wrapper is still vulnerable and the fresh-pin fork passes 7/7 tests (single-tx `chargePayment`
front-run, `authorizePayment`+`capturePayment`, tiny 6-wei edge, wrong/no-signature controls,
legit merchant path, 200-run fuzz). **But the wrapper has zero USDC/native balance, its predicted
TokenStore has no code/balance, and it emitted zero logs from deployment through the fresh pin
(0 events, nonce=1).** There is no live victim and no pending signed Permit2 authorization.
The only gate is a victim-signed `ChargeParams`/`AuthParams` payload, which cannot be
manufactured permissionlessly. Live extractable value = **$0.00**.

## Addresses (Base mainnet, chain id 8453)

| Role | Address |
|---|---|
| Vulnerable wrapper `ERC20CommerceEscrowWrapper` | `0x9A73b3774183d07d4a2b585B04982F2Ec672B03b` (13,681 B; codehash `0x8db288fc...6c86`) |
| AuthCaptureEscrow (immutable `commerceEscrow`) | `0xBdEA0D1bcC5966192B070Fdf62aB4EF5b4420cff` (codehash `0x06c98122...4b20`) |
| Permit2PaymentCollector | `0x992476B9Ee81d52a5BdA0622C333938D0Af0aB26` (codehash `0xcc32a5c2...5ed24`) |
| ERC20FeeProxy (immutable `erc20FeeProxy`) | `0x1892196E80C4c17ea5100Da765Ab48c1fE2Fb814` (codehash `0xfe7593c8...1d141`) |
| Base USDC | `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` (6 decimals) |
| Canonical Permit2 | `0x000000000022D473030F116dDEE9F6B43aC78BA3` |
| Predicted wrapper TokenStore | `0x91996e1D6ca09F51039F9Fbe259AC2A418424162` (no code; 0 USDC) |

Explorer: https://basescan.org/address/0x9A73b3774183d07d4a2b585B04982F2Ec672B03b

Live reads (`../evidence/live_state_raw.json`, `../evidence/exit_and_gas_quotes.json`):
- `wrapper.commerceEscrow()=0xBdEA...`, `erc20FeeProxy()=0x1892...`; wrapper USDC balance `0`,
  native balance `0`, nonce `1`; predicted TokenStore code `0x`, USDC `0`.
- `collector.collectorType()=0` (Payment), `authCaptureEscrow()=0xBdEA...`, `permit2()=0x0000...22D4`.
- `eth_getLogs(wrapper, 76908532..77079925)` in 4 chunks = `[]`; dossier Blockscout logs/txs `[]`.
- Fresh fork at block 77079925: `test_exploit_chargeFrontrunSingleTx` PASS, `test_exploit_frontrunAuthorizationAndSweepToAttacker` PASS, `test_exploit_tinyAmount6Wei` PASS, controls PASS, fuzz 200/200 PASS (`../evidence/fork_all_controls_fuzz_freshpin.log`).

## Files

- `src/Frontrun.s.sol` — guarded Foundry helper. Reads all ChargeParams from env and calls
  `chargePayment` with attacker as merchant/operator/feeReceiver. Default `CONFIRM_BROADCAST != YES_I_UNDERSTAND_EX409`
  simulates locally; if `COLLECTOR_DATA` is empty it aborts with `NO_LIVE_PAYLOAD` (as designed:
  no live victim). Broadcast reads `PRIVATE_KEY` only from env and calls `vm.startBroadcast(pk)`.
- `test/CommerceEscrowFrontrun_fresh.t.sol` — fresh-pin fork test (pin updated to 77079925),
  vendored `lib/forge-std/` (unlisted).
- `run.sh` — preflight (chain id, code hashes, immutables, balances, tokenstore, logs since
  dossier pin) + dry-run default (runs fork tests); `--broadcast` double-gated.
- `submit.sh` — explicit broadcast wrapper.
- `build_unsigned_tx.py` — ABI-encodes a `chargePayment` transaction; `unsigned_tx.json` is a
  demo template (dummy payer/signature; never broadcast).
- `foundry.toml` — solc 0.8.26, optimizer 200.

## Env vars (names only; never paste values into files)

| Env | Purpose |
|---|---|
| `RPC_URL` | Base mainnet read RPC (chain id 8453) |
| `FORK_BLOCK` | Optional fork block, default pinned `77079925` |
| `ATTACKER` | Dry-run simulation address only |
| `PRIVATE_KEY` | Broadcast only; 0x-prefixed EOA key; read from env |
| `CONFIRM_BROADCAST` | Must equal `YES_I_UNDERSTAND_EX409` |
| `ACKNOWLEDGE_NO_GO` | Must equal `YES_I_UNDERSTAND_EX409_NO_LIVE_VICTIM` |
| `PAYMENT_REFERENCE`, `PAYER`, `TOKEN`, `AMOUNT`, `MAX_AMOUNT` | Victim signed ChargeParams fields |
| `PRE_APPROVAL_EXPIRY`, `AUTHORIZATION_EXPIRY`, `REFUND_EXPIRY` | Victim signed expiries |
| `TOKEN_COLLECTOR`, `COLLECTOR_DATA` | Collector address and victim Permit2 signature bytes |
| `ATTACKER_MERCHANT`, `ATTACKER_OPERATOR`, `FEE_BPS`, `FEE_RECEIVER` | Optional attacker overrides |

## Exact commands

```bash
cd execution-campaign/reports/EX-409-request-network-commerce-escrow-frontrun/broadcast

# 1) Dry-run (no key, no tx): live-state preflight + fresh-pin fork tests
RPC_URL="<Base mainnet RPC>" ./run.sh --dry-run

# 2) Broadcast (NO-GO: only with a real victim signed payload and explicit consent)
export PRIVATE_KEY="<from secure env/keystore; never paste into files>"
export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX409
export ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_EX409_NO_LIVE_VICTIM
export PAYMENT_REFERENCE=...
export PAYER=...
export TOKEN=0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913
export AMOUNT=...; export MAX_AMOUNT=...
export PRE_APPROVAL_EXPIRY=...; export AUTHORIZATION_EXPIRY=...; export REFUND_EXPIRY=...
export TOKEN_COLLECTOR=0x992476B9Ee81d52a5BdA0622C333938D0Af0aB26
export COLLECTOR_DATA=0x<victim signature>
RPC_URL="<Base mainnet RPC>" ./submit.sh
```

Direct Forge equivalent:

```bash
RPC_URL="<Base RPC>" forge test --match-path test/CommerceEscrowFrontrun_fresh.t.sol --fuzz-runs 100 -vv
# script simulation only (aborts with NO_LIVE_PAYLOAD if COLLECTOR_DATA not set):
forge script src/Frontrun.s.sol:Frontrun --rpc-url "$RPC_URL" -vvvv
```

## Preflight checks / abort conditions (hard-coded in `run.sh`)

1. `eth_chainId == 8453`; wrapper/escrow/collector/feeProxy code hashes match pinned values.
2. Immutables `commerceEscrow()`/`erc20FeeProxy()` match; wrapper USDC and native balances are 0;
   predicted TokenStore code is `0x` and USDC 0.
3. `eth_getLogs` wrapper from dossier pin 76908532 to fork block returns 0 logs (in <=50k chunks).
4. Dry-run fork test must PASS 7/7 (3 exploit + 3 controls + fuzz 100 runs).
5. Broadcast aborts unless `CONFIRM_BROADCAST`, `ACKNOWLEDGE_NO_GO`, `PRIVATE_KEY`, and all
   payload env vars are present.

Expected dry-run output tail:

```
  wrapper_usdc=0 wrapper_eth_wei=0 nonce=1
  predicted TokenStore 0x9199... code_len=0 usdc=0
  wrapper_logs_since_dossier_pin=0
  ECONOMICS: expected_live_victim_value=$0 ... condition requires a victim-signed Permit2 Authorization.
[PASS] testFuzz_exploitAnyAmountAndFee(uint256,uint16) (runs: 100)
[PASS] test_exploit_chargeFrontrunSingleTx() ...
DRY-RUN complete. No transaction broadcast.
```

## Private mempool / ordering (Base)

- Base is an OP Stack single-sequencer chain with **no public P2P mempool**; Flashbots Protect and
  MEV Blocker do not support Base. Submit via the official Base sequencer RPC
  `https://mainnet.base.org` or a trusted RPC with a competitive priority fee; do not share any
  signed victim payload through public channels. Optional keyless third-party endpoint such as
  `https://base.merkle.io` can be used, but it is still an RPC to the sequencer.
- Copycat analysis: the attack is a race to be the first `chargePayment` with the victim's
  signed Permit2 payload and substituted merchant/operator. Anyone who sees the payload can
  copy the same call; the winner gets the USDC, the loser reverts if the victim/another
  attacker already consumed the PaymentInfo (`PaymentAlreadyExists` / `PaymentAlreadyCollected`).
  If the legitimate victim tx lands first, attacker loses only gas (~$0.004). If attacker wins,
  victim loses `amount`, legitimate merchant receives 0. Because Base has no public mempool,
  the main leak vector is a malicious/compromised relayer/API or public broadcast outside Base.

## Cross-chain funding / repatriation (ETH treasury)

- **ETH → Base:** Across SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` (Ethereum) →
  `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64` (Base); live public quote at ETH/USD $1,541.82:
  0.01 ETH fee `2,879,131,720,139 wei` (~$0.0044), fill ~2s, min deposit `0.000318319 ETH`
  (~$0.49). Fallback: canonical Base L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35`
  `depositETH` (L1 gas, ~2-5 min) or CEX ETH withdrawal to Base. Base native ETH is the gas token.
- **Base → Ethereum (profit):** if a victim payment was captured, the asset is Base USDC.
  Across `0x09aea4...` → `0x5c7BCd...` live 100 USDC quote: fee `173,291` raw = $0.173291,
  output 99.826709 USDC, fill ~7s, min deposit 0.531136 USDC. Fallback: swap USDC→ETH on
  Uniswap V3 Base pool `0xd0b53d9277642d899df5c87a3966a349a798f224` (fee 500; live balances
  1,068,922.34 USDC / 2,473.485 WETH, ~$1,541.69/ETH) then Across ETH Base→Ethereum, or canonical
  L2StandardBridge `0x4200000000000000000000000000000000000010` (7-day challenge). Net repatriated:
  `amount - 0.004 gas - 0.17% bridge - swap` if a victim exists; currently $0.
- **Gas funding:** Across min deposit 0.000318319 ETH ($0.49) remains as Base ETH; Ethereum L1
  deposit gas ~$0.13 at ~0.87 gwei; total starting capital from Ethereum ≈ **$0.63** (or $0.004
  if already on Base). Under $500.

## Rollback / exit plan

The exploit is one atomic Base tx. If it reverts (wrong/no signature, already collected, or
victim/other attacker landed first), no state changes; loss is gas (~$0.004) plus any bridge
slippage. If it succeeds, the victim's signed authorization is consumed and USDC is in the
attacker's wallet; the transfer is irreversible, there is no protocol admin/upgrade to undo it.
Sweep USDC to ETH/treasury via the route above. Do not broadcast without a real independent
victim signature; the package is NO-GO in current state.
