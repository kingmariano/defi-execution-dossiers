# EX-62 broadcast package — Alt Fun direct-mint pre-seed subsidy (HyperEVM, chain 999)

> **Verdict: NO-GO (category `no_go`).** The 1-bp direct-mint pre-seed subsidy code
> path exists in live `Bonding._seedRebalancing/_seedDirectMint`
> (`DIRECT_MINT_PRESEED_BPS = 1`, runtime codehash unchanged from dossier pin
> 54,514,660 to live pin 54,538,575), and our exact-source harness reproduces a
> bounded LP subsidy (~$0.90 at a $9,000 graduation; $1.44 in the harness's
> rate-pumped $14,400 state). But at live HyperEVM there are **zero `Graduating`
> tokens**; 7,707 curve tokens have max curve value **$1,119.66** (NOPONS, 12.4%
> filled) versus the **$9,000** threshold; latest graduation was 2026-12-15 (~6.2
> days ago); on-chain `pairCount = 7,991` unchanged and zero launched/graduating/
> graduated events over the 25,516-block pin→head window. The maximum theoretical
> subsidy even at a $9,000 graduation is **0.0001 × $9,000 = $0.90 (< $5)**; forcing
> NOPONS to graduate by buying costs ~$7,940 USDC and loses ~$2,300 after the locked
> LP migration. **Do not broadcast.**

## Addresses (HyperEVM mainnet, chain ID 999)

| Role | Address |
|---|---|
| Bonding proxy (owner Safe, router = Router, DIRECT_MINT_PRESEED_BPS=1) | `0xb68811BcC0e4FcD825aA49F9453b065ddF752FcB` |
| Bonding implementation | `0xa86c98783D2ed24075BD22A699EFaf44941580Ec` |
| Zap proxy | `0x693F12E9E6B35b34458793546065E8b08e0299d6` |
| Zap implementation | `0xf457a883284851b1d92C07A098c2903B4D86c571` |
| Factory (pairCount 7991) | `0xd5E5Fef4cFeFb67bbA0aA1dc74B2Cd196B4786AC` |
| Curve Router | `0x70c7eC6f85B960379b7ee60Af72E0f419d915878` |
| LPLock proxy / impl | `0x8Deb9603d5F31471E993c23f73E4bDdB702a7476` / `0x5D4886E94160677C029Fcdb0e7c0734EBFA2B12f` |
| FeeVault proxy / impl | `0xb4894380282533A86cb241145fac54AaAc995F18` / `0xEBE048d9478d2e6B9EDebb5030928326Af9BEfa2` |
| Token impl | `0xfbEc3D3c42427Dc2c08A2401e53758F02cecB540` |
| Owner Safe 3/4 | `0xA9117ef9cDd376087e0847d1D10E915EABbf8a43` |
| USDC (HyperEVM) | `0xb88339CB7199b77E23DB6E890353E22632Ba630f` |
| BounceTech GlobalStorage | `0xa07d06383c1863c8A54d427aC890643d76cc03ff` |
| HyperSwap V2 factory / router | `0x724412c00059bf7d6ee7d4a1d0d5cd4de3ea1c48` / `0xb4a9c4e6ea8e2191d2fa5b380452a634fb21240a` |
| WHYPE | `0x5555555555555555555555555555555555555555` |
| Highest curve token NOPONS (12.4%, $1,119.66) | `0x56bef6fe79ea2F83D2b833f89E02594b62c00000` |
| NOPONS curve pair / LT | `0xb6bec80805dcda0406c923fea65fc5d8a0254e71` / `0xAe65e3C8903DDA957242E8Ea03c4DDda97DEF313` |

Explorer links:
- Bonding: https://hyperevmscan.io/address/0xb68811BcC0e4FcD825aA49F9453b065ddF752FcB
- Factory: https://hyperevmscan.io/address/0xd5E5Fef4cFeFb67bbA0aA1dc74B2Cd196B4786AC
- NOPONS: https://hyperevmscan.io/address/0x56bef6fe79ea2F83D2b833f89E02594b62c00000

## Files

- `script/EX62AltFunPreseed.s.sol` — no-dependency Foundry script. Reads
  `PRIVATE_KEY`, `TOKEN_ADDRESS`, `ACTION` (`plan|preseed|trigger|finalize|burn|full`),
  `DRY_RUN` (default 1). `plan` read-only validates lifecycle and computes
  `reserveToken = floor(tokensForLP/10000)`, `reserveLT = 1 wei`; `preseed` creates
  the HyperSwap pair if absent (requires `totalSupply == 0`), transfers reserves,
  mints LP to caller; `finalize` calls permissionless `Bonding.finalizeGraduation(token)`;
  `burn` exits attacker LP; `full` assumes the token is already `Graduating` and runs
  preseed + finalize + burn in one script run (multiple broadcast txs). Broadcast mode
  uses `vm.startBroadcast(pk)`.
- `run.sh` — preflight + chain-id 999 + codehash check + threshold/bps check +
  optional token lifecycle/subsidy check + dry-run default (no PRIVATE_KEY) + double
  confirmation gates for `--broadcast`. `--broadcast` requires `ACTION`,
  `TOKEN_ADDRESS`, `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND` and
  `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_GO`.
- `submit.sh` — wrapper delegating to `run.sh --broadcast` with identical gates.
- `unsigned_tx.json` — unsigned example txs for `triggerGraduation(token)` and
  `finalizeGraduation(token)` on chain 999.
- `calldata.txt` — selectors/calldata examples for preseed/finalize/burn.
- `foundry.toml` — solc 0.8.24, cancun, via_ir.


> **HyperEVM precompile caveat (verified 2026-12-22):** BounceTech LT
> `exchangeRate()` calls a HyperEVM precompile (L1BlockNumber/0x809) unimplemented by
> local revm; `forge script` local fork `eth_call` to `canGraduate`/`exchangeRate`
> reverts. `run.sh --dry-run` catches this in `plan` and still prints NO-GO. For a
> future `canGraduate` token use node-side `cast send --rpc-url
> "$BROADCAST_RPC_URL" --private-key "$PRIVATE_KEY" 0xb688...2FcB
> "triggerGraduation(address)" "$TOKEN_ADDRESS"` (or your wallet) to trigger phase 1;
> on an already-`Graduating` token, preseed/finalize/full use cached
> `pendingGraduation` storage and do not need the precompile. Full live fork
> finalization remains UNVERIFIED.

## Environment variables (names only)

```
RPC_URL                # required HyperEVM read RPC (chain id 999)
BROADCAST_RPC_URL      # optional broadcast RPC, default https://rpc.hyperliquid.xyz/evm
PRIVATE_KEY            # broadcast only; never required for --dry-run; never commit
TOKEN_ADDRESS          # token to check/pre-seed/finalize (must be Graduating for preseed/full)
ACTION                 # plan | preseed | trigger | finalize | burn | full
CONFIRM_BROADCAST      # must equal YES_I_UNDERSTAND for --broadcast
ACKNOWLEDGE_NO_GO      # must equal YES_I_UNDERSTAND_NO_GO for --broadcast
DRY_RUN                # internal default 1; broadcast sets 0
```

No key or key-bearing URL is stored in this package. Load secrets locally with
`set -a; . ./.env; set +a` and override `RPC_URL` with a full HyperEVM read RPC.

## Exact commands

From this `broadcast/` directory:

```bash
# 1. Dry-run (default; no broadcast; no PRIVATE_KEY). No live Graduating token -> abort/NO-GO.
export RPC_URL="<hyperevm-mainnet-rpc>"
unset TOKEN_ADDRESS
./run.sh --dry-run

# To inspect a specific token (still read-only):
TOKEN_ADDRESS="0x56bef6fe79ea2F83D2b833f89E02594b62c00000" ./run.sh --dry-run

# 2. Broadcast — NOT RECOMMENDED / NO-GO. Only if a future Grader token exists and
#    you accept the <$5 theoretical subsidy and keeper race:
export PRIVATE_KEY="<attacker-key-in-env>"
export BROADCAST_RPC_URL="https://rpc.hyperliquid.xyz/evm"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_NO_GO"

# token must be Graduating (pendingGraduation populated) with zero LP in the
# HyperSwap pair; caller must already hold floor(tokensForLP/10000) tokens and >=1 wei LT:
TOKEN_ADDRESS="<graduating-token>" ACTION=preseed ./run.sh --broadcast
TOKEN_ADDRESS="<graduating-token>" ACTION=finalize ./run.sh --broadcast
TOKEN_ADDRESS="<graduating-token>" ACTION=burn ./run.sh --broadcast
# or one script run:
TOKEN_ADDRESS="<graduating-token>" ACTION=full ./run.sh --broadcast
```

Expected dry-run output (at HyperEVM pin 54,538,575 / head 54,540,176):

```
EX-62 preflight
  chain_id=999 block=...
  pairCount=7991 threshold=9000000000000000000000 DIRECT_MINT_PRESEED_BPS=1
  zap_minUsdcAmount=10000000 bounce_minTransactionSize=10000000
  NO-GO: max theoretical subsidy at $9,000 graduation = 0.0001*9000 = $0.90 (<$5);
         live Graduating tokens=0; max curve value ~$1,119.66 (NOPONS) << $9,000;
         latest graduation 2026-12-15; force-graduation NOPONS loses ~$2,300.
  mode=DRY_RUN: running forge script plan (read-only)...
  ABORT_NO_TOKEN / ABORT_NO_ELIGIBLE_TOKEN (expected at current state)
DRY-RUN complete. No transaction broadcast.
```

## Preflight checks and abort conditions

1. `RPC_URL` missing or chain id ≠ 999.
2. Runtime codehash mismatch:
   - Bonding proxy `0x97b6d3ad...db72f4`; Bonding impl `0x0995ad17...838098`
   - Zap proxy `0x97b6d3ad...db72f4`; Zap impl `0x940d48c0...d25561`
   - Factory `0x413e5af3...8bf8ff2`; Router `0xdf835606...fb9e8d5`
3. `graduationThresholdUsd() != 9,000e18` or `DIRECT_MINT_PRESEED_BPS() != 1`
   or `minUsdcAmount() != 10e6` or BounceTech `minTransactionSize() != 10e6` → abort.
4. `TOKEN_ADDRESS` set but `!isGraduating && !canGraduate` → abort (current live
   NOPONS aborts). For `preseed`/`finalize`/`burn`/`full`, require `isGraduating`.
5. Pair already has LP `totalSupply > 0` → abort (existing LP contest changes band math).
6. `--broadcast` without `PRIVATE_KEY`, `TOKEN_ADDRESS`, valid `ACTION`,
   `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_GO`
   → abort. `BROADCAST_RPC_URL` chain id ≠ 999 → abort.
7. Script aborts if computed 1-bp subsidy ≥ $5? No hard cap coded; preflight prints
   subsidy; NO-GO acknowledgement required. For current/foreseeable states subsidy is
   <$1.5.

## Private mempool / MEV route (HyperEVM)

- HyperEVM is Hyperliquid's EVM L1 with a permissioned validator/sequencer set; there
  is **no public mempool** and no Flashbots Protect/MEV Blocker/bloXroute/Titan private
  endpoint documented for chain 999. Submit directly to the official RPC
  `https://rpc.hyperliquid.xyz/evm` (`BROADCAST_RPC_URL` default) or your own node.
- Keeper race: `finalizeGraduation` is permissionless and alt.fun's keeper drives it
  within ~60 s of `TokenGraduating`. The attacker must pre-seed the HyperSwap pair
  before finalize; using `ACTION=full` on a `Graduating` token sends preseed + finalize
  as sequential broadcast txs. If the keeper finalizes between them, the attacker's
  pre-seeded LP still exists and can be burned afterward (`ACTION=burn`); the subsidy
  is not lost, only the script's later `finalize` call would revert `NotGraduating`.
- Copycat: if another observer sees the preseed tx, HyperEVM has no public pending-tx
  pool; after preseed, the attacker's LP is already minted. A copycat could pre-seed
  the same pair first only by winning ordering; pair can be created early, but its
  reserves must stay within 1 bp of `(tokensForLP, ltFromPair)` at finalize. The
  maximum gain is <$1.5, so MEV competition is negligible but possible.

## Cross-chain funding / repatriation / gas token

- **ETH → HyperEVM (gas HYPE):** Relay live quote 0.01 ETH ($14.79) -> 0.22791869 HYPE
  ($14.68), fee $0.111 (0.75%; relayer 0.00003447 ETH = $0.050995 + L1 gas $0.005491 +
  relayer gas/service), ~2 s, minOut 0.22336032 HYPE, 1.99% slippage; deposit tx to
  `0x4cd00e387622c35bddb9b4c962c136462338bc31` on chain 1. Fallback official Hyperliquid
  bridge: send native USDC on Arbitrum to legacy Bridge2
  `0x2df1c51e09aecf9cacb7bc98cb1742757f163df7` (min 5 USDC, <1 min, code verified) or
  preferred CCTP route; move HyperCore USDC/HYPE to HyperEVM via CoreDepositWallet
  `0x6b9e773128f453f5c2c60935ee2de2cbc5390a24` / system addresses
  `0x2000...0000` (USDC) and `0x2222...2222` (HYPE); CEX fallback.
- **HyperEVM → ETH:** Relay live quote 0.01 HYPE -> 0.0004157817 ETH, fee $0.02667
  (4.54%), ~4 s, minOut 0.0003974874 ETH; 0.001 HYPE -> 0.0000264629 ETH, fee $0.0250
  (39.24%), ~4 s. Fallback Hyperliquid bridge back to Arbitrum USDC (min 5 USDC, 3-4
  min validator withdrawal) then Relay Arbitrum->Ethereum; CEX.
- **Gas-token acquisition:** swap USDC->HYPE on HyperSwap V2 USDC/WHYPE pair
  `0x3212945caaeeb8b9294fff87b191f8df7c7e8641` (reserves at pin: 1,141,460? raw
  `0x116ad4` USDC units = 1.14146 USDC? wait pair reserves decoded: WHYPE 0.0173? see
  evidence; use small) — or receive native HYPE directly via Relay 1->999 as above.
  HyperEVM gas price 100,000,000 wei (0.1 gwei); a ~2.2M-gas local exact-source POC
  transaction costs ~0.00022 HYPE (~$0.014); live handler gas could be ~0.005–$0.02.
  Capital min: ~$20 (10 USDC token buy minimum + 10 USDC BounceTech LT mint minimum to
  get 1 wei LT) + gas/bridge ~$0.12-0.20.
- **Net repatriated value:** even if a future graduation existed at $9,000, gross
  subsidy $0.90 minus Relay round-trip fees ($0.11+$0.03) and swap/sell fees (~$0.02)
  leaves ~$0.74, <$5; no current trigger. Full details `../evidence/funding_exit_routes.md`.

## Rollback / exit plan if the first tx lands but the second fails

- `preseed` tx: transfers `reserveToken` tokens + 1 wei LT to the HyperSwap pair and
  mints LP to attacker. If a later `finalize` does not happen, the attacker can call
  `burn` on the pair to recover its proportional share of reserves (its own tokens +
  dust LT), or wait for anyone/keeper to finalize. No permanent loss beyond gas/swap
  fees unless pair burned wrong; the 1 wei LT dust is negligible.
- `finalize` by keeper first: attacker's LP already exists; run `ACTION=burn` to exit.
- `trigger` on a `Curve` token that then fails to reach graduation: tokens/LT remain
  attacker's; pair pre-seed can be burned if `totalSupply>0`; no admin action needed.
- Worst-case loss: token purchase (~$10 min) + LT mint (~$10 min) + gas/bridge
  (~$0.15–$0.30) = ~$20–$21 if the token/market moves against you or pair is not
  finalized; still under $500, but upside is <$5.
