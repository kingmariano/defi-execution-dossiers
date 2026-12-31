# EX-109 RobinFun — guarded Robinhood Chain broadcast package (NO-GO)

**Verdict: NO-GO.** The pre-V3 `RobinToken` reentrancy is live and fork-reproduced at
pin block 145,900,999, but the CREATE factory flow is **victim-dependent**: the attacker
must launch a new V1/V1b/V2 token with `feeRecipient = attacker contract`, and a
third-party buyer must fund the ~5.8 ETH curve raise to graduation. A self-funded attack
loses ETH (observed −2.0773 ETH; theoretical floor loss ≥0.2432 ETH before gas) even
with token duplication, so the gate cannot be manufactured permissionlessly. Nothing in
this package was signed or broadcast.

## Files

- `script/RobinFunExploit.s.sol` — Foundry script with `vm.startBroadcast(pk)` reading
  `PRIVATE_KEY` and `RPC_URL` from env; reproduces the V1 self-funded path and logs the
  negative net ETH delta.
- `foundry.toml`, vendored `lib/forge-std/` (vendor, not listed in `verdict.json.files`).
- `run.sh` — default READ-ONLY `forge script ... -vvvv` (no `--broadcast`); requires env
  `PRIVATE_KEY` and `RPC_URL` (never in files/commands).
- `submit.sh` — refuses unless `CONFIRM_BROADCAST=YES_ACK_NO_GO_RISK` and
  `ALLOW_SELF_FUNDED_LOSS=YES_ACK_NEGATIVE_EV` are set; then adds `--broadcast`.
- `unsigned_tx.json` — unsigned EIP-1559 template for the V1 `createToken` call
  (feeRecipient placeholder must be replaced with the deployed Exploiter address).

## Live addresses (Robinhood Chain, chainId 4663, native ETH)

- V1 factory (verified, vulnerable template): `0x653a69C1Fc844bf6596A322a05E07151E36F46f4`
  (code 15,898 B; live ETH balance `0.747574955454258511`, `ethUsdPrice` `$1,619.56`).
- V1b factory: `0xD952A74C85a2221a7DaB185c62cfD7EBa8C94AFC` (0.111104755998472172 ETH).
- V2 factory: `0xD69A9fDee44a42c8E614128FEda486128cB27222` (0.042229207997079338 ETH).
- V7 fixed factory: `0x4f85392EeFCC26775dA9D9bEc36f07d1B26E434B` (0.477839235176240115 ETH).
- WETH `0x0bd7d308f8e1639fab988df18a8011f41eacad73`; Uniswap V2 factory
  `0x8bceaa40b9acdfaedf85adf4ff01f5ad6517937f`; router
  `0x89e5db8b5aa49aa85ac63f691524311aeb649eba`.
- V1 graduated token (`ROBINFUN`) `0x36b4c795d171b713b5f04c4972b83487ec6a0e8e`, pair
  `0x75a8abebfd846ac3aba07c466dfc8a2c4e7334e5` (feeRecipient = deployer EOA, no callback).
- Explorer: `https://robinhoodchain.blockscout.com`.

## Exact commands (env names only, no keys in commands)

```bash
cd execution-campaign/reports/EX-109-robinfun-mint-from-nothing-reentrancy/broadcast
# Dry-run simulation only (no broadcast):
export RPC_URL="https://rpc.mainnet.chain.robinhood.com"  # or your own env endpoint
export PRIVATE_KEY="<env only; never paste into a file or shell history>"
bash run.sh
```

Expected output at pin block 145,900,999: `Wrong chain` if chainId != 4663; sufficient
balance guard `sender needs >= ~6.2 ETH`; with a funded sender on a fork, logs the
self-funded sequence and attacker net ETH delta **≈ −2.0773 ETH** (the NO-GO result).
For a fast local fork check without keys, use the evidence tests:

```bash
# evidence/forge_self_funded_and_victim.txt shows:
#   victim baseline: attacker net +1.496539288232840604 ETH (victim required)
#   self-funded:     attacker net -2.077331533960478412 ETH (no victim)
# evidence/forge_victim_sizing.txt shows victim-dependent sizing from 0.001 ETH stake.
```

Broadcast is guarded and NOT recommended (NO-GO; self-funded loses ETH):

```bash
export CONFIRM_BROADCAST=YES_ACK_NO_GO_RISK
export ALLOW_SELF_FUNDED_LOSS=YES_ACK_NEGATIVE_EV
export PRIVATE_KEY="<env only>" RPC_URL="<env only>"
bash submit.sh
```

## Abort conditions (enforced)

1. Chain id != 4663.
2. V1 factory has no code or `ethUsdPrice()`/`totalLiveRealEth()` read fails.
3. Sender balance < `INITIAL_BUY_WEI` (default 0.3 ETH) + 5.9 ETH self-funded curve cost.
4. `CONFIRM_BROADCAST` / `ALLOW_SELF_FUNDED_LOSS` missing or wrong (both scripts).
5. The script deliberately uses the self-funded negative-EV path; there is no command
   in this package that can force a third-party victim buyer. Do not use this package
   against a live launchpad expecting profit.

## Private mempool / ordering

Robinhood Chain is an Arbitrum Orbit L2 with a centralized Robinhood sequencer; there
is **no public Flashbots-style mempool** and no documented private relay. Transactions
go directly to the sequencer RPC (`https://rpc.mainnet.chain.robinhood.com` / listed
RPCs). Mitigation: atomic single transaction per step, low slippage, submit the
`createToken` + buy + `graduate` + trigger sequence promptly; sequencer ordering and
censorship risk remain (no private bundle route documented — label UNVERIFIED if a
third-party relay claims support).

## Cross-chain funding / repatriation (ETH treasury)

- ETH → Robinhood Chain: canonical Arbitrum Orbit bridge
  `https://portal.arbitrum.io/bridge?destinationChain=robinhood-chain&sourceChain=ethereum`
  (ETH deposits ~10 min; retryable ticket if L2 leg fails; fund extra ETH for L2 gas).
  Fast alternatives: Relay or Across (seconds, small fee), LayerZero/Stargate, Chainlink
  CCIP/Transporter, LiFi aggregator. Fallback: CEX ETH withdrawal to chain 4663.
- Robinhood Chain → ETH: canonical withdrawal takes ~7-day challenge period + L1 claim
  gas; fast routes Relay/Across or LiFi; fallback CEX deposit. WETH or ETH exit via
  on-chain WETH/USDG pools (top pool WETH/USDG ~$573k liquidity).
- No key-bearing RPC URL or secret appears in this package.
