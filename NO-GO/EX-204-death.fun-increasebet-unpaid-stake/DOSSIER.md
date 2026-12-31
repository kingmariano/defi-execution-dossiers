# Death.fun — `increaseBet` credits unpaid stake and is replayable (EXTRACTABLE)

- **Campaign:** remaining-defi-categories, wave 27, agent 17
- **Target:** death.fun (`death.fun`, queue rank 1333, DefiLlama category `Luck Games`, primary track `nft-gaming`, chain `Abstract` chainId 2741)
- **Verdict:** **EXTRACTABLE — confidence HIGH**
- **Bug class:** `U-03` unprivileged entry/auth, `U-07` fee/reward accounting, `U-08` rounding/quantity edge, `U-02` custody/solvency (asset credited without payment), `NFT-08` luck-game bankroll/atomicity, `NFT-09` reward/game emission accounting
- **Where:** `DeathFun` implementation `0x2c133230CFca00b9bf78c46DAe03A97019D96551` behind `TransparentUpgradeableProxy` `0x27EDd16eE56958fddCBA08947f12C43DDeC2B20C` (Abstract, chainId 2741)
- **PoC pinned block:** `45017868` (pre-transaction state of real `increaseBet` tx `0x11dab0336ea0cbb9cb42d999239bb1cf195346512b0af82d5d13038bc236b626`, block `45017869`, and block `45035600` for settled payout state).

## Addresses (verified at pinned block / latest Abstract)

| Role | Address |
|---|---|
| Death.fun proxy (`TransparentUpgradeableProxy`) | `0x27EDd16eE56958fddCBA08947f12C43DDeC2B20C` |
| ProxyAdmin (owner `0x937CddeCf00cD7f1f667f385deDFaE275A0f2Ea7`) | `0x054318d34E114840948d93d932AF76a13e19ff2C` |
| Current implementation (`DeathFun`, zksolc 1.5.13, solc 0.8.24) | `0x2c133230CFca00b9bf78c46DAe03A97019D96551` |
| Earlier implementations (historical, 0 ETH) | `0xa0cecfbf51b80e73cd2a27494de6949ac0b67927`, `0xaa2f22f5481b432fbc11f7a0448375fb2d96d20a`, `0x403e61d903a2c653c892d7a23342cbdaba7fc0d2` |
| Legacy DeathRaceGame (verified source, 0.045173739 CORE, owner `0x937C…`, server/owner-only) | `0x0d55076685ecb11c0caf4fa749d26823b509d03e` |
| Legacy early contract (0 ETH, owner `0x937C…`, gameCounter 0) | `0x337c37962463faac50e08d8a4e0adfc4c826e849` |
| Self-destructed legacy address (no code, 0 ETH) | `0x3ed668c24eac57ed0d8e5ee4efc99035c29f1a76` |
| Owner / deployer EOA | `0x937CddeCf00cD7f1f667f385deDFaE275A0f2Ea7` |

All contracts were created directly or indirectly by deployer `0x937C…`; the `ContractDeployer` (0x000…8006) `ContractDeployed` logs show 8 direct creations plus ProxyAdmin `0x054318…` created by the proxy constructor inside the proxy deployment transaction. Full lineage is recorded in `addresses/death.fun.json`.

## Bug

`increaseBet(uint256 onChainGameId, uint256 amount, uint256 deadline, bytes calldata serverSignature)` is payable and is called by the player to increase an active game's stake (double-down / insurance / split stake in blackjack-style rounds). The deployed implementation does **not** enforce `msg.value == amount` (or any minimum value) and does **not** consume a nonce/unique signed request. It executes:

- `game.betAmount += amount` (the signed parameter), not `msg.value`;
- emits `BetIncrease(onChainGameId indexed, amount, player indexed)` with `amount` — the same value as the signed parameter;
- accepts `msg.value = 0`;
- the same signature can be replayed arbitrarily many times, each time adding `amount` to `game.betAmount` and emitting another `BetIncrease` event.

The server signature binds the game, amount and deadline, but not `msg.value` (a zero-value call with the historical signature succeeds), so the contract is the only place payment could have been enforced and it is missing that check.

Downstream, the server-signed `cashOut` payout is based on the **total stake including the increased amount**. This is visible in real games:

