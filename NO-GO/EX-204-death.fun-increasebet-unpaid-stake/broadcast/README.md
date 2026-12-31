# EX-204 death.fun — guarded audit package (Abstract, chain id 2741)

**Verdict: NO-GO — `no_go`.** The deployed bytecode still has the missing `msg.value` check in `increaseBet` (fork PoC at historical block 45017868 passes), **but the finding is not executable or profitable on live state**:

- Proxy `0x27EDd16eE56958fddCBA08947f12C43DDeC2B20C` balance at pinned block **90,371,247** (hash `0x55799ba0…cb2eaa`, 2026-12-24T20:01:31Z) is **62,423,266,286,571 wei = 0.0000624233 ETH ≈ $0.0955** (ETH $1,529.17). Max theoretical net even with a live signer and gas 0.8M @45.25M wei/gas is **$0.040 < $5**.
- Bankroll gone: balance was 17.309762 ETH at block 88,000,000 and 0.0000624 ETH from block 89,000,000 onward; last activity block 88,026,900. Owner-only `withdrawFunds(uint256,address)` (`0x744bfe61`) moved funds (tx `0x70ebf7…` withdrew 0.01351 ETH; unprivileged call reverts `OwnableUnauthorizedAccount`).
- Off-chain server-signature gate: both `increaseBet` and `cashOut` require backend signatures; not permissionless. Historical signature `deadline=1773209320` (2026-03-11T06:08:40Z) is expired — fresh `eth_call` reverts **`SignatureExpired`** (`0x0819bdcd`); game `4191810` is now `status=2` (settled) with `betAmount=0.002 ETH`. `death.fun` now serves only an Abstract shutdown notice; Abscan is discontinued.
- Abstract is in **Limited Operational Mode** since 2026-12-15; chain/RPC and native ETH bridge still running at pin, final cutoff unannounced.

**Nothing in this package is broadcast by the analysis.** Default mode is preflight-only. Any broadcast requires `--broadcast` **AND** `CONFIRM_BROADCAST=YES` **AND** `OVERRIDE_NOGO=YES` **AND** env keys; it will still revert for the expired signature.

## Addresses (verified code hashes at pin 90,371,247)

| Role | Address | Code hash |
|---|---|---|
| Proxy (TransparentUpgradeableProxy) | `0x27EDd16eE56958fddCBA08947f12C43DDeC2B20C` | `0x0b824fbd…90f747c` (7,200 B) |
| ProxyAdmin (owner `0x937C…`) | `0x054318d34E114840948d93d932AF76a13e19ff2C` | `0x00caec87…cb09eb` (4,512 B) |
| Implementation `DeathFun` | `0x2c133230CFca00b9bf78c46DAe03A97019D96551` | `0x77624985…90c7a88` (30,624 B) |
| Legacy DeathRaceGame (0.045173739 native, owner/server-only) | `0x0d55076685ecb11c0caf4fa749d26823b509d03e` | `0x9f020692…2ef6aa` |
| Legacy early (0 ETH) | `0x337c37962463faac50e08d8a4e0adfc4c826e849` | `0xdbb24590…1fd0d` |
| Owner/deployer EOA | `0x937CddeCf00cD7f1f667f385deDFaE275A0f2Ea7` | EOA |

## Live state checks (see `../evidence/raw_reads.json`)

- `proxy_balance`: `62,423,266,286,571` wei (same at dossier block 90,368,771 and fresh pin 90,371,247).
- Implementation slot `0x360894…d382bbc` = `0x2c133230…6551`; `owner()` of ProxyAdmin = `0x937C…`.
- Games: `4192091` bet 4e15 wei / status 1 (Won) / payout 8e15 (historical only); `4191810` bet 2e15 / status 2 (settled/lost); no active playable game or valid signature found.
- `increaseBet` replay at fresh pin: reverts `SignatureExpired`; `withdrawFunds` from random address reverts `OwnableUnauthorizedAccount`.
- Flashloan feasibility: impossible/irrelevant — exploit requires off-chain server signatures for two separate actions; no flashloan can forge them or hold across signing. DefiLlama chains: Aave V3 / Balancer / Euler are not deployed on Abstract; canonical Morpho Blue `0xBBBBBb…FFCb` has empty code (size 0). Working capital $1.58 (0.001 ETH base bet + ~$0.055 gas) is dust; residual extractable is $0.0955 gross.

## Commands (env names only; dry-run default)

```bash
cd execution-campaign/reports/EX-204-death.fun-increasebet-unpaid-stake/broadcast
chmod +x run.sh submit.sh

# 1) Dry-run preflight (no key needed): chain/codehash/balance checks + NO-GO status
RPC_URL="https://api.mainnet.abs.xyz" ./run.sh --dry-run
# expected: proxy_balance_wei: 62423266286571, mode: DRY_RUN_PREFLIGHT_ONLY_NO_BROADCAST

# 2) Audit reproduction of unsigned_tx.json (historical calldata; will revert SignatureExpired)
RPC_URL="https://api.mainnet.abs.xyz" ./submit.sh --dry-run

# 3) NOT RECOMMENDED (NO-GO): broadcast only with explicit gates + keys in env
export PRIVATE_KEY="<your-key>"
export CONFIRM_BROADCAST="YES"
export OVERRIDE_NOGO="YES"
export OP="increaseBet" GAME_ID="4191810" AMOUNT="1000000000000000" DEADLINE="1773209320" SIG="0xc1723b…a11b"
RPC_URL="https://api.mainnet.abs.xyz" ./run.sh --broadcast
unset PRIVATE_KEY CONFIRM_BROADCAST OVERRIDE_NOGO
```

## Preflight / abort conditions

- Wrong chain id ≠ 2741; proxy or implementation code hash changed; owner/impl slot changed.
- Residual proxy balance < $5 (current $0.0955) — **abort as NO-GO**; no profitable extraction exists.
- `increaseBet` requires a valid, unexpired backend signature and active game; fresh historical call reverts `SignatureExpired`; site/backend shutdown means no new signatures.
- `--broadcast` without `CONFIRM_BROADCAST=YES`, `OVERRIDE_NOGO=YES`, `PRIVATE_KEY`, and all of `GAME_ID/AMOUNT/DEADLINE/SIG` refuses; key-bearing RPC URL refuses.

## Private mempool / MEV / rollback / exit

- Abstract uses a centralized zkSync-era sequencer; there is no public mempool or Flashbots/MEV Blocker-style relay. Transactions are ordered by the sequencer; no front-running protection exists beyond direct RPC submission and atomicity (the exploit is not atomic due to server signatures).
- No profitable exit/repatriation: max extractable from the contract is $0.0955 gross, and ETH bridge-off to Ethereum takes up to 24 h+ in limited mode; fixed bridge/claim gas (~$0.04+) already exceeds residual. Realizable value is **$0**.
- Rollback: none needed; do not broadcast. If an audited reproduction tx is sent it reverts atomically (expired signature) except gas (~$0.05). Worst-case loss if attempted with a fresh signed game: $1.58 stake + gas ($0.055) with payout capped by the $0.0955 bankroll.
- Explorers: Abscan discontinued (`https://abscan.org` shows service discontinued notice); use RPC reads or `https://block-explorer-api.mainnet.abs.xyz`. Public announcement: `https://x.com/AbstractChain/status/2132610390798590071` (Limited Operational Mode, 2026-12-14).
- No keys or key-bearing URLs are stored in this package.
