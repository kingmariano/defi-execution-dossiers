// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;
import {Test} from "forge-std/Test.sol";
import {console} from "forge-std/console.sol";

interface IERC20X { function balanceOf(address) external view returns (uint256); }
interface IAuction {
    function buy(address revenueReceiver, uint256 expectedEpochId, uint256 deadline, uint256 maximumPayment) external returns (uint256);
    function epochId() external view returns (uint256);
    function currentPrice() external view returns (uint256);
    function epochStartedAt() external view returns (uint256);
    function epochDuration() external view returns (uint256);
    function resonance() external view returns (address);
}
interface IResonance {
    function earnedRevenue(address strategy) external view returns (uint256);
    function remainingRevenue() external view returns (uint256);
}

contract GlazeForkTest is Test {
    address constant USDG = 0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168;
    address constant RES35 = 0x2e501353E21fd7C11aa6bF07ab18f9d7D3c94a99;
    address constant AUCT_FE44 = 0xFe44bCdC2391aa76d5d942b763C009269846F8fe;
    address constant AUCT_NEG = 0xFc9C682B41dFFD96533a9e93aa1093e4eCd8b89B;
    uint256 constant ZERO_NEG = 1797924169;
    address attacker = address(0xA11CE);

    address[] auctions;
    uint256[] zeroAts;

    function setUp() public {
        vm.createSelectFork("https://rpc.mainnet.chain.robinhood.com", 143745762);
        vm.deal(attacker, 1 ether);
        _load();
    }

    function _load() internal {
        address[146] memory a = [
        0x1B8F6dA504DB57C7387644F240b0D14Bf2a2aC82,
        0xcc5c1AEbBbcA9304689AEeC153A2C0C660B463a7,
        0x5d2f0C37A2833E76582Eda9FaB76562230594DC8,
        0x6B145f4c2F446A5F1916A798Aa5E78166856AC49,
        0x762b87F31f6511576229aeE948E1EF43c9eA36D0,
        0xF3723a426B93C84A1Ad97bdf27A801A5F095E101,
        0x44f2feF11725F5f3C7d4A8849d53b88213fd5d1c,
        0xb8C103c3c555fe308801D0580693fB5526Ec1c1e,
        0x3Ef2E288b132e28420129DDA17d7a5860153e03B,
        0xe6A3DABc9757dB31e767eed370Cb8AEA4888a506,
        0xb5C5cD09c977eCa404DE2F7339a03777755bb00A,
        0xB01775a1013D8adD7ce978FAbE8D7B0cf8C6010f,
        0xC913cD6cc585100B09078aF2a5EFD93A165457f5,
        0x9D494897ca245dD79AD57F4E80242c42621De03E,
        0x3ae44FCDcD1cFdE64245ad9901f74Ec5af747Df7,
        0x450D9643dc58959D865E0184Ae347b238e071ce2,
        0x7E7a67562c88F0a39b922bA27Bd395C8B5892bf6,
        0xa0e16c1b14E63232B26cfaA0132aF624c35C61Ef,
        0x5d6Ff0c3Da109b1fbc84FE72f7d9B4299B8D04cD,
        0xfe96b2a286Cd788f83943E7b25b074786edDA655,
        0x024c2FFEE0CFC6b3e428dbD40625516E515dc679,
        0x0E7C2eBBd584D163877CaCcA420aE144DA8124b9,
        0x428366F98384D3B13fCAbF3AC95218AA36808F81,
        0xa2c704ef29200e99902d664246dcC9f735E4094f,
        0xd9ca0924e7b45c2E725B6D6138F343E40cD63CA6,
        0x62653703aEfcfD01267053361022764D0D31aDaF,
        0x125fae7aB60BF2CeE9298e0e4644c28CecD3D90F,
        0xf13761E457C2D553ADFd1c612d707fa400742F1E,
        0xA3CD9e2B3261386F4758aB117945cc0786b8B00b,
        0x87Ce19fEe1a41d03206032f2E2ae3EF4bCbc606E,
        0x49705A020627ba242D782bd0466a64b8Aea71D63,
        0x29FBd5ef25e5B387d8266D6CEA6D27D8E22FB3D7,
        0x332F2A6Cd43d9685e3Cc86A2EB07A209126d72EC,
        0x67202EfA2012C8F0b00301f11c18CCa31E46d676,
        0xE892710c59b057130036070B36bd4a2912aCBc0b,
        0x7c3Bf189dde4FF8C20961272186264cBF395c492,
        0xdFD74B7Dd717F05D2AE27E4b9e20a9Ce3CC32f96,
        0x801B64971EC8eC7bc37295eebadd1e0169037eb6,
        0xb70D5517BF5551f1dcD62982e1cDE568b370C8a6,
        0x61BF6912FCd6De4C6C40238C966619b8Af2683A4,
        0x83b19969777eDd940F59C331C389275Cf74bF885,
        0x31F6EBea91E2F0B4FdFf7736306d4536a3790a90,
        0xAE6B5504066144E3D1BE2313926d524574199355,
        0xE1d0FaDF224157ba798f327c425EA85F2D8a6596,
        0xC85e6ac5fdd28384a136C38D3986E1234aF934ca,
        0x21c1dFe75c88117aFF33bcD39ACa84a0141b448e,
        0xB0469de20DD887F1c986C5CFAfaE26496B4b9b16,
        0xC411BfC737465A13c43A220c3E17d008e067413c,
        0xcA081d227FF3db6BB1359FD37FeD81A08939C5c0,
        0x9B2CCA33723C12f76a31Ac38eDFC1C53FaE86FA0,
        0x2aDC3CABB93807f41275c6e0520f506209998374,
        0x5b67c14502DE9b1BA60fa3cbccAe14BA38c031E4,
        0x5D1F15E90f2620fB0f5F176d0e0E6e824262260b,
        0x922E0a714dd2815AD8Cb883A5522a024D4e8c3a7,
        0x93b7d4eA9880cC4F6a69b3200D186eB59b746bb1,
        0xBa0F1BA192DF49c0321d4218fe013d8861399d13,
        0xdDFEe774C7824b9359B764d19039FcB0c356dcD9,
        0xEd03f268692D89B8BcF21dDc8aA0c793244e4d46,
        0x87E82FDBd53fEEC1968a72ddC812E33c641E9a28,
        0xD9c19170b9616F901a17a0FD2B516F923D8b773c,
        0x308C05d05d037703AE77E0AfE99156C0704B63AD,
        0xcFF850ACeA114bfD8413BF5014808111e3a97fe7,
        0x2218a55bCf1A50897aD05E9f40e1d1482d391D0C,
        0x87f8Bc50Ddb9cA3C152cec004739e1Db6569f134,
        0xf45D598ebfeB619d40d63eE831f9814e1BFE1d73,
        0x70edE1ee454C4CFCB86870a030CaC3c7044f227f,
        0xDA3a41D0C86507bEF4224eF4A594df3c592685D1,
        0x42CAF87a547702C14bAc36b1c9209C46204a9d2e,
        0x85F6a643F645720d0F2F6538B1C188473D82D253,
        0xd5495E5ceeE176E9200D7504bd1aF9245b79096C,
        0x5B7818d3991040002A571368C4EC24E32fB8083B,
        0xb9f190bcA914E8E02C507F2F3a9771251b56A14e,
        0xa609e9dE3dA8dAAcb999D74E08F883cbD30B3a85,
        0xfC5C9A23150e705e2D928c3E8339E7A4B0335BA8,
        0x2bc00e420325d56FE1013aa67Ef37335e40d2a97,
        0xB2Db1Eb82F9d82BCd21eBfD1435a3AcbDdAc0c4d,
        0x80C04B4593F2d02214123869c5B72e03d224C9a8,
        0x5f0065B5B9580EF5c6311F172b25173Ac581205d,
        0x65111231A9FF351b4938fB8CdA4D90e35E11efF8,
        0x58f127A28C4a88a06bA01F375482AeBEAB21F9E0,
        0x1Eb4455fD09bB5Ba1A4BECCfD6EB3dC66F9D855b,
        0x2871c3b1551373fa0Ce95B8AEa4E7e548632cb32,
        0x3dAAEc55e6b6868A25FC275e4444C0d1648061fF,
        0x4D81f68E0645eD1EbE5880052bdaa6c8Cc07E4b2,
        0xD52C52900174f8558D48C224b91F09EF5De82A0a,
        0xD8bF91593F22Bd2599953D8E254610c9B4170a11,
        0xe8bB07F94C27fccf442210D5AeA0198649360BAb,
        0x1D94561D28e56595f3444152f1F8cC3616b3c463,
        0x78040F487C17F07BF03620156993bFAe31758C45,
        0xcA74F4F2D6c834124148bC0141A7ede0B4cF22B7,
        0x0CfCeE11d57cad661AF5A4c1Da1764Cb2774eaaD,
        0x47c8f7f19c5831a2eeb93d78c980AfB80C263fc1,
        0x59D7bfD43428335B71a7Ef7A6b495A9029193ba2,
        0xa83398bca07aA28b4dC353aFDD7Ca82e9021ccDF,
        0x946487A16B3b1711409f99c14c4047305Be19592,
        0xB619791D5f03dE62170510a0FB9134ac92c8beE5,
        0x2f62c385CDdFcB6F2C3986306463Cd1e550Aa0C9,
        0xF85D02Be58C5aEC18005953D84D3c32Cfe27196D,
        0x30D4B1311b54F8f0AC27db7A8065d698c4A29525,
        0x812269F290Abb4C395CcA611f542640A14FC3a73,
        0xFcEaE760a8EF6E810e0F7534633EEA90843937Cf,
        0x61F8649050E39ACBc944D9037d711ce80f67091f,
        0x278BbfFfd4aCBdA2822188a747A4866A06785Eb1,
        0x5E3c2c8d15a1e42973d53aCd676799759Eea109f,
        0x8A2836264413Bd3325Aec899e4161e53dF6bdb6C,
        0x9BCA1CFe51a9cdaeA1Cf05AaD60Fdf87eCa64Aee,
        0x43D5beECc57b37Ab4e28f92c04eD75c07135C005,
        0x5094bA9ab6C1b605597e1A4dE6F02F90bbb188f8,
        0xBE5923c45B462Eb89877671861a9AA4eb2188214,
        0x2752388a764f03e3cAFD602589A194b23b18473C,
        0x9bEBbbbF920cAcbf577Af88a1b4d6DBd702056F3,
        0xEB8a10441A3a17B747b87423b466047ef25587FD,
        0x110153809997DeB3e5a0b2A3e18ec9985D613922,
        0x6d9e62986CD4426adccA9aBeC7425FA7c3BcbC0E,
        0x91c5a1Cd47DdF84470629FCF8acede1Fc96de279,
        0x5285a7b79Ee3D02840a1B090802cc038Ef0C8EB8,
        0x7dB34a76d7041356dC77A83463d21D473E9f13eA,
        0x72073A476515896Fba801e76047917204aDA92aF,
        0x83c6aE6b8722434cFDde8489207cE37529aCE8B0,
        0xc24697237996453Ad9c2ad90099861ACb857FB03,
        0x47099818B82AAcA84ea3a4b0c22bB9dEcDfAA32a,
        0xFc9C682B41dFFD96533a9e93aa1093e4eCd8b89B,
        0x4e82Dcce74cD20Bc073Ddf841dC39598B6967db5,
        0xF1eBCe62d1089de3EF2B489ee8736B28BaB943EA,
        0x1920ec47f5978034d4703d892F590d0b14e0Ef8d,
        0xd9BBf608A448Cd0a11A026C4858D65C27Fa339Fe,
        0x9cE76bf30a61884dE251C36d828329fef07c6A07,
        0x2528363Bb050983a334Be00905C8315CafDefBC5,
        0x0Eb26ff5Ff1D22f5FAB8bD0F61968a2aDAb3875a,
        0x980ccc94df84F1E04346f259970ed8875Fa3c575,
        0xc6c9E452dA9CEAf9C262eEa744261625B7A7A45c,
        0x873Ad307C19513681020B57F161ec7299F3b2913,
        0x10364561a4E54962A1a6dAeDf37B4Cb8EcdfEcb1,
        0x1fb3A9780a24c631787311ca52ec9cF5014fddb1,
        0xAF7bAFE1B42EE84A9098175470235A905e122b59,
        0x03889b4c8BA1a414e7469178f3CB88ff4F4019A1,
        0x9e578BC7AF71CC542350cc57e0B633ed42B2EeD2,
        0x5dd6666bD7adDa5FD265Ab9667E4d7AE8C235Ffa,
        0xdad0d89Ba590a803670d76Bb4eDE31ea937A1dAd,
        0xC645169A52948ec953d48034923A1334674C6362,
        0x07ce0B01318135464CFcAeb109770eBC056098Ff,
        0x40dC6Bf636d74d98cC5B3B7669e1B3c8E25D19e8,
        0x1aDb9c6ACf30a419a63026d0f1d88D34c56EB932,
        0x89074599e56De1708873a195b893fce2E071233A,
        0xFe44bCdC2391aa76d5d942b763C009269846F8fe,
        0xF6095a4632b26cCFDc0e7c95Ee48c62069F28725
        ];
        uint256[146] memory z = [
        uint256(1793732282),
        uint256(1793732286),
        uint256(1793732608),
        uint256(1793732608),
        uint256(1793732608),
        uint256(1793732608),
        uint256(1793733097),
        uint256(1793733279),
        uint256(1793733321),
        uint256(1793734532),
        uint256(1793734963),
        uint256(1793735955),
        uint256(1793735955),
        uint256(1793742687),
        uint256(1793763960),
        uint256(1793763960),
        uint256(1793763960),
        uint256(1793763960),
        uint256(1793846274),
        uint256(1793846274),
        uint256(1793866957),
        uint256(1793866957),
        uint256(1793866957),
        uint256(1793866957),
        uint256(1793866957),
        uint256(1793907595),
        uint256(1793907707),
        uint256(1793954202),
        uint256(1793954222),
        uint256(1793954244),
        uint256(1794126980),
        uint256(1794164716),
        uint256(1794164716),
        uint256(1794164716),
        uint256(1794164716),
        uint256(1794165431),
        uint256(1794167736),
        uint256(1794869073),
        uint256(1795076825),
        uint256(1795097039),
        uint256(1795097342),
        uint256(1795097614),
        uint256(1795150966),
        uint256(1795150999),
        uint256(1795153479),
        uint256(1795518250),
        uint256(1795807839),
        uint256(1795828104),
        uint256(1796082533),
        uint256(1796082584),
        uint256(1796195482),
        uint256(1796762211),
        uint256(1796762211),
        uint256(1796762211),
        uint256(1796762211),
        uint256(1796762211),
        uint256(1796762211),
        uint256(1796762211),
        uint256(1796883828),
        uint256(1796883833),
        uint256(1796883836),
        uint256(1797226048),
        uint256(1797230018),
        uint256(1797230333),
        uint256(1797231560),
        uint256(1797239237),
        uint256(1797239600),
        uint256(1797240458),
        uint256(1797241308),
        uint256(1797245494),
        uint256(1797246267),
        uint256(1797247305),
        uint256(1797247675),
        uint256(1797247799),
        uint256(1797248371),
        uint256(1797249759),
        uint256(1797249795),
        uint256(1797251423),
        uint256(1797251739),
        uint256(1797253777),
        uint256(1797253819),
        uint256(1797256006),
        uint256(1797265609),
        uint256(1797265700),
        uint256(1797266911),
        uint256(1797273057),
        uint256(1797273512),
        uint256(1797281848),
        uint256(1797286532),
        uint256(1797293766),
        uint256(1797296325),
        uint256(1797297990),
        uint256(1797298817),
        uint256(1797301790),
        uint256(1797302656),
        uint256(1797303852),
        uint256(1797314936),
        uint256(1797327857),
        uint256(1797334577),
        uint256(1797334577),
        uint256(1797408508),
        uint256(1797408534),
        uint256(1797477015),
        uint256(1797477015),
        uint256(1797477015),
        uint256(1797477015),
        uint256(1797477516),
        uint256(1797477516),
        uint256(1797477516),
        uint256(1797477798),
        uint256(1797477798),
        uint256(1797477798),
        uint256(1797478076),
        uint256(1797478076),
        uint256(1797478076),
        uint256(1797480877),
        uint256(1797480877),
        uint256(1797481312),
        uint256(1797481312),
        uint256(1797874663),
        uint256(1797874702),
        uint256(1797924169),
        uint256(1797926712),
        uint256(1797931078),
        uint256(1797935799),
        uint256(1797937116),
        uint256(1797938404),
        uint256(1797942338),
        uint256(1797942872),
        uint256(1797943215),
        uint256(1797943990),
        uint256(1797944170),
        uint256(1797956315),
        uint256(1797973373),
        uint256(1797974569),
        uint256(1797975086),
        uint256(1797976109),
        uint256(1797976637),
        uint256(1797980353),
        uint256(1797981355),
        uint256(1797981451),
        uint256(1797984880),
        uint256(1797985886),
        uint256(1797986299),
        uint256(1797986659),
        uint256(1798033035)
        ];
        for (uint256 i; i < 146; i++) {
            auctions.push(a[i]);
            zeroAts.push(z[i]);
        }
    }

    function test_vesting() public {
        console.log("t0 timestamp", block.timestamp);
        console.log("res35 remaining", IResonance(RES35).remainingRevenue());
        console.log("res35 earned fe44", IResonance(RES35).earnedRevenue(AUCT_FE44));
        uint256[5] memory deltas = [uint256(1 days), 6 days, 1 days, 30 days, 366 days];
        for (uint256 i; i < deltas.length; i++) {
            vm.warp(block.timestamp + deltas[i]);
            console.log("after warp", block.timestamp);
            console.log("res35 remaining", IResonance(RES35).remainingRevenue());
            console.log("res35 earned fe44", IResonance(RES35).earnedRevenue(AUCT_FE44));
        }
    }

    function test_negative_controls() public {
        IAuction a = IAuction(AUCT_NEG);
        uint256 zeroAt = a.epochStartedAt() + a.epochDuration();
        require(zeroAt == ZERO_NEG, "zeroAt changed");
        require(block.timestamp < zeroAt, "already zero");
        console.log("neg control pre-zero price", a.currentPrice());
        uint256 beforePre = IERC20X(USDG).balanceOf(attacker);
        (bool okPre, bytes memory retPre) = address(a).call(abi.encodeWithSignature("buy(address,uint256,uint256,uint256)", attacker, a.epochId(), block.timestamp, 0));
        console.log("pre-zero call ok", okPre, "got USDG", IERC20X(USDG).balanceOf(attacker) - beforePre);
        require(!okPre, "pre-zero maxPayment=0 buy must revert");
        retPre;
        vm.warp(zeroAt);
        uint256 beforeBal = IERC20X(USDG).balanceOf(attacker);
        vm.prank(attacker);
        uint256 paid = a.buy(attacker, a.epochId(), block.timestamp, 0);
        uint256 got = IERC20X(USDG).balanceOf(attacker) - beforeBal;
        console.log("neg control at zero paid", paid, "got USDG", got);
        require(paid == 0 && got > 0, "zero buy failed");
        uint256 before2 = IERC20X(USDG).balanceOf(attacker);
        (bool ok2, bytes memory ret2) = address(a).call(abi.encodeWithSignature("buy(address,uint256,uint256,uint256)", attacker, a.epochId(), block.timestamp, 0));
        uint256 got2 = IERC20X(USDG).balanceOf(attacker) - before2;
        console.log("neg control second buy same block ok", ok2, "got USDG", got2);
        require(!ok2 && got2 == 0, "second zero buy must revert and drain nothing");
        ret2;
    }

    function test_next_zero_sweep() public {
        uint256 total;
        uint256 count;
        for (uint256 i; i < auctions.length; i++) {
            if (zeroAts[i] > block.timestamp) vm.warp(zeroAts[i]);
            IAuction a = IAuction(auctions[i]);
            uint256 beforeBal = IERC20X(USDG).balanceOf(attacker);
            uint256 eid = a.epochId();
            vm.prank(attacker);
            try a.buy(attacker, eid, block.timestamp, 0) returns (uint256 paid) {
                uint256 got = IERC20X(USDG).balanceOf(attacker) - beforeBal;
                if (got > 0) {
                    total += got;
                    count++;
                    console.log("i", i, "got", got);
                    console.log("auction", auctions[i]);
                }
            } catch {}
        }
        console.log("NEXT ZERO SWEEP total USDG raw", total);
        console.log("count", count, "final t", block.timestamp);
    }

    function test_full_vest_sweep() public {
        vm.warp(block.timestamp + 366 days);
        uint256 total;
        uint256 count;
        for (uint256 i; i < auctions.length; i++) {
            IAuction a = IAuction(auctions[i]);
            uint256 beforeBal = IERC20X(USDG).balanceOf(attacker);
            uint256 eid = a.epochId();
            vm.prank(attacker);
            try a.buy(attacker, eid, block.timestamp, 0) returns (uint256 paid) {
                uint256 got = IERC20X(USDG).balanceOf(attacker) - beforeBal;
                if (got > 0) {
                    total += got;
                    count++;
                    console.log("full got", got);
                }
            } catch {}
        }
        console.log("FULL VEST SWEEP total USDG raw", total);
        console.log("count", count, "final t", block.timestamp);
    }
}
