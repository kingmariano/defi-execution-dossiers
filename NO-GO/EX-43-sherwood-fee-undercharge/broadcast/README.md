# EX-43 Sherwood — broadcast package (NO-GO; reproducible fee-undercharge demo)

**Verdict:** NO-GO (`no_go`) — the protocol fee is undercharged, but the "saving" is retained out of the
attacker's own note. Absolute net execution at the dossier's 1,000 USDG scale is **-2.50 USDG before gas**
(you deposit 1,000 USDG and withdraw 997.5 USDG); no third-party value is transferred. This package is
complete and guarded so the on-chain path can be reproduced safely, not because it is profitable.

## Addresses (Robinhood Chain, chainId 4663)
- Vault: `0xf54013b8BE8fdFcF0CD1fD727c803F16c2450736` (immutable `SherwoodVault`, codehash `0xbd64758c...`)
- USDG: `0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168` (6 decimals; assetId = uint160(USDG))
- Verifier2: `0x3d7bEA6294BC033fAA7e0e06F2D94088106CDb79`; Hasher4: `0x03b2637fe5d20d24457236974bCECe6ecf22587e`
- Protocol fee recipient: `0x6cEE2DC8A42A5AA3f28799ea8Ebd23Ea5e07cc08` (live USDG balance 77.1 USDG at pin)
- WETH: `0x0Bd7D308f8E1639FAb988df18A8011f41EAcAD73`; SwapLogic proxy: `0x52445Ae1B988CfDc668EB15628629ED7d0890C6A` (impl `0x10562a98...`)
- Explorer: https://robinhoodchain.blockscout.com/address/0xf54013b8BE8fdFcF0CD1fD727c803F16c2450736

## Files
- `foundry.toml` — solc 0.8.24, via_ir.
- `gen_fee_proofs.js` — builds a fresh Groth16 deposit + split-withdrawal proof pair for the sender's
  address at the live USDG tree state (epoch 0, nextIndex 690) and writes `script/FeeProofData.sol`.
  Requires node modules (`ethers`, `poseidon-lite`, `snarkjs`) and the public `transaction2.{wasm,zkey}`
  artifacts. Default paths: `/tmp/opencode/sherwood-contracts/node_modules` and
  `/tmp/opencode/sherwood-wallet-extension/public/circuits/transaction2.*`; override with
  `SHERWOOD_NODE_MODULES` and `CIRCUIT_BASE`. Proof uses fresh random keys each run.
- `script/FeeUndercharge.s.sol` — preflight + deposit `V=1,000 USDG` (`extAmount=+V, fee=0`) + split
  withdrawal (`extAmount=-500,000,001`, `fee=499,999,999` to self, recipient=self). Net: receive
  997.5 USDG, pay 2.5 USDG protocol fee (normal fee on full V would be 5.0 USDG).
- `script/FeeProofData.sol` — generated/current proof constants (default checked-in copy is the
  dossier's ATTACKER=0x1111 proof; `submit.sh` regenerates it for the sender before simulation/broadcast).
- `submit.sh` — chain-id check (4663), fee/tree/root/nullifier-style preflight, proof regeneration,
  dry-run by default; broadcast only with `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX43`.

## Exact commands
```bash
cd execution-campaign/reports/EX-43-sherwood-fee-undercharge/broadcast
export RPC_URL="https://robinhood-rpc.publicnode.com"   # use a trusted/private RPC for broadcast
export PRIVATE_KEY="<your key>"                         # never commit; script derives recipient from it
# optional: export RECIPIENT=0x<your address>
# optional: export SHERWOOD_NODE_MODULES=... CIRCUIT_BASE=...
bash submit.sh                                          # DRY RUN simulation (default)
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX43 bash submit.sh  # ACTUAL BROADCAST (will lose 2.5 USDG + gas)
```
Requirements: sender must hold >= 1,000 USDG and gas ETH on Robinhood Chain. Expected dry-run output:
preflight passes, two `transact` calls succeed; protocol fee recipient gains 2.5 USDG; sender ends with
997.5 USDG (from 1,000 USDG start) => **-2.5 USDG before gas**. Abort conditions built into preflight:
wrong chain id, `withdrawFeeBps != 50`, `nextIndex != 690`, root mismatch, root not known, deposit
nullifier already spent, sender balance < 1,000 USDG, or proof generation failure (tree epoch/nextIndex
advanced). If the tree advanced, do not broadcast; the dossier proofs are state-specific.

## Funding / repatriation (ETH treasury)
- **ETH -> Robinhood Chain:** canonical Arbitrum bridge Delayed Inbox on Ethereum
  `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D`, `depositEth()` (selector `0x439370b1`), ~10 min,
  cost = Ethereum L1 gas only (~$0.01 at 0.058 gwei). Fast fallback: Across/Relay/LayerZero (~seconds;
  fees from quote). For USDG capital: Across sends USDC from Ethereum/Base and lands USDG on Robinhood
  (live quote 1,000 USDC -> 999.294 USDG, cost 0.706 USDC = 0.071%, fill ~1s, min 0.500152 USDC,
  max 113,680.90368 USDC); fallback canonical bridge + DEX swap (USDG/WETH Uniswap V3 0.01% pool ~$8M).
- **Robinhood Chain -> ETH treasury:** Across USDG -> Ethereum USDC quote at 1,000 USDG: output
  999.282999 USDC, fee 0.717 USDG (0.0717%), fill ~8s, min 0.500152 USDG, max 525,088.60646 USDG;
  then USDC -> WETH/ETH on mainnet Uniswap V3 0.05% pool `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640`
  (fee 0.05%, L1 gas ~$0.01 at 0.058 gwei). Fallback: canonical 7-day withdrawal via Robinhood Outbox
  `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` + L1 claim gas; or Relay/LiFi/0x.
- Net repatriated at the PoC scale: start 1,000 USDG -> withdraw 997.5 USDG -> Across/bridge to
  ~996.78 USDC -> ~$996.78 (about **-$3.22 vs start**, before gas) — negative, not profit.

## Private mempool / front-running
- Robinhood Chain is an Arbitrum Nitro L2 with a single sequencer and **no public pending-tx mempool
  or known Flashbots/MEV-Blocker-style private relay**. Submit via the official sequencer RPC
  `https://rpc.mainnet.chain.robinhood.com/` or a trusted RPC; the sequencer orders FIFO.
- Copycat analysis: the proof binds `extDataHash` including `recipient` and `feeRecipient`; a searcher
  replaying the same raw tx pays gas while funds still go to the owner's recipient, and changing the
  recipient invalidates the proof. The only value at stake is the owner's own fee saving, so no
  profitable front-run exists. Atomicity: if either proof/tx reverts, no funds move.
