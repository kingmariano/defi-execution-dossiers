# EX-333 broadcast package — Fantasy.top arbitrary NFT burn (Base 8453)

**Verdict: NO-GO — `no_go`** (verified live destructive/griefing bug, but attacker receives **0** ETH/tokens/NFTs; only pays gas ~$0.0017; max profit $0.00. No realizable value to exit.)

The Base V3 `Exchange._buy(..., burnAfterPurchase=true)` lets any EOA submit a self-signed zero-price ETH sell order for any `FantasyCards` token ID. `_executeFundsTransfer` returns immediately when `amount == 0`; `ExecutionDelegate.burnFantasyCard(collection, tokenId, trader)` only checks `contracts[msg.sender]` and `revokedApproval[trader]` (trader = attacker), never `ownerOf(tokenId) == trader` or victim approval, so it burns the victim's NFT permanently. Bug is fork-proven at fresh Base pin **77053130**; attacker net is strictly negative gas. This package is complete and guarded for audit/reproducibility only.

## Addresses / pin (Base chain id 8453)

| Role | Address / value |
|---|---|
| Exchange (12,432 B, `0xacfd71fa...82ad6`) | `0x944477131278F358285e1750c278342BE42DEc35` |
| ExecutionDelegate (6,557 B, `0x75933354...c98a0`) | `0xEDf7FEd543af7925Aa6417b2e0C91Ba35d64f103` |
| FantasyCards (8,024 B, `0x2559960c...d8e0`) | `0x806aB8Efb6b0Db382A76972AD97Fa830EEd1274E` |
| Minter (18,712 B) | `0x0edA1E0e63c665755FD9FebE1b556563164e5E19` |
| Owner / admin Safe (2/4) | `0x87300D35353D21479e0c96B87D9a7997726f4c16` |
| Pin | block **77053130**, hash `0x33f400eb027251285839ad3e055e396a79c09cbb28f67d8c671324c9cca693c3`, 2026-12-30T03:23:21Z |
| Live conditions | ExecutionDelegate.paused=false, contracts(Exchange)=true, FantasyCards.hasRole(EXECUTION_DELEGATE_ROLE,ED)=true, whitelistedCollections(FantasyCards)=true, minimumPrice(ETH)=0, tokenCounter=759343, victim token 759342 owner `0xb5e006...8dD8` balance 319 |

Explorer: https://basescan.org/address/0x944477131278F358285e1750c278342BE42DEc35 .

## Files
- `script/Execute.s.sol` — guarded Foundry script: chain id 8453, live codehash/paused/whitelist/role checks, reads `PRIVATE_KEY` (dry-run default key 1 simulation only), signs EIP-712 sell order, calls `Exchange.buy(order, sig, true)` inside `vm.startBroadcast`.
- `test/FantasyBurnFresh.t.sol` — fork test at pin 77053130 (burn PASS gas 185,420; negative controls for non-burn path and nonexistent token both revert).
- `run.sh` — default dry-run (`forge script` no --broadcast); broadcast requires `--broadcast`, `CONFIRM_BROADCAST=YES_BROADCAST_EX333`, `PRIVATE_KEY`.
- `submit.sh` — wrapper with same confirmation gate.
- `unsigned_tx.json` — unsigned tx template + EIP-712 typed data/placeholder (no signature/key).
- `build_unsigned_tx.py` — local helper (reads PRIVATE_KEY/RPC_URL from env; prints unsigned tx JSON; never broadcasts or prints key).
- `foundry.toml` — solc 0.8.20, no libs.

## Env vars (names only)
- `RPC_URL` — Base JSON-RPC (chain id 8453).
- `PRIVATE_KEY` — only for broadcast or optional local tx builder; never stored in files.
- `TOKEN_ID`, `ORDER_SALT`, `ORDER_TTL` — optional order parameters (default 759342 / 310001 / 86400s).
- `CONFIRM_BROADCAST=YES_BROADCAST_EX333` — explicit broadcast gate.

## Commands
```bash
cd execution-campaign/reports/EX-333-fantasy.top-arbitrary-nft-burn/broadcast
export RPC_URL="<Base JSON-RPC>"

# 1) DRY-RUN (default; no key/broadcast)
./run.sh

# 2) Fork proof at fresh pin
BASE_RPC="$RPC_URL" forge test --match-contract FantasyBurnFreshTest -vv

# 3) Build unsigned calldata/tx locally (still no broadcast)
PRIVATE_KEY="<your key in shell env>" RPC_URL="$RPC_URL" TOKEN_ID=759342 ./build_unsigned_tx.py > my_tx.json

# 4) Broadcast only after explicit review (NO-GO: destructive griefing only)
export CONFIRM_BROADCAST=YES_BROADCAST_EX333
export PRIVATE_KEY="<funded EOA key in your own shell>"
export PRIVATE_RPC_URL="<your Base sequencer/private RPC>"   # optional
./submit.sh --broadcast
```
Expected dry-run: preflight chain/codehash checks pass; simulation tx calls `buy((attacker,1,FantasyCards,759342,ETH,0,expiry,0,salt),sig,true)` to Exchange; `Script ran successfully`; no transaction signed/broadcast.

## Abort conditions (run.sh + script enforce)
- chain id != 8453; any codehash changed; ExecutionDelegate paused; Exchange not approved in ExecutionDelegate; FantasyCards not whitelisted; token does not exist; order hash already filled/cancelled; `CONFIRM_BROADCAST` wrong; `PRIVATE_KEY` unset; submit RPC chain id mismatch; script asserts revert on any state change.

## Private mempool / ordering
- Base is an OP-stack L2 with a centralized Coinbase sequencer and **no public p2p mempool**; submit directly to sequencer RPC (`https://mainnet.base.org`) or own/private RPC (`PRIVATE_RPC_URL`). No permissionless Flashbots Protect/MEV Blocker/Titan bundle relay verified on Base at pin; bloXroute private tx if subscribed or own sequencer-forwarding RPC is the private route. Command: `RPC_URL=... PRIVATE_RPC_URL=... CONFIRM_BROADCAST=YES_BROADCAST_EX333 PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh --broadcast`.
- Copycat analysis: no economic value to steal; any observer copying the calldata merely burns another/ same NFT for gas. No MEV.

## Cross-chain funding / repatriation (ETH treasury)
- **ETH -> Base gas token:** Across V3 SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` -> Base SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`, asset ETH (instant relay ~2 s; minimum deposit ~0.0003 ETH; fee/low L1 gas). Fallbacks: Base L1StandardBridge `0x3154Cf16ccdb4C6D922629664174b904d80F2C35` `depositETH` (minutes), Coinbase ETH withdrawal, Relay/LI.FI. Live quote UNVERIFIED (LI.FI base endpoint returned 404/rate-limited during this run); not decision-relevant because gross profit is $0.
- **Base -> ETH profit:** **No profit asset exists** (burn destroys victim NFT; attacker receives nothing). If any hypothetical ETH remained, route = Base ETH -> Across Base SpokePool `0x09aea4...` -> Ethereum SpokePool `0x5c7BCd6E...` or Base USDC -> CCTP/Across -> Ethereum; realizable value $0.
- All-in minimum capital = gas only ~$0.0017 local on Base (+ any bridge/funding cost from ETH treasury if not already funded, ≥$0.1 L1 gas); fits $500 but yields negative net.

## Rollback / failure plan
- Transaction is irreversible to victim (NFT burn); there is no recovery. If tx reverts, only gas lost. Do not broadcast: economic value is zero/negative.
