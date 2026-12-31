# EX-364 — Mint Club V1 stranded Zap token sweep (BSC) — guarded broadcast package

**Verdict: NO-GO — category `no_go` — confidence HIGH.**
Net on BSC at fresh pin 142303103 (2026-12-30T04:23:14Z) is **≈ $0.03139 USD** after gas and swaps; gross realized to USDT is **$0.06368** (or $0.06819 including the 0.00001 BNB used to acquire MINT). The ETH↔BSC bridge round-trip is larger than gross. This package is complete so the path is auditable/reproducible; do not broadcast for profit.

## What is live
- BSC chain id 56, pinned block **142303103** (`0x745649e14d7acf557ad50bce608be2c23cd18cf349fba953f21a7a3d7be33959`).
- `MintClubBond` `0x8BBac0C7583Cc146244a18863E708bFFbbF19975` (codehash unchanged `0x946bc06c…79efb`, 6,620 bytes).
- `MintClubZapV2` `0x5d1f0031eC952761294D6326A41f123AE7785546` holds **550 BUIDLER** (`0x5b46362b26B97c7acC40e5FFF67B502B4f247653`).
- `MintClubZapV5` `0x35A358F72024ac7ca040CAAE314296E5377E6157` holds **250 ECW** (`0xD5612b54A7Ce0e463fc394692c55858b1fDE6F18`).
- Full scan of all **4,801** Mint Club tokens × 5 Zaps (V2–V6) at pin found only those two nonzero balances (`evidence/bsc_live_state_and_scan.json`).
- `zapIn(MINT, token, 1000, 0, 0)` pulls 1,000 wei MINT, mints ~1 wei of the target token, then transfers the Zap's entire target-token balance to the caller. Selling the swept tokens to the Bond returns **817,278.688043784494467034 MINT** (`evidence/fork_test.log`).

## Exact commands
```sh
cd execution-campaign/reports/EX-364-mint-club-v1-zap-stranded-token-sweep/broadcast
export RPC_URL=<bsc-mainnet-rpc-chain-56>     # env only; no key-bearing URL in files
./run.sh status
./run.sh --dry-run                            # local fork simulation; PRIVATE_KEY MUST be unset
# NOT RECOMMENDED (NO-GO; double-gated, env only):
export PRIVATE_KEY=<signer-key-in-env>
export PRIVATE_RPC_URL=<private-bsc-rpc-in-env>
export CONFIRM_BROADCAST=YES_I_UNDERSTAND
export ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_031_USD
./run.sh --broadcast
```
`submit.sh` is a wrapper for `./run.sh --broadcast` with identical gates. All keys/RPC secrets are read from env only; never put them in files or command history.

## Expected output (dry-run, fork)
`Script ran successfully.` with `SweepRun(actor, dryRun=true, buidlerSwept=550000000000000000001, ecwSwept=250000000000000000000, mintReceived≈875178e18 incl. acquired MINT, usdtReceived≈0.0689e18)`. Live expected net after 0.00001 BNB acquisition and ~1.419M gas (11 txs) at 0.05 gwei: **+$0.03139** (`evidence/economics.json`, `evidence/fork_test.log`, `evidence/dry_run_simulation.log`).

## Abort / preflight conditions
- `run.sh status` aborts unless chain id is 56, Bond/ZapV2/ZapV5 codehashes match pinned values, `ZapV2.BUIDLER == 550000000000000000000`, `ZapV5.ECW == 250000000000000000000`.
- Script aborts if codehash changes, balances differ, MINT profit < 800,000e18, or Zaps not drained.
- Broadcast gate requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_031_USD`, `PRIVATE_KEY`, `PRIVATE_RPC_URL` chain id 56, and sender BNB balance ≥ 0.0001 BNB.
- Explorer: https://bscscan.com/address/0x8BBac0C7583Cc146244a18863E708bFFbbF19975 , https://bscscan.com/address/0x5d1f0031eC952761294D6326A41f123AE7785546 , https://bscscan.com/address/0x35A358F72024ac7ca040CAAE314296E5377E6157

## Private mempool / ordering
BSC has no canonical Flashbots Protect default. Use **bloXroute BSC Protect/BDN**, **48Club validator private RPC**, **NodeReal MegaNode private mempool**, or your own BSC node via `PRIVATE_RPC_URL`. Public mempool copycats can replicate the permissionless sweep and take the dust; loss is bounded by gas (~$0.02–0.03). Exact private submission command is the `--broadcast` invocation above with `PRIVATE_RPC_URL` pointing at the private endpoint.

## Cross-chain funding / repatriation (ETH treasury)
- ETH→BSC: live LiFi quote (0.01 ETH, $15.7189) → 0.03408734 BNB ($15.6669), fees $0.0393+$0.016761 and gas $0.0390 (~$0.09 total), 24 s; route layerswap. Alternative Relay deposit `0x4cd00e387622c35bddb9b4c962c136462338bc31` or deBridge DLN DlnSource `0xeF4fB24aD0916217251F553c0596F8Edc630EB66` (flat fee). Fallback Stargate V2 BSC USDT pool `0x138EB30f73BC423c6455C53df6D89CB01d9eBc63` + swap to BNB, or CEX Binance. Gas token BNB is delivered directly by these routes.
- BSC→ETH: live LiFi quote 0.001 BNB ($0.4596) → 0.000272962752312080 ETH ($0.4291), cost ≈$0.0305, 10 s; sell MINT→WBNB→USDT on Pancake V2 router `0x10ED43C718714eb63d5aA57B78B54704E256024E`, then Relay/deBridge or Stargate USDT pool `0x138EB3…Bc63`. Fallback CEX BNB deposit.
- Round-trip cost ~$0.09–$0.12 > $0.0637 gross → net to ETH treasury **$0**. See `evidence/lifi_bridge_quotes.json`, `evidence/bridge_contracts.json`.

## Rollback / partial-failure plan
If the MINT acquisition tx lands but a Zap sweep/approval fails, you still hold the acquired MINT (≈$0.0045); sell it back to BNB via the same router. If only one Zap is swept, sell that token back to the Bond and re-run for the other Zap after preflight. Worst-case loss is gas + swap round-trip (`< $0.04`), no principal is locked. **Do not bridge funds from ETH to attempt this NO-GO.**
