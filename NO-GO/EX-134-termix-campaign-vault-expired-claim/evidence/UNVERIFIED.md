# UNVERIFIED items — EX-134 TermiX

1. **Historical CampaignFunded log discovery before dossier pin 74,115,000**: archive
   `eth_getLogs` on public BSC/Base RPCs requires a personal token (403); BlockScout API
   was Cloudflare-blocked; Etherscan V2 logs on Base returned "Free API access is not
   supported for this chain"; GoldRush returned credit limit 402; Dune not used. We
   re-verified the 5 known campaigns by direct `campaigns(bytes32)` calls and reconciled
   all events: vault USDC balance 310,000 raw = 3×100,000 committed expired slots +
   10,000 raw dust (campaign `0xe407` 1M reward already Released/paid and excluded).
   We also scanned all vault logs from pin 74,115,000 to fresh pin 74,757,991 in 10,000-
   block chunks via Tenderly public Base gateway: **0 logs** (no new campaigns or slot
   actions). Historical windows around the known claim/submit/release events were fetched
   and slotKeys recovered from transaction input. Any hypothetical pre-pin campaign with
   zero remaining vault balance cannot add extractable value.
2. **Robinhood Chain historical campaign enumeration**: RH RPC (`rpc.mainnet.chain.robinhood.com`,
   chain id 4663) verified fresh block 145,899,736: vault `0x437F...` has USDG balance 0,
   implementation slot `0x97d14D...`, same fee/staking/owner config; campaign state for
   the 5 known IDs is empty. Historical RH `eth_getLogs` over old ranges not scanned due
   public RPC limits; zero vault balance means no live value, so no impact.
3. **CCTP V2 MessageTransmitterV2 `0x81D40F21F12A8F0E3252Bccb954D722d4c464B64` code**: only
   TokenMessengerV2 `0x28b5...` code was read on Base; MessageTransmitter address taken
   from Circle docs. Exact CCTP fast-transfer fee quote not obtained; standard fee is
   documented 0, and even deBridge flat 0.001 ETH (~$1.537) exceeds fresh path gross $0.01,
   so NO-GO does not depend on it.
4. **Bound-provider ownership/keys**: provider addresses are EOAs (code size 0); whether
   the operators are active or will claim is UNVERIFIED. We do not hold their keys and
   cannot sign as them; broadcast script aborts if signer != provider. Also the two
   Claimed slots (`0x5661`, `0xcf68`) remain raceable/griefable via permissionless
   `reclaimAbandonedSlot` until the provider submits; we did not broadcast such tx (no
   gain to attacker; only brand benefits).
5. **Exact Base per-tx L1 data fee**: `GAS_ORACLE.l1BaseFee()` read = 107,941,894 wei
   (0.108 gwei); exact encoded-tx L1 blob/calldata fee not measured, but at this base fee
   it is <$0.0001 per tx and does not affect the negative economics ($0.01 reward vs
   $2.62 L2 gas all 1000 slots; bound path net still ~$0.29 for provider).
