# EX-291 — Private mempool / ordering on PulseChain

- **No private mempool:** PulseChain (chain id 369) has **no Flashbots Protect, MEV Blocker,
  bloXroute Protect, Merkle/Titan relay, or documented sequencer private transaction endpoint**
  found. Transactions submitted to `https://rpc.pulsechain.com` or other public RPCs gossip on the
  public network.
- **Mitigation:** submit the two ordered txs (deploy `PulseJitAttacker`; pre-fund fee WATT and
  `attack`) through a direct RPC or own/validator node with no public announcement, tight timing
  near/after fee accrual, and the on-chain `MIN_REWARD` guard. The attack itself is a single atomic
  transaction (flash swap + stake + collect + claim + withdraw + repay all in `uniswapV2Call`);
  there is no partially-open position to sandwich. A copycat cannot insert itself mid-tx; it can
  only race to call `collect()` earlier in the same block/previous block.
- **Copycat / race analysis:** `collect()` is permissionless and any bot watching pending
  LQTYStaking gains or the public mempool could call `collect()` first. If it does and our attack
  lands afterwards, `claimAllRewards` yields ~0; `MIN_REWARD` reverts the whole transaction,
  including the flash swap, so we lose only gas (~$0.007, ~2.19M gas × 0.000625 PLS/gas ×
  $4.90e-6). Without that guard the attacker would lose the entire flash fee (~$11.60 at 90%
  borrow). Because `collect()` can be called by anyone at any time, there is no persistent
  exclusivity on accumulated fees; this is a material competition risk when pending is near the
  threshold.
- **Worst-case loss:** with guard, gas only (~$0.007) if the attack reverts; if the script's
  pre-funding tx (fee WATT transfer to attacker contract) lands but `attack` reverts, fee WATT
  remains in the attacker contract and can be recovered via `rescue(WATT, EOA)` (only recipient).
  No bridge is involved in the attack tx itself; onboarding bridge costs are sunk separately.
