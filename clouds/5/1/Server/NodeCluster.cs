namespace HotelBooking;

public sealed class NodeCluster : IDisposable
{
    private readonly object _sync = new();
    private readonly ILogger<NodeCluster> _logger;
    private readonly DistributedNode[] _nodes;
    private int? _leaderId;
    private int? _pendingLeaderFailureId;
    private string? _committedValue;

    public NodeCluster(ILogger<NodeCluster> logger, int nodeCount = 5)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(nodeCount, 1);
        _logger = logger;
        _nodes = Enumerable.Range(1, nodeCount)
            .Select(id => new DistributedNode(
                id,
                Enumerable.Range(1, nodeCount).Where(peerId => peerId != id),
                logger
            ))
            .ToArray();
        _leaderId = null;
    }

    public IReadOnlyList<NodeInfo> GetNodes()
    {
        lock (_sync)
        {
            return _nodes.Select(n => new NodeInfo(
                n.Id,
                n.State.ToString().ToUpperInvariant(),
                n.Role.ToString().ToUpperInvariant(),
                n.LastSeen.ToString("HH:mm:ss.fff"),
                n.PeerIds
            )).ToList().AsReadOnly();
        }
    }

    public NodeInfo? GetNode(int nodeId)
    {
        lock (_sync)
        {
            var node = _nodes.FirstOrDefault(n => n.Id == nodeId);
            return node is null ? null : new NodeInfo(
                node.Id,
                node.State.ToString().ToUpperInvariant(),
                node.Role.ToString().ToUpperInvariant(),
                node.LastSeen.ToString("HH:mm:ss.fff"),
                node.PeerIds
            );
        }
    }

    public ElectionResult ElectLeader()
    {
        lock (_sync)
        {
            _logger.LogInformation("Election started");

            foreach (var node in _nodes)
            {
                _logger.LogInformation(
                    "Node {NodeId} {State}",
                    node.Id,
                    node.State.ToString().ToUpperInvariant()
                );
            }

            var availableNodes = _nodes
                .Where(n => n.State == NodeState.Available)
                .OrderByDescending(n => n.Id)
                .ToArray();

            if (availableNodes.Length == 0)
            {
                _leaderId = null;
                var result = new ElectionResult("FAILED", null, null, "No available nodes for election.");
                _logger.LogError("Leader election FAILED: No available nodes.");
                return result;
            }

            var leader = availableNodes.First();
            _leaderId = leader.Id;
            _pendingLeaderFailureId = null;

            foreach (var node in _nodes)
            {
                node.SetRole(node.Id == leader.Id ? NodeRole.Leader : NodeRole.Follower);
            }

            _logger.LogInformation(
                "Node {LeaderId} elected as LEADER | Role set for all nodes",
                leader.Id
            );

            return new ElectionResult("SUCCESS", leader.Id, leader.Name, null);
        }
    }

    public NodeInfo? FailNode(int nodeId)
    {
        lock (_sync)
        {
            var node = _nodes.FirstOrDefault(n => n.Id == nodeId);
            if (node is null)
                throw new ArgumentException($"Node {nodeId} not found.", nameof(nodeId));

            var wasLeader = _leaderId == nodeId;
            node.SetRole(NodeRole.Follower);
            node.SetAvailable(false);

            if (wasLeader)
            {
                _logger.LogWarning("Current LEADER Node {NodeId} has FAILED.", nodeId);
                _leaderId = null;
                _pendingLeaderFailureId = nodeId;
            }

            return new NodeInfo(
                nodeId,
                "FAILED",
                "FOLLOWER",
                node.LastSeen.ToString("HH:mm:ss.fff"),
                node.PeerIds
            );
        }
    }

    public NodeInfo? RestoreNode(int nodeId)
    {
        lock (_sync)
        {
            var node = _nodes.FirstOrDefault(n => n.Id == nodeId);
            if (node is null)
                throw new ArgumentException($"Node {nodeId} not found.", nameof(nodeId));

            node.SetAvailable(true);
            node.SetRole(NodeRole.Follower);
            if (_pendingLeaderFailureId == nodeId)
                _pendingLeaderFailureId = null;

            return new NodeInfo(
                nodeId,
                "AVAILABLE",
                "FOLLOWER",
                node.LastSeen.ToString("HH:mm:ss.fff"),
                node.PeerIds
            );
        }
    }

    public bool? CheckHeartbeat(int nodeId)
    {
        int senderId;
        lock (_sync)
        {
            var sender = _nodes.FirstOrDefault(n =>
                n.State == NodeState.Available && n.Id != nodeId
            );
            senderId = sender?.Id ?? nodeId;
        }

        return SendHeartbeat(senderId, nodeId).ResponseReceived;
    }

    public HeartbeatResult SendHeartbeat(int senderId, int targetId)
    {
        lock (_sync)
        {
            var sender = FindNode(senderId);
            var target = FindNode(targetId);
            if (sender.State == NodeState.Failed)
                throw new ArgumentException(
                    $"Node {senderId} is FAILED and cannot send a heartbeat.",
                    nameof(senderId)
                );

            _logger.LogInformation(
                "Node {SenderId} -> HEARTBEAT -> Node {TargetId}",
                senderId,
                targetId
            );

            var responded = target.RespondToHeartbeat();
            if (!responded)
            {
                _logger.LogWarning(
                    "Node {TargetId} -> NO RESPONSE",
                    targetId
                );

                if (_pendingLeaderFailureId == targetId)
                {
                    _logger.LogWarning("Node {TargetId} heartbeat timeout", targetId);
                    _logger.LogInformation("Node {TargetId} excluded", targetId);
                    ElectLeader();
                }
            }
            else
            {
                _logger.LogInformation("Node {TargetId} -> HEARTBEAT ACK", targetId);
            }

            return new HeartbeatResult(
                senderId,
                targetId,
                responded,
                target.State.ToString().ToUpperInvariant(),
                _leaderId
            );
        }
    }

    public NodeMessageResult SendMessage(int senderId, int targetId, string message)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(message);

        lock (_sync)
        {
            var sender = FindNode(senderId);
            var target = FindNode(targetId);
            if (sender.State == NodeState.Failed)
                throw new ArgumentException(
                    $"Node {senderId} is FAILED and cannot send messages.",
                    nameof(senderId)
                );

            var delivered = target.ReceiveMessage(senderId, message);
            _logger.LogInformation(
                "Node {SenderId} -> Node {TargetId}: {Message} | {DeliveryStatus}",
                senderId,
                targetId,
                message,
                delivered ? "DELIVERED" : "NO RESPONSE"
            );

            return new NodeMessageResult(senderId, targetId, message, delivered);
        }
    }

    public VoteResult ProposeValue(int proposerId, string proposalValue)
    {
        lock (_sync)
        {
            if (_leaderId is null || _leaderId != proposerId)
            {
                var error = $"Node {proposerId} is not the current LEADER.";
                _logger.LogError("ProposeValue FAILED: {Error}", error);
                return new VoteResult("FAILED", proposerId, proposalValue, 0, 0, 0, false, error);
            }

            var leader = _nodes.FirstOrDefault(n => n.Id == proposerId);
            if (leader is null || leader.State == NodeState.Failed)
            {
                var error = $"LEADER Node {proposerId} is FAILED.";
                _logger.LogError("ProposeValue FAILED: {Error}", error);
                return new VoteResult("FAILED", proposerId, proposalValue, 0, 0, 0, false, error);
            }
            if (string.IsNullOrWhiteSpace(proposalValue))
            {
                var error = "Proposal value cannot be empty.";
                _logger.LogError("ProposeValue FAILED: {Error}", error);
                return new VoteResult("FAILED", proposerId, proposalValue, 0, 0, _nodes.Length / 2 + 1, false, error);
            }

            _logger.LogInformation(
                "Leader Node {ProposerId} -> PROPOSE {ProposalValue}",
                proposerId, proposalValue
            );

            int majorityRequired = _nodes.Length / 2 + 1;

            int yesVotes = 0;
            int noVotes = 0;

            foreach (var node in _nodes)
            {
                if (node.Id != proposerId)
                {
                    _logger.LogInformation(
                        "Leader Node {ProposerId} -> Node {NodeId}: PROPOSE {ProposalValue}",
                        proposerId,
                        node.Id,
                        proposalValue
                    );
                }

                bool votedYes = node.VoteOnProposal(proposalValue);
                if (votedYes)
                {
                    yesVotes++;
                    _logger.LogInformation("Node {NodeId} -> YES | Proposal: {ProposalValue}", node.Id, proposalValue);
                }
                else
                {
                    noVotes++;
                    _logger.LogInformation("Node {NodeId} -> NO | Proposal: {ProposalValue}", node.Id, proposalValue);
                }
            }

            bool consensusAchieved = yesVotes >= majorityRequired;
            if (consensusAchieved)
                _committedValue = proposalValue;

            _logger.LogInformation(
                "YES = {YesVotes}, NO = {NoVotes}, Majority = {MajorityRequired} | {ConsensusStatus}",
                yesVotes, noVotes, majorityRequired,
                consensusAchieved ? "CONSENSUS ACHIEVED" : "CONSENSUS NOT ACHIEVED"
            );

            return new VoteResult(
                consensusAchieved ? "SUCCESS" : "FAILED",
                proposerId,
                proposalValue,
                yesVotes,
                noVotes,
                majorityRequired,
                consensusAchieved,
                consensusAchieved
                    ? null
                    : $"Consensus not achieved: {yesVotes} YES votes; {majorityRequired} required."
            );
        }
    }

    public int GetAvailableCount()
    {
        lock (_sync)
        {
            return _nodes.Count(n => n.State == NodeState.Available);
        }
    }

    public int GetMajorityRequired()
    {
        lock (_sync)
        {
            return _nodes.Length / 2 + 1;
        }
    }

    public int? GetLeaderId()
    {
        lock (_sync)
        {
            return _leaderId;
        }
    }

    public string? GetCommittedValue()
    {
        lock (_sync)
        {
            return _committedValue;
        }
    }

    public string GetClusterStatus()
    {
        lock (_sync)
        {
            var available = _nodes.Count(n => n.State == NodeState.Available);
            var failed = _nodes.Count(n => n.State == NodeState.Failed);
            var leader = _leaderId is int lid ? $"Node {lid}" : "None";
            return $"Available: {available}, Failed: {failed}, Leader: {leader}";
        }
    }

    public void Dispose()
    {
        lock (_sync)
        {
            _leaderId = null;
            _pendingLeaderFailureId = null;
            foreach (var node in _nodes)
                node.SetRole(NodeRole.Follower);
        }
    }

    private DistributedNode FindNode(int nodeId) =>
        _nodes.FirstOrDefault(node => node.Id == nodeId)
        ?? throw new ArgumentException($"Node {nodeId} not found.", nameof(nodeId));
}