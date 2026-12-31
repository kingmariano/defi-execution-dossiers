# EX-29 — Infinite Trading Protocol UniV3AutoCompounder first-depositor share inflation — Base (8453)

**Verdict context: NO-GO (`no_go`)** — the deployed implementation is genuinely vulnerable
(bytecode matches commit `393e6a6d`; fork-proven at live pin block **73543256**), but all four
unseeded proxies have `totalShares()==0` and `totalLiquidity()==0`: **no victim depositor exists**,
so expected profit now is **$0**. The attacker can only arm (seed + direct NFPM donation) and wait
for an unpredictable third-party deposit; there is no permissionless way to manufacture the victim
trigger. See `../REPORT.md` and `../verdict.json`.

## Addresses (Base 8453)

| Role | Address | Explorer |
|---|---|---|
| UniV3AutoCompounder implementation (vulnerable, UUPS) | `0x1c0D7650E200199395b1b5AB109f7914D13D724d` | https://basescan.org/address/0x1c0D7650E200199395b1b5AB109f7914D13D724d |
| Target vault ITP/cbEGGS (default; unseeded) | `0xa1bCA9F6d9618348e7C33284082e2959a3449aA8` | https://basescan.org/address/0xa1bCA9F6d9618348e7C33284082e2959a3449aA8 |
| Unseeded ITP/USDC | `0xf0e3305e81744e4dfa2d01c0a145814357a89018` | https://basescan.org/address/0xf0e3305e81744e4dfa2d01c0a145814357a89018 |
| Unseeded ITP/cbXRP | `0x2fe57c7a0978d5bA39461572b87db41131b43646` | https://basescan.org/address/0x2fe57c7a0978d5bA39461572b87db41131b43646 |
| Unseeded ITP/AERO | `0xd75d5d3ef0880ff25fd66d4fdf5b461ffb97674d` | https://basescan.org/address/0xd75d5d3ef0880ff25fd66d4fdf5b461ffb97674d |
| Seeded WETH/cbEGGS (not first-depositor exposed) | `0xd248b1e882c4444674D83eF912713113B719f7Ce` | https://basescan.org/address/0xd248b1e882c4444674D83eF912713113B719f7Ce |
| Uniswap V3 NFPM | `0x03a520b32C04BF3bEEf7BEb72E919cf822Ed34f1` | https://basescan.org/address/0x03a520b32C04BF3bEEf7BEb72E919cf822Ed34f1 |
| ITP token (Base HypERC20) | `0xBA8CD87120aCA631F59231f9fD6c5469BbEE3440` | https://basescan.org/address/0xBA8CD87120aCA631F59231f9fD6c5469BbEE3440 |
| cbEGGS token | `0xdDbAbe113c376f51E5817242871879353098c296` | https://basescan.org/address/0xdDbAbe113c376f51E5817242871879353098c296 |
| cbXRP token | `0xcb585250f852C6c6bf90434AB21A00f02833a4af` | https://basescan.org/address/0xcb585250f852C6c6bf90434AB21A00f02833a4af |
| AERO token | `0x940181a94A35A4569E4529A3CDfB74e38FD98631` | https://basescan.org/address/0x940181a94A35A4569E4529A3CDfB74e38FD98631 |
| Owner/DAO Safe | `0xb5dB6e5a301E595B76F40319896a8dbDc277CEfB` | https://basescan.org/address/0xb5dB6e5a301E595B76F40319896a8dbDc277CEfB |

## Files

- `script/Exploit.s.sol` — Foundry script with `vm.startBroadcast(vm.envUint("PRIVATE_KEY"))`;
  preflight-only mode; `EX29_PHASE=arm` (seed 200 wei/1 wei + direct NFPM `increaseLiquidity`
  50 ITP/1 cbEGGS) and `EX29_PHASE=harvest` (`withdraw(userShares(sender))`). Aborts if
  chain-id != 8453, implementation changed, arm vault has shares, harvest has no shares, or
  (broadcast) `CONFIRM_BROADCAST != YES_BROADCAST_EX29`.
- `test/FirstDepositor.t.sol` — live-pin fork proof (block 73543256): positive victim->0 shares
  capture, no-victim no-profit negative control, unauthorized `compound/rescueTokens/NFPM.collect`
  revert controls, seeded-vault state check.
- `run.sh` — chain-id check, implementation/state preflight, dry-run default, confirmation env gate.
- `submit.sh` — broadcast-only wrapper requiring `--broadcast` and `CONFIRM_BROADCAST=YES_BROADCAST_EX29`.
- `calldata/` — exact calldata for seed deposit, direct NFPM donation (deadline template), withdraw(1),
  and approve templates.
- `unsigned_tx.json` — unsigned transaction templates (no keys/signatures; not broadcastable as an
  exploit without a victim deposit).
