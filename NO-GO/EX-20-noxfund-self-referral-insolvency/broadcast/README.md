# EX-20 — NoxFund self-referral + promised-ROI drain (BNB Smart Chain) — guarded broadcast package

> **VERDICT: NO-GO (`no_go`), confidence MEDIUM.** Fork tests at pinned live block
> **140737661** confirm the 8-address self-referral chain and 45-day principal lock still
> execute against unchanged deployed bytecode: max frozen-state profit **+243,825.74 USDT**
> (PoC path) / **+243,837.46 USDT** (package also recovers setup principals), requiring
> **278,664.96 USDT** big deposit + 7 USDT setup. **However**, the pool is in active
> structural outflow: over the 15.73 h from dossier pin 140611880 to live pin 140737661,
> balance fell **269,808.19 -> 258,272.76 USDT** (−11,535.44 = **−17,598.9 USDT/day**
> net), while breakeven for a 45-day principal recovery requires net outflow
> **≤ A/45 = 5,728.3 USDT/day**. Any 45-day deposit now is therefore expected to lose its
> locked principal unless inflows reverse sharply. Combined with the ~$279.6k all-in
> capital > $500, the verdict is NO-GO. This complete guarded package is still provided.

## Addresses (BNB Smart Chain, chain id 56)

| Role | Address |
|---|---|
| NoxFund (ownerless, immutable, non-proxy, 10,424 bytes) | `0x433830E36585bdACC840E1caB419C4211bBf13f5` |
| BSC USDT (18 decimals) | `0x55d398326f99059fF775485246999027B3197955` |
| 5% fee recipient | `0xC9Bdfe5597e9030114860059045f3893DE84a1F6` |
| Executor deployed by script | emitted as `EXECUTOR_ADDRESS` |
| Deployer EOA / zero-value sibling | `0xA22a837716C32448D893006a99624177ea54FDe1` / `0x6e1ae65aea61538fe589731ae0f8da38c84b18dc` |

Pinned live block used for evidence: **140737661** (2026-12-22T00:34:22Z,
hash `0x652ce97759491e8658c66365f7ad7d799d191584753583ce4de55983399f06ee`).
Dossier pin: 140611880 (2026-12-21T08:50:30Z). Code hash unchanged:
`0x1c3f2083944a99cdbf933888721f499b287c2e69e740e5d79635400c4ee48d1b`.

## Environment variables (names only — never write secrets into files)

- `RPC_URL` (required) — BSC RPC; chain id must be 56. Use a private/validator-direct BSC
  endpoint for broadcast (see private mempool below).
- `PRIVATE_KEY` (broadcast only) — funded BSC EOA key; read by the Foundry script from env.
- `CONFIRM_BROADCAST=YES_EX20_BSC` (broadcast only) — explicit gate.
- `BIG_AMOUNT` (optional raw 18-dec USDT; default computed live as
  `(available*1000/925) - 10e18`).
- `EXECUTOR_ADDRESS` (claim/exit; or auto-saved in `/tmp/opencode_ex20_executor.txt`).
- `FORK_BLOCK` (optional; dry-run pins fork block, e.g. `140737661`).
- `SENDER_ADDRESS` (optional dry-run only; default `0x…bEEF`).

## Exact commands (run from this `broadcast/` directory)

```bash
# 1) Default dry-run at pinned live state (deploys in-memory, deals USDT, runs 8-address
#    chain, warps 45 days, exits; NO key, NO broadcast)
RPC_URL="$BSC_RPC_URL" FORK_BLOCK=140737661 ./run.sh

# 2) Confirmation-gate check (must abort without broadcast)
RPC_URL="$BSC_RPC_URL" ./run.sh sim --broadcast
# -> ABORT: real broadcast requires CONFIRM_BROADCAST=YES_EX20_BSC

# 3) Real broadcast (NOT recommended — see REPORT.md; guard rails enforced anyway)
export RPC_URL="<your BSC private/validator RPC>"
export PRIVATE_KEY="<your funded BSC EOA key>"
export CONFIRM_BROADCAST=YES_EX20_BSC

./run.sh enter --broadcast          # deploys NoxFundExecutor, funds USDT, enters 8 deposits, withdraws referrals
# optional daily: ./run.sh claim --broadcast
# only after >= 45 days from enteredAt:
./run.sh exit --broadcast           # checks 45-day maturity + pool available >= principal, then exits
# submit.sh enter | claim | exit is the same guarded path:
./submit.sh enter
```

