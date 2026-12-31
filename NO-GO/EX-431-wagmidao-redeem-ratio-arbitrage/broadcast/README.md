# EX-431 — WagmiDAO redeem-ratio arbitrage — Harmony One

**Guarded broadcast package (NO-GO; read `../REPORT.md` first).**
Default mode is a read-only local fork test at pinned final block **93,624,315**.
Broadcast requires `--broadcast` AND `CONFIRM_BROADCAST=YES` AND `PRIVATE_KEY` in env,
and is additionally blocked while Harmony's chain head remains at 93,624,315 (halted).
Keys are read from env only and never printed or stored.

## Live verdict and hard blockers

- **Harmony One is halted at block 93,624,315** (timestamp `2026-09-10T14:41:43Z`,
  hash `0xfe561c86...c67c90`; three public RPCs agree). No mainnet transaction can be mined.
- Even if the chain resumed, maximum gross payout is **0.692 1USDC** (`692000` raw) at
  `0x0D4d...` — **below the $5 GO floor before any gas/exit/bridge cost**. At live
  CoinGecko/DefiLlama WONE `$0.000881` (2026-12-31), selling 0.692 1USDC into the only
  1USDC/WONE pair returns ~2.48 WONE = **$0.0022**; no external 1USDC price/exit exists.
- Do not broadcast. This package is kept reproducible/auditable only.

## Addresses (Harmony One chain id 1666600000)

- Vulnerable redeem contract: `0x0D4db79a2927de0bc1C7236aeEd9096c54306c3a`
  (`ratio = 45,454,545,454,545`, `usdc = 0x9854...DfAb4`, `wagmi = 0x8750...41E3`)
- 1USDC: `0x985458E523dB3d53125813eD68c274899e9DfAb4` (6 decimals)
- GMI: `0x8750F5651AF49950b5419928Fecefca7c82141E3` (18 decimals)
- WONE: `0xcF664087a5bB0237a0BAd6742852ec6c8d69A27a`
- 1USDC/WONE pair: `0x14e505d9961Ee91AbC151da22D4DAcB1366e0EC1`
- GMI/1USDC pair: `0x73919726cC9d988cEa1a378772e5f775dF33C049`
- Sibling redeem contracts (0 1USDC, controls): `0x5cE6B9bc3754568946D59C18039412b73b80ab94`
  and `0x37a26727b7eA4AC859cb65bd1a322eBa814c5e7E`

## Files

- `test/WagmiRedeemFork.t.sol` — fork test reproducing the exact drain at block 93624315
  (`test_Exploit_RedeemRatioArbitrage` + zero-USDC sibling control). Models 0.02 ONE with
  `vm.deal`; no real funds.
- `script/WagmiRedeem.s.sol` — guarded `vm.startBroadcast` script reading `PRIVATE_KEY`
  from env; asserts exact pinned state before execution (aborts if any state changed).
- `unsigned_tx.json` — unsigned step-by-step calldata reference with `<SENDER>` placeholder.
- `run.sh` — default `--dry-run` runs the fork test; `--broadcast` guarded.
- `submit.sh` — guarded broadcast wrapper.

## Env vars (names only)

- `RPC_URL_HARMONY` — Harmony JSON-RPC endpoint (default public `https://api.harmony.one`).
- `PRIVATE_KEY` — attacker EOA private key, broadcast only (never printed/stored).
- `CONFIRM_BROADCAST=YES` — required for `--broadcast` / `submit.sh`.

## Commands

```bash
cd execution-campaign/reports/EX-431-wagmidao-redeem-ratio-arbitrage/broadcast

# Dry-run: read-only fork test at final block 93624315 (no key needed)
export RPC_URL_HARMONY=https://api.harmony.one
./run.sh --dry-run

# Broadcast (will REFUSE: Harmony halted; only after explicit confirmation + key)
# export PRIVATE_KEY=...            # from your wallet/secret store, never commit
# export CONFIRM_BROADCAST=YES
# ./run.sh --broadcast
```

## Expected dry-run output (exact)

```
[PASS] test_Control_ZeroUsdcRedeemNotProfitable() (gas: 10891)
[PASS] test_Exploit_RedeemRatioArbitrage() (gas: 584771)
  initial_wone: 20000000000000000
  wone_spent: 11089718972889347
  final_wone: 8910281027110653
  gmi_bought: 55537621358156083571
  gmi_redeemed: 31454545454545140000
  leftover_gmi: 24083075903610943571
  initial_value_usdc_1e6: 3624
  final_value_usdc_1e6: 693614
  profit_usdc_1e6: 689990
```

## Preflight / abort conditions (enforced)

- `block.chainid == 1666600000`.
- `redeem.usdc() == 1USDC`, `redeem.wagmi() == GMI`, `redeem.ratio() == 45454545454545`.
- `1USDC.balanceOf(redeem) == 692000` (aborts if swept/changed).
- Pair token ordering, reserves exact: (1,106,485 / 6,105,841,487,496,187,575) and
  (7,693,082,757,854,939,273,112,028 / 276,207,297).
- `gmiOut >= 31,454,545,454,545,140,000`; final `1USDC.balanceOf(redeem) == 0`.
- `run.sh --broadcast` refuses while `cast block-number <= 93624315` (chain halted).

## Private mempool / front-running

Harmony One has no Flashbots-style private mempool/relay; with the chain halted there is
no submission path at all. If the chain ever resumes: submit the single atomic transaction
directly to a trusted/own Harmony node (never a public mempool), because a copycat seeing
`redeem(31454545454545140000)` in a public mempool could replicate the buy+redeem with
their own funds and take the 0.692 1USDC; our tx would then revert. Prize is <$0.70 so
competition is unlikely but the race exists. No bridge route exists while halted.

## Rollback / exit plan

- Transaction is atomic; on revert only gas is lost (584,771 gas × 100 gwei = 0.0584865 ONE
  = ~$0.00005 at live WONE $0.000881, or ~$0.0106 at dossier WONE $0.18122).
- On success attacker holds 692,000 raw 1USDC + leftover 24.083 GMI + 0.00891 WONE.
  Exit path: swap 1USDC -> WONE on pair `0x14e5...` (live exit ~2.48 WONE ≈ $0.0022 at
  live WONE; ~$0.45 at dossier WONE), then no live bridge; Harmony's historical bridge is
  not usable during halt. Dossier / report must not count 1USDC at par as cash.
- If the chain restarts with different state, the script aborts on preflight mismatch.

## Explorer links

Harmony block explorer sunset/unreachable; verify with RPC calls in `../evidence/fresh_state.json`
and `../evidence/multi_rpc_probe.json`. Address pages (may be offline):
`https://explorer.harmony.one/address/0x0D4db79a2927de0bc1C7236aeEd9096c54306c3a`.
