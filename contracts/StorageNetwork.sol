// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

contract StorageNetwork is Ownable, ReentrancyGuard {
    struct StorageNode {
        address nodeAddress;
        string ipAddress;
        uint256 capacity;
        uint256 usedSpace;
        uint256 pricePerGB;
        bool isActive;
        uint256 reputation;
        uint256 totalClients;
    }

    struct StorageRequest {
        uint256 id;
        address client;
        address storageNode;
        uint256 size;
        uint256 duration;
        uint256 price;
        uint256 startTime;
        uint256 endTime;
        RequestStatus status;
        string fileHash;
    }

    enum RequestStatus {
        Pending,
        Active,
        Completed,
        Cancelled
    }

    mapping(uint256 => StorageNode) public storageNodes;
    mapping(uint256 => StorageRequest) public storageRequests;
    mapping(address => uint256[]) public nodeRequests;
    mapping(address => uint256[]) public clientRequests;
    
    uint256 public nodeCount;
    uint256 public requestCount;
    uint256 public constant PLATFORM_FEE_PERCENTAGE = 5; // 5%

    event NodeRegistered(uint256 indexed nodeId, address indexed nodeAddress, uint256 capacity, uint256 pricePerGB);
    event StorageRequested(uint256 indexed requestId, address indexed client, uint256 size, uint256 duration);
    event RequestAccepted(uint256 indexed requestId, address indexed storageNode);
    event RequestCompleted(uint256 indexed requestId, address indexed client, address indexed storageNode);

    constructor() Ownable(msg.sender) {}

    function registerStorageNode(
        string memory ipAddress,
        uint256 capacity,
        uint256 pricePerGB
    ) external returns (uint256) {
        require(bytes(ipAddress).length > 0, "IP address required");
        require(capacity > 0, "Capacity must be greater than 0");
        require(pricePerGB > 0, "Price must be greater than 0");

        nodeCount++;
        storageNodes[nodeCount] = StorageNode({
            nodeAddress: msg.sender,
            ipAddress: ipAddress,
            capacity: capacity,
            usedSpace: 0,
            pricePerGB: pricePerGB,
            isActive: true,
            reputation: 100,
            totalClients: 0
        });

        emit NodeRegistered(nodeCount, msg.sender, capacity, pricePerGB);
        return nodeCount;
    }

    function requestStorage(
        uint256 nodeId,
        uint256 size,
        uint256 duration,
        string memory fileHash
    ) external payable returns (uint256) {
        StorageNode storage node = storageNodes[nodeId];
        require(node.isActive, "Node not active");
        require(size > 0, "Size must be greater than 0");
        require(duration > 0, "Duration must be greater than 0");
        require(node.capacity >= node.usedSpace + size, "Insufficient capacity");

        uint256 price = (size * node.pricePerGB * duration) / (365 days); // Annual rate
        require(msg.value >= price, "Insufficient payment");

        requestCount++;
        storageRequests[requestCount] = StorageRequest({
            id: requestCount,
            client: msg.sender,
            storageNode: node.nodeAddress,
            size: size,
            duration: duration,
            price: price,
            startTime: 0,
            endTime: 0,
            status: RequestStatus.Pending,
            fileHash: fileHash
        });

        nodeRequests[node.nodeAddress].push(requestCount);
        clientRequests[msg.sender].push(requestCount);

        emit StorageRequested(requestCount, msg.sender, size, duration);
        return requestCount;
    }

    function acceptStorageRequest(uint256 requestId) external {
        StorageRequest storage request = storageRequests[requestId];
        require(request.storageNode == msg.sender, "Not the assigned node");
        require(request.status == RequestStatus.Pending, "Request not pending");

        StorageNode storage node = storageNodes[findNodeByAddress(msg.sender)];
        require(node.capacity >= node.usedSpace + request.size, "Insufficient capacity");

        request.status = RequestStatus.Active;
        request.startTime = block.timestamp;
        request.endTime = block.timestamp + request.duration;

        node.usedSpace += request.size;
        node.totalClients++;

        emit RequestAccepted(requestId, msg.sender);
    }

    function completeStorageRequest(uint256 requestId) external nonReentrant {
        StorageRequest storage request = storageRequests[requestId];
        require(request.storageNode == msg.sender, "Not the assigned node");
        require(request.status == RequestStatus.Active, "Request not active");

        request.status = RequestStatus.Completed;

        StorageNode storage node = storageNodes[findNodeByAddress(msg.sender)];
        node.usedSpace -= request.size;

        // Calculate payment
        uint256 platformFee = (request.price * PLATFORM_FEE_PERCENTAGE) / 100;
        uint256 nodePayment = request.price - platformFee;

        // Pay storage node
        payable(msg.sender).transfer(nodePayment);

        // Update node reputation
        node.reputation = (node.reputation + 10 > 100) ? 100 : node.reputation + 10;

        emit RequestCompleted(requestId, request.client, msg.sender);
    }

    function cancelStorageRequest(uint256 requestId) external {
        StorageRequest storage request = storageRequests[requestId];
        require(request.client == msg.sender, "Not the client");
        require(request.status == RequestStatus.Pending, "Cannot cancel active request");

        request.status = RequestStatus.Cancelled;

        // Refund client
        payable(msg.sender).transfer(request.price);
    }

    function findNodeByAddress(address nodeAddress) internal view returns (uint256) {
        for (uint256 i = 1; i <= nodeCount; i++) {
            if (storageNodes[i].nodeAddress == nodeAddress) {
                return i;
            }
        }
        return 0;
    }

    function getStorageNode(uint256 nodeId) external view returns (
        address nodeAddress,
        string memory ipAddress,
        uint256 capacity,
        uint256 usedSpace,
        uint256 pricePerGB,
        bool isActive,
        uint256 reputation,
        uint256 totalClients
    ) {
        StorageNode storage node = storageNodes[nodeId];
        return (
            node.nodeAddress,
            node.ipAddress,
            node.capacity,
            node.usedSpace,
            node.pricePerGB,
            node.isActive,
            node.reputation,
            node.totalClients
        );
    }

    function getStorageRequest(uint256 requestId) external view returns (
        uint256 id,
        address client,
        address storageNode,
        uint256 size,
        uint256 duration,
        uint256 price,
        uint256 startTime,
        uint256 endTime,
        RequestStatus status,
        string memory fileHash
    ) {
        StorageRequest storage request = storageRequests[requestId];
        return (
            request.id,
            request.client,
            request.storageNode,
            request.size,
            request.duration,
            request.price,
            request.startTime,
            request.endTime,
            request.status,
            request.fileHash
        );
    }

    function getNodeRequests(address nodeAddress) external view returns (uint256[] memory) {
        return nodeRequests[nodeAddress];
    }

    function getClientRequests(address client) external view returns (uint256[] memory) {
        return clientRequests[client];
    }

    function getTotalNodes() external view returns (uint256) {
        return nodeCount;
    }

    function getTotalRequests() external view returns (uint256) {
        return requestCount;
    }

    function withdrawPlatformFees() external onlyOwner {
        payable(owner()).transfer(address(this).balance);
    }
}
