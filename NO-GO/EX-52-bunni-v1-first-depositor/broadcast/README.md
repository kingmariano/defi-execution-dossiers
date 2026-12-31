# EX-52 Bunni v1 first-depositor inflation — NO-GO broadcast package

**Verdict: NO-GO (`no_go`), confidence HIGH.** The deployed BunniHub v1.0.1 still
has the first-depositor donate/round-to-1-share path, but it requires a future
victim deposit that cannot be manufactured permissionlessly; expected net now is
**$0**. Read `../REPORT.md` first.
**Pinned block:** Ethereum mainnet (chain id **1**) block **26682715** (hash
`0x86d8df6ca97e5196bb8936e16c9b457eded832ca0cdb576c182ec152fec34e92`,
2026-12-22T01:41:47Z, gasLimit 60,000,000, baseFee 64,695,388 wei).

## Fatal live blockers (numbers at pin)
1. **No victim depositor / trigger cannot be manufactured.** `Deposit`, `Withdraw`,
   `Compound`, `NewBunni`, `SetProtocolFee`, `PayProtocolFee` logs from dossier pin
   26679894 through 26682715 are all **zero**; all 85 active Ethereum BunniToken
   supplies match the dossier exactly; zero-supply owed-fee token
   `0x9DcD...9F62` has supply 0 and only 1 wei position/tokensOwed.
2. **Official Bunni UI multicall + Bunni Zap `sharesMin`** mitigate the natural
   customer path; only direct/integrator non-atomic depositors are exposed, and no
   such orderflow exists at pin.
3. **Even with a simulated $20 victim** the deterministic fork gross is
   **2.499998 USDC + 0.001690935254377575 WETH = $4.99964** (live ETH $1478.49 /
   USDC $0.99984), already marginally below $5 before gas. Needs victim >~$20 to
   clear $5 gross; min all-in capital ≈$12.15 (seed ~$2.00 + donation ~$10.00 + gas)
   and profit ≈25% of victim deposit.
4. **State/evidence discrepancy:** dossier `state_pinned.json` recorded
   `protocolFee=0.05e18`, but on-chain at both 26679894 and 26682715 it is
   **0.1e18** (`100000000000000000`); no SetProtocolFee event in 26679894..26682715.
   It does not affect deposit/withdraw math (compound fee only).

## Addresses
- BunniHub v1.0.1 (runtime 22,781 B, keccak `0xdbdf3c2cae70d920fdc1bfc5a216666531effacc69dbf986cc7097bbf9749c7e`, same CREATE3 address + bytecode on Ethereum/Arbitrum/Optimism/Polygon): `0xb5087F95643A9a4069471A28d32C569D9bd57fE4`
- BunniLens `0xB73F303472C4fD4FF3B9f59ce0F9b13E47fbfD19`; BunniMigrator `0xdf841e93c94cE3b777271FE5E130bf54Ae63C2c9`
- Owner Safe (2-of-3, owners `0x5f35...364e`, `0xAfD5...A0A0`, `0x1bfD...A71f`, no modules): `0x9a8FEe232DCF73060Af348a1B62Cdb0a19852d13`
- Pinned USDC/WETH 0.05% pool: `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640`; USDC `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48`; WETH `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2`; key ticks `-887200, 887200`
- Existing zero-supply owed-fee token: `0x9DcD73e3Da9d7445875C4A310cB897A987969F62` / pool `0x56d6FA1FCa8e7153F25817F4c8f1E99579dDfa48`
- Explorer: https://etherscan.io/address/0xb5087F95643A9a4069471A28d32C569D9bd57fE4

## Files
- `foundry.toml` — solc 0.8.20, via_ir, optimizer 200, evm paris, no external libs.
- `src/BunniFirstDepositorExecutor.sol` — helper that handles Uniswap V3 mint callback (direct donation to BunniHub position), deploys token if absent, seeds >1e9 liquidity, withdraws to 1 share, donates D; `harvest()` withdraws the 1 share after a victim deposit.
- `script/BunniFirstDepositor.s.sol` — guarded Foundry script (`vm.startBroadcast(pk)`), `STAGE=arm` or `STAGE=harvest`, preflight chain/hash/owner, reads params from env; beneficiary/owner derived as `vm.addr(pk)`.
- `test/BunniFork.t.sol` — 5 fork tests at block 26682715 (live pin state, deterministic simulated-victim exploit, 2 negative controls, zero-supply owed token check).
- `run.sh` — default `--dry-run` preflight + fork tests; `--broadcast` requires `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES`, `CONFIRM_NO_GO_OVERRIDE=YES` + interactive `BROADCAST`.
- `submit.sh` — private-mempool wrapper (Flashbots Protect default / MEV Blocker), same gates + interactive `PRIVATE-BROADCAST`.
- `unsigned_tx.json` — unsigned calldata templates (approve, deployBunniToken, deposit, withdraw, pool.mint, executor arm/harvest) with placeholder EOA; no keys/signatures.

