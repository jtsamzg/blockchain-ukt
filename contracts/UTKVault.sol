// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import "./UTKToken.sol";

contract UTKVault is Ownable, ReentrancyGuard {
    using ECDSA for bytes32;

    UTKToken public utkToken;
    
    // Multi-signature configuration
    uint256 public constant REQUIRED_SIGNATURES = 5;
    uint256 public constant VESTING_PERIOD = 90 days; // 3 months
    
    address public superAdmin;
    mapping(address => bool) public isAdmin;
    address[] public admins;
    
    // Transfer request structure
    struct TransferRequest {
        address recipient;
        uint256 amount;
        uint256 requestId;
        uint256 timestamp;
        bool executed;
        mapping(address => bool) signatures;
        uint256 signatureCount;
    }
    
    // Vesting structure
    struct VestingInfo {
        uint256 amount;
        uint256 lockStartTime;
        bool isLocked;
    }
    
    mapping(uint256 => TransferRequest) public transferRequests;
    mapping(address => VestingInfo) public userVesting;
    uint256 public nextRequestId = 1;
    
    event AdminAdded(address indexed admin);
    event AdminRemoved(address indexed admin);
    event TransferRequestCreated(uint256 indexed requestId, address indexed recipient, uint256 amount);
    event TransferRequestSigned(uint256 indexed requestId, address indexed admin);
    event TransferRequestExecuted(uint256 indexed requestId, address indexed recipient, uint256 amount);
    event TokensReleased(address indexed recipient, uint256 amount);
    event TokensUnlocked(address indexed recipient, uint256 amount);

    modifier onlySuperAdmin() {
        require(msg.sender == superAdmin, "Only super admin can call this function");
        _;
    }

    modifier onlyAdmin() {
        require(isAdmin[msg.sender], "Only admin can call this function");
        _;
    }

    constructor(address _utkToken, address _superAdmin) Ownable(_superAdmin) {
        require(_utkToken != address(0), "Invalid token address");
        require(_superAdmin != address(0), "Invalid super admin address");
        
        utkToken = UTKToken(_utkToken);
        superAdmin = _superAdmin;
    }

    /**
     * @dev Add a new admin. Only super admin can call this function.
     * @param _admin The address of the new admin
     */
    function addAdmin(address _admin) external onlySuperAdmin {
        require(_admin != address(0), "Invalid admin address");
        require(!isAdmin[_admin], "Address is already an admin");
        require(admins.length < REQUIRED_SIGNATURES, "Maximum number of admins reached");
        
        isAdmin[_admin] = true;
        admins.push(_admin);
        emit AdminAdded(_admin);
    }

    /**
     * @dev Remove an admin. Only super admin can call this function.
     * @param _admin The address of the admin to remove
     */
    function removeAdmin(address _admin) external onlySuperAdmin {
        require(isAdmin[_admin], "Address is not an admin");
        
        isAdmin[_admin] = false;
        
        // Remove from admins array
        for (uint256 i = 0; i < admins.length; i++) {
            if (admins[i] == _admin) {
                admins[i] = admins[admins.length - 1];
                admins.pop();
                break;
            }
        }
        
        emit AdminRemoved(_admin);
    }

    /**
     * @dev Create a transfer request. Only admins can create requests.
     * @param _recipient The address to transfer tokens to
     * @param _amount The amount of tokens to transfer
     */
    function createTransferRequest(address _recipient, uint256 _amount) external onlyAdmin {
        require(_recipient != address(0), "Invalid recipient address");
        require(_amount > 0, "Amount must be greater than 0");
        require(utkToken.balanceOf(address(this)) >= _amount, "Insufficient vault balance");
        
        uint256 requestId = nextRequestId++;
        TransferRequest storage request = transferRequests[requestId];
        
        request.recipient = _recipient;
        request.amount = _amount;
        request.requestId = requestId;
        request.timestamp = block.timestamp;
        request.executed = false;
        request.signatureCount = 0;
        
        // Auto-sign by the creator
        request.signatures[msg.sender] = true;
        request.signatureCount = 1;
        
        emit TransferRequestCreated(requestId, _recipient, _amount);
        emit TransferRequestSigned(requestId, msg.sender);
    }

    /**
     * @dev Sign a transfer request. Only admins can sign requests.
     * @param _requestId The ID of the request to sign
     */
    function signTransferRequest(uint256 _requestId) external onlyAdmin {
        TransferRequest storage request = transferRequests[_requestId];
        require(request.recipient != address(0), "Request does not exist");
        require(!request.executed, "Request already executed");
        require(!request.signatures[msg.sender], "Already signed this request");
        
        request.signatures[msg.sender] = true;
        request.signatureCount++;
        
        emit TransferRequestSigned(_requestId, msg.sender);
        
        // Execute if we have enough signatures
        if (request.signatureCount >= REQUIRED_SIGNATURES) {
            _executeTransferRequest(_requestId);
        }
    }

    /**
     * @dev Execute a transfer request when enough signatures are collected
     * @param _requestId The ID of the request to execute
     */
    function _executeTransferRequest(uint256 _requestId) internal {
        TransferRequest storage request = transferRequests[_requestId];
        require(request.signatureCount >= REQUIRED_SIGNATURES, "Not enough signatures");
        require(!request.executed, "Request already executed");
        
        request.executed = true;
        
        // Transfer tokens to recipient with vesting
        _transferWithVesting(request.recipient, request.amount);
        
        emit TransferRequestExecuted(_requestId, request.recipient, request.amount);
    }

    /**
     * @dev Transfer tokens to a user with vesting period
     * @param _recipient The address to transfer tokens to
     * @param _amount The amount of tokens to transfer
     */
    function _transferWithVesting(address _recipient, uint256 _amount) internal {
        VestingInfo storage vesting = userVesting[_recipient];
        
        // Prevent transfers to users who already have locked tokens
        require(!vesting.isLocked, "User already has locked tokens. Use releaseTokensWithoutVesting for users without locked tokens");
        
        // First time transfer, start new vesting period
        vesting.amount = _amount;
        vesting.lockStartTime = block.timestamp;
        vesting.isLocked = true;
                
        emit TokensReleased(_recipient, _amount);
    }

    /**
     * @dev Allow users to unlock their vested tokens after the vesting period
     */
    function unlockTokens() external nonReentrant {
        VestingInfo storage vesting = userVesting[msg.sender];
        require(vesting.isLocked, "No locked tokens found");
        require(block.timestamp >= vesting.lockStartTime + VESTING_PERIOD, "Vesting period not completed");
        
        uint256 amount = vesting.amount;
        vesting.amount = 0;
        vesting.isLocked = false;
        vesting.lockStartTime = 0;
        
        // Transfer tokens from vault to user's wallet
        require(utkToken.transfer(msg.sender, amount), "Transfer failed");
        
        emit TokensUnlocked(msg.sender, amount);
    }

    /**
     * @dev Get vesting information for a user
     * @param _user The address of the user
     * @return amount The locked amount
     * @return lockStartTime The lock start time
     * @return isLocked Whether tokens are locked
     * @return unlockTime When tokens can be unlocked
     */
    function getVestingInfo(address _user) external view returns (
        uint256 amount,
        uint256 lockStartTime,
        bool isLocked,
        uint256 unlockTime
    ) {
        VestingInfo storage vesting = userVesting[_user];
        return (
            vesting.amount,
            vesting.lockStartTime,
            vesting.isLocked,
            vesting.lockStartTime + VESTING_PERIOD
        );
    }

    /**
     * @dev Get all admins
     * @return Array of admin addresses
     */
    function getAllAdmins() external view returns (address[] memory) {
        return admins;
    }

    /**
     * @dev Get transfer request details
     * @param _requestId The ID of the request
     * @return recipient The recipient address
     * @return amount The amount
     * @return timestamp The request timestamp
     * @return executed Whether the request was executed
     * @return signatureCount The number of signatures
     */
    function getTransferRequest(uint256 _requestId) external view returns (
        address recipient,
        uint256 amount,
        uint256 timestamp,
        bool executed,
        uint256 signatureCount
    ) {
        TransferRequest storage request = transferRequests[_requestId];
        return (
            request.recipient,
            request.amount,
            request.timestamp,
            request.executed,
            request.signatureCount
        );
    }

    /**
     * @dev Check if an admin has signed a specific request
     * @param _requestId The ID of the request
     * @param _admin The admin address
     * @return Whether the admin has signed
     */
    function hasSignedRequest(uint256 _requestId, address _admin) external view returns (bool) {
        return transferRequests[_requestId].signatures[_admin];
    }

    /**
     * @dev Emergency function to withdraw tokens (only super admin)
     * @param _amount The amount to withdraw
     */
    function emergencyWithdraw(uint256 _amount) external onlySuperAdmin {
        require(utkToken.transfer(superAdmin, _amount), "Transfer failed");
    }
}
