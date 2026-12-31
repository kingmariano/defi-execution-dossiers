# EX-72 — Polkamarkets legacy PredictionMarketV3 `createMarket` reentrancy — guarded broadcast package

**Verdict context: NO-GO (`no_go`)** — the legacy V3 reentrancy is live and fork-proven on Gnosis
block **49912061**: a single transaction drains all five unpaused FantasyERC20 land tokens from
`PredictionMarketV3 0x503c9f...` (`11,017,738.144826903614220299` tokens total), but those tokens
are **non-transferable outside the tokenManager (the PM contract itself)** and have **zero DEX/CEX
exit**. Realized USD now = **$0**. See `../REPORT.md`.

## What the transaction path does

Gnosis Chain (chain id 100). Legacy `PredictionMarketV3.createMarket` has no `nonReentrant` and no
`allowedManagers` allowlist. The attacker passes attacker-controlled `realitio` and `manager`:

1. Outer `createMarket` starts with `marketId = marketIndex`, then calls
   `desc.realitio.askQuestionERC20(...)`.
2. During that callback the attacker re-enters `createMarket` with the same `marketIndex`,
   target token, and 1 wei seed. Inner call completes and increments `marketIndex`.
3. Outer call resumes, writes resolution/manager fields and calls `_addLiquidity` on the already
   initialized market with an attacker cheap token (no-op `transferFrom`); the market's token is the
   target token and liquidity accounting credits the PM's entire target-token balance.
4. Attacker (manager/realitio) calls `adminResolveMarketOutcome(marketId, 0)` and `claimLiquidity`
   -> PM transfers its whole target-token balance to the attacker contract.

Our single-tx `PolkaAttackRunnerE72` constructor deploys `MockCheapTokenE72` +
`PolkaV3AttackerE72` and executes the drain for `EX72_TOKEN`. The attacker contract then holds
FantasyERC20 tokens that can only be sent back to the PM (`tokenManager`); no onward transfer/DEX
sale is possible.

## Files

- `script/Ex72Polka.s.sol` — Foundry script (`EX72_TOKEN` default VOZ; `EX72_PREFLIGHT_ONLY=1`
  read-only; `vm.startBroadcast(pk)` only after env key; codehash/chain/token guards).
- `test/Ex72Fork.t.sol` — Gnosis fork dry-run at block 49912061: drains all 5 unpaused tokens
  (logs match dossier exactly) + negative control that FantasyERC20 transfer to an EOA reverts and
  only transfer to tokenManager succeeds.
- `run.sh` — guarded launcher: default `--dry-run`; chain-id 100; PM codehash/token checks; fork-sim
  mode; zero-exit acknowledgement gate on broadcast; never prints RPC_URL.
- `submit.sh` — explicit broadcast entrypoint requiring `CONFIRM_BROADCAST=YES_BROADCAST_EX72` +
  `EX72_ACK_ZERO_EXIT=YES_I_UNDERSTAND_NO_CASH_EXIT`.
- `unsigned_tx.json` — unsigned creation tx template (no keys/nonce/signature; zero owner placeholder).
- `foundry.toml` + vendored `lib/forge-std/` (not listed in verdict `files`).

## Addresses and explorer links (Gnosis unless noted)

