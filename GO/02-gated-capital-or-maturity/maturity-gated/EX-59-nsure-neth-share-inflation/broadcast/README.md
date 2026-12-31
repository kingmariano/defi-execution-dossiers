# EX-59 broadcast package — Nsure nETH share inflation (Ethereum mainnet)

> **Verdict: GO · Category `maturity_gated` (confidence MEDIUM).**
> 17 wei mints 692.032820924554048697 nETH against 2,440 wei backing, filling the
> last 682.642290828713010419 nETH of CapitalStake capacity for 0.68264229% of
> 1.8 NSURE/block emissions. One-year accrual = 32,291.710925361440244861 NSURE
> ≈ 0.008114 ETH ≈ **$12.00 gross / ~$11.91 net after gas**. Immediate claim = 0.
> Net crosses $0 after 2.85 days; >$5 after ~154.9 days (2027-05-25); 1-year
> maturity 2027-12-22T01:02:47Z. Max cumulative until NSURE max-supply cap ≈
> 176,356.28 NSURE ≈ **$64.92 net** over ~5.46 years. Capital is 17 wei + gas
> (~$0.09 all-in), far below $500; no flashloan needed.

## Addresses (Ethereum mainnet, chain id 1)

| Role | Address |
|---|---|
| CapitalConverter (nETH) | `0xa6b658Ce4b1CDb4E7d8f97dFFB549B8688CAFb84` |
| CapitalStake | `0xB98eD9800fCD2982d26Cf0E4a6B53C96bbeff6A6` |
| NSURE token | `0x20945cA1df56D237fD40036d47E866C7DcCD2114` |
| Uniswap V2 NSURE/WETH pair | `0xed196f5f01e8c99eF4c6d77B83CCaF629032A8f2` |
| Uniswap V2 Router02 | `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` |
| WETH | `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` |

Explorer links:
- Converter: https://etherscan.io/address/0xa6b658Ce4b1CDb4E7d8f97dFFB549B8688CAFb84
- CapitalStake: https://etherscan.io/address/0xB98eD9800fCD2982d26Cf0E4a6B53C96bbeff6A6
- NSURE token: https://etherscan.io/address/0x20945cA1df56D237fD40036d47E866C7DcCD2114
- Uniswap pair: https://etherscan.io/address/0xed196f5f01e8c99eF4c6d77B83CCaF629032A8f2

## Files
- `script/EX59Nsure.s.sol` — no-dependency Foundry script; stages `setup` / `claim` / `sell`; reads `PRIVATE_KEY` (broadcast only), `ATTACKER_ADDRESS`, `DRY_RUN` (default 1), `STAGE`, `SLIPPAGE_BPS` (default 100), `YEAR_BLOCKS` (dry-run claim simulation default 2,628,000). Uses `vm.startBroadcast()` in broadcast mode.
- `run.sh` — preflight + chain-id 1 + codehash checks + paused/canDeposit/capacity checks + dry-run default + confirmation/private-RPC gates.
- `submit.sh` — wrapper delegating to `run.sh --broadcast` with identical gates.
- `tx.json` — unsigned example setup/claim/sell transactions and gas estimates at pinned block 26682521.
- `calldata.txt` — human-readable calldata for `convert(17)`, `approve`, `deposit(0,remaining)`, `claim(0)`.
- `foundry.toml` — solc 0.8.24, cancun, via_ir.

## Environment variables (names only — no secrets stored)
```
RPC_URL                  # required full Ethereum mainnet read RPC (chain id 1)
ATTACKER_ADDRESS         # recipient/position owner; optional in dry-run (default 0x...bEEF); derived from PRIVATE_KEY in broadcast if omitted
PRIVATE_KEY              # broadcast only; never supply for DRY_RUN=1; never paste/commit
BROADCAST_RPC_URL        # optional, default REDACTED (Flashbots Protect)
STAGE                    # setup | claim | sell (or use --stage)
CONFIRM_BROADCAST        # must equal YES_I_UNDERSTAND for --broadcast
PRIORITY_FEE_WEI         # optional, default 0 (Flashbots Protect base-fee inclusion)
SLIPPAGE_BPS             # optional, default 100 (1%) for sell
YEAR_BLOCKS              # optional dry-run claim warp blocks, default 2628000
ALLOW_PUBLIC_RPC         # must be YES_I_UNDERSTAND to override a non-private broadcast RPC (not recommended)
```
Load secrets from your local environment: `set -a; . ./.env; set +a` (never echo keys). Note the repo `.env` `RPC_URL` is Flashbots Protect (method-restricted for historical `--block`); use a full read RPC such as `https://ethereum-rpc.publicnode.com` for `RPC_URL` during preflight/dry-run, while `BROADCAST_RPC_URL` defaults to Flashbots Protect.