- `foundry.toml` + vendored `lib/forge-std/` (vendored library is not part of `verdict.json` files list).

## Environment variables (names only)

Required preflight: `RPC_URL` (Base mainnet, chain id 8453). Optional: `EX29_PHASE=preflight|arm|harvest`
(default `preflight`), `EX29_VAULT` (default target vault), `EX29_DRY_RUN=1` (set by run.sh dry-run),
`EX29_PREFLIGHT_ONLY=1` (set by run.sh when no key in dry-run), `EX29_SEED_AMOUNT0` (200),
`EX29_SEED_AMOUNT1` (1), `EX29_DONATE_AMOUNT0` (`50000000000000000000`), `EX29_DONATE_AMOUNT1`
(`1000000000000000000`), `FORK_URL` (for `forge test`). Broadcast-only: `PRIVATE_KEY` (local env
only), `CONFIRM_BROADCAST=YES_BROADCAST_EX29`. Never write keys or key-bearing RPC URLs into files.

## Exact commands

Run from this `broadcast/` directory:

```bash
# 1) DEFAULT READ-ONLY PREFLIGHT / DRY-RUN (no key needed). Expected on live state:
export RPC_URL="https://mainnet.base.org"
./run.sh --dry-run
# -> PREFLIGHT ... totalShares=0 totalLiquidity=0
# -> ABORT: NO-GO: live unseeded vaults have totalShares=0 ... no victim deposit exists ... net now = $0
# exit code 1

# 2) FORK SIMULATION (no broadcast, no key): positive + negative controls at pinned block 73543256
export FORK_URL="$RPC_URL"
forge test --match-path test/FirstDepositor.t.sol -vv

# 3) HYPOTHETICAL ARM DRY-RUN (only if PRIVATE_KEY is set locally; still no broadcast)
export PRIVATE_KEY="0x..."   # local shell only
EX29_PHASE=arm ./run.sh --dry-run
# 4) HYPOTHETICAL PRIVATE-SEQUENCER BROADCAST (only after a victim deposit is known/observed;
#    live state is NO-GO and refused by preflight)
export CONFIRM_BROADCAST="YES_BROADCAST_EX29"
EX29_PHASE=arm ./run.sh --broadcast       # arms vault; requires sender ITP/cbEGGS balances
# ... wait for victim deposit tx into the armed vault (victim shares round to 0) ...
EX29_PHASE=harvest ./run.sh --broadcast   # withdraw attacker shares, collects donation+victim
```

## Expected output

- `./run.sh --dry-run` on live pinned state exits 1 with `PREFLIGHT chain=8453 ... totalShares=0
  totalLiquidity=0` and `ABORT: NO-GO: live unseeded vaults have totalShares=0 ... expected net now = $0`.
- Fork test passes: `victim shares 0`, attacker `+9.999999999999999967 ITP` and
  `+0.000415999248329212 cbEGGS` on a 10 ITP/10 cbEGGS victim; no-victim round-trip PnL `-2 wei`
  ITP and `-2 wei` cbEGGS; `compound()` reverts `"Not authorized"`, `rescueTokens()` `"Not owner"`,
  unauthorized NFPM `collect` reverts.
- If a genuine victim deposit occurs after arming: `arm` logs `shares=1`, `tokenId=5168834`,
  `donationLiquidity=322490018577790231`; `harvest` logs token0/token1 deltas including victim loss.

## Abort conditions (hard checks in run.sh / script)

- `cast chain-id` != `8453`.
- Proxy ERC-1967 implementation slot != `0x1c0D7650E200199395b1b5AB109f7914D13D724d`.
- Default `preflight`: always aborts NO-GO (no victim deposit; totalShares=0).
- `arm`: `totalShares != 0` or `totalLiquidity != 0`; sender token0/token1 balance < seed+donation;
  seed mints 0 shares; donation call reverts; chain/impl mismatch.
- `harvest`: sender `userShares == 0`; withdraw reverts; chain/impl mismatch.
- Broadcast mode requires `--broadcast`, `CONFIRM_BROADCAST=YES_BROADCAST_EX29`, and `PRIVATE_KEY`;
  `submit.sh` re-checks the same gate.

## Private mempool / MEV route (Base)

