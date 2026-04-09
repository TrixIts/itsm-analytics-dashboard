@IsTest
private class AgentforceTelemetryDashCtrlTest {
    @IsTest
    static void testTelemetryDashboard_DefaultWindowAndClassification() {
        Datetime nowValue = System.now();
        List<AgentforceTelemetryDashboardController.SessionTestInput> sessions =
            new List<AgentforceTelemetryDashboardController.SessionTestInput>{
                buildSession(
                    'voice-recent',
                    nowValue.addDays(-5),
                    'Voice',
                    'NikeVoiceAgent',
                    'Voice',
                    new Map<String, Integer>{ 'GeneralFAQ' => 2 },
                    new List<String>{ 'Input', 'Output', 'Input', 'Output' },
                    new List<String>()
                ),
                buildSession(
                    'voice-escalated',
                    nowValue.addDays(-2),
                    'Voice',
                    'NikeVoiceAgent',
                    'Voice',
                    new Map<String, Integer>{ 'StoreEscalation' => 1 },
                    new List<String>{ 'Input', 'Output' },
                    new List<String>()
                ),
                buildSession(
                    'messaging-followup',
                    nowValue.addDays(-1),
                    'Messaging',
                    'SlackAgent',
                    'Messaging',
                    new Map<String, Integer>{ 'AccountAccess' => 1 },
                    new List<String>{ 'Input', 'Output' },
                    new List<String>{ 'EmployeeRequestManagement.CreateIncidentForEmployee' }
                ),
                buildSession(
                    'too-old',
                    nowValue.addDays(-45),
                    'Voice',
                    'LegacyAgent',
                    'Voice',
                    new Map<String, Integer>{ 'LegacyTopic' => 3 },
                    new List<String>{ 'Input', 'Output' },
                    new List<String>()
                )
            };

        AgentforceTelemetryDashboardController.DashboardResponse response =
            AgentforceTelemetryDashboardController.getTelemetryDashboardForTest(999, 'ALL', 'ALL', sessions);

        System.assertEquals(30, response.daysBack);
        System.assertEquals('ALL', response.selectedChannel);
        System.assertEquals('ALL', response.selectedAgent);
        System.assertEquals(3, response.totalSessions);
        System.assertEquals(1, response.likelyDeflectedSessions);
        System.assertEquals(2, response.followUpSessions);
        System.assertEquals(0, response.abandonedSessions);
        System.assertEquals(0, response.unresolvedSessions);
        System.assertEquals(0, response.incompleteSessions);
        System.assertEquals(1, response.knowledgeSurfacedSessions);
        System.assertEquals(0, response.explicitSessionEndSessions);
        System.assertEquals(1, response.incidentActionSessions);
        System.assertEquals(1, response.workflowSignalSessions);
        System.assertEquals(1, response.escalationSessions);
        System.assertEquals(4, response.totalTurns);
        System.assertEquals(8, response.totalMessages);
        System.assertEquals(4, response.inputMessages);
        System.assertEquals(4, response.outputMessages);
        System.assertEquals(3, response.recentSessions.size());
        System.assertEquals('messaging-followup', response.recentSessions[0].sessionId);
        System.assertEquals('Incident / Case Signal', response.recentSessions[0].resultLabel);
        System.assertEquals('voice-escalated', response.recentSessions[1].sessionId);
        System.assertEquals('Escalated', response.recentSessions[1].resultLabel);
        System.assertEquals('voice-recent', response.recentSessions[2].sessionId);
        System.assertEquals('Likely Deflected', response.recentSessions[2].resultLabel);
        System.assertEquals(3, response.channelOptions.size());
        System.assertEquals('Messaging', response.channelOptions[1].value);
        System.assertEquals('Voice', response.channelOptions[2].value);
        System.assertEquals(3, response.agentOptions.size());
        System.assertEquals('NikeVoiceAgent', response.agentOptions[1].value);
        System.assertEquals('SlackAgent', response.agentOptions[2].value);
        System.assertEquals(null, response.emptyStateMessage);
    }

