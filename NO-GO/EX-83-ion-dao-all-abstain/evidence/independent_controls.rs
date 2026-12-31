use cosmwasm_std::{testing::mock_env, Decimal, Uint128};
use cw_utils::Expiration;

use crate::proposal::{BlockTime, Proposal, Votes};
use crate::threshold::Threshold;

const S: u128 = 1_722_266_657; // live STAKED_TOTAL at 2026-12-22
const XMIN: u128 = 738_114_282; // ceil(3*S/7)

fn mk(total_weight: u128, votes: Votes) -> Proposal {
    let env = mock_env();
    Proposal {
        status: cw3::Status::Open,
        msgs: vec![],
        submitted_at: BlockTime { height: env.block.height, time: env.block.time },
        deposit_ends_at: Expiration::AtHeight(env.block.height),
        vote_starts_at: BlockTime { height: env.block.height, time: env.block.time },
        vote_ends_at: Expiration::AtHeight(env.block.height),
        threshold: Threshold {
            threshold: Decimal::percent(50),
            quorum: Decimal::percent(30),
            veto_threshold: Decimal::percent(30),
        },
        total_weight: Uint128::new(total_weight),
        votes,
        total_deposit: Uint128::new(500_000),
        deposit_base_amount: Uint128::new(500_000),
        deposit_claimable: false,
        ..Default::default()
    }
}

#[test]
fn independent_boundary_and_negative_controls() {
    // Exact minimum: total_weight = S + XMIN
    let tw = S + XMIN;
    let abstain_only = mk(tw, Votes { yes: Uint128::zero(), no: Uint128::zero(), abstain: Uint128::new(XMIN), veto: Uint128::zero() });
    assert!(abstain_only.is_passed(), "exact-quorum abstain passes");

    // Below quorum by 1 uion -> fails
    let below = mk(tw, Votes { yes: Uint128::zero(), no: Uint128::zero(), abstain: Uint128::new(XMIN - 1), veto: Uint128::zero() });
    assert!(!below.is_passed(), "below-quorum abstain must fail");

    // One No vote (even 1 uion) makes opinions>0 and yes=0 -> fails
    let one_no = mk(tw, Votes { yes: Uint128::zero(), no: Uint128::new(1), abstain: Uint128::new(XMIN), veto: Uint128::zero() });
    assert!(!one_no.is_passed(), "one No vote must defeat all-abstain");

    // Veto at 30% of total_weight -> fails
    let veto = mk(tw, Votes { yes: Uint128::zero(), no: Uint128::zero(), abstain: Uint128::new(XMIN), veto: Uint128::new(738_114_282) });
    assert!(!veto.is_passed(), "30% veto must defeat");

    // Voting Yes with same exact quorum stake also passes (abstain bug is not needed for passage)
    let yes = mk(tw, Votes { yes: Uint128::new(XMIN), no: Uint128::zero(), abstain: Uint128::zero(), veto: Uint128::zero() });
    assert!(yes.is_passed(), "exact-quorum YES also passes");

    // YES fails if below quorum even with 100% yes
    let yes_below = mk(tw, Votes { yes: Uint128::new(XMIN - 1), no: Uint128::zero(), abstain: Uint128::zero(), veto: Uint128::zero() });
    assert!(!yes_below.is_passed());

    // One No <= X does not defeat YES
    let yes_one_no = mk(tw, Votes { yes: Uint128::new(XMIN), no: Uint128::new(1), abstain: Uint128::zero(), veto: Uint128::zero() });
    assert!(yes_one_no.is_passed(), "YES survives a small No vote");

    println!("CONTROLS_OK: exact XMIN={} quorum_need={} (tw={}); below=-1 fails; one_no fails; veto30 fails; yes_at_XMIN passes; yes_below fails; yes_one_no passes", XMIN, (3*tw + 9)/10, tw);
}
