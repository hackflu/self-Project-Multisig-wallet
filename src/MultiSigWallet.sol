// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/// @title MultiSigWallet
/// @author hackflu
/// @notice Propose a new transaction to be approved by the wallet owners.
/// @dev used bitwise and enumerable mapping
contract MultiSigWallet {
    /*//////////////////////////////////////////////////////////////
                            TYPE DECLARATIONS
    //////////////////////////////////////////////////////////////*/
    struct Transaction {
        address to;
        uint value;
        bytes data;
        bool executed;
        bool exists;
    }
    /*//////////////////////////////////////////////////////////////
                               STATE VARS
    //////////////////////////////////////////////////////////////*/
    address[] public multiOwners; // store the owners to sign the transactions
    address public owner;
    mapping(uint256 => Transaction) public trackTransaction;
    mapping(uint256 => uint256) public confirmations; // using the txId to define the address has approved or not

    /*//////////////////////////////////////////////////////////////
                                 EVENTS
    //////////////////////////////////////////////////////////////*/
    event AddedPartner(address);
    event TransactionSubmitted(uint256);
    event OwnerRevoked(address , uint256);
    /*//////////////////////////////////////////////////////////////
                                 ERRORS
    //////////////////////////////////////////////////////////////*/
    error MultiSigWallet__InvalidAddress();
    error MultiSigWallet__ValueZero();
    error MultiSigWallet__DataEmpty();
    error MultiSigWallet__NotOwner();
    error MultiSigWallet__TxidIsZero();
    error MultiSigWallet__TxidNotExist(uint256);
    error MultiSigWallet__NotOwners(address);
    error MultiSigWallet__NoConfirmationFoundByOwner(address);
    error MultiSigWallet__TxidAlreadyExecuted();
    error MultiSigWallet__NotEnoughConfirmation();

    /*//////////////////////////////////////////////////////////////
                                MODIFIERS
    //////////////////////////////////////////////////////////////*/
    modifier onlyOwner() {
        if(msg.sender != owner){
            revert MultiSigWallet__NotOwner();
        }
        _;
    }
    /*//////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/
    constructor() {
        owner = msg.sender;
    }
    /*//////////////////////////////////////////////////////////////
                            EXTERNAL FUNCTION
    //////////////////////////////////////////////////////////////*/
    /// @notice submit the transactions for approval
    /// @param to target address the multisig will interact with.
    /// @param value Amount of ETH (wei) to send with the transaction.
    /// @param data  Which function to call and with what arguments
    function submitTransaction(
        address to,
        uint value,
        bytes calldata data
    ) external onlyOwner{
        if(to == address(0)){
            revert MultiSigWallet__InvalidAddress();
        }
        if(value == 0){
            revert MultiSigWallet__ValueZero();
        }
        if(data.length == 0){
            revert MultiSigWallet__DataEmpty();
        }

        uint txId = getTxId(to, value, data);
        Transaction memory newtx = Transaction({
            to : to,
            value : value,
            data : data,
            executed : false,
            exists : true
        });
        trackTransaction[txId] = newtx;
        emit TransactionSubmitted(txId);
    }

    /// @notice confirm the transaction by the owners
    /// @param txId the unique txId
    /// @dev used bitwise for tracking the participating owners
    function confirmTransaction(uint txId) external {
        if(trackTransaction[txId].exists == false){
            revert MultiSigWallet__TxidNotExist(txId);
        }
        (bool check ,uint256 owner_index) = _onlyOwners(msg.sender);
        if(!check){
            revert MultiSigWallet__NotOwners(msg.sender);
        }
        confirmations[txId] |= (uint256(1) << uint256(owner_index));
    }

    function revokeConfirmation(uint txId) external {
        if(trackTransaction[txId].exists == false){
            revert MultiSigWallet__TxidNotExist(txId);
        }
        (bool checkOwners , uint256 index) = _onlyOwners(msg.sender);
        if(!checkOwners){
            revert MultiSigWallet__NotOwners(msg.sender);
        }
        if((confirmations[txId] & (uint256(1) << uint256(index))) != 0 ){
            confirmations[txId] &= ~(uint256(1) << uint256(index));
            emit OwnerRevoked(msg.sender , txId);
        }
        revert MultiSigWallet__NoConfirmationFoundByOwner(msg.sender);
    }
    function executeTransaction(uint txId) external onlyOwner{
        if(trackTransaction[txId].exists != false){
            revert MultiSigWallet__TxidAlreadyExecuted();
        }
        uint256 totalOwners = multiOwners.length;
        uint256 requiredConfirmation = (uint256(1) << totalOwners);
        if(confirmations[txId] != requiredConfirmation){
            revert MultiSigWallet__NotEnoughConfirmation();
        }
        trackTransaction[txId].executed = true;
        trackTransaction[txId].exists = false;
    }

    /*//////////////////////////////////////////////////////////////
                             PUBLIC FUNCTION
    //////////////////////////////////////////////////////////////*/
    function getTxId(address _to ,uint _value,bytes calldata _data) public pure returns(uint256){
        return _hashValue(_to, _value, _data);
    }

    /*//////////////////////////////////////////////////////////////
                            INTERNAL FUNCTION
    //////////////////////////////////////////////////////////////*/
    function _hashValue(address _to , uint _value, bytes calldata _data) internal pure returns(uint256){
        return uint256(keccak256(abi.encode(_to,_value,_data)));
    }

    function addPartner(address _partner) internal {
        multiOwners.push(_partner);
        emit AddedPartner(_partner);
    }

    function _onlyOwners(address _partner) internal view returns(bool , uint256){
        for(uint i = 0; i < multiOwners.length;i++){
            if(multiOwners[i]  == _partner){
                return (true , i);
            }
        }
        return (false,0);
    }

}