## Exact commands (from this `broadcast/` directory)
```bash
# 1. Dry-run setup (default; no broadcast, no PRIVATE_KEY)
export RPC_URL="https://ethereum-rpc.publicnode.com"
export ATTACKER_ADDRESS="<your-address>"
./run.sh --dry-run --stage setup

# 2. Broadcast setup (private Flashbots Protect; sends convert/approve/deposit)
export PRIVATE_KEY="<your-key-in-env>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
./run.sh --broadcast --stage setup

# 3. After reward accrual (minimum ~2.85 days for positive net; ~155 days for >$5; 1 yr target):
./run.sh --dry-run --stage claim          # preflight pendingNsure; simulates 1-yr warp only if position exists
./run.sh --broadcast --stage claim
./run.sh --dry-run --stage sell           # quotes Uniswap V2 getAmountsOut and 1% minOut
./run.sh --broadcast --stage sell
```
Expected dry-run output (tested at Ethereum block ~26,682,693 with publicnode):
```
EX-59 preflight stage=setup mode=--dry-run
  chain_id=1 block=...
  converter=0xa6b658... totalSupply=99327063709171286989581 smartBalance_wei=2440 maxConvert=10000000000000000000000
  capitalStake=0xB98eD9... pool_amount=99317357709171286989581 capacityMax=100000000000000000000000 remaining=682642290828713010419 userCap=10000000000000000000000 nsurePerBlock=1800000000000000000
  min_deposit_wei=17 expected_minted_neth=692032820924554048697 share_ppm=6826
  mode=DRY_RUN (no broadcast). Running forge script simulation...
Script ran successfully.
DRY-RUN complete. No transaction broadcast.
```
Expected broadcast result: 3 setup txs (convert 17 wei, approve, deposit) fill pool to 100,000 nETH; `userInfo(0,attacker).amount = 682642290828713010419`. One-year claim yields 32,291.71092536144 NSURE; sell returns 0.008114080651647591 ETH (live reserves at pin).

## Preflight checks and abort conditions
`run.sh` aborts if:
1. `RPC_URL` missing or chain id ≠ 1.
2. Converter / CapitalStake / NSURE runtime codehash differs from pinned:
   - converter `0x5058798da3116059c7b3cad4fc48d99d2e0856b0e40738c56335ed5e987dbdbc`
   - CapitalStake `0x9863b432950b62cf9e53a526b4ebd4780f3b5b990219ee2fc961ed99a5a8671e`
   - NSURE `0xf40d8cea5ff6c726055f811df99d5cba08ac54c0322006de3d38cab3c7379e64`
3. converter or CapitalStake paused; `canDeposit()!=true`; converter `smartBalance()==0`.
4. `setup`: remaining capacity is 0 (already filled), remaining > `userCapacityMax(0)`, computed deposit cannot mint ≥remaining, or min deposit > `maxConvert()`.
5. `claim --broadcast`: no `userInfo.amount` for attacker or `pendingNsure==0`.
6. `sell --broadcast`: NSURE balance is 0.
7. `--broadcast`: `PRIVATE_KEY` missing; `CONFIRM_BROADCAST != YES_I_UNDERSTAND`; `BROADCAST_RPC_URL` chain id ≠1; or non-private RPC without `ALLOW_PUBLIC_RPC=YES_I_UNDERSTAND`.

## Private mempool / MEV route (Ethereum)
- Primary: **Flashbots Protect** RPC `REDACTED` (`BROADCAST_RPC_URL` default). `forge script --broadcast` posts signed txs there, avoiding public mempool exposure.
- Alternative: **MEV Blocker** `https://rpc.mevblocker.io` or bloXroute protected RPC; for atomic bundle, submit the 3 setup calls via `eth_sendBundle` to `https://relay.flashbots.net` (bundle params: `txs`, `blockNumber`; same funded EOA/signatures).
- Why private: `convert(17)` + deposit can be copied by any searcher who sees calldata in a public mempool; a copycat could fill the 682.642 nETH residual capacity first and capture the 0.68264229% NSURE stream. Private submission (or atomic bundle) removes the pending-tx visibility. After deposit, only `msg.sender` can `claim`; no third-party theft path.

## Cross-chain / funding / exit
Treasury chain = Ethereum mainnet = target chain; **no bridge required** for funding or repatriation; native ETH is gas. Profit exit: NSURE → Uniswap V2 NSURE/WETH pair `0xed19...` via Router02 `0x7a25...` `swapExactTokensForETH` (0.3% LP fee + ~0.16% impact at 32,291 NSURE; output 0.008114 ETH = $12.004 gross at pinned Chainlink ETH $1,479.43); gas ≈$0.094 all-in. Details in `../evidence/funding_exit_routes.md`.

## Rollback / exit plan
- If setup tx 1 (`convert`) succeeds but approve/deposit fails: 692.0328 nETH remains in attacker wallet; can retry approve+deposit while capacity remains; nETH exit after next block returns only ~proportional 2,457 wei dust (~17 wei), so no ETH profit but no material loss beyond gas. No approval to attacker by third parties.
- If another actor fills remaining capacity before deposit: deposit reverts (`exceed the total limit`); loss is setup gas (~$0.045). Re-run preflight; path is exhausted if remaining=0.
- Rewards can be claimed at any time after accrual; no principal lock. If owner pauses CapitalStake or sets reward 0, stop and retain NSURE already claimed; loss is gas only.
- To exit NSURE without selling, hold token; only Uniswap V2 pair was found (Sushi/V3 pools absent). Revoke approvals after use with `cast send <token> "approve(address,uint256)" <spender> 0` if desired.