| Game | Base bet (`GameCreated`) | `BetIncrease` | On-chain `game.betAmount` | `cashOut` payout | Multiplier |
|---|---:|---:|---:|---:|---:|
| `4192091` | `0.002 ETH` (tx `0x259333…`) | `0.002 ETH` (double, tx `0xef1d88…`, block 45035572) | `0.004 ETH` | `0.008 ETH` (tx `0x65a059…`, block 45035583) | 2× total bet |
| `4193286` | `0.001 ETH` (tx `0xa2af47…`) | `0.001 ETH` (tx `0x52bbcb…`, block 45088727) | `0.002 ETH` | `0.004 ETH` (tx `0xadd5d2…`, block 45088739) | 2× total bet |
| `4193159` | `0.001 ETH` | `0.0005 ETH` (insurance) | `0.0015 ETH` | `0.0015 ETH` | insurance pays 3× `0.0005` |

For game `4192091`, a player using the unpaid `increaseBet` path pays only the `0.002 ETH` base bet, the contract still records `0.004 ETH` total stake, and the server-signed winning `cashOut` pays `0.008 ETH`: +`0.006 ETH` profit paid out of the house bankroll instead of break-even `0.004 ETH` payout. For the insurance case, the player receives the insurance payout without paying the `0.0005 ETH` premium (and if the dealer does not have blackjack, the unpaid premium is simply never collected).

## Path (all calls unprivileged)

1. Player asks the game backend for a normal `increaseBet` signature (e.g., double-down / insurance during blackjack), or reuses any historical `increaseBet` signature that has not expired for an active game. Backend signs `(gameId, amount, deadline)` with an admin key; the player is the normal player of the game.
2. Player calls `increaseBet(gameId, amount, deadline, sig)` with `msg.value = 0`. Transaction succeeds (foundry fork of deployed runtime bytecode, block `45017868`, game `4191810`: bet `1e15 → 2e15`, `DEATH.balance` unchanged). The `BetIncrease` event is emitted with `amount = 1e15`.
3. Player (optionally) replays the identical signature again with `msg.value = 0`: bet becomes `3e15`, another `BetIncrease(gameId, 1e15, player)` is emitted. Replay is repeatable; no nonce or per-game increase hash is stored/consumed.
4. On a winning hand / accepted insurance, the server signs `cashOut` with a `payoutAmount` computed from the total recorded stake (verified by real game `4192091`: base 0.002 + increase 0.002 → payout 0.008; real game `4193286`: base 0.001 + increase 0.001 → payout 0.004). The player calls `cashOut` and receives the payout; the unpaid part of the stake comes directly from the contract bankroll.

## Before / after state (fork of deployed proxy, block `45017868`, game `4191810`)

| Field | Before | After first zero-value `increaseBet` | After replay |
|---|---:|---:|---:|
| `game.betAmount` | `1,000,000,000,000,000` (0.001 ETH) | `2,000,000,000,000,000` | `3,000,000,000,000,000` |
| `game.status` | `0` (Active) | `0` (Active) | `0` (Active) |
| `DEATH.balance` | `62,423,266,286,571` wei | unchanged | unchanged |
| `BetIncrease` event data | — | `1,000,000,000,000,000` | `1,000,000,000,000,000` |

The historical real tx `0x11dab0336ea0cbb9cb42d999239bb1cf195346512b0af82d5d13038bc236b626` (block 45017869, player `0x9F06C49e76C58209055E0C89D6272e963d96AbBe`) carried `msg.value = 0.001 ETH`, and the same signature was accepted with `msg.value = 0` in the fork test.

## Economics

