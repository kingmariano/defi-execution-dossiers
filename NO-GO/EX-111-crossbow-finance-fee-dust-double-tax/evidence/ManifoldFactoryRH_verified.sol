// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import { Ownable } from "@openzeppelin/contracts/access/Ownable.sol";
import { Ownable2Step } from "@openzeppelin/contracts/access/Ownable2Step.sol";
import { ReentrancyGuard } from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import { Clones } from "@openzeppelin/contracts/proxy/Clones.sol";
import { IManifoldFactory3 } from "../v7s3/interfaces/IV7S3Support.sol";
import { FAMILY_UNIV3 } from "../v7s3/interfaces/IManifoldEngine3.sol";
import { IChainlinkFeedMin } from "./interfaces/IV7RHSupport.sol";
import { FeedRow, IFeedRegistry } from "./interfaces/IFeedRegistry.sol";

interface IManifoldCoreWire {
    function initialize(address owner_) external;

    function setEngine(uint16 family, address engine) external;

    function setLens(uint16 family, address lens) external;

    function transferOwnership(address newOwner) external;
}

interface IManifoldCoreGen {
    function factory() external view returns (address);

    function owner() external view returns (address);

    function defaultRewardToken() external view returns (address);

    function cowSettlement() external view returns (address);

    function perfFeeBps() external view returns (uint16);
}