`submit.sh` refuses unless `CONFIRM_BROADCAST=YES_EX20_BSC`, then runs
`run.sh <action> --broadcast`.

### Expected output at pinned live block 140737661 (dry-run)

```
SIM_BLOCK_NUMBER 140737661
SIM_CONTRACT_BAL_BEFORE 258272756113755438255769
SIM_AVAILABLE_BEFORE 257774337099152149864856
SIM_BIG_AMOUNT 278664959026110432286330
SIM_TOTAL_INITIAL 278671959026110432286330
SIM_REFERRAL_SWEPT 55733891805222086457262
SIM_FINAL_OWNER_USDT 522509423173957060536864
SIM_PROFIT_USDT 243837464147846628250534
```

(These are **frozen-state** numbers: the fork warps 45 days with no other depositors
acting. The PoC-only path that does not withdraw setup principals yields
`profit = 243,825.739147846628250534 USDT`; remaining contract = `513.419014603288390919`
of which pending referrals = `498.419014603288390913`.) Independent negative controls:
direct self-referral reverts `NoxFund: self-referral`; inactive/referrer revert
`NoxFund: referrer must be active depositor`; no-reference 1000 USDT gets only
675 USDT ROI (67.5%) and zero 20% referral; single-level referral on 1000 USDT gets only
80 USDT (8%); principal withdraw before 45 days reverts `NoxFund: capital still locked`.

## Preflight and abort conditions

`run.sh` checks all of these and aborts on failure:
1. `RPC_URL` set and `cast chain-id` equals **56**.
2. NoxFund bytecode hash equals
   `0x1c3f2083944a99cdbf933888721f499b287c2e69e740e5d79635400c4ee48d1b`.
3. Reads `contractInfo()` (balance, available, pending referrals, globalDeposited,
   globalWithdrawnROI, globalWithdrawnPrincipal, participants) and computes
   `bigAmount = available*1000/925 - 10e18`, `totalNeeded = bigAmount + 7e18`.
4. Broadcast only: `CONFIRM_BROADCAST=YES_EX20_BSC`; `PRIVATE_KEY` set; sender BSC USDT
   balance >= `totalNeeded`; sender BNB > 0.
5. Broadcast only: dry-run full simulation must pass before sending.
6. `exit` only: `enteredAt > 0`; current block timestamp >= `enteredAt + 3,888,000 s`
   (45 days) and `timeUntilUnlock(actor7,0) == 0`; `available >= bigDeposit` (otherwise
   abort: principal cannot be withdrawn); warns if `available < principal + pendingROI`
   (withdrawPrincipal would pay principal and preserve unpaid ROI).
7. Smart-contract guard: `exitAll` itself requires `block.timestamp >= enteredAt + 45 days`;
   `onlyOwner` on every executor entry point.

Exit preflight at the pinned state would abort if attempted before maturity; if outflow
continues at the live rate, at day 45 `available` is projected to be far below
`bigDeposit`, so `./run.sh exit --broadcast` will abort rather than burn gas.

## Rollback / failure handling

- If `enter` reverts inside the transaction, the whole 8-deposit sequence reverts; USDT
  already transferred to the executor can be recovered with `rescueUSDT(owner)` (owner
  only).
- If tokens are sent to the executor before `enter` and user aborts, `rescueUSDT(owner)`
  returns them.
- Once `enter` lands, funds are locked in NoxFund for 45 days; there is **no admin/pause/
  upgrade/early-exit** in NoxFund, so the only rollback is waiting for day 45 or claiming
  daily ROI (`claimROI`) while the pool can pay. Worst case if the pool empties before
  day 45: principal is lost (only referral + any claimed ROI recovered).

## Explorer links

- https://bscscan.com/address/0x433830E36585bdACC840E1caB419C4211bBf13f5
- https://bscscan.com/address/0x55d398326f99059fF775485246999027B3197955
- https://bscscan.com/address/0xC9Bdfe5597e9030114860059045f3893DE84a1F6

