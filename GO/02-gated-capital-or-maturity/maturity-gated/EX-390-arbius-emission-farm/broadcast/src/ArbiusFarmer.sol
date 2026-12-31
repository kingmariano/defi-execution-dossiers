// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

interface IArbiusEngine {
    function bulkSubmitTask(uint8 version_, address owner_, bytes32 model_, uint256 fee_, bytes calldata input_, uint256 n_) external;
    function bulkSubmitSolution(bytes32[] calldata taskids_, bytes[] calldata cids_) external;
    function claimSolution(bytes32 taskid_) external;
    function prevhash() external view returns (bytes32);
    function generateIPFSCID(bytes calldata content_) external pure returns (bytes memory);
    function generateCommitment(address sender_, bytes32 taskid_, bytes calldata cid_) external pure returns (bytes32);
    function signalCommitment(bytes32 commitment_) external;
    function initiateValidatorWithdraw(uint256 amount_) external returns (uint256);
    function validatorWithdraw(uint256 count_, address to_) external;
    function validators(address) external view returns (uint256 staked, uint256 since, address addr);
    function totalHeld() external view returns (uint256);
}

interface IERC20AIUS {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
}

/// @notice Permissionless Arbius zero-work emission farmer helper.
/// Deployed by the executing owner EOA; owner is validator (via validatorDeposit)
/// and task owner, so taskOwner rewards are paid directly to the owner EOA.
contract ArbiusFarmer {
    IArbiusEngine public constant ENGINE = IArbiusEngine(0x9b51Ef044d3486A1fB0A2D55A6e0CeeAdd323E66);
    IERC20AIUS public constant AIUS = IERC20AIUS(0x4a24B101728e07A52053c13FB4dB2BcF490CAbc3);
    bytes32 public constant MODEL1 = 0xa473c70e9d7c872ac948d20546bc79db55fa64ca325a4b229aaffddb7f86aae0;
    uint256 public constant MODEL_FEE = 3500000000000000; // 0.0035 AIUS (live model1 fee)
    bytes public constant INPUT = bytes("arbius-farmer-batch-v1");
    bytes public constant SOLUTION_CID = bytes("fabricated-zero-work-cid");

    address public immutable owner;
    bytes32[] public chunkStarts;
    uint256[] public chunkCounts;
    bool[] public chunkSolved;
    bool[] public chunkClaimed;
    uint256 public lastWithdrawCount;

    event ChunkSubmitted(uint256 indexed idx, uint256 n, bytes32 startPrevhash, bytes32 endPrevhash);
    event ChunkSolved(uint256 indexed idx);
    event ChunkClaimed(uint256 indexed idx);
    event WithdrawInitiated(uint256 count, uint256 amount);
    event Withdrawn(uint256 count, address to);

    modifier onlyOwner() {
        require(msg.sender == owner, "only owner");
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    /// @notice Allow engine to pull task fees (0.0035 AIUS per task) from this helper.
    function approveEngine() external onlyOwner {
        require(AIUS.approve(address(ENGINE), type(uint256).max), "approve failed");
    }

    function chunkLength() external view returns (uint256) {
        return chunkStarts.length;
    }

    /// @notice Submit n new fake tasks chained from engine.prevhash and signal commitments.
    function submitChunk(uint256 n) external onlyOwner {
        require(n > 0, "n=0");
        bytes32 p0 = ENGINE.prevhash();
        ENGINE.bulkSubmitTask(0, owner, MODEL1, MODEL_FEE, INPUT, n);
        bytes memory cid = ENGINE.generateIPFSCID(INPUT);
        bytes32 p = p0;
        for (uint256 i = 0; i < n; i++) {
            p = keccak256(abi.encode(address(this), p, MODEL1, MODEL_FEE, cid));
            ENGINE.signalCommitment(ENGINE.generateCommitment(address(this), p, SOLUTION_CID));
        }
        uint256 idx = chunkStarts.length;
        chunkStarts.push(p0);
        chunkCounts.push(n);
        chunkSolved.push(false);
        chunkClaimed.push(false);
        emit ChunkSubmitted(idx, n, p0, p);
    }

    function _ids(uint256 idx) internal view returns (bytes32[] memory ids) {
        uint256 n = chunkCounts[idx];
        bytes memory cid = ENGINE.generateIPFSCID(INPUT);
        bytes32 p = chunkStarts[idx];
        ids = new bytes32[](n);
        for (uint256 i = 0; i < n; i++) {
            p = keccak256(abi.encode(address(this), p, MODEL1, MODEL_FEE, cid));
            ids[i] = p;
        }
        return ids;
    }

    /// @notice Submit solutions for a chunk (must be in a later block than submitChunk).
    function solveChunk(uint256 idx) external onlyOwner {
        require(idx < chunkStarts.length, "bad idx");
        require(!chunkSolved[idx], "solved");
        bytes32[] memory ids = _ids(idx);
        bytes[] memory cids = new bytes[](ids.length);
        for (uint256 i = 0; i < ids.length; i++) cids[i] = SOLUTION_CID;
        ENGINE.bulkSubmitSolution(ids, cids);
        chunkSolved[idx] = true;
        emit ChunkSolved(idx);
    }

    /// @notice Claim rewards for all tasks in a chunk after minClaimSolutionTime (3600s).
    function claimChunk(uint256 idx) external onlyOwner {
        require(idx < chunkStarts.length, "bad idx");
        require(chunkSolved[idx], "not solved");
        require(!chunkClaimed[idx], "claimed");
        bytes32[] memory ids = _ids(idx);
        for (uint256 i = 0; i < ids.length; i++) ENGINE.claimSolution(ids[i]);
        chunkClaimed[idx] = true;
        emit ChunkClaimed(idx);
    }

    /// @notice Start 3-day validator withdraw for amount (choose min(totalHeld, staked)).
    function initiateWithdraw(uint256 amount) external onlyOwner returns (uint256 count) {
        count = ENGINE.initiateValidatorWithdraw(amount);
        lastWithdrawCount = count;
        emit WithdrawInitiated(count, amount);
    }

    /// @notice Withdraw after exitValidatorMinUnlockTime (3 days). Sends AIUS to owner.
    function withdraw(uint256 count) external onlyOwner {
        ENGINE.validatorWithdraw(count, owner);
        emit Withdrawn(count, owner);
    }

    /// @notice Swap all AIUS held by this helper? Task owner rewards go to owner EOA; helper normally has 0.
    function sweepAIUS() external onlyOwner {
        uint256 b = AIUS.balanceOf(address(this));
        if (b > 0) {
            // transfer via low-level call; AIUS standard ERC20
            (bool ok, bytes memory ret) = address(AIUS).call(abi.encodeWithSignature("transfer(address,uint256)", owner, b));
            require(ok && (ret.length == 0 || abi.decode(ret, (bool))), "transfer failed");
        }
    }
}
