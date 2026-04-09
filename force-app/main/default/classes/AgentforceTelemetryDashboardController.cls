public with sharing class AgentforceTelemetryDashboardController {
    private static final Set<Integer> SUPPORTED_DAY_WINDOWS = new Set<Integer>{ 7, 30, 90 };
    private static final Integer MAX_TOPIC_ROWS = 10;
    private static final Integer MAX_RECENT_SESSIONS = 12;
    private static final String ALL_FILTER_VALUE = 'ALL';

    @AuraEnabled(cacheable=true)
    public static DashboardResponse getTelemetryDashboard(Integer daysBack, String channelFilter, String agentFilter) {
        Integer effectiveDays = normalizeDays(daysBack);
        String normalizedChannel = normalizeFilter(channelFilter);
        String normalizedAgent = normalizeFilter(agentFilter);
        Datetime threshold = System.now().addDays(-effectiveDays);

        Map<String, SessionAccumulator> allSessions = loadSessions(threshold);
        List<FilterOption> channelOptions = buildChannelOptions(allSessions.values());

        Map<String, SessionAccumulator> filteredSessions = filterSessionsByChannel(allSessions, normalizedChannel);
        loadParticipants(threshold, filteredSessions.values());
        List<FilterOption> agentOptions = buildAgentOptions(filteredSessions.values());

        if (normalizedAgent != null) {
            filteredSessions = filterSessionsByAgent(filteredSessions, normalizedAgent);
        }

        loadInteractions(threshold, filteredSessions.values());
        loadMessages(threshold, filteredSessions.values());
        loadActionSteps(threshold, filteredSessions.values());

        return buildResponse(
            effectiveDays,
            normalizedChannel,
            normalizedAgent,
            channelOptions,
            agentOptions,
            filteredSessions.values()
        );
    }

    @TestVisible
    private static DashboardResponse getTelemetryDashboardForTest(
        Integer daysBack,
        String channelFilter,
        String agentFilter,
        List<SessionTestInput> sessionInputs
    ) {
        Integer effectiveDays = normalizeDays(daysBack);
        String normalizedChannel = normalizeFilter(channelFilter);
        String normalizedAgent = normalizeFilter(agentFilter);
        Datetime threshold = System.now().addDays(-effectiveDays);

        Map<String, SessionAccumulator> allSessions = new Map<String, SessionAccumulator>();
        if (sessionInputs != null) {
            for (SessionTestInput input : sessionInputs) {
                SessionAccumulator session = buildSessionFromTestInput(input);
                if (session == null || session.startedAt == null || session.startedAt < threshold) {
                    continue;
                }
                allSessions.put(session.sessionId, session);
            }
        }

        List<FilterOption> channelOptions = buildChannelOptions(allSessions.values());
        Map<String, SessionAccumulator> filteredSessions = filterSessionsByChannel(allSessions, normalizedChannel);
        List<FilterOption> agentOptions = buildAgentOptions(filteredSessions.values());

        if (normalizedAgent != null) {
            filteredSessions = filterSessionsByAgent(filteredSessions, normalizedAgent);
        }

        return buildResponse(
            effectiveDays,
            normalizedChannel,
            normalizedAgent,
            channelOptions,
            agentOptions,
            filteredSessions.values()
        );
    }

    private static DashboardResponse buildResponse(
        Integer daysBack,
        String selectedChannel,
        String selectedAgent,
        List<FilterOption> channelOptions,
        List<FilterOption> agentOptions,
        List<SessionAccumulator> sessionValues
    ) {
        DashboardResponse response = new DashboardResponse();
        response.daysBack = daysBack;
        response.selectedChannel = String.isBlank(selectedChannel) ? ALL_FILTER_VALUE : selectedChannel;
        response.selectedAgent = String.isBlank(selectedAgent) ? ALL_FILTER_VALUE : selectedAgent;
        response.channelOptions = channelOptions;
        response.agentOptions = agentOptions;
        response.methodologyNote =
            'Session outcomes are telemetry-derived proxies. Because session end type is not populated in this org, sessions are classified from the observed topics, actions, agent assignment, knowledge/article signals, and explicit session-end timing.';
        response.channelMetrics = new List<ChannelMetric>();
        response.agentMetrics = new List<AgentMetric>();
        response.topicMetrics = new List<TopicMetric>();
        response.recentSessions = new List<RecentSession>();

        if (sessionValues.isEmpty()) {
            response.emptyStateMessage = 'No Agentforce telemetry matched the current filters.';
            return response;
        }

        Map<String, ChannelMetric> channelMetricMap = new Map<String, ChannelMetric>();
        Map<String, AgentMetric> agentMetricMap = new Map<String, AgentMetric>();
        Map<String, TopicMetric> topicMetricMap = new Map<String, TopicMetric>();

        List<SessionAccumulator> sessions = new List<SessionAccumulator>(sessionValues);
        sessions.sort();

        Integer totalSessions = 0;
        Integer likelyDeflectedSessions = 0;
        Integer followUpSessions = 0;
        Integer abandonedSessions = 0;
        Integer unresolvedSessions = 0;
        Integer incompleteSessions = 0;
        Integer knowledgeSurfacedSessions = 0;
        Integer explicitSessionEndSessions = 0;
        Integer incidentActionSessions = 0;
        Integer workflowSignalSessions = 0;
        Integer escalationSessions = 0;
        Integer totalTurns = 0;
        Integer totalMessages = 0;
        Integer inputMessages = 0;
        Integer outputMessages = 0;

        for (SessionAccumulator session : sessions) {
            totalSessions++;
            totalTurns += session.turnCount;
            totalMessages += session.messageCount;
            inputMessages += session.inputMessageCount;
            outputMessages += session.outputMessageCount;

            Boolean isLikelyDeflected = session.isLikelyDeflected();
            Boolean requiresOperationalFollowUp = session.requiresOperationalFollowUp();
            Boolean isDroppedSession = session.isDroppedSession();
            Boolean isUnresolvedSession = session.isUnresolvedSession();

            if (isLikelyDeflected) {
                likelyDeflectedSessions++;
            }
            if (requiresOperationalFollowUp) {
                followUpSessions++;
            }
            if (isDroppedSession) {
                abandonedSessions++;
                incompleteSessions++;
            }
            if (isUnresolvedSession) {
                unresolvedSessions++;
                incompleteSessions++;
            }
            if (session.hasKnowledgeSignal()) {
                knowledgeSurfacedSessions++;
            }
            if (session.hasExplicitSessionEnd()) {
                explicitSessionEndSessions++;
            }
            if (session.hasIncidentAction) {
                incidentActionSessions++;
            }
            if (session.hasWorkflowSignal()) {
                workflowSignalSessions++;
            }
            if (session.hasEscalationTopic) {
                escalationSessions++;
            }

            String channelKey = String.isBlank(session.channel) ? 'Unknown' : session.channel;
            if (!channelMetricMap.containsKey(channelKey)) {
                ChannelMetric metric = new ChannelMetric();
                metric.channel = channelKey;
                channelMetricMap.put(channelKey, metric);
            }
            ChannelMetric channelMetric = channelMetricMap.get(channelKey);
            channelMetric.totalSessions++;
            channelMetric.totalTurns += session.turnCount;
            channelMetric.totalMessages += session.messageCount;
            if (isLikelyDeflected) {
                channelMetric.likelyDeflectedSessions++;
            }
            if (requiresOperationalFollowUp) {
                channelMetric.followUpSessions++;
            }
            if (isDroppedSession) {
                channelMetric.abandonedSessions++;
                channelMetric.incompleteSessions++;
            }
            if (isUnresolvedSession) {
                channelMetric.unresolvedSessions++;
                channelMetric.incompleteSessions++;
            }
            if (session.hasIncidentAction) {
                channelMetric.incidentActionSessions++;
            }
            if (session.hasWorkflowSignal()) {
                channelMetric.workflowSignalSessions++;
            }
            if (session.hasEscalationTopic) {
                channelMetric.escalationSessions++;
            }

            String agentKey = String.isBlank(session.agentApiName) ? 'Unknown Agent' : session.agentApiName;
            if (!agentMetricMap.containsKey(agentKey)) {
                AgentMetric metric = new AgentMetric();
                metric.agentApiName = agentKey;
                metric.agentType = session.agentType;
                agentMetricMap.put(agentKey, metric);
            }
            AgentMetric agentMetric = agentMetricMap.get(agentKey);
            agentMetric.totalSessions++;
            if (isLikelyDeflected) {
                agentMetric.likelyDeflectedSessions++;
            }
            if (requiresOperationalFollowUp) {
                agentMetric.followUpSessions++;
            }
            if (isDroppedSession) {
                agentMetric.abandonedSessions++;
                agentMetric.incompleteSessions++;
            }
            if (isUnresolvedSession) {
                agentMetric.unresolvedSessions++;
                agentMetric.incompleteSessions++;
            }
            if (session.hasIncidentAction) {
                agentMetric.incidentActionSessions++;
            }
            if (session.hasWorkflowSignal()) {
                agentMetric.workflowSignalSessions++;
            }
            if (session.hasEscalationTopic) {
                agentMetric.escalationSessions++;
            }

            for (String topic : session.topicCounts.keySet()) {
                if (!topicMetricMap.containsKey(topic)) {
                    TopicMetric metric = new TopicMetric();
                    metric.topic = topic;
                    topicMetricMap.put(topic, metric);
                }
                TopicMetric topicMetric = topicMetricMap.get(topic);
                topicMetric.totalTurns += session.topicCounts.get(topic);
                if (!topicMetric.sessionIds.contains(session.sessionId)) {
                    topicMetric.sessionIds.add(session.sessionId);
                    topicMetric.totalSessions++;
                    if (isLikelyDeflected) {
                        topicMetric.likelyDeflectedSessions++;
                    }
                    if (requiresOperationalFollowUp) {
                        topicMetric.followUpSessions++;
                    }
                    if (isDroppedSession) {
                        topicMetric.abandonedSessions++;
                        topicMetric.incompleteSessions++;
                    }
                    if (isUnresolvedSession) {
                        topicMetric.unresolvedSessions++;
                        topicMetric.incompleteSessions++;
                    }
                    if (session.hasIncidentAction) {
                        topicMetric.incidentActionSessions++;
                    }
                    if (session.hasWorkflowSignal()) {
                        topicMetric.workflowSignalSessions++;
                    }
                    if (session.hasEscalationTopic) {
                        topicMetric.escalationSessions++;
                    }
                }
            }

            if (response.recentSessions.size() < MAX_RECENT_SESSIONS) {
                response.recentSessions.add(buildRecentSession(session));
            }
        }

        response.totalSessions = totalSessions;
        response.likelyDeflectedSessions = likelyDeflectedSessions;
        response.followUpSessions = followUpSessions;
        response.abandonedSessions = abandonedSessions;
        response.unresolvedSessions = unresolvedSessions;
        response.incompleteSessions = incompleteSessions;
        response.knowledgeSurfacedSessions = knowledgeSurfacedSessions;
        response.explicitSessionEndSessions = explicitSessionEndSessions;
        response.incidentActionSessions = incidentActionSessions;
        response.workflowSignalSessions = workflowSignalSessions;
        response.escalationSessions = escalationSessions;
        response.totalTurns = totalTurns;
        response.totalMessages = totalMessages;
        response.inputMessages = inputMessages;
        response.outputMessages = outputMessages;
        response.likelyDeflectionRate = ratio(likelyDeflectedSessions, totalSessions);
        response.followUpRate = ratio(followUpSessions, totalSessions);
        response.abandonedRate = ratio(abandonedSessions, totalSessions);
        response.unresolvedRate = ratio(unresolvedSessions, totalSessions);
        response.incompleteRate = ratio(incompleteSessions, totalSessions);
        response.knowledgeSurfacedRate = ratio(knowledgeSurfacedSessions, totalSessions);
        response.explicitSessionEndRate = ratio(explicitSessionEndSessions, totalSessions);
        response.incidentSignalRate = ratio(incidentActionSessions, totalSessions);
        response.workflowSignalRate = ratio(workflowSignalSessions, totalSessions);

        response.channelMetrics = new List<ChannelMetric>(channelMetricMap.values());
        for (ChannelMetric metric : response.channelMetrics) {
            metric.likelyDeflectionRate = ratio(metric.likelyDeflectedSessions, metric.totalSessions);
        }
        response.channelMetrics.sort();

        response.agentMetrics = new List<AgentMetric>(agentMetricMap.values());
        for (AgentMetric metric : response.agentMetrics) {
            metric.likelyDeflectionRate = ratio(metric.likelyDeflectedSessions, metric.totalSessions);
        }
        response.agentMetrics.sort();

        response.topicMetrics = new List<TopicMetric>(topicMetricMap.values());
        for (TopicMetric metric : response.topicMetrics) {
            metric.likelyDeflectionRate = ratio(metric.likelyDeflectedSessions, metric.totalSessions);
            metric.sessionIds = null;
        }
        response.topicMetrics.sort();
        if (response.topicMetrics.size() > MAX_TOPIC_ROWS) {
            List<TopicMetric> limitedTopics = new List<TopicMetric>();
            for (Integer i = 0; i < MAX_TOPIC_ROWS; i++) {
                limitedTopics.add(response.topicMetrics[i]);
            }
            response.topicMetrics = limitedTopics;
        }

        return response;
    }

    private static RecentSession buildRecentSession(SessionAccumulator session) {
        RecentSession item = new RecentSession();
        item.sessionId = session.sessionId;
        item.channel = session.channel;
        item.agentApiName = session.agentApiName;
        item.agentType = session.agentType;
        item.primaryTopic = session.getPrimaryTopic();
        item.startedAt = session.startedAt;
        item.turnCount = session.turnCount;
        item.messageCount = session.messageCount;
        item.hasIncidentAction = session.hasIncidentAction;
        item.hasEscalationTopic = session.hasEscalationTopic;
        item.hasKnowledgeSignal = session.hasKnowledgeSignal();
        item.hasExplicitSessionEnd = session.hasExplicitSessionEnd();
        item.resultLabel = session.getResultLabel();
        item.resultVariant = session.getResultVariant();
        item.relatedVoiceCallId = session.relatedVoiceCallId;
        item.relatedMessagingSessionId = session.relatedMessagingSessionId;
        return item;
    }

    private static Map<String, SessionAccumulator> loadSessions(Datetime threshold) {
        Map<String, SessionAccumulator> sessions = new Map<String, SessionAccumulator>();
        String soql =
            'SELECT ssot__Id__c, ssot__StartTimestamp__c, ssot__AiAgentChannelType__c, ' +
            'ssot__RelatedVoiceCallId__c, ssot__RelatedMessagingSessionId__c ' +
            'FROM ssot__AiAgentSession__dlm ' +
            'WHERE ssot__StartTimestamp__c >= :threshold';

        for (SObject row : Database.query(soql, AccessLevel.USER_MODE)) {
            SessionAccumulator session = new SessionAccumulator();
            session.sessionId = (String) row.get('ssot__Id__c');
            session.startedAt = (Datetime) row.get('ssot__StartTimestamp__c');
            session.channel = normalizeDisplayValue((String) row.get('ssot__AiAgentChannelType__c'));
            session.relatedVoiceCallId = normalizeDisplayValue((String) row.get('ssot__RelatedVoiceCallId__c'));
            session.relatedMessagingSessionId = normalizeDisplayValue((String) row.get('ssot__RelatedMessagingSessionId__c'));
            sessions.put(session.sessionId, session);
        }
        return sessions;
    }

    private static void loadParticipants(Datetime threshold, List<SessionAccumulator> sessions) {
        if (sessions.isEmpty()) {
            return;
        }

        Set<String> sessionIds = new Set<String>();
        for (SessionAccumulator session : sessions) {
            sessionIds.add(session.sessionId);
        }

        String soql =
            'SELECT ssot__AiAgentSessionId__c, ssot__AiAgentApiName__c, ssot__AiAgentType__c ' +
            'FROM ssot__AiAgentSessionParticipant__dlm ' +
            'WHERE ssot__StartTimestamp__c >= :threshold ' +
            'AND ssot__AiAgentSessionParticipantRole__c = \'AGENT\' ' +
            'AND ssot__AiAgentSessionId__c IN :sessionIds';

        Map<String, SessionAccumulator> byId = toSessionMap(sessions);
        for (SObject row : Database.query(soql, AccessLevel.USER_MODE)) {
            String sessionId = (String) row.get('ssot__AiAgentSessionId__c');
            if (!byId.containsKey(sessionId)) {
                continue;
            }
            SessionAccumulator session = byId.get(sessionId);
            if (String.isBlank(session.agentApiName)) {
                session.agentApiName = normalizeDisplayValue((String) row.get('ssot__AiAgentApiName__c'));
                session.agentType = normalizeDisplayValue((String) row.get('ssot__AiAgentType__c'));
            }
        }
    }

    private static void loadInteractions(Datetime threshold, List<SessionAccumulator> sessions) {
        if (sessions.isEmpty()) {
            return;
        }

        Set<String> sessionIds = new Set<String>();
        for (SessionAccumulator session : sessions) {
            sessionIds.add(session.sessionId);
        }

        String soql =
            'SELECT ssot__Id__c, ssot__AiAgentSessionId__c, ssot__AiAgentInteractionType__c, ' +
            'ssot__TopicApiName__c, ssot__StartTimestamp__c, ssot__EndTimestamp__c ' +
            'FROM ssot__AiAgentInteraction__dlm ' +
            'WHERE ssot__StartTimestamp__c >= :threshold ' +
            'AND ssot__AiAgentSessionId__c IN :sessionIds';

        Map<String, SessionAccumulator> byId = toSessionMap(sessions);
        for (SObject row : Database.query(soql, AccessLevel.USER_MODE)) {
            String sessionId = (String) row.get('ssot__AiAgentSessionId__c');
            if (!byId.containsKey(sessionId)) {
                continue;
            }

            SessionAccumulator session = byId.get(sessionId);
            String interactionId = (String) row.get('ssot__Id__c');
            String interactionType = normalizeDisplayValue((String) row.get('ssot__AiAgentInteractionType__c'));
            String topic = normalizeDisplayValue((String) row.get('ssot__TopicApiName__c'));
            Datetime interactionStart = (Datetime) row.get('ssot__StartTimestamp__c');
            Datetime interactionEnd = (Datetime) row.get('ssot__EndTimestamp__c');

            session.interactionIds.add(interactionId);
            session.interactionToTopic.put(interactionId, topic);
            session.registerInteractionTiming(interactionType, interactionStart, interactionEnd);

            if ('TURN'.equalsIgnoreCase(interactionType)) {
                session.turnCount++;
                session.incrementTopic(topic);
            }
        }
    }

    private static void loadMessages(Datetime threshold, List<SessionAccumulator> sessions) {
        if (sessions.isEmpty()) {
            return;
        }

        Set<String> sessionIds = new Set<String>();
        for (SessionAccumulator session : sessions) {
            sessionIds.add(session.sessionId);
        }

        String soql =
            'SELECT ssot__AiAgentSessionId__c, ssot__AiAgentInteractionMessageType__c, ssot__MessageSentTimestamp__c ' +
            'FROM ssot__AiAgentInteractionMessage__dlm ' +
            'WHERE ssot__MessageSentTimestamp__c >= :threshold ' +
            'AND ssot__AiAgentSessionId__c IN :sessionIds';

        Map<String, SessionAccumulator> byId = toSessionMap(sessions);
        for (SObject row : Database.query(soql, AccessLevel.USER_MODE)) {
            String sessionId = (String) row.get('ssot__AiAgentSessionId__c');
            if (!byId.containsKey(sessionId)) {
                continue;
            }
            byId.get(sessionId).incrementMessage(
                (String) row.get('ssot__AiAgentInteractionMessageType__c'),
                (Datetime) row.get('ssot__MessageSentTimestamp__c')
            );
        }
    }

    private static void loadActionSteps(Datetime threshold, List<SessionAccumulator> sessions) {
        if (sessions.isEmpty()) {
            return;
        }

        Set<String> interactionIds = new Set<String>();
        Map<String, SessionAccumulator> interactionToSession = new Map<String, SessionAccumulator>();
        for (SessionAccumulator session : sessions) {
            for (String interactionId : session.interactionIds) {
                interactionIds.add(interactionId);
                interactionToSession.put(interactionId, session);
            }
        }
        if (interactionIds.isEmpty()) {
            return;
        }

        String soql =
            'SELECT ssot__AiAgentInteractionId__c, ssot__Name__c ' +
            'FROM ssot__AiAgentInteractionStep__dlm ' +
            'WHERE ssot__StartTimestamp__c >= :threshold ' +
            'AND ssot__AiAgentInteractionStepType__c = \'ACTION_STEP\' ' +
            'AND ssot__AiAgentInteractionId__c IN :interactionIds';

        for (SObject row : Database.query(soql, AccessLevel.USER_MODE)) {
            String interactionId = (String) row.get('ssot__AiAgentInteractionId__c');
            if (!interactionToSession.containsKey(interactionId)) {
                continue;
            }
            interactionToSession.get(interactionId).registerAction((String) row.get('ssot__Name__c'));
        }
    }

    private static Map<String, SessionAccumulator> filterSessionsByChannel(
        Map<String, SessionAccumulator> sessions,
        String channelFilter
    ) {
        if (String.isBlank(channelFilter)) {
            return new Map<String, SessionAccumulator>(sessions);
        }

        Map<String, SessionAccumulator> filtered = new Map<String, SessionAccumulator>();
        for (SessionAccumulator session : sessions.values()) {
            if (channelFilter == session.channel) {
                filtered.put(session.sessionId, session);
            }
        }
        return filtered;
    }

    private static Map<String, SessionAccumulator> filterSessionsByAgent(
        Map<String, SessionAccumulator> sessions,
        String agentFilter
    ) {
        if (String.isBlank(agentFilter)) {
            return sessions;
        }

        Map<String, SessionAccumulator> filtered = new Map<String, SessionAccumulator>();
        for (SessionAccumulator session : sessions.values()) {
            if (agentFilter == session.agentApiName) {
                filtered.put(session.sessionId, session);
            }
        }
        return filtered;
    }

    private static Map<String, SessionAccumulator> toSessionMap(List<SessionAccumulator> sessions) {
        Map<String, SessionAccumulator> mapById = new Map<String, SessionAccumulator>();
        for (SessionAccumulator session : sessions) {
            mapById.put(session.sessionId, session);
        }
        return mapById;
    }

    private static List<FilterOption> buildChannelOptions(Iterable<SessionAccumulator> sessions) {
        Set<String> values = new Set<String>();
        for (SessionAccumulator session : sessions) {
            values.add(session.channel);
        }
        return buildOptions(values);
    }

    private static List<FilterOption> buildAgentOptions(Iterable<SessionAccumulator> sessions) {
        Set<String> values = new Set<String>();
        for (SessionAccumulator session : sessions) {
            if (!String.isBlank(session.agentApiName)) {
                values.add(session.agentApiName);
            }
        }
        return buildOptions(values);
    }

    private static List<FilterOption> buildOptions(Set<String> values) {
        List<String> sortedValues = new List<String>(values);
        sortedValues.sort();

        List<FilterOption> options = new List<FilterOption>();
        FilterOption allOption = new FilterOption();
        allOption.label = 'All';
        allOption.value = ALL_FILTER_VALUE;
        options.add(allOption);

        for (String value : sortedValues) {
            if (String.isBlank(value)) {
                continue;
            }
            FilterOption option = new FilterOption();
            option.label = value;
            option.value = value;
            options.add(option);
        }
        return options;
    }

    private static Decimal ratio(Integer numerator, Integer denominator) {
        if (denominator == null || denominator == 0) {
            return 0;
        }
        return Decimal.valueOf(numerator) / Decimal.valueOf(denominator);
    }

    private static Integer normalizeDays(Integer daysBack) {
        if (daysBack == null || !SUPPORTED_DAY_WINDOWS.contains(daysBack)) {
            return 30;
        }
        return daysBack;
    }

    private static String normalizeFilter(String filterValue) {
        if (String.isBlank(filterValue) || ALL_FILTER_VALUE == filterValue) {
            return null;
        }
        return filterValue;
    }

    private static String normalizeDisplayValue(String value) {
        if (String.isBlank(value) || 'NOT_SET' == value) {
            return null;
        }
        return value;
    }

    @TestVisible
    private static SessionAccumulator buildSessionFromTestInput(SessionTestInput input) {
        if (input == null || String.isBlank(input.sessionId)) {
            return null;
        }

        SessionAccumulator session = new SessionAccumulator();
        session.sessionId = input.sessionId;
        session.startedAt = input.startedAt;
        session.channel = normalizeDisplayValue(input.channel);
        session.relatedVoiceCallId = normalizeDisplayValue(input.relatedVoiceCallId);
        session.relatedMessagingSessionId = normalizeDisplayValue(input.relatedMessagingSessionId);
        session.agentApiName = normalizeDisplayValue(input.agentApiName);
        session.agentType = normalizeDisplayValue(input.agentType);
        session.lastActivityAt = input.lastActivityAt;
        session.explicitSessionEndAt = input.explicitSessionEndAt;
        session.hasSessionEndInteraction = input.explicitSessionEndAt != null;

        if (input.topicCounts != null) {
            for (String topic : input.topicCounts.keySet()) {
                Integer count = input.topicCounts.get(topic);
                Integer safeCount = count == null || count < 0 ? 0 : count;
                if (safeCount == 0) {
                    continue;
                }
                String normalizedTopic = String.isBlank(topic) ? 'Other' : topic;
                session.topicCounts.put(normalizedTopic, safeCount);
                session.turnCount += safeCount;
                if (isEscalationTopic(normalizedTopic)) {
                    session.hasEscalationTopic = true;
                }
                if (isRecordManagementTopic(normalizedTopic)) {
                    session.hasWorkflowTopicSignal = true;
                }
                if (isKnowledgeTopic(normalizedTopic)) {
                    session.hasKnowledgeTopicSignal = true;
                }
            }
        }

        if (input.messageTypes != null) {
            for (String messageType : input.messageTypes) {
                session.incrementMessage(messageType, null);
            }
        }

        if (input.actionNames != null) {
            for (String actionName : input.actionNames) {
                session.registerAction(actionName);
            }
        }

        if (session.lastActivityAt == null) {
            session.lastActivityAt = session.explicitSessionEndAt == null ? session.startedAt : session.explicitSessionEndAt;
        }

        return session;
    }

    private class SessionAccumulator implements Comparable {
        public String sessionId;
        public Datetime startedAt;
        public String channel;
        public String relatedVoiceCallId;
        public String relatedMessagingSessionId;
        public String agentApiName;
        public String agentType;
        public Datetime lastActivityAt;
        public Datetime explicitSessionEndAt;
        public Integer turnCount = 0;
        public Integer messageCount = 0;
        public Integer inputMessageCount = 0;
        public Integer outputMessageCount = 0;
        public Boolean hasIncidentAction = false;
        public Boolean hasWorkflowAction = false;
        public Boolean hasWorkflowTopicSignal = false;
        public Boolean hasKnowledgeAction = false;
        public Boolean hasKnowledgeTopicSignal = false;
        public Boolean hasEscalationTopic = false;
        public Boolean hasSessionEndInteraction = false;
        public Set<String> interactionIds = new Set<String>();
        public Map<String, String> interactionToTopic = new Map<String, String>();
        public Map<String, Integer> topicCounts = new Map<String, Integer>();

        public void incrementTopic(String topicValue) {
            String topic = String.isBlank(topicValue) ? 'Other' : topicValue;
            topicCounts.put(topic, (topicCounts.containsKey(topic) ? topicCounts.get(topic) : 0) + 1);
            if (isEscalationTopic(topic)) {
                hasEscalationTopic = true;
            }
            if (isRecordManagementTopic(topic)) {
                hasWorkflowTopicSignal = true;
            }
            if (isKnowledgeTopic(topic)) {
                hasKnowledgeTopicSignal = true;
            }
        }

        public void incrementMessage(String messageType, Datetime messageSentAt) {
            messageCount++;
            if ('Input'.equalsIgnoreCase(messageType)) {
                inputMessageCount++;
            } else if ('Output'.equalsIgnoreCase(messageType)) {
                outputMessageCount++;
            }
            if (messageSentAt != null && (lastActivityAt == null || messageSentAt > lastActivityAt)) {
                lastActivityAt = messageSentAt;
            }
        }

        public void registerAction(String actionName) {
            if (isIncidentAction(actionName)) {
                hasIncidentAction = true;
            }
            if (isWorkflowAction(actionName)) {
                hasWorkflowAction = true;
            }
            if (isKnowledgeAction(actionName)) {
                hasKnowledgeAction = true;
            }
        }

        public void registerInteractionTiming(String interactionType, Datetime interactionStart, Datetime interactionEnd) {
            Datetime candidate = interactionEnd == null ? interactionStart : interactionEnd;
            if (candidate != null && (lastActivityAt == null || candidate > lastActivityAt)) {
                lastActivityAt = candidate;
            }

            if ('SESSION_END'.equalsIgnoreCase(interactionType)) {
                hasSessionEndInteraction = true;
                explicitSessionEndAt = candidate == null ? interactionStart : candidate;
            }
        }

        public Boolean requiresOperationalFollowUp() {
            return hasEscalationTopic || hasWorkflowSignal();
        }

        public Boolean hasKnowledgeSignal() {
            return hasKnowledgeAction || hasKnowledgeTopicSignal;
        }

        public Boolean hasExplicitSessionEnd() {
            return hasSessionEndInteraction || explicitSessionEndAt != null;
        }

        public Integer getSessionDurationSeconds() {
            if (startedAt == null) {
                return null;
            }
            Datetime endedAt = explicitSessionEndAt == null ? lastActivityAt : explicitSessionEndAt;
            if (endedAt == null || endedAt < startedAt) {
                return null;
            }
            Long durationMs = endedAt.getTime() - startedAt.getTime();
            return Integer.valueOf(Math.floor(durationMs / 1000));
        }

        private Boolean endedQuickly() {
            Integer durationSeconds = getSessionDurationSeconds();
            if (durationSeconds == null || !hasExplicitSessionEnd()) {
                return false;
            }
            return durationSeconds <= (isVoiceChannel() ? 90 : 180);
        }

        private Boolean hasMeaningfulEngagement() {
            Integer durationSeconds = getSessionDurationSeconds();
            return inputMessageCount > 0 &&
                outputMessageCount > 0 &&
                (turnCount > 1 || messageCount >= 4 || (durationSeconds != null && durationSeconds >= 120));
        }

        public Boolean isDroppedSession() {
            if (requiresOperationalFollowUp()) {
                return false;
            }

            if (hasKnowledgeSignal()) {
                return false;
            }

            if (isVoiceChannel() && !hasKnownAgent() && endedQuickly() && messageCount <= 2 && turnCount <= 1) {
                return true;
            }

            if (!isVoiceChannel() && hasExplicitSessionEnd() && outputMessageCount > 0 && inputMessageCount == 0 && turnCount <= 1) {
                return true;
            }

            if (!isVoiceChannel() && endedQuickly() && outputMessageCount > inputMessageCount && inputMessageCount <= 1 && turnCount <= 1) {
                return true;
            }

            return endedQuickly() && messageCount <= 1 && turnCount == 0;
        }

        public Boolean isUnresolvedSession() {
            if (requiresOperationalFollowUp() || isDroppedSession()) {
                return false;
            }

            if (hasKnowledgeSignal()) {
                return false;
            }

            if (!hasKnownAgent() && messageCount > 2) {
                return true;
            }

            if (outputMessageCount == 0 && inputMessageCount > 0) {
                return true;
            }

            if (hasExplicitSessionEnd() && !hasMeaningfulEngagement()) {
                return true;
            }

            return !hasExplicitSessionEnd() && !hasMeaningfulEngagement();
        }

        public Boolean isLikelyDeflected() {
            return !requiresOperationalFollowUp() && !isDroppedSession() && !isUnresolvedSession();
        }

        public Boolean hasWorkflowSignal() {
            return hasIncidentAction || hasWorkflowAction || hasWorkflowTopicSignal;
        }

        private Boolean isVoiceChannel() {
            String normalizedChannel = String.isBlank(channel) ? '' : channel.toLowerCase();
            return !String.isBlank(relatedVoiceCallId) ||
                normalizedChannel.contains('voice') ||
                normalizedChannel.contains('pstn') ||
                normalizedChannel.contains('phone');
        }

        private Boolean hasKnownAgent() {
            if (String.isBlank(agentApiName)) {
                return false;
            }
            String normalizedAgent = agentApiName.toLowerCase();
            return normalizedAgent != 'unknown' && normalizedAgent != 'unknown agent';
        }

        public String getPrimaryTopic() {
            String topTopic = null;
            Integer topCount = -1;
            for (String topic : topicCounts.keySet()) {
                Integer count = topicCounts.get(topic);
                if (count > topCount) {
                    topCount = count;
                    topTopic = topic;
                }
            }
            return topTopic == null ? 'Other' : topTopic;
        }

        public String getResultLabel() {
            if (hasIncidentAction) {
                return 'Incident / Case Signal';
            }
            if (hasEscalationTopic) {
                return 'Escalated';
            }
            if (hasWorkflowSignal()) {
                return 'Workflow Follow-up';
            }
            if (isDroppedSession()) {
                return 'Dropped / Abandoned';
            }
            if (isUnresolvedSession()) {
                return 'Unresolved';
            }
            return 'Likely Deflected';
        }

        public String getResultVariant() {
            if (hasIncidentAction) {
                return 'error';
            }
            if (hasEscalationTopic) {
                return 'warning';
            }
            if (hasWorkflowSignal()) {
                return 'warning';
            }
            if (isDroppedSession()) {
                return 'warning';
            }
            if (isUnresolvedSession()) {
                return 'warning';
            }
            return 'success';
        }

        public Integer compareTo(Object other) {
            SessionAccumulator rhs = (SessionAccumulator) other;
            if (startedAt == rhs.startedAt) {
                return 0;
            }
            if (startedAt == null) {
                return 1;
            }
            if (rhs.startedAt == null) {
                return -1;
            }
            return startedAt > rhs.startedAt ? -1 : 1;
        }
    }

    private static Boolean isEscalationTopic(String topic) {
        if (String.isBlank(topic) || 'Other' == topic || 'NOT_SET' == topic) {
            return false;
        }
        String lowerTopic = topic.toLowerCase();
        return lowerTopic.contains('escalation') || lowerTopic.contains('handoff') || lowerTopic.contains('transfer');
    }

    private static Boolean isRecordManagementTopic(String topic) {
        if (String.isBlank(topic) || 'Other' == topic || 'NOT_SET' == topic) {
            return false;
        }
        String lowerTopic = topic.toLowerCase();
        return lowerTopic.contains('incidentmanagement') ||
            lowerTopic.contains('problemmanagement') ||
            lowerTopic.contains('changerequestmanagement');
    }

    private static Boolean isKnowledgeTopic(String topic) {
        if (String.isBlank(topic) || 'Other' == topic || 'NOT_SET' == topic) {
            return false;
        }
        String lowerTopic = topic.toLowerCase();
        return lowerTopic.contains('knowledge') ||
            lowerTopic.contains('article') ||
            lowerTopic.contains('faq') ||
            lowerTopic.contains('answer');
    }

    private static Boolean isIncidentAction(String actionName) {
        if (String.isBlank(actionName)) {
            return false;
        }
        String normalized = actionName.toLowerCase();
        return normalized.contains('createincident') ||
            normalized.contains('create_incident') ||
            normalized.contains('createcase') ||
            normalized.contains('create_case') ||
            normalized.contains('create ticket') ||
            normalized.contains('createticket');
    }

    private static Boolean isWorkflowAction(String actionName) {
        if (String.isBlank(actionName)) {
            return false;
        }
        String normalized = actionName.toLowerCase();
        return isIncidentAction(actionName) ||
            normalized.contains('incidentmanagement') ||
            normalized.contains('problemmanagement') ||
            normalized.contains('changerequestmanagement') ||
            normalized.contains('summarizeincident') ||
            normalized.contains('identifyrecordbyname') ||
            normalized.contains('evaluateproblemcreationrequirement') ||
            normalized.contains('createproblemresolutionsummary') ||
            normalized.contains('proposeresolutionsummaryforproblem') ||
            normalized.contains('summarizechangerequest');
    }

    private static Boolean isKnowledgeAction(String actionName) {
        if (String.isBlank(actionName)) {
            return false;
        }
        String normalized = actionName.toLowerCase();
        return normalized.contains('knowledge') ||
            normalized.contains('article') ||
            normalized.contains('faq') ||
            normalized.contains('recommendation') ||
            normalized.contains('answer');
    }

    public class DashboardResponse {
        @AuraEnabled public Integer daysBack;
        @AuraEnabled public String selectedChannel;
        @AuraEnabled public String selectedAgent;
        @AuraEnabled public Integer totalSessions;
        @AuraEnabled public Integer likelyDeflectedSessions;
        @AuraEnabled public Integer followUpSessions;
        @AuraEnabled public Integer abandonedSessions;
        @AuraEnabled public Integer unresolvedSessions;
        @AuraEnabled public Integer incompleteSessions;
        @AuraEnabled public Integer knowledgeSurfacedSessions;
        @AuraEnabled public Integer explicitSessionEndSessions;
        @AuraEnabled public Integer incidentActionSessions;
        @AuraEnabled public Integer workflowSignalSessions;
        @AuraEnabled public Integer escalationSessions;
        @AuraEnabled public Integer totalTurns;
        @AuraEnabled public Integer totalMessages;
        @AuraEnabled public Integer inputMessages;
        @AuraEnabled public Integer outputMessages;
        @AuraEnabled public Decimal likelyDeflectionRate;
        @AuraEnabled public Decimal followUpRate;
        @AuraEnabled public Decimal abandonedRate;
        @AuraEnabled public Decimal unresolvedRate;
        @AuraEnabled public Decimal incompleteRate;
        @AuraEnabled public Decimal knowledgeSurfacedRate;
        @AuraEnabled public Decimal explicitSessionEndRate;
        @AuraEnabled public Decimal incidentSignalRate;
        @AuraEnabled public Decimal workflowSignalRate;
        @AuraEnabled public String methodologyNote;
        @AuraEnabled public String emptyStateMessage;
        @AuraEnabled public List<FilterOption> channelOptions;
        @AuraEnabled public List<FilterOption> agentOptions;
        @AuraEnabled public List<ChannelMetric> channelMetrics;
        @AuraEnabled public List<AgentMetric> agentMetrics;
        @AuraEnabled public List<TopicMetric> topicMetrics;
        @AuraEnabled public List<RecentSession> recentSessions;
    }

    public class FilterOption {
        @AuraEnabled public String label;
        @AuraEnabled public String value;
    }

    public class ChannelMetric implements Comparable {
        @AuraEnabled public String channel;
        @AuraEnabled public Integer totalSessions = 0;
        @AuraEnabled public Integer likelyDeflectedSessions = 0;
        @AuraEnabled public Integer followUpSessions = 0;
        @AuraEnabled public Integer abandonedSessions = 0;
        @AuraEnabled public Integer unresolvedSessions = 0;
        @AuraEnabled public Integer incompleteSessions = 0;
        @AuraEnabled public Integer incidentActionSessions = 0;
        @AuraEnabled public Integer workflowSignalSessions = 0;
        @AuraEnabled public Integer escalationSessions = 0;
        @AuraEnabled public Integer totalTurns = 0;
        @AuraEnabled public Integer totalMessages = 0;
        @AuraEnabled public Decimal likelyDeflectionRate = 0;

        public Integer compareTo(Object other) {
            ChannelMetric rhs = (ChannelMetric) other;
            Integer leftCount = totalSessions == null ? 0 : totalSessions;
            Integer rightCount = rhs.totalSessions == null ? 0 : rhs.totalSessions;
            if (leftCount == rightCount) {
                return String.valueOf(channel).compareTo(String.valueOf(rhs.channel));
            }
            return rightCount - leftCount;
        }
    }

    public class AgentMetric implements Comparable {
        @AuraEnabled public String agentApiName;
        @AuraEnabled public String agentType;
        @AuraEnabled public Integer totalSessions = 0;
        @AuraEnabled public Integer likelyDeflectedSessions = 0;
        @AuraEnabled public Integer followUpSessions = 0;
        @AuraEnabled public Integer abandonedSessions = 0;
        @AuraEnabled public Integer unresolvedSessions = 0;
        @AuraEnabled public Integer incompleteSessions = 0;
        @AuraEnabled public Integer incidentActionSessions = 0;
        @AuraEnabled public Integer workflowSignalSessions = 0;
        @AuraEnabled public Integer escalationSessions = 0;
        @AuraEnabled public Decimal likelyDeflectionRate = 0;

        public Integer compareTo(Object other) {
            AgentMetric rhs = (AgentMetric) other;
            Integer leftCount = totalSessions == null ? 0 : totalSessions;
            Integer rightCount = rhs.totalSessions == null ? 0 : rhs.totalSessions;
            if (leftCount == rightCount) {
                return String.valueOf(agentApiName).compareTo(String.valueOf(rhs.agentApiName));
            }
            return rightCount - leftCount;
        }
    }

    public class TopicMetric implements Comparable {
        @AuraEnabled public String topic;
        @AuraEnabled public Integer totalSessions = 0;
        @AuraEnabled public Integer totalTurns = 0;
        @AuraEnabled public Integer likelyDeflectedSessions = 0;
        @AuraEnabled public Integer followUpSessions = 0;
        @AuraEnabled public Integer abandonedSessions = 0;
        @AuraEnabled public Integer unresolvedSessions = 0;
        @AuraEnabled public Integer incompleteSessions = 0;
        @AuraEnabled public Integer incidentActionSessions = 0;
        @AuraEnabled public Integer workflowSignalSessions = 0;
        @AuraEnabled public Integer escalationSessions = 0;
        @AuraEnabled public Decimal likelyDeflectionRate = 0;
        public Set<String> sessionIds = new Set<String>();

        public Integer compareTo(Object other) {
            TopicMetric rhs = (TopicMetric) other;
            Integer leftCount = totalTurns == null ? 0 : totalTurns;
            Integer rightCount = rhs.totalTurns == null ? 0 : rhs.totalTurns;
            if (leftCount == rightCount) {
                return String.valueOf(topic).compareTo(String.valueOf(rhs.topic));
            }
            return rightCount - leftCount;
        }
    }

    public class RecentSession {
        @AuraEnabled public String sessionId;
        @AuraEnabled public String channel;
        @AuraEnabled public String agentApiName;
        @AuraEnabled public String agentType;
        @AuraEnabled public String primaryTopic;
        @AuraEnabled public Datetime startedAt;
        @AuraEnabled public Integer turnCount;
        @AuraEnabled public Integer messageCount;
        @AuraEnabled public Boolean hasIncidentAction;
        @AuraEnabled public Boolean hasEscalationTopic;
        @AuraEnabled public Boolean hasKnowledgeSignal;
        @AuraEnabled public Boolean hasExplicitSessionEnd;
        @AuraEnabled public String resultLabel;
        @AuraEnabled public String resultVariant;
        @AuraEnabled public String relatedVoiceCallId;
        @AuraEnabled public String relatedMessagingSessionId;
    }

    public class SessionTestInput {
        public String sessionId;
        public Datetime startedAt;
        public String channel;
        public String relatedVoiceCallId;
        public String relatedMessagingSessionId;
        public String agentApiName;
        public String agentType;
        public Datetime lastActivityAt;
        public Datetime explicitSessionEndAt;
        public Map<String, Integer> topicCounts;
        public List<String> messageTypes;
        public List<String> actionNames;
    }
}
