# EX-02 UNVERIFIED blockers / caveats

1. **Allbridge Core non-custodial USDC route — UNVERIFIED quote.** On 2026-12-22
   `https://core-rest-api.allbridge.io/chains` returned HTTP 500 (Heroku
   Application Error), so the exact Ethereum→Algorand USDC same-asset fee,
   relayer fee, minimum and time could not be quoted live. Allbridge docs list
   Algorand support and a typical ~0.1% service fee + relayer fee; this is a
   fallback only. Primary funding/repatriation uses CEX and is priced with
   explicit fee-tier assumptions.
2. **CEX account-specific fees/time — UNVERIFIED.** Trading fees (0.1% best tier
   to 0.6% retail), ETH withdrawal fee (~$0.45–$1.50), KYC and withdrawal limits
   are account/jurisdiction-specific. Report gives both $1.50 best-tier and
   retail-fee sensitivity; at 0.6% each way net falls to ~$4.4 (<$5).
3. **Optional target 17 reward-token path — UNVERIFIED.** Pool
   `2715280153` has `rewardTokenId=2601475944` (WOOF, url `rug.ninja`,
   rewardPerPayout 1,000,000 base units). Source shows `removeStake` sends the
   reward token to the staker if `rewardTokenBalance>0`, requiring an ASA
   opt-in. We did not run an AVM devnet scenario with a live reward token; token
   value is treated as $0 and target 17 is excluded from the default package.
4. **Mainnet time-travel simulation — not possible on public algod.** Live
   `reti_stake.py stake --dry-run` simulation passed against mainnet state for a
   funded sender (evidence `broadcast_stake_dryrun.log`), and the exact deployed
   bytecode (registry sha `e8f578bc…`, pool template sha `a1a45e1c…`) was
   executed end-to-end on a local Algorand 5.1.2 devnet (`local_devnet_poc.log`,
   attacker delta +4,568,900 microAlgo on a 5 ALGO donation after 320-round
   delay). We could not fast-forward mainnet rounds for the live pools, so the
   epoch-boundary payout on live app `3070282511` is derived from exact deployed
   source + live state, not a mainnet fork.
5. **Maturity date precision.** Derived from measured 2.95–2.99 s/round; Algorand
   round time can vary with participation/upgrades. Dates are accurate to
   roughly ±hours over 12 days.
6. **Other pools with large surplus are unreachable, not omitted by mistake.**
   Validator 172 pool 6 (41,470.8 ALGO), validator 45 pool 4 (4,859.4 ALGO), and
   validator 223 pools 2–6 cannot be selected by `addStake` at small size because
   `findPoolForStaker` selects pool 1 first; expired-sunset pools revert. No
   mainnet/dry-run transaction was sent to prove the expected revert, but source
   and live pool states are deterministic.
7. **Copycat/front-run competition on Algorand cannot be simulated.** Algorand
   has no private mempool; mitigation is own-node submission/timing, not privacy.
8. **Algorand tx fee budget.** Script mirrors the dossier PoC's 100,000 microAlgo
   flat fee for app calls (conservative opcode budget); actual fee could be
   lower, which would slightly improve net. Estimate used 0.36 ALGO/pool.