    @IsTest
    static void testTelemetryDashboard_ChannelAndAgentFiltering() {
        Datetime nowValue = System.now();
        List<AgentforceTelemetryDashboardController.SessionTestInput> sessions =
            new List<AgentforceTelemetryDashboardController.SessionTestInput>{
                buildSession(
                    'voice-agent-a',
                    nowValue.addDays(-3),
                    'Voice',
                    'AgentA',
                    'Voice',
                    new Map<String, Integer>{ 'GeneralHelp' => 1 },
                    new List<String>{ 'Input', 'Output' },
                    new List<String>()
                ),
                buildSession(
                    'voice-agent-b',
                    nowValue.addDays(-2),
                    'Voice',
                    'AgentB',
                    'Voice',
                    new Map<String, Integer>{ 'Troubleshooting' => 2 },
                    new List<String>{ 'Input', 'Output' },
                    new List<String>()
                ),
                buildSession(
                    'messaging-agent-c',
                    nowValue.addDays(-1),
                    'Messaging',
                    'AgentC',
                    'Messaging',
                    new Map<String, Integer>{ 'MessagingHelp' => 1 },
                    new List<String>{ 'Input', 'Output' },
                    new List<String>()
                )
            };

        AgentforceTelemetryDashboardController.DashboardResponse response =
            AgentforceTelemetryDashboardController.getTelemetryDashboardForTest(7, 'Voice', 'AgentB', sessions);

        System.assertEquals(7, response.daysBack);
        System.assertEquals('Voice', response.selectedChannel);
        System.assertEquals('AgentB', response.selectedAgent);
        System.assertEquals(1, response.totalSessions);
        System.assertEquals(1, response.likelyDeflectedSessions);
        System.assertEquals(0, response.followUpSessions);
        System.assertEquals(3, response.agentOptions.size(), 'Agent options should be scoped after the channel filter and before the final agent filter');
        System.assertEquals('AgentA', response.agentOptions[1].value);
        System.assertEquals('AgentB', response.agentOptions[2].value);
        System.assertEquals(1, response.channelMetrics[0].totalSessions, 'Channel metric should reflect the final filtered session set');
        System.assertEquals('AgentB', response.recentSessions[0].agentApiName);
    }

    @IsTest
    static void testTelemetryDashboard_DroppedVoiceSession() {
        Datetime nowValue = System.now();
        AgentforceTelemetryDashboardController.SessionTestInput droppedSession = buildSession(
            'voice-drop',
            nowValue.addMinutes(-10),
            'Voice',
            null,
            'Voice',
            new Map<String, Integer>(),
            new List<String>{ 'Output' },
            new List<String>()
        );
        droppedSession.explicitSessionEndAt = nowValue.addMinutes(-10).addSeconds(35);

        List<AgentforceTelemetryDashboardController.SessionTestInput> sessions =
            new List<AgentforceTelemetryDashboardController.SessionTestInput>{
                droppedSession
            };

        AgentforceTelemetryDashboardController.DashboardResponse response =
            AgentforceTelemetryDashboardController.getTelemetryDashboardForTest(30, 'ALL', 'ALL', sessions);

        System.assertEquals(1, response.totalSessions);
        System.assertEquals(0, response.likelyDeflectedSessions);
        System.assertEquals(0, response.followUpSessions);
        System.assertEquals(1, response.abandonedSessions);
        System.assertEquals(0, response.unresolvedSessions);
        System.assertEquals(1, response.incompleteSessions);
        System.assertEquals(1, response.explicitSessionEndSessions);
        System.assertEquals('Dropped / Abandoned', response.recentSessions[0].resultLabel);
        System.assertEquals(1, response.channelMetrics[0].abandonedSessions);
        System.assertEquals(1, response.agentMetrics[0].abandonedSessions);
    }

    @IsTest
    static void testTelemetryDashboard_UnresolvedMessagingSession() {
        Datetime nowValue = System.now();
        List<AgentforceTelemetryDashboardController.SessionTestInput> sessions =
            new List<AgentforceTelemetryDashboardController.SessionTestInput>{
                buildSession(
                    'messaging-unresolved',
                    nowValue.addMinutes(-20),
                    'Slack',
                    'IT_Service_Agent',
                    'Messaging',
                    new Map<String, Integer>(),
                    new List<String>{ 'Input', 'Input' },
                    new List<String>()
                )
            };

        AgentforceTelemetryDashboardController.DashboardResponse response =
            AgentforceTelemetryDashboardController.getTelemetryDashboardForTest(30, 'ALL', 'ALL', sessions);

        System.assertEquals(1, response.totalSessions);
        System.assertEquals(0, response.likelyDeflectedSessions);
        System.assertEquals(0, response.followUpSessions);
        System.assertEquals(0, response.abandonedSessions);
        System.assertEquals(1, response.unresolvedSessions);
        System.assertEquals(1, response.incompleteSessions);
        System.assertEquals('Unresolved', response.recentSessions[0].resultLabel);
        System.assertEquals(1, response.channelMetrics[0].unresolvedSessions);
        System.assertEquals(1, response.agentMetrics[0].unresolvedSessions);
    }

