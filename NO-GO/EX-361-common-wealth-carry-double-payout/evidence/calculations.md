# EX-361 calculations (pin Base 77062031)

- Fund USDC balance live: 140030.123129 USDC (dossier pin 141,217.693656; delta -1,187.570527 since pin; still >> 1,461.54 payout).
- Holder 0xA6e5... has ended stake 69,950.924 WLTH (value 456.849484 USDC, start 1759390805 + duration 36288000 = 1795678805 < block 1798602781), 4 tSPAX NFTs value 1,012 USDC.
- getAvailableFundsDetails(holder) before = 1,262.376219 USDC; userNextPayout=6; global nextPayoutToUnlock=8; carryCollected[4..7]=true, investorCount=281 each.
- Fork at fresh pin: discount 633 -> 1995 bps after holder unstake; avail 1,262.376219 -> 1,461.537160 USDC; withdraw delta 1,461.537160; extra 199.160941 USDC.
- Fresh attacker address: getAvailableFundsDetails=0; unstake reverts; withdraw reverts; past investment value at payout blocks=0; buying/transferring NFT 559 gives attacker current value 256 USDC but past value 0 and available 0.
- Unprivileged attacker realizable value = $0; min capital for holder = gas only (~$0.005-0.01); no flashloan/capital needed.
