# EX-361 UNVERIFIED items

1. **Whether the user/operator controls any qualifying investor address** (one of the 281 tSPAX payout snapshot holders, or another fund's qualifying holder with ended stake and unclaimed payout): keys are off-chain; default package/attacker wallet has none. If the operator does control such an account, holder path is fork-proven and yields 199.160941 USDC extra (one-time, not third-party extractable).
2. **Fast-bridge live quotes**: Relay 429, LiFi 403; canonical Base bridge contracts verified on-chain. Not material to NO-GO because unprivileged realizable value is $0.
3. **Full enumeration of every account across all 281 tSPAX payout investors**: not possible to prove none of 281 addresses is a public/unsecured account; on-chain code checks showed holder is EIP-7702 SMA7702 with validation. Any exploitable third-party account would require a separate private-key/authorization flaw, not evidenced.
4. **Archive RPC at dossier pin 76,397,479**: public RPC proof window limitation; live pin 77,062,031 state and fresh fork verified; impl codehash matches dossier-reported impl addresses.