    @IsTest
    static void testTelemetryDashboard_KnowledgeSignalCountsAsPositiveClosureHint() {
        Datetime nowValue = System.now();
        AgentforceTelemetryDashboardController.SessionTestInput knowledgeSession = buildSession(
            'messaging-knowledge',
            nowValue.addMinutes(-15),
            'Slack',
            'IT_Service_Agent',
            'Messaging',
            new Map<String, Integer>{ 'KnowledgeHelp' => 1 },
            new List<String>{ 'Input', 'Output', 'Input', 'Output' },
            new List<String>{ 'Knowledge.SearchArticle' }
        );
        knowledgeSession.explicitSessionEndAt = nowValue.addMinutes(-12);

        AgentforceTelemetryDashboardController.DashboardResponse response =
            AgentforceTelemetryDashboardController.getTelemetryDashboardForTest(
                30,
                'ALL',
                'ALL',
                new List<AgentforceTelemetryDashboardController.SessionTestInput>{ knowledgeSession }
            );

        System.assertEquals(1, response.totalSessions);
        System.assertEquals(1, response.likelyDeflectedSessions);
        System.assertEquals(1, response.knowledgeSurfacedSessions);
        System.assertEquals(1, response.explicitSessionEndSessions);
        System.assertEquals(0, response.incompleteSessions);
        System.assertEquals('Likely Deflected', response.recentSessions[0].resultLabel);
        System.assertEquals(true, response.recentSessions[0].hasKnowledgeSignal);
        System.assertEquals(true, response.recentSessions[0].hasExplicitSessionEnd);
    }

    @IsTest
    static void testTelemetryDashboard_TopicTruncation() {
        Datetime nowValue = System.now();
        List<AgentforceTelemetryDashboardController.SessionTestInput> sessions =
            new List<AgentforceTelemetryDashboardController.SessionTestInput>();

        for (Integer i = 1; i <= 11; i++) {
            sessions.add(
                buildSession(
                    'session-' + i,
                    nowValue.addMinutes(-i),
                    'Voice',
                    'TopicAgent',
                    'Voice',
                    new Map<String, Integer>{ 'Topic' + i => i },
                    new List<String>{ 'Input', 'Output' },
                    new List<String>()
                )
            );
        }

        AgentforceTelemetryDashboardController.DashboardResponse response =
            AgentforceTelemetryDashboardController.getTelemetryDashboardForTest(30, 'ALL', 'ALL', sessions);

        System.assertEquals(10, response.topicMetrics.size());
        System.assertEquals('Topic11', response.topicMetrics[0].topic);
        System.assertEquals(11, response.topicMetrics[0].totalTurns);
        for (AgentforceTelemetryDashboardController.TopicMetric metric : response.topicMetrics) {
            System.assertNotEquals('Topic1', metric.topic, 'The lowest-volume topic should be trimmed off');
        }
    }

    @IsTest
    static void testTelemetryDashboard_EmptyStateAndNullInputs() {
        AgentforceTelemetryDashboardController.DashboardResponse response =
            AgentforceTelemetryDashboardController.getTelemetryDashboardForTest(30, 'ALL', 'ALL', null);

        System.assertEquals('No Agentforce telemetry matched the current filters.', response.emptyStateMessage);
        System.assertEquals(1, response.channelOptions.size());
        System.assertEquals('All', response.channelOptions[0].label);
        System.assertEquals(1, response.agentOptions.size());
        System.assertEquals(0, response.recentSessions.size());
        System.assertEquals(0, response.channelMetrics.size());
        System.assertEquals(0, response.agentMetrics.size());
        System.assertEquals(0, response.topicMetrics.size());
    }

    @IsTest
    static void testTelemetryDashboard_WorkflowSignalFromIncidentManagement() {
        Datetime nowValue = System.now();
        List<AgentforceTelemetryDashboardController.SessionTestInput> sessions =
            new List<AgentforceTelemetryDashboardController.SessionTestInput>{
                buildSession(
                    'incident-summary',
                    nowValue.addDays(-1),
                    'Slack',
                    'IT_Service_Agent',
                    'Messaging',
                    new Map<String, Integer>{ 'IncidentManagement_16jWt000000E6IT' => 2 },
                    new List<String>{ 'Input', 'Output' },
                    new List<String>{ 'IncidentManagement_16jWt000000E6IT.SummarizeIncident_179Wt0000006GRu' }
                )
            };

        AgentforceTelemetryDashboardController.DashboardResponse response =
            AgentforceTelemetryDashboardController.getTelemetryDashboardForTest(30, 'ALL', 'ALL', sessions);

        System.assertEquals(1, response.totalSessions);
        System.assertEquals(0, response.likelyDeflectedSessions);
        System.assertEquals(1, response.followUpSessions);
        System.assertEquals(0, response.incompleteSessions);
        System.assertEquals(1, response.workflowSignalSessions);
        System.assertEquals(0, response.incidentActionSessions);
        System.assertEquals('Workflow Follow-up', response.recentSessions[0].resultLabel);
    }

    @IsTest
    static void testTelemetryDashboard_WorkflowSignalFromTopicOnly() {
        Datetime nowValue = System.now();
        List<AgentforceTelemetryDashboardController.SessionTestInput> sessions =
            new List<AgentforceTelemetryDashboardController.SessionTestInput>{
                buildSession(
                    'incident-topic-only',
                    nowValue.addDays(-1),
                    'Slack',
                    'IT_Service_Agent',
                    'Messaging',
                    new Map<String, Integer>{ 'IncidentManagement_16jWt000000E6IT' => 1 },
                    new List<String>{ 'Input', 'Output' },
                    new List<String>()
                )
            };

        AgentforceTelemetryDashboardController.DashboardResponse response =
            AgentforceTelemetryDashboardController.getTelemetryDashboardForTest(30, 'ALL', 'ALL', sessions);

        System.assertEquals(1, response.totalSessions);
        System.assertEquals(0, response.likelyDeflectedSessions);
        System.assertEquals(1, response.followUpSessions);
        System.assertEquals(0, response.incompleteSessions);
        System.assertEquals(1, response.workflowSignalSessions);
        System.assertEquals(0, response.incidentActionSessions);
        System.assertEquals('Workflow Follow-up', response.recentSessions[0].resultLabel);
    }

    @IsTest
    static void testTelemetryDashboard_NormalizesUnknownChannelAndNotSetValues() {
        Datetime nowValue = System.now();
        List<AgentforceTelemetryDashboardController.SessionTestInput> sessions =
            new List<AgentforceTelemetryDashboardController.SessionTestInput>{
                buildSession(
                    'unknown-channel',
                    nowValue.addDays(-1),
                    'NOT_SET',
                    'UnknownAgent',
                    'Messaging',
                    new Map<String, Integer>{ 'GeneralFAQ' => 1 },
                    new List<String>{ 'Input', 'Output', 'Other' },
                    new List<String>()
                )
            };

        AgentforceTelemetryDashboardController.DashboardResponse response =
            AgentforceTelemetryDashboardController.getTelemetryDashboardForTest(30, 'ALL', 'ALL', sessions);

        System.assertEquals(1, response.totalSessions);
        System.assertEquals(1, response.likelyDeflectedSessions);
        System.assertEquals(0, response.incompleteSessions);
        System.assertEquals('Unknown', response.channelMetrics[0].channel);
        System.assertEquals(3, response.totalMessages);
        System.assertEquals(1, response.inputMessages);
        System.assertEquals(1, response.outputMessages);
    }

    private static AgentforceTelemetryDashboardController.SessionTestInput buildSession(
        String sessionId,
        Datetime startedAt,
        String channel,
        String agentApiName,
        String agentType,
        Map<String, Integer> topicCounts,
        List<String> messageTypes,
        List<String> actionNames
    ) {
        AgentforceTelemetryDashboardController.SessionTestInput input =
            new AgentforceTelemetryDashboardController.SessionTestInput();
        input.sessionId = sessionId;
        input.startedAt = startedAt;
        input.channel = channel;
        input.agentApiName = agentApiName;
        input.agentType = agentType;
        input.topicCounts = topicCounts;
        input.messageTypes = messageTypes;
        input.actionNames = actionNames;
        return input;
    }
}