contract ManifoldFactoryRH is Ownable2Step, ReentrancyGuard, IManifoldFactory3, IFeedRegistry {

    struct Generation {
        address implementation;
        bytes32 implementationCodehash;
        address defaultRewardToken;
        address cowSettlement;
        uint16 perfFeeBps;
        uint16 secondLegBps;
        bool active;
    }

    struct ModulePlan {
        uint16 family;
        bytes engineInitcode;
        bytes lensInitcode;
    }

    address public treasury;

    mapping(bytes32 => bool) public moduleAllowed;

    mapping(bytes32 => uint16) public engineFamily;

    mapping(bytes32 => uint16) public lensFamily;

    uint256 public generationCount;
    mapping(uint256 => Generation) public generations;

    mapping(address => bool) public isVault;
    mapping(bytes32 => address) public vaultBySalt;

    mapping(address => FeedRow) public feedRegistry;
    address[] public registryTokens;
    mapping(address => bool) private _listed;
    uint256 public feedRegistryVersion;

    event GenerationRegistered(
        uint256 indexed genId,
        address implementation,
        bytes32 implementationCodehash,
        address defaultRewardToken,
        address cowSettlement,
        uint16 perfFeeBps,
        uint16 secondLegBps
    );
    event GenerationActiveSet(uint256 indexed genId, bool active);
    event EngineAllowed(uint16 indexed family, bytes32 indexed codeHash);
    event LensAllowed(uint16 indexed family, bytes32 indexed codeHash);
    event ModuleRevoked(bytes32 indexed codeHash);
    event TreasurySet(address indexed oldTreasury, address indexed newTreasury);
    event VaultDeployed(address indexed core, address indexed vaultOwner, uint256 indexed genId, bytes32 salt);
    event ModulesWired(address indexed core, uint16 indexed family, address engine, address lens);

    event FeedRegistrySet(address indexed token, address feed, uint32 staleAfter, uint8 tokDec, uint256 version);

    error ZeroAddress();
    error ZeroHash();
    error InvalidFamily();
    error HashBoundElsewhere();
    error UnknownGeneration();
    error GenerationInactive();
    error ImplementationNoCode();
    error ImplementationForeign();
    error ImplementationCodehash();
    error ImplementationOwner();
    error DeployFailed();
    error ModuleNotAllowed();
    error Unauthorized();
    error BadDecimals();

    constructor(address _owner, address _treasury) Ownable(_owner) {
        if (_treasury == address(0)) revert ZeroAddress();
        treasury = _treasury;
        emit TreasurySet(address(0), _treasury);
    }

    function renounceOwnership() public view override onlyOwner {
        revert Unauthorized();
    }

    function registerGeneration(address implementation, bytes32 expectedCodehash)
        external
        onlyOwner
        returns (uint256 genId)
    {
        if (implementation == address(0)) revert ZeroAddress();
        if (expectedCodehash == bytes32(0)) revert ZeroHash();
        if (implementation.code.length == 0) revert ImplementationNoCode();

        if (implementation.codehash != expectedCodehash) revert ImplementationCodehash();

        if (isVault[implementation]) revert ImplementationForeign();
        IManifoldCoreGen impl = IManifoldCoreGen(implementation);
        if (impl.factory() != address(this)) revert ImplementationForeign();

        if (impl.owner() != address(this)) revert ImplementationOwner();
        address defaultRewardToken = impl.defaultRewardToken();
        address cowSettlement = impl.cowSettlement();
        uint16 perfFeeBps = impl.perfFeeBps();
        genId = generationCount++;
        generations[genId] =
            Generation(implementation, expectedCodehash, defaultRewardToken, cowSettlement, perfFeeBps, 0, true);
        emit GenerationRegistered(
            genId, implementation, expectedCodehash, defaultRewardToken, cowSettlement, perfFeeBps, 0
        );
    }

    function setGenerationActive(uint256 genId, bool active) external onlyOwner {
        if (genId >= generationCount) revert UnknownGeneration();
        generations[genId].active = active;
        emit GenerationActiveSet(genId, active);
    }

    function allowEngine(uint16 family, bytes32 codeHash) external onlyOwner {
        if (family == 0) revert InvalidFamily();
        if (codeHash == bytes32(0)) revert ZeroHash();
        if (lensFamily[codeHash] != 0) revert HashBoundElsewhere();
        engineFamily[codeHash] = family;
        moduleAllowed[codeHash] = true;
        emit EngineAllowed(family, codeHash);
    }

    function allowLens(uint16 family, bytes32 codeHash) external onlyOwner {
        if (family == 0 || family == FAMILY_UNIV3) revert InvalidFamily();
        if (codeHash == bytes32(0)) revert ZeroHash();
        if (engineFamily[codeHash] != 0) revert HashBoundElsewhere();
        lensFamily[codeHash] = family;
        moduleAllowed[codeHash] = true;
        emit LensAllowed(family, codeHash);
    }

    function revokeModule(bytes32 codeHash) external onlyOwner {
        moduleAllowed[codeHash] = false;
        emit ModuleRevoked(codeHash);
    }

    function setTreasury(address _treasury) external onlyOwner {
        if (_treasury == address(0)) revert ZeroAddress();
        emit TreasurySet(treasury, _treasury);
        treasury = _treasury;
    }

    function setFeed(address token, address feed, uint32 staleAfter, uint8 tokDec, int192 minAnswer, int192 maxAnswer)
        external
        onlyOwner
    {
        if (token == address(0)) revert ZeroAddress();
        uint8 fDec;
        if (feed != address(0)) {
            if (staleAfter == 0 || tokDec == 0 || tokDec > 30) revert BadDecimals();
            if (minAnswer <= 0 || maxAnswer <= minAnswer || maxAnswer - minAnswer < 2) revert BadDecimals();
            try IChainlinkFeedMin(feed).decimals() returns (uint8 d) {
                fDec = d;
            } catch {
                revert BadDecimals();
            }
            if (uint256(fDec) + tokDec > 59) revert BadDecimals();
        } else {
            (staleAfter, tokDec, minAnswer, maxAnswer) = (0, 0, 0, 0);
        }
        if (!_listed[token]) {
            _listed[token] = true;
            registryTokens.push(token);
        }
        feedRegistry[token] = FeedRow(feed, staleAfter, tokDec, fDec, minAnswer, maxAnswer);
        emit FeedRegistrySet(token, feed, staleAfter, tokDec, ++feedRegistryVersion);
    }

    function feedRegistryRows() external view returns (address[] memory tokens, FeedRow[] memory rows) {
        tokens = registryTokens;
        rows = new FeedRow[](tokens.length);
        for (uint256 i; i < tokens.length; ++i) rows[i] = feedRegistry[tokens[i]];
    }

    function deployVault(uint256 genId, bytes32 userSalt, ModulePlan[] calldata plans)
        external
        nonReentrant
        returns (address core, address[] memory engines, address[] memory lenses)
    {
        if (genId >= generationCount) revert UnknownGeneration();
        Generation storage g = generations[genId];
        if (!g.active) revert GenerationInactive();

        bytes32 salt = keccak256(abi.encodePacked(msg.sender, userSalt));
        if (vaultBySalt[salt] != address(0)) revert DeployFailed();

        core = Clones.cloneDeterministic(g.implementation, salt);
        IManifoldCoreWire(core).initialize(address(this));

        engines = new address[](plans.length);
        lenses = new address[](plans.length);
        for (uint256 i; i < plans.length; ++i) {
            uint16 family = plans[i].family;
            if (plans[i].engineInitcode.length > 0) {
                address eng = _deployModule(plans[i].engineInitcode);

                if (!moduleAllowed[eng.codehash] || engineFamily[eng.codehash] != family) revert ModuleNotAllowed();
                IManifoldCoreWire(core).setEngine(family, eng);
                engines[i] = eng;
            }
            if (plans[i].lensInitcode.length > 0) {
                address lens = _deployModule(plans[i].lensInitcode);
                if (!moduleAllowed[lens.codehash] || lensFamily[lens.codehash] != family) revert ModuleNotAllowed();
                IManifoldCoreWire(core).setLens(family, lens);
                lenses[i] = lens;
            }
            emit ModulesWired(core, family, engines[i], lenses[i]);
        }

        IManifoldCoreWire(core).transferOwnership(msg.sender);

        isVault[core] = true;
        vaultBySalt[salt] = core;
        emit VaultDeployed(core, msg.sender, genId, salt);
    }

    function _deployModule(bytes calldata initcode) internal returns (address module_) {
        bytes memory ic = initcode;
        assembly ("memory-safe") {
            module_ := create(0, add(ic, 0x20), mload(ic))
        }
        if (module_ == address(0)) revert DeployFailed();
    }

    function predictVault(uint256 genId, address deployer, bytes32 userSalt) external view returns (address) {

        if (genId >= generationCount) revert UnknownGeneration();
        return Clones.predictDeterministicAddress(
            generations[genId].implementation, keccak256(abi.encodePacked(deployer, userSalt)), address(this)
        );
    }

    function computeSalt(address deployer, bytes32 userSalt) external pure returns (bytes32) {
        return keccak256(abi.encodePacked(deployer, userSalt));
    }
}