## Cross-chain funding / repatriation (ETH treasury)

Quotes captured live 2026-12-22 via deBridge DLN public quote API
(`evidence/bridge_quotes.json`; `approximateFulfillmentDelay` as returned by API):
- **Ethereum USDT -> BSC USDT:** deBridge DLN, 278,700 USDT quote output
  `277,776.340440597807387631` BSC USDT (fee ~`$923.66` = ~0.331%, ETA **75 min**);
  1,000 USDT quote output `996.693726619095084533` BSC USDT (fee ~`$3.31`, ETA 3 min).
  If treasury holds ETH, swap ETH->USDT on Ethereum (~5 bp + gas) first; direct
  `187 ETH -> BSC USDT` quote gives `275,434.243780190709285383 USDT` (ETA 75 min,
  includes ~0.8% ETH->USDT route cost).
  Fallback: Binance CEX ETH/USDT deposit -> BSC BEP20 withdrawal (KYC, minutes,
  ~$1 withdrawal fee) or Stargate/LayerZero.
- **BSC USDT -> Ethereum (repatriation):** deBridge DLN, 278,700 BSC USDT quote output
  `277,999.957487` ETH USDC (fee `$700.04` = 0.251%, ETA **57 min**) or
  `278,029.413152` ETH USDT (fee `$670.59`, ETA 57 min); 20 BSC USDT -> `19.950101`
  ETH USDC (fee `$0.0499`, ETA 12 min); 100 BSC USDT -> `99.750339` ETH USDC (ETA 12 min).
  Fallback: Binance USDT BEP20 deposit -> ERC20 withdrawal (KYC, minutes, low fee) or
  Stargate.
- **Gas token (BNB):** deBridge native `ETH -> BNB`: 0.01 ETH quote outputs
  `0.033445288079891863 BNB` (~$14.73, ETA 3 min); 0.05 ETH -> `0.167335429452180773 BNB`
  (~$73.72, ETA 3 min). BSC gas price live `50,000,000 wei` (0.05 gwei); enter path
  ~5.3M gas (~$0.14 at ~$440/BNB), exit ~1M gas. Smaller BNB can be acquired by swapping
  USDT->BNB on PancakeSwap or via Binance withdrawal; bridge minimum ~0.01 ETH, leftover
  BNB retains value.
- **Net repatriated value (frozen-state max):** gross profit `243,837.464 USDT`; bridge in
  ~`$926.64` (0.331% on ~$279,598.6 input to deliver 278,671.96) + bridge out ~`$1,257.4`
  (0.241% on ~$522,509.4) + gas ~`$0.2` => **~$241,653 net** (all costs) if the 45-day
  pool survives. With CEX fallback (~$1-5 fees) net is closer to gross, but KYC/CEX
  counterparty risk applies.

## Private mempool / front-running

BSC has a **public mempool** with active sandwich/MEV bots. Do not broadcast the funding
or deposit/exit transactions to a public RPC. Named routes:
- **Primary:** **bloXroute BSC Protect** (protected BSC RPC endpoint issued with your
  bloXroute account; set `BSC_PRIVATE_RPC_URL` / `RPC_URL` to it) — submit with
  `forge script script/NoxFundBsc.s.sol:NoxFundBsc --rpc-url "$BSC_PRIVATE_RPC_URL" --sig "runEnter()" --broadcast --slow`
  or `cast send --rpc-url "$BSC_PRIVATE_RPC_URL" "$EXECUTOR_ADDRESS" "enter(uint256)" "$BIG_AMOUNT"`.
- **Alternative:** validator-direct / private transaction endpoints such as 48Club
  validator RPC (`https://rpc.48.club`) or NodeReal MegaNode private-mempool service;
  verify current endpoint/auth in your account. Use `submit.sh` with `RPC_URL` set to the
  private endpoint.
- Copycat analysis: NoxFund is ownerless and permissionless; a searcher seeing a deposit
  tx can copy the 8-address self-referral chain (or front-run `withdrawPrincipal` at day
  45 / ROI claims) because profit comes from the same shared pool. The 45-day gap makes
  copycat/competing-creditor risk high; batching enter in one executor tx and using a
  private RPC mitigates front-running of the entry but cannot prevent other depositors
  from draining the pool during the 45 days.
