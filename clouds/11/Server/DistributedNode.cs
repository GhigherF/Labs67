namespace HotelBooking;

public enum NodeState { Available, Failed }
public enum NodeRole { Leader, Follower }

public sealed record NodeStateInfo(
    int NodeId,
    string Name,
    string State,
    string Role,
    DateTimeOffset LastSeen
)
{
    public bool IsAvailable => State == "AVAILABLE";
}

public sealed record ElectionResult(
    string Status,
    int? LeaderId,
    string LeaderName,
    string? Error
);

public sealed record VoteResult(
    string Status,
    int ProposerId,
    string ProposalValue,
    int YesVotes,
    int NoVotes,
    int MajorityRequired,
    bool ConsensusAchieved,
    string? Error
);

public sealed record NodeInfo(
    int NodeId,
    string State,
    string Role,
    string LastSeen
);

public sealed class DistributedNode
{
    private readonly object _sync = new();
    private readonly ILogger _logger;

    public int Id { get; init; }
    public string Name => $"Node {Id}";
    public NodeState State { get; private set; } = NodeState.Available;
    public NodeRole Role { get; private set; } = NodeRole.Follower;
    public DateTimeOffset LastSeen { get; private set; } = DateTimeOffset.UtcNow;

    public DistributedNode(int id, ILogger logger)
    {
        Id = id;
        _logger = logger;
    }

    public NodeStateInfo GetInfo() =>
        new(Id, Name, State.ToString(), Role.ToString(), LastSeen);

    public void SetAvailable(bool available)
    {
        lock (_sync)
        {
            State = available ? NodeState.Available : NodeState.Failed;
            LastSeen = DateTimeOffset.UtcNow;
            _logger.LogInformation(
                "Node {NodeId} -> State changed: {State}, Role: {Role}",
                Id, State, Role
            );
        }
    }

    public void SetRole(NodeRole role)
    {
        lock (_sync)
        {
            Role = role;
            LastSeen = DateTimeOffset.UtcNow;
            _logger.LogInformation(
                "Node {NodeId} -> Role changed: {Role}, State: {State}",
                Id, Role, State
            );
        }
    }

    public void UpdateLastSeen()
    {
        lock (_sync)
        {
            LastSeen = DateTimeOffset.UtcNow;
        }
    }

    public bool IsAvailable()
    {
        lock (_sync)
        {
            return State == NodeState.Available;
        }
    }

    public void RespondToHeartbeat()
    {
        lock (_sync)
        {
            if (State == NodeState.Failed)
                throw new InvalidOperationException($"Node {Id} is FAILED and cannot respond to heartbeat.");
            LastSeen = DateTimeOffset.UtcNow;
            _logger.LogInformation(
                "Node {NodeId} -> ALIVE | Responded to heartbeat at {Time}",
                Id, LastSeen
            );
        }
    }

    public bool VoteOnProposal(string proposalValue)
    {
        lock (_sync)
        {
            if (State == NodeState.Failed)
                throw new InvalidOperationException($"Node {Id} is FAILED and cannot vote.");
            _logger.LogInformation(
                "Node {NodeId} -> YES | Proposal: {ProposalValue}, Role: {Role}",
                Id, proposalValue, Role
            );
            return true;
        }
    }
}