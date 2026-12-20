using HotelBooking;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Logging.Abstractions;

namespace Server.Tests;

public sealed class Lab7Tests
{
    private static readonly ILogger<NodeCluster> ClusterLogger = NullLogger<NodeCluster>.Instance;

    [Fact]
    public void Node_CreatesWithUniqueId()
    {
        using var cluster = CreateCluster(5);

        var nodes = cluster.GetNodes();
        Assert.Equal(5, nodes.Count);
        Assert.Equal(new[] { 1, 2, 3, 4, 5 }, nodes.Select(n => n.NodeId).Order());
    }

    [Fact]
    public void Node_HasUniqueIds()
    {
        using var cluster = CreateCluster(5);

        var ids = cluster.GetNodes().Select(n => n.NodeId).ToList();
        Assert.Equal(ids.Count, ids.Distinct().Count());
    }

    [Fact]
    public void Nodes_KnowTheirPeersAndCanExchangeMessages()
    {
        using var cluster = CreateCluster(5);

        Assert.Equal(new[] { 1, 2, 4, 5 }, cluster.GetNode(3)?.PeerIds);

        var delivered = cluster.SendMessage(1, 3, "test-message");
        cluster.FailNode(5);
        var rejected = cluster.SendMessage(1, 5, "unreachable");

        Assert.True(delivered.Delivered);
        Assert.Equal("test-message", delivered.Message);
        Assert.False(rejected.Delivered);
    }

    [Fact]
    public void Node_States_AvailableByDefault()
    {
        using var cluster = CreateCluster(5);

        var nodes = cluster.GetNodes();
        Assert.All(nodes, n => Assert.Equal("AVAILABLE", n.State));
    }

    [Fact]
    public void Node_Roles_FollowerByDefault()
    {
        using var cluster = CreateCluster(5);

        var nodes = cluster.GetNodes();
        Assert.All(nodes, n => Assert.Equal("FOLLOWER", n.Role));
    }

    [Fact]
    public void Cluster_ElectsLeaderWithHighestAvailableId()
    {
        using var cluster = CreateCluster(5);

        var result = cluster.ElectLeader();

        Assert.Equal("SUCCESS", result.Status);
        Assert.Equal(5, result.LeaderId);
        Assert.Equal("Node 5", result.LeaderName);
    }

    [Fact]
    public void Cluster_CannotElectFailedNodeAsLeader()
    {
        using var cluster = CreateCluster(5);

        cluster.FailNode(5);
        cluster.FailNode(4);

        var result = cluster.ElectLeader();

        Assert.Equal("SUCCESS", result.Status);
        Assert.Equal(3, result.LeaderId);
    }

    [Fact]
    public void Cluster_FailsWhenNoAvailableNodes()
    {
        using var cluster = CreateCluster(3);

        cluster.FailNode(1);
        cluster.FailNode(2);
        cluster.FailNode(3);

        var result = cluster.ElectLeader();

        Assert.Equal("FAILED", result.Status);
        Assert.Null(result.LeaderId);
        Assert.Contains("No available nodes", result.Error);
    }

    [Fact]
    public void Cluster_DetectsLeaderFailureAndReElects()
    {
        using var cluster = CreateCluster(5);

        var firstElection = cluster.ElectLeader();
        Assert.Equal(5, firstElection.LeaderId);

        cluster.FailNode(5);

        var secondElection = cluster.ElectLeader();
        Assert.Equal(4, secondElection.LeaderId);
    }

    [Fact]
    public void Cluster_CalculatesMajorityCorrectly()
    {
        using var cluster = CreateCluster(5);

        // All 5 available: majority = 5/2 + 1 = 3
        Assert.Equal(3, cluster.GetMajorityRequired());

        // Fail one node: 4 available: majority = 4/2 + 1 = 3
        cluster.FailNode(5);
        Assert.Equal(3, cluster.GetMajorityRequired());

        // Quorum is based on the configured cluster size and remains 3.
        cluster.FailNode(4);
        Assert.Equal(3, cluster.GetMajorityRequired());
    }