| Role | Address | Explorer |
|---|---|---|
| Vulnerable `PredictionMarketV3` (main) | `0x503c9f98398dc3433ABa819BF3eC0b97e02B8D04` | https://gnosis.blockscout.com/address/0x503c9f98398dc3433ABa819BF3eC0b97e02B8D04 |
| Vulnerable `PredictionMarketV3` (PM2) | `0xDcBe79f74c98368141798eA0b7b979B9bA54b026` | https://gnosis.blockscout.com/address/0xDcBe79f74c98368141798eA0b7b979B9bA54b026 |
| VOZ land token (target default) | `0x8469e67116BAE54B40ce128B05bb9fF0e536C247` | https://gnosis.blockscout.com/address/0x8469e67116BAE54B40ce128B05bb9fF0e536C247 |
| EPI land token | `0x09044E3EAe47e534E198E91BCa7c95Ba4813E235` | https://gnosis.blockscout.com/address/0x09044E3EAe47e534E198E91BCa7c95Ba4813E235 |
| ALPHA land token | `0x32eA9CceE822Bc7D9857a248044EE5DAC0ebB9f2` | https://gnosis.blockscout.com/address/0x32eA9CceE822Bc7D9857a248044EE5DAC0ebB9f2 |
| BEAR land token | `0xF8091335cA3Ae02F77785174515D45b9000e680A` | https://gnosis.blockscout.com/address/0xF8091335cA3Ae02F77785174515D45b9000e680A |
| TEST land token | `0xe796Ec3C395c1eD180956190f39D6b68ac0A3C0c` | https://gnosis.blockscout.com/address/0xe796Ec3C395c1eD180956190f39D6b68ac0A3C0c |
| PCL paused on Gnosis (not drainable) | `0x1997C21C3488741A399e0AeC6d856876573C223c` | https://gnosis.blockscout.com/address/0x1997C21C3488741A399e0AeC6d856876573C223c |
| Gnosis V3_4 fixed proxy (control) | `0x39E66eE6b2ddaf4DEfDEd3038E0162180dbeF340` | https://gnosis.blockscout.com/address/0x39E66eE6b2ddaf4DEfDEd3038E0162180dbeF340 |
| Gnosis V3_4 fixed impl | `0x537dc41fbb4f9faa4b9d6f8e6c2eb9071274f72b` | https://gnosis.blockscout.com/address/0x537dc41fbb4f9faa4b9d6f8e6c2eb9071274f72b |
| Celo vulnerable PM | `0xDcBe79f74c98368141798eA0b7b979B9bA54b026` | https://celo.blockscout.com/address/0xDcBe79f74c98368141798eA0b7b979B9bA54b026 |
| Arbitrum vulnerable PM | `0x21DFb0a12D77f4e0D2cF9008d0C2643d1e36DA41` | https://arbitrum.blockscout.com/address/0x21DFb0a12D77f4e0D2cF9008d0C2643d1e36DA41 |
| Arbitrum PTS | `0x00343b6099c2b738c1b8a749eae54022e990a0b2` | https://arbitrum.blockscout.com/address/0x00343b6099c2b738c1b8a749eae54022e990a0b2 |

## Environment variables (names only)

`RPC_URL` (required; chain id must be 100), `PRIVATE_KEY` (required only for `--broadcast`; optional
for dry-run simulation; never stored in files), `FORK_URL` (optional fork-sim RPC; default RPC_URL),
`FORK_BLOCK` (optional; default `49912061`), `EX72_TOKEN` (target token; default VOZ
`0x8469e67116BAE54B40ce128B05bb9fF0e536C247`; alternatives EPI/ALPHA/BEAR/TEST; PCL rejected as
paused), `CONFIRM_BROADCAST=YES_BROADCAST_EX72`,
`EX72_ACK_ZERO_EXIT=YES_I_UNDERSTAND_NO_CASH_EXIT` (required broadcast NO-GO guard).

Never place a key or key-bearing RPC URL in any file; `.env` is not shipped.

## Exact commands

Run from this `broadcast/` directory:

```bash
# 1) READ-ONLY PREFLIGHT + DRY-RUN (default; no key needed, never broadcasts)
export RPC_URL="https://rpc.gnosischain.com"
./run.sh --dry-run

# 2) LOCAL FORK SIMULATION at pinned block 49912061 (no signing/broadcast)
FORK_URL="https://rpc.gnosischain.com" FORK_BLOCK=49912061 ./run.sh --fork-sim

# 3) OPTIONAL dry-run forge simulation with local key env (never --broadcast here)
export PRIVATE_KEY="0x..."     # local only
./run.sh --dry-run

# 4) BROADCAST (NO-GO zero-exit acknowledgement required; reads key env locally)
export RPC_URL="https://rpc.gnosischain.com"   # use own/private RPC if available; no Gnosis private mempool verified
export PRIVATE_KEY="0x..."                     # local only
export EX72_TOKEN="0x8469e67116BAE54B40ce128B05bb9fF0e536C247"
export CONFIRM_BROADCAST="YES_BROADCAST_EX72"
export EX72_ACK_ZERO_EXIT="YES_I_UNDERSTAND_NO_CASH_EXIT"
./run.sh --broadcast
# direct equivalent:
# EX72_PREFLIGHT_ONLY=0 EX72_TOKEN=0x8469... forge script \
#   script/Ex72Polka.s.sol:Ex72Polka --rpc-url "$RPC_URL" --broadcast --slow -vvvv
```

## Expected output

- `./run.sh --dry-run` prints chain_id=100, block number, PM codehash OK, `marketIndex=354`,
  `tokenManager=0x503c9f...`, `paused=false`, PM token balance `10659413592566277940616458` units,
  `current realizable USD=0`, then `EX72 preflight-only OK (no transaction signed or sent)`.
