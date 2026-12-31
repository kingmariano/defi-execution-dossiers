# EX-54 UNVERIFIED items and exact blockers

1. **Verified Solidity source / ABI UNVERIFIED.** SmartChef p40 deployed bytecode at
   `0xc3c0E4CD5aA51090bd73cC07E6ecC48Aca6d8c68` (7,834 bytes, hash
   `0x185f1acc…`) was not retrieved from a verified explorer in this run. Function
   selectors (`deposit` 0xb6b55f25, `withdraw` 0x2e1a7d4d, `emergencyWithdraw`
   0xdb2e21bc, etc.) and full fork execution of deployed bytecode at block 113361692
   prove behavior (deposit/withdraw/pending/not-yet lock), but no verified source lines
   were matched. Blocker: explorer API/source not fetched; behavior is ground truth.
2. **Maturity timestamp UNVERIFIED to exact second.** On-chain gate is exact block
   `118,192,000`; wall-clock date depends on future block production. Pool-life average
   block time 0.4377 s/block (from startBlock 111,928,000 ts 1797274698 → pin ts
   1797902375) gives remaining 4,830,308 blocks ≈ 24.46 days → **2027-01-15T12:45Z**
   (consistent with pool name `…0115-2027`). Recent 1,000/10,000 blocks averaged
   ~0.50 s/block, which would give **2027-01-19T00:12Z**. Blocker: future block-time
   policy; exact gate block is immutable.
3. **Exit / maturity path not executed on live chain.** Forks roll/warp to
   block 118,192,000 and 24.5 days; public RPC cannot advance time. Deployed bytecode
   with `vm.roll/vm.warp` passes (EX54Live/EX54Route/EX54Fork); no live-state execution
   possible without waiting 24.5 days. Label: fork-verified only.
4. **Arbitrage/price risk is scenario-modeled, not live-observed market data.**
   Negative control uses an independent address funded with 18.95M SINGLE (`deal`) to
   normalize the pool price after the attacker buy (exactly the behavior of any holder
   selling into the +50% pump). It does not prove when/whether third parties will
   arbitrage, nor SINGLE's CEX/market price; fork-proven flows show the fork profit
   disappears and flips to −$151 on a 500 USDC spend. Blocker: off-chain order flow and
   future SINGLE price unknown.
5. **First-claim race with real existing stakers UNVERIFIED.** Existing stakers are not
   enumerated in the pool; math shows if existing 25.82M SINGLE stakers withdraw first at
   block 118,192,000 the pool is short by ~1.157M SINGLE (~$24.86 at spot) relative to
   attacker's full claim, so attacker's full `withdraw` reverts / partial recovery only.
   No live staker identity/automation checked. Blocker: off-chain staker behavior.
6. **CRO gas bridge and Crypto.com fallback fees are dynamic.** Relay 0.001 ETH→43.97 CRO
   quote captured at pin; actual fee varies with ETH/CRO price and relayer. Crypto.com App
   Bridge support/fees are from docs checked 2026-12-22; KYC/limits not tested. Symbiosis
   API returned 400 during check — quote UNVERIFIED.
7. **CCTP attestation time/fast availability dynamic.** Circle docs checked 2026-12-22:
   Standard free, Cronos source Fast N/A, ~13–19 min; actual attestation latency can vary.
   `receiveMessage` manual claim/liveness not executed.
8. **Dossier WOULD-BE profit mismatch reconciled but exact source of `$0.158` delta**
   from pin advance is arithmetic from pending formula; dossier's 746-spend path at old
   pin was not replayed at old block (we replayed current pin only). Dossier's old pin
   numbers were not independently re-executed at block 113298613 in this run.
9. **Dossier's global claim "only p40 has bonusEnd > pin and totalStaked > 0"** verified
   fresh for all 68 pools at pin 113361692; however pool list source was dossier recon
   files (`contracts_25.json`/`smartchef_state.json`), not independently re-enumerated
   from factory events. Blocker: not queried factory event logs; 68-pool state scan fresh
   at pin.
10. **Leveraged-farming core (Bank/Vault/Worker/WMasterChef) not re-fuzzed.** Dossier
    wave_12 logs show 1000-run/128-run fuzz clean; we did not rerun those fuzz suites.
    Blocker: time; only the SmartChef p40 bug is targeted here.
11. **EIP-1559 / app-side mempool behavior on Cronos** (v1.8) not tested for ordering;
    docs/PR confirm FIFO mempool + optional app-side mempool. BlockPi MEV protection and
    1inch Tx Gateway support claimed by vendor docs/search, not tested with credentials.
12. **`unsigned_tx.json` calldata** is an example bound to placeholder sender and fixed
    deadlines/amounts; must be regenerated for the user's address/nonce/deadline.