    [Fact]
    public void Cluster_AchievesConsensusWithMajority()
    {
        using var cluster = CreateCluster(5);

        cluster.ElectLeader();

        var result = cluster.ProposeValue(5, "ConfigurationVersion=10");

        Assert.Equal("SUCCESS", result.Status);
        Assert.True(result.ConsensusAchieved);
        Assert.Equal(5, result.YesVotes);
        Assert.Equal(0, result.NoVotes);
        Assert.Equal(3, result.MajorityRequired);
    }

    [Fact]
    public void Cluster_CannotAchieveConsensusWithoutMajority()
    {
        using var cluster = CreateCluster(5);

        // Fail 3 nodes: only 2 of 5 can vote, but quorum remains 3.
        cluster.FailNode(5);
        cluster.FailNode(4);
        cluster.FailNode(3);

        var election = cluster.ElectLeader();
        Assert.Equal(2, election.LeaderId);

        var result = cluster.ProposeValue(2, "TestProposal");

        Assert.Equal("FAILED", result.Status);
        Assert.False(result.ConsensusAchieved);
        Assert.Equal(2, result.YesVotes);
        Assert.Equal(3, result.NoVotes);
        Assert.Equal(3, result.MajorityRequired);
        Assert.Null(cluster.GetCommittedValue());
    }

    [Fact]
    public void Cluster_HandlesNodeFailureDuringVoting()
    {
        using var cluster = CreateCluster(5);

        cluster.ElectLeader();

        // Fail node 3 before voting
        cluster.FailNode(3);

        var result = cluster.ProposeValue(5, "TestProposal");

        Assert.Equal("SUCCESS", result.Status);
        Assert.Equal(4, result.YesVotes); // Nodes 1,2,4,5
        Assert.Equal(1, result.NoVotes);
        Assert.True(result.ConsensusAchieved);
    }

    [Fact]
    public void Cluster_RejectsProposalFromNonLeader()
    {
        using var cluster = CreateCluster(5);

        cluster.ElectLeader(); // Node 5 is leader

        var result = cluster.ProposeValue(1, "UnauthorizedProposal");

        Assert.Equal("FAILED", result.Status);
        Assert.False(result.ConsensusAchieved);
        Assert.Contains("not the current LEADER", result.Error);
    }

    [Fact]
    public void Cluster_RestoresNodeAfterFailure()
    {
        using var cluster = CreateCluster(5);

        cluster.FailNode(5);
        Assert.Equal(4, cluster.GetAvailableCount());

        cluster.RestoreNode(5);
        Assert.Equal(5, cluster.GetAvailableCount());
    }

    [Fact]
    public void Cluster_HeartbeatReturnsAliveForAvailableNode()
    {
        using var cluster = CreateCluster(5);

        var result = cluster.CheckHeartbeat(3);

        Assert.True(result);
    }

    [Fact]
    public void Cluster_HeartbeatReturnsFalseForFailedNode()
    {
        using var cluster = CreateCluster(5);

        cluster.FailNode(3);
        var result = cluster.CheckHeartbeat(3);

        Assert.False(result);
    }

    [Fact]
    public void HeartbeatTimeoutForFailedLeaderAutomaticallyElectsNextAvailableNode()
    {
        using var cluster = CreateCluster(5);
        Assert.Equal(5, cluster.ElectLeader().LeaderId);

        cluster.FailNode(5);
        var heartbeat = cluster.SendHeartbeat(2, 5);

        Assert.False(heartbeat.ResponseReceived);
        Assert.Equal(4, heartbeat.LeaderId);
        Assert.Equal(4, cluster.GetLeaderId());
        Assert.Single(cluster.GetNodes(), node => node.Role == "LEADER");
        Assert.Equal("FAILED", cluster.GetNode(5)?.State);
    }