- `./run.sh --fork-sim` runs 2 tests and prints:
  marketIds `354/356/358/360/362`, per-token `pm_balance_after 0`,
  `grand_total_pm_drained 11017738144826903614220299`,
  `grand_total_attacker_final 11022738144826903614220299`, and
  `negative control: transfer to EOA reverted; transfer to tokenManager allowed` (2/2 pass).
- Broadcast deploys `PolkaAttackRunnerE72` in one tx and logs runner/attacker addresses,
  drained marketId, `drained` tokens, PM balance after `0`, runner token balance.

## Abort conditions (hard checks in `run.sh` / script)

- `cast chain-id` != 100; PM_MAIN codehash mismatch; PM2/target token no code.
- Token `paused()==true` (PCL rejected); `tokenManager()!=PM_MAIN`; PM target balance `==0`.
- Missing `CONFIRM_BROADCAST=YES_BROADCAST_EX72` or
  `EX72_ACK_ZERO_EXIT=YES_I_UNDERSTAND_NO_CASH_EXIT`; sender xDAI balance `<= 0.0001 xDAI`.
- If any tx reverts, no state change except gas; runner constructor enforces `drained >= pmBalanceBefore`
  and PM balance zero. There is no slippage/oracle leg.

## Private mempool / MEV route

- **Gnosis has no verified Flashbots Protect / MEV Blocker private mempool endpoint.** Use your own
  node or a trusted direct RPC; verify before submission whether the RPC offers a private tx path.
  Do not assume Gnosis validators hide public mempool transactions.
- Mitigation: the runner is **one atomic deployment transaction**; there is no multi-tx ordering
  window. Copycat risk is economic near zero because drained tokens are non-transferable and yield
  $0; a copier only denies you the token control/freeze. Use modest gas price and verify chain id.

## Cross-chain funding / repatriation (ETH treasury -> Gnosis -> ETH)

- **ETH -> Gnosis:** canonical OmniBridge Ethereum ForeignOmnibridge proxy
  `0x88ad09518695c6c3712AC10a214bE5109a655671` -> Gnosis HomeOmniBridge proxy
  `0x75Df5AF045d91108662D8080fD1FEFAd6aA0bb59`; send native ETH, receive WETH on Gnosis
  `0x6A023CCd1ff6F2045C3309768eAd9E68F978f6e1`. Protocol fee 0% (verified ForeignOmnibridge source
  has no fee deduction), ~5-15 min, practical min 0.0001 ETH, plus Ethereum deposit gas (~$0.01).
- **Gas-token (xDAI) acquisition:** swap WETH -> WXDAI on SushiSwap V2 pair
  `0x8C0C36c85192204c8d782F763fF5a30f5bA0192F` via router
  `0x1b02dA8Cb0d097eB8D57A175b88c7D8b47997506`, 0.3% fee; live reserves 6.7408 WETH /
  9,996.7276 WXDAI (~$9.9k/side). WXDAI `0xe91D153E0b41518A2Ce8Dd3D7944Fa863463a97d` unwraps to
  native xDAI gas token.
- **Fallback:** Relay (relay.link) / Across aggregator to Gnosis WETH/xDAI, or CEX withdrawal of
  xDAI (KYC, UNVERIFIED).
- **Gnosis -> ETH (only if any value existed; current $0):** swap WXDAI -> WETH on the same Sushi
  pair (0.3%), bridge WETH via HomeOmniBridge -> ForeignOmnibridge, unwrap WETH
  `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` to ETH. Fee ~0.3% + gas, time ~5-15 min; fallback
  Relay/Across/CEX. At $0 realized value no repatriation is economical.

## Rollback / exit if tx lands but something fails

- If the deployment tx lands but you expected a different token/state: the drained tokens are
  already in the runner's attacker contract; the only permitted transfer destination is the PM
  tokenManager itself (`transfer(PM, ...)`), so you cannot recover them to an EOA or sell them.
  Do not send follow-up attempts; loss is gas only (~10^-10 xDAI at measured basefee, or your
  chosen priority fee).
- If tx reverts: atomic deployment/drain reverts; no state changes; only gas lost.
- If PCL paused is targeted: preflight aborts; seed `claimTokens()` would revert on paused mint.
- Recommended action: **do not broadcast.** A future change in token transferability/redemption or
  a new CEX/DEX listing would require re-evaluating the verdict.