## Env (names only; never commit values)
```
RPC_URL=<Ethereum mainnet archive RPC, chain 1 arch>     # or ETH_RPC_URL
PRIVATE_KEY=<EOA private key, only for --broadcast/submit.sh; env only>
PRIVATE_RPC_URL=REDACTED                # submit.sh; alt https://rpc.mevblocker.io, bloXroute, Merkle, Titan
STAGE=arm|harvest
FUND_USDC=<raw USDC transferred from owner to executor, e.g. 10500000>
FUND_WETH=<raw WETH, e.g. 10050000000000000>
SEED_USDC=<raw USDC seed, e.g. 1000000>
SEED_WETH=<raw WETH seed, e.g. 1000000000000000>
DONATION_LIQUIDITY=<uint128, e.g. 130035966347 for victimLiq/2 at pin>
EXECUTOR=<deployed executor address, STAGE=harvest>
PIN_BLOCK=26682715
CONFIRM_BROADCAST=YES
CONFIRM_NO_GO_OVERRIDE=YES
```

## Exact commands
```bash
cd execution-campaign/reports/EX-52-bunni-v1-first-depositor/broadcast
export RPC_URL="<Ethereum archive RPC>"    # env only; never put key-bearing URL in files
./run.sh --dry-run
# expected: preflight prints chain_id=1, BunniHub codehash/owner OK, protocolFee=1e17,
# Safe threshold=2; then 5/5 tests pass (see ../evidence/fork_verify.log, ../evidence/dry_run.log).
# Pin fork numbers: victim shares=1; attacker USDC delta=2,499,998 raw;
# WETH delta=1,690,935,254,377,575 wei; gross ≈$4.99964; negative controls dust deposit
# reverts and no-donation victim gets 260,071,932,695 shares with attacker delta -1/-1 wei.

# NO-GO: do NOT broadcast. Only if a victim deposit is actually observed and you override:
export PRIVATE_KEY="<your EOA key, env only>"
STAGE=arm FUND_USDC=10500000 FUND_WETH=10050000000000000 SEED_USDC=1000000 \
  SEED_WETH=1000000000000000 DONATION_LIQUIDITY=130035966347 \
  CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES ./run.sh --broadcast
# after an observed victim deposit:
STAGE=harvest EXECUTOR="<executor address>" CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES ./submit.sh
```

## Preflight / abort conditions (run.sh, submit.sh, script, executor)
- chain id must be 1; head age ≤ 600 s
- BunniHub size 22,781 / keccak `0xdbdf3c2c...749c7e`; `owner()` still Safe `0x9a8F...2d13`
- `STAGE=arm` requires fresh key `getBunniToken(key)==0`, token totalSupply==0, pool address/tick constants exact, `SEED` > MIN_INITIAL_SHARES (1e9) via addedLiquidity check, `shares>1`, after withdraw totalSupply==1 and executor holds 1 share
- `STAGE=harvest` requires executor owns >0 shares; abort if no token/shares
- official UI path uses multicall + Zap `sharesMin`; abort if any state/code/owner change or victim orderflow not observed
- current expected net is $0; do not arm speculative capital

## Funding ETH treasury → Ethereum mainnet (same chain, no bridge)
Ethereum mainnet is the ETH treasury chain; gas token is native ETH. Acquire USDC/WETH for seed/donation via Uniswap V3 USDC/WETH 0.05% pool `0x88e6...5640` or transfer/CEX; ETH/stable gas costs ~$0.15 for the tx set at ~65–90 Mwei base fee. No bridge needed.

## Repatriation Ethereum → ETH treasury (same chain, no bridge)
Profit is raw USDC + WETH (e.g., 2.499998 USDC + 0.001690935 WETH for the $20 simulated victim). Swap USDC→WETH and WETH→ETH via Uniswap V3 pool `0x88e6...5640` (0.05% fee + gas), or hold USDC/WETH; fallback CEX. No bridge/cross-chain step. Net after 0.05% swap and gas ≈ $4.94 on the deterministic $20 victim (before gas ~$4.9996, still <$5 gross); needs larger victim to clear $5 net. If no victim appears, withdraw the executor's sole 1 share: because totalSupply==1, `withdraw(1)` removes all seeded+donated liquidity and returns the donation tokens (minus rounding/gas), recovering working capital.

## Private mempool / front-running / rollback
- Ethereum mainnet: use Flashbots Protect `REDACTED` (default `PRIVATE_RPC_URL`), MEV Blocker `https://rpc.mevblocker.io`, or bloXroute/Merkle/Titan. `submit.sh` runs `forge script ... --rpc-url "$PRIVATE_RPC_URL" --broadcast --skip-simulation -vvvv`. Do not use the public mempool: arming reveals a seeded token and a searcher can copycat or beat the first deposit; a victim tx can be sandwiched if visible.
- Copycats: any searcher can deploy the same CREATE3 token and seed/donate; first-depositor race is public once `arm` lands. The donation is only profitable if a victim then deposits while attacker is sole shareholder; attacker can harvest immediately after seeing the victim tx land, or bundle with a known victim tx (bundle inclusion not guaranteed). Official UI multicall+sharesMin means victim flow is scarce.
- Rollback: if `arm` tx reverts, no token/position change and only gas is spent. If `arm` succeeds and no victim appears, call `harvest` (or withdraw the sole 1 share from the executor) to recover the donated liquidity; left-over funding is swept back to owner by `arm`. If a victim deposit lands, execute `harvest` promptly; if harvest reverts, do not retry blindly—check token supply/share balance/state. Never leave armed capital unattended.
