// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import "forge-std/Test.sol";

interface IRarity {
    function summon(uint256 _class) external payable;
    function next_summoner() external view returns (uint256);
    function ownerOf(uint256 tokenId) external view returns (address);
}
interface IACDice {
    function roll(uint8 roleIndex, uint tokenId, uint expect, uint amount) external returns (uint, bool);
    function copper() external view returns (address);
    function NPC() external view returns (uint);
    function NPCRole() external view returns (uint8);
    function base() external view returns (uint);
}
interface IAssetBoxCopper {
    function getbalance(uint8 roleIndex, uint tokenId) external view returns (uint);
    function getRole(uint8 index) external view returns (address);
    function totalSupply() external view returns (uint);
}
interface IMeatNPC {
    function claim(uint8 roleIndex, uint tokenId, uint amount) external;
}
interface ICopperNPC {
    function ratio() external view returns (uint);
    function assetBox() external view returns (address);
    function token() external view returns (address);
    function totalSupply() external view returns (uint);
}

contract ACDiceFreshTest is Test {
    address constant RARITY   = 0xce761D788DF608BD21bdd59d6f4B54b2e27F25Bb;
    address constant ACDICE   = 0xf2B9729d9a8D833bEF161D3550EFEFD496f256E2;
    address constant COPPER   = 0x53d55024E171d4e80a319e237DBfd26041B86873;
    address constant MEAT     = 0x9F0D3E73f3b5265ea8c1DB7F2D59883062d463ad;
    address constant MEAT_NPC = 0x9C5FC9e2016bFFA00DcE7F40eB0aa475238A39Ce;
    address constant COPPER_NPC = 0x6b5C0412CF82Cc26F9Ef7349E6f3c950314a80ad;
    address constant ATTACKER = address(uint160(0xA11CE));
    receive() external payable {}

    function setUp() public {
        vm.createSelectFork(vm.envOr("FANTOM_RPC", string("https://rpcapi.fantom.network")), vm.envOr("FORK_BLOCK", uint256(124561067)));
    }

    function test_fresh_pin_win_and_meat() public {
        uint256 npcBefore = IAssetBoxCopper(COPPER).getbalance(3, 0);
        uint256 flag = uint256(vm.load(ACDICE, bytes32(uint256(0))));
        uint256 prevHash = uint256(blockhash(block.number - 1));
        uint256 rand = uint256(keccak256(abi.encodePacked(prevHash, flag + 1))) % 100;
        emit log_named_uint("fork_block", block.number);
        emit log_named_uint("fork_timestamp", block.timestamp);
        emit log_named_uint("npc_before", npcBefore);
        emit log_named_uint("flag_before", flag);
        emit log_named_uint("prev_hash_low", prevHash & 0xffffffff);
        emit log_named_uint("random", rand);
        require(rand <= 94, "rand not winnable");
        uint256 expect = rand < 3 ? 3 : rand + 1;
        uint256 amount = 32768;
        uint256 odds = 98 * 10000 / expect - 10000;
        uint256 win = odds * amount / 10000;
        uint256 fee = win * 10 / 100;
        uint256 gain = win - fee;
        emit log_named_uint("expect", expect);
        emit log_named_uint("expected_gain", gain);
        uint256 nextBefore = IRarity(RARITY).next_summoner();
        vm.prank(ATTACKER);
        IRarity(RARITY).summon(1);
        uint256 tokenId = nextBefore;
        require(IRarity(RARITY).ownerOf(tokenId) == ATTACKER, "owner");
        uint256 cBefore = IAssetBoxCopper(COPPER).getbalance(1, tokenId);
        vm.prank(ATTACKER);
        (uint256 random, bool result) = IACDice(ACDICE).roll(1, tokenId, expect, amount);
        require(result, "must win");
        uint256 cAfter = IAssetBoxCopper(COPPER).getbalance(1, tokenId);
        uint256 npcAfter = IAssetBoxCopper(COPPER).getbalance(3, 0);
        emit log_named_uint("random_returned", random);
        emit log_named_uint("attacker_copper_gain", cAfter - cBefore);
        emit log_named_uint("npc_after", npcAfter);
        emit log_named_uint("copper_total_supply", IAssetBoxCopper(COPPER).totalSupply());
        assertEq(cAfter - cBefore, gain);
        assertEq(npcBefore - npcAfter, gain);
        // convert 100 Copper -> 100 Meat? MeatNPC ratio 12 means burns 1200 Copper for 100 Meat?
        uint256 meatBefore = IAssetBoxCopper(MEAT).getbalance(1, tokenId);
        vm.prank(ATTACKER);
        IMeatNPC(MEAT_NPC).claim(1, tokenId, 100); // burns 100*12=1200 Copper, mints 100 Meat
        uint256 meatAfter = IAssetBoxCopper(MEAT).getbalance(1, tokenId);
        emit log_named_uint("meat_minted_for_1200_copper", meatAfter - meatBefore);
        emit log_named_uint("copper_after_meat_conversion", IAssetBoxCopper(COPPER).getbalance(1, tokenId));
        emit log_named_uint("copper_npc_ratio", ICopperNPC(COPPER_NPC).ratio());
        emit log_named_uint("copper_npc_total_sold", ICopperNPC(COPPER_NPC).totalSupply());
    }

    function test_loss_reverts_at_zero_balance() public {
        uint256 tokenId = IRarity(RARITY).next_summoner();
        vm.prank(ATTACKER);
        IRarity(RARITY).summon(1);
        uint256 flag = uint256(vm.load(ACDICE, bytes32(uint256(0))));
        uint256 rand = uint256(keccak256(abi.encodePacked(uint256(blockhash(block.number - 1)), flag + 1))) % 100;
        // pick an expect that loses if rand >=3; if rand<3, use expect=3 which wins; pick expect=3 and test condition
        uint256 expect = 3;
        if (rand < expect) {
            // choose expect lower? min 3; force loss using top expect 95? win if rand<95; no losing expect if rand<3 -> skip
            emit log_string("rand<3 no losing expect available at this block; rolling winning");
        }
        emit log_named_uint("random", rand);
        vm.prank(ATTACKER);
        if (rand >= expect) {
            vm.expectRevert();
            IACDice(ACDICE).roll(1, tokenId, expect, 32768);
        } else {
            (uint256 r, bool res) = IACDice(ACDICE).roll(1, tokenId, expect, 32768);
            emit log_named_uint("win_when_rand_lt_3", r);
            require(res, "win");
        }
        emit log_named_uint("npc_still", IAssetBoxCopper(COPPER).getbalance(3, 0));
    }

    function test_can_attempt_second_roll_after_win() public {
        uint256 npcBefore = IAssetBoxCopper(COPPER).getbalance(3, 0);
        uint256 flag = uint256(vm.load(ACDICE, bytes32(uint256(0))));
        uint256 prevHash = uint256(blockhash(block.number - 1));
        uint256 rand = uint256(keccak256(abi.encodePacked(prevHash, flag + 1))) % 100;
        require(rand <= 94, "rand not winnable");
        uint256 expect = rand < 3 ? 3 : rand + 1;
        uint256 token1 = IRarity(RARITY).next_summoner();
        vm.prank(ATTACKER);
        IRarity(RARITY).summon(1);
        vm.prank(ATTACKER);
        IACDice(ACDICE).roll(1, token1, expect, 32768);
        uint256 npcAfter1 = IAssetBoxCopper(COPPER).getbalance(3, 0);
        emit log_named_uint("npc_after_first", npcAfter1);
        // second roll in same block: flag is now flag+1; random2 uses flag+2
        uint256 rand2 = uint256(keccak256(abi.encodePacked(prevHash, flag + 2))) % 100;
        emit log_named_uint("random2", rand2);
        if (rand2 <= 94) {
            uint256 expect2 = rand2 < 3 ? 3 : rand2 + 1;
            uint256 odds2 = 98 * 10000 / expect2 - 10000;
            uint256 maxAmt = 32768;
            uint256 gain2 = (odds2 * maxAmt / 10000) * 90 / 100;
            while (gain2 > npcAfter1 && maxAmt > 1024) { maxAmt -= 1024; gain2 = (odds2 * maxAmt / 10000) * 90 / 100; }
            uint256 token2 = IRarity(RARITY).next_summoner();
            vm.prank(ATTACKER);
            IRarity(RARITY).summon(1);
            vm.prank(ATTACKER);
            IACDice(ACDICE).roll(1, token2, expect2, maxAmt);
            emit log_named_uint("second_gain", gain2);
            emit log_named_uint("npc_after_second", IAssetBoxCopper(COPPER).getbalance(3, 0));
        } else {
            emit log_string("second roll random>=95; would revert loss with zero balance");
        }
    }
}
