# EX-426 — dossier vs live state reconciliation

Dossier pin 104,478,875; fresh pin **104,491,238** hash `0x931918bedc85d6d845d827a40346da9c2fe43d26abb8f9ef087d15031a730743` timestamp **1798676547 / 2026-12-31T00:22:27Z**; exploit block 104,382,153 (2026-12-29). CROWN sell fee 300,000 (30%), swapEnabled=false, buyFee 0.

| Item | Dossier | Live at fresh pin | Difference |
|---|---|---|---|
| CROWN totalSupply | 2,476,282.773613952 (2,476,282,773,613,952 raw) | 2,476,282,773,613,952 raw | match |
| E2 totalSupply / index / circulating / E3 balance | 2,013,350,098,187,258,871 raw / 402,670,019,637 / 1 raw / 2,013,350,098,187,258,870 raw | exact match | match |
| E3 CROWN balance / contractBalance | 14,769,082,148,791 raw | exact match | match |
| E3 epoch | number 5, distribute 14,769,082,148,790 raw, endTime 1,642,075,200 | number 5, distribute 14,769,082,148,790 raw, length 28,800, endTime 1,642,075,200 | match |
| DC nextEpochTime | 1,642,075,200 (after 5 × 28,800 advances) | 1,642,075,200 | match |
| T2 excessReserves / reserves | excess 1,006,291,530,644,453,171 raw; 1,008,781,461.242823407 CROWN V1 held | totalReserves 1,008,767,813,418,067,123 raw, totalDebt 0, excess 1,006,291,530,644,453,171 raw; CROWN V1 balance 1,008,781,461.242823407 | match (dossier CROWN V1 balance is 1,008,781,461.242823407; totalReserves 1,008,767,813.418067123) |
| CROWN/MIM pair | 6.635415356927275205 MIM / 39,593.953772795 CROWN | exact match | pair already drained by exploit |
| CROWN/WAVAX pair | ~0.002046 WAVAX | 4,502.931458405 CROWN / 0.0020459864531981 WAVAX | match |
| E1/S2B sibling | 25,774.27 CROWN in E1; 13,790.659 sCROWN circulating; DB rate 5000, nextEpochTime 1642017600 | E1 contractBalance 25,774,270,448,520 raw; S2B circulating 13,790,659,214,860 raw; DB info(0)=(5000, E1), nextEpochTime 1,642,017,600 | match |
| Historical exploit economics | net +0.107682383 AVAX (~$0.592 at $5.4994) after 0.0330516642 AVAX gas | receipt status 0x1, gasUsed 1,636,221, 47 logs; at live AVAX $5.623 historical net ≈$0.606 | match historically; not repeatable now |
| Verdict "executable_now" / "residual claims remain" | says residual 14,769 CROWN queued and repeated calls can mint | **WRONG for a fresh attacker**: stake() triggers rebase first; 14,769 CROWN goes to existing 1 wei circulating dust holder (index jumps 402.67e9→5.947e24); fresh 2-rebase attack nets $0.00059 pre-gas vs $0.223 gas. Max net now = $0 | dossier overstates current executability; only historical exploit was positive |
| Profit cap | CROWN/MIM ~6.635 MIM (~$0.10) | total observable exits $0.0991 < min gas $0.184 | net negative; $0 realizable |

All other live values match; the bug/state is real and was exploited at block 104,382,153, but no executable profit remains at current state.