Base has **no public peer-to-peer mempool**; Base nodes do not gossip pending transactions to peers
and forward them to the single sequencer (Base docs: https://docs.base.org/specifications/transactions/transaction-ordering).
There is no Flashbots Protect on Base (Ethereum mainnet only). Submit through a trusted Base
sequencer RPC (`RPC_URL` set to your own node or dedicated private endpoint; never a socialized
public orderflow endpoint). The sequencer sees transactions in plaintext and orders them by its
rules; a searcher who sees your arm+donation before a victim deposit can outbid/be first depositor.
Mitigations: keep intent off public channels, pre-arm in advance only if a victim is anticipated,
use fresh nonce and private RPC, and harvest promptly in the same trusted RPC path. Because profit
requires a victim deposit, copycat risk is real if you arm publicly and a victim is later seen
(another actor can become first depositor before you or a victim can be sandwiched); do not arm
unless you can private-submit. See `../evidence/mempool_notes.md`.

## Cross-chain funding / repatriation (ETH treasury) and exit

- **ETH → Base:** Across V3 SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` (Ethereum) →
  Base SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`; bridge WETH (wrap ETH) and unwrap
  to native ETH on Base (Base gas token is ETH). Live Across quote 0.001 WETH: fee
  `0.0000020678 WETH` ≈ `$0.0031`, ~2 s; 0.01 WETH fee ≈ `$0.0057`, ~2 s; minimum accepted
  practical 0.0005 WETH (~$0.74; fee ~$0.0029). Fallback: canonical Base L1StandardBridge
  `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` / OptimismPortal
  `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` depositETH (L1 gas only, ~1–2 min; no protocol
  minimum, but L1 gas >$0.01). For ITP acquisition: Base DEX ITP pools are dust/zero; buy ITP on
  Optimism Velodrome (ITP/OP `0x79F1af622FE2C636a2d946F03A62D1DfC8cA6de4`, ITP/VELO
  `0xC04754F8027aBBFe9EeA492C9cC78b66946a07D1`, ITP/USDC `0xB84C932059A49e82C2c1bb96E29D59Ec921998Be`,
  aggregate TVL ~$9k) and bridge via Hyperlane: Optimism ITP Hyperlane collateral router
  `0xb231e9c3bc267db389e3bf5d6ab26ca078c6123b` (`routers(8453)=0xBA8CD87120aCA631F59231f9fD6c5469BbEE3440`)
  calls `transferRemote(8453, bytes32(recipient), amount)` to Base HypERC20 ITP
  `0xBA8CD87120aCA631F59231f9fD6c5469BbEE3440`; Base ITP `routers(10)=0xb231e9c3...`;
  Base ITP `quoteGasPayment(10)=7,823,745,067,994 wei` (~$0.0116); relayer latency minutes
  (UNVERIFIED live transfer). cbEGGS is bought directly via `cbEGGS.buy{value}(receiver)` on Base
  (start=true; 0.01 ETH → 9.0817 cbEGGS).
- **Base → ETH (repatriate victim ITP/cbEGGS or swap proceeds):** swap ITP/counter-asset to
  USDC/WETH on Base/Optimism (note Base ITP pools dust; bridge ITP to Optimism via Hyperlane then
  sell, or use victim's counter-asset), then Across Base SpokePool → Ethereum SpokePool: live
  quote USDC 1 USDC fee `0.013439 USDC` (~1.34%, ~7 s); 100 USDC fee `0.033239 USDC` (0.033%, ~7 s);
  0.1 USDC is **too low** for Across ("Sent amount is too low relative to fees"); WETH 0.001 Base→ETH
  fee `0.0000104644 WETH` ≈ `$0.0155` (~6 s), 0.01 WETH fee `$0.0256`. Fallback: canonical Base
  L2StandardBridge `0x4200000000000000000000000000000000000010` withdrawal requires 7-day
  challenge period + L1 finalization gas; CEX deposit (sell/bridge via exchange) as last resort.
- **Net repatriated:** only after a victim deposit; e.g. 10 ITP victim loss = `$0.051477` gross,
  minus attacker gas `$0.0087` L2 + ~$0.001 L1 ≈ `$0.0415` before token-acquisition/bridge costs;
  on-chain economics of a 10 ITP victim are dust ($< $0.05). Donation principal `$0.2574` is
  recoverable on withdraw (2 wei rounding loss). A ~$490 victim deposit could yield ~$490 gross
  with ~$490 recovered donation, still conditional on the victim.

## Rollback / exit if a tx lands but the next fails

1. **Seed landed (arm step 1) but donation failed:** vault has totalShares=1 (attacker) and tiny
   200 wei/1 wei position; call `harvest`/`withdraw(1)` to recover the dust, minus gas.
2. **Donation landed but no victim:** attacker is sole shareholder; `withdraw(shares)` recovers
   donation principal minus ~2 wei rounding (fork-proven) and gas. `pendingFees` are untouched.
3. **Victim deposit landed:** immediately `harvest` (`withdraw`) from the same private/sequencer
   path; if it fails, shares remain yours and position stays withdrawable; retry.
4. **Implementation upgraded/paused by Safe:** `withdraw` may revert or behavior may change;
   abort preflight detects implementation mismatch before any transaction. Worst-case loss on
   abort = gas; if donation already sent, up to `$0.2574` donation + gas (owner `rescueTokens`
   only moves loose token balances, not the NFT; a malicious upgrade could trap the position).