    [Fact]
    public void HeartbeatFromFailedNodeIsRejected()
    {
        using var cluster = CreateCluster(5);
        cluster.FailNode(2);

        var error = Assert.Throws<ArgumentException>(() => cluster.SendHeartbeat(2, 5));

        Assert.Contains("cannot send a heartbeat", error.Message);
    }

    [Fact]
    public void Cluster_OnlyOneLeaderAtATime()
    {
        using var cluster = CreateCluster(5);

        var result1 = cluster.ElectLeader();
        var result2 = cluster.ElectLeader();

        Assert.Equal(result1.LeaderId, result2.LeaderId);
        Assert.NotNull(result1.LeaderId);
    }

    [Fact]
    public void Cluster_FailedNodeCannotVote()
    {
        using var cluster = CreateCluster(5);

        cluster.ElectLeader();
        cluster.FailNode(1);

        var result = cluster.ProposeValue(5, "TestProposal");

        // Nodes 2,3,4,5 vote YES; failed Node 1 contributes a NO.
        Assert.Equal(4, result.YesVotes);
        Assert.Equal(1, result.NoVotes);
        Assert.True(result.ConsensusAchieved);
    }

    [Fact]
    public void Cluster_RequiresConfiguredMajorityForFourAndThreeAvailableNodes()
    {
        using var oneFailed = CreateCluster(5);
        oneFailed.FailNode(5);
        Assert.Equal(4, oneFailed.ElectLeader().LeaderId);
        var fourVotes = oneFailed.ProposeValue(4, "ConfigurationVersion=10");
        Assert.True(fourVotes.ConsensusAchieved);
        Assert.Equal(4, fourVotes.YesVotes);
        Assert.Equal(1, fourVotes.NoVotes);
        Assert.Equal(3, fourVotes.MajorityRequired);
        Assert.Equal("ConfigurationVersion=10", oneFailed.GetCommittedValue());

        using var twoFailed = CreateCluster(5);
        twoFailed.FailNode(5);
        twoFailed.FailNode(4);
        Assert.Equal(3, twoFailed.ElectLeader().LeaderId);
        var threeVotes = twoFailed.ProposeValue(3, "ConfigurationVersion=11");
        Assert.True(threeVotes.ConsensusAchieved);
        Assert.Equal(3, threeVotes.YesVotes);
        Assert.Equal(2, threeVotes.NoVotes);
        Assert.Equal(3, threeVotes.MajorityRequired);
        Assert.Equal("ConfigurationVersion=11", twoFailed.GetCommittedValue());
    }

    [Fact]
    public void FailedConsensusDoesNotCommitProposedValue()
    {
        using var cluster = CreateCluster(5);
        cluster.FailNode(5);
        cluster.FailNode(4);
        cluster.FailNode(3);
        Assert.Equal(2, cluster.ElectLeader().LeaderId);

        var result = cluster.ProposeValue(2, "Uncommitted");

        Assert.False(result.ConsensusAchieved);
        Assert.Equal(2, result.YesVotes);
        Assert.Equal(3, result.NoVotes);
        Assert.Equal(3, result.MajorityRequired);
        Assert.Null(cluster.GetCommittedValue());
    }

    [Fact]
    public void FailedConsensusDoesNotReplacePreviouslyCommittedValue()
    {
        using var cluster = CreateCluster(5);
        Assert.Equal(5, cluster.ElectLeader().LeaderId);
        Assert.True(cluster.ProposeValue(5, "Committed").ConsensusAchieved);

        cluster.FailNode(5);
        cluster.FailNode(4);
        cluster.FailNode(3);
        Assert.Equal(2, cluster.ElectLeader().LeaderId);

        var result = cluster.ProposeValue(2, "Rejected");

        Assert.False(result.ConsensusAchieved);
        Assert.Equal("Committed", cluster.GetCommittedValue());
    }

    private static NodeCluster CreateCluster(int nodeCount) =>
        new(ClusterLogger, nodeCount);
}