- **Historical live bankroll:** Abscan snapshot metadata (2026-02-08) records the proxy balance as **$251,190.03** and 8,337,851 transactions; DefiLlama cumulative volume **$91.42M**. At the pre-shutdown bankroll the exploit can drain up to the bankroll on repeated winning/doubled/insurance hands; the only requirement is normal backend signatures.
- **Current residual (2026-12-24, block ~90,368,700):** proxy balance `62,423,266,286,571` wei = **0.000062423266286571 ETH** at `$1,521.64/ETH` = **$0.0950**. Gas price on Abstract RPC `eth_gasPrice = 45,250,000 wei` (0.04525 gwei). A minimal sequence (createGame dust bet + increaseBet with value 0 + cashOut, plus signatures obtained off-chain) is ~0.6–0.8M gas ≈ **0.000027–0.000036 ETH ($0.041–$0.055)**; net **≈ +$0.04** even at the depleted post-shutdown balance. Legacy contract `0x0d550766…` holds an additional `0.045173739 CORE` but is the earlier `DeathRaceGame` with only server/owner cash-out paths and no `increaseBet`; its funds are not attacker-extractable.
- **Gate:** requires the Death.fun off-chain signer to issue the normal `increaseBet` signature and the subsequent `cashOut` signature (the contract cannot forge signatures). The site has announced Abstract's Dec 15, 2026 shutdown, so current signer liveness is not guaranteed; the exploit is executable in any live period (and on any fork/state where a valid signature is available). The trigger is a player requesting a normal double-down/insurance increase and then submitting the tx with `msg.value = 0` (or replaying the signature).
- **Pre-shutdown profitability:** on a 0.002 ETH base bet, game `4192091` pays 0.008 ETH after a 0.002 ETH unpaid increase: attacker pays 0.002, receives 0.008, net **+0.006 ETH** per winning hand (gas on Abstract is negligible relative to this). Replayed increases can make on-chain `game.betAmount` arbitrarily large if the backend consumes the on-chain stake or events.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_27/work/death.fun/fuzz/test/DeathFunPoC.t.sol`
- Config: `research/campaigns/remaining-defi-categories/waves/wave_27/work/death.fun/fuzz/foundry.toml`
- Command:
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_27/work/death.fun/fuzz
  /tmp/fz/forge test --fork-url https://api.mainnet.abs.xyz --zksync --zk-evm-interpreter \
    --suppress-errors sendtransfer --suppress-warnings assemblycreate -vv
  ```
- Result (`fuzz/evidence_poc.log`):
  - `[PASS] test_increaseBet_zeroValue_and_replay()` — deployed runtime at block 45017868; zero-value call increments bet 1e15→2e15, `BetIncrease` emits 1e15, contract balance unchanged; same signature replay increments to 3e15.
  - `[PASS] test_historical_payout_carries_unpaid_increase()` — block 45035600, game 4192091: `betAmount=4e15`, `status=Won`, `payoutAmount=8e15`, `gameState` contains `"isDoubled":true` and `"baseBetAmount":"2000000000000000"`.
- Raw evidence: `work/death.fun/evidence.json`, `raw/impl_runtime.bin`, `raw/txlist_asc.json`, `raw/deployer_creations`, event logs in result.

## Risks / limitations

- **Signer trust gate:** the off-chain signer must provide a valid `increaseBet` signature (and later a `cashOut` signature). This is the normal game workflow, not a privileged-role bypass; the contract should still enforce payment for a signed stake increase. If the backend independently checks `tx.value` before signing `cashOut`, the payout part of the exploit is blocked, but the on-chain state/event lie and free stake inflation remain.
- **Current residual TVL is tiny** ($0.095) because the owner/treasury drained the bankroll after Abstract's shutdown; the vulnerability was materially exploitable while the bankroll was live (~$251k at the last archived snapshot). The tiny current balance caps immediate profit at ~$0.04 after gas.
- **Replay impact depends on the backend:** the same signature is replayable on-chain to arbitrary `betAmount` growth and duplicate `BetIncrease` events; if the backend uses the on-chain `game.betAmount` or event stream for payout/stake accounting, one signature amplifies extraction arbitrarily; if it uses its own single-double state, replay only corrupts on-chain accounting/events.
- **Related signature-binding gap (secondary, non-realizable alone):** `createGame`'s server hash omits `gameConfig` (fork test at block 9970138: appending a space to `gameConfig` still satisfied the original signature). This mutates the on-chain audit record but does not move value by itself because `payoutAmount` is independently server-signed and no on-chain logic reads `gameConfig`; it is recorded as a fairness/accounting caveat, not a separate extraction path.
- Legacy contract `0x0d5507…` (0.045 CORE) is verified `DeathRaceGame` with server-only `cashOut`/`markGameAsLost` and owner-only `withdrawFunds`; no public withdrawal path was found.
