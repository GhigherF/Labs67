namespace HotelBooking;

public sealed class NodeCluster : IDisposable
{
    private readonly object _sync = new();
    private readonly ILogger<NodeCluster> _logger;
    private readonly DistributedNode[] _nodes;
    private int? _leaderId;
    private bool _disposed;

    public NodeCluster(ILogger<NodeCluster> logger, int nodeCount = 5)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(nodeCount, 1);
        _logger = logger;
        _nodes = Enumerable.Range(1, nodeCount)
            .Select(id => new DistributedNode(id, logger))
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
                n.LastSeen.ToString("HH:mm:ss.fff")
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
                node.LastSeen.ToString("HH:mm:ss.fff")
            );
        }
    }

    public ElectionResult ElectLeader()
    {
        lock (_sync)
        {
            _logger.LogInformation("Election started");

            var availableNodes = _nodes.Where(n => n.State == NodeState.Available).OrderByDescending(n => n.Id).ToArray();

            _logger.LogInformation("Available nodes: {Count}", availableNodes.Length);

            if (availableNodes.Length == 0)
            {
                _leaderId = null;
                var result = new ElectionResult("FAILED", null, null, "No available nodes for election.");
                _logger.LogError("Leader election FAILED: No available nodes.");
                return result;
            }

            var leader = availableNodes.First();
            _leaderId = leader.Id;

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

            node.SetAvailable(false);

            if (_leaderId == nodeId)
            {
                _logger.LogWarning("Current LEADER Node {NodeId} has FAILED.", nodeId);
                _leaderId = null;
            }

            return new NodeInfo(nodeId, "FAILED", node.Role.ToString(), node.LastSeen.ToString("HH:mm:ss.fff"));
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

            return new NodeInfo(nodeId, "AVAILABLE", "FOLLOWER", node.LastSeen.ToString("HH:mm:ss.fff"));
        }
    }

    public bool? CheckHeartbeat(int nodeId)
    {
        lock (_sync)
        {
            var node = _nodes.FirstOrDefault(n => n.Id == nodeId);
            if (node is null)
                throw new ArgumentException($"Node {nodeId} not found.", nameof(nodeId));

            if (node.State == NodeState.Failed)
            {
                _logger.LogWarning(
                    "Node {NodeId} heartbeat timeout | NO RESPONSE | State: FAILED",
                    nodeId
                );
                return false;
            }

            node.RespondToHeartbeat();
            _logger.LogInformation(
                "Node {NodeId} heartbeat OK | ALIVE | State: AVAILABLE",
                nodeId
            );
            return true;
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

            _logger.LogInformation(
                "Leader Node {ProposerId} -> PROPOSE {ProposalValue}",
                proposerId, proposalValue
            );

            var availableNodes = _nodes.Where(n => n.State == NodeState.Available).ToList();
            int majorityRequired = availableNodes.Count / 2 + 1;

            int yesVotes = 0;
            int noVotes = 0;

            foreach (var node in availableNodes)
            {
                try
                {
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
                catch (Exception ex)
                {
                    noVotes++;
                    _logger.LogError(ex, "Node {NodeId} -> NO | Error: {Error}", node.Id, ex.Message);
                }
            }

            bool consensusAchieved = yesVotes >= majorityRequired;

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
                null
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
            var availableCount = _nodes.Count(n => n.State == NodeState.Available);
            return availableCount / 2 + 1;
        }
    }

    public int? GetLeaderId() => _leaderId;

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
        if (!_disposed)
        {
            _disposed = true;
        }
    }
}