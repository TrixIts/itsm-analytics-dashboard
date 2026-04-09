import { LightningElement, api, track } from 'lwc';
import getTelemetryDashboard from '@salesforce/apex/AgentforceTelemetryDashboardController.getTelemetryDashboard';

const DAYS_OPTIONS = [
    { label: 'Last 7 Days', value: '7' },
    { label: 'Last 30 Days', value: '30' },
    { label: 'Last 90 Days', value: '90' }
];

const DEFAULT_SESSION_INSIGHTS_PATH = '/lightning/cmp/runtime_analytics_evf_aie__record';

const SESSION_LINK_COLUMN = {
    label: 'Session Details',
    type: 'button',
    initialWidth: 155,
    typeAttributes: {
        label: { fieldName: 'sessionLinkLabel' },
        name: 'openSession',
        title: { fieldName: 'sessionLinkTooltip' },
        tooltip: { fieldName: 'sessionLinkTooltip' },
        variant: 'base',
        disabled: { fieldName: 'sessionLinkDisabled' }
    }
};

const SESSION_DATA_COLUMNS = [
    {
        label: 'Started',
        fieldName: 'startedAt',
        type: 'date',
        initialWidth: 165,
        typeAttributes: {
            year: 'numeric',
            month: 'short',
            day: '2-digit',
            hour: '2-digit',
            minute: '2-digit'
        }
    },
    { label: 'Channel', fieldName: 'channel', type: 'text', initialWidth: 110 },
    { label: 'Agent', fieldName: 'agentApiName', type: 'text', wrapText: true, initialWidth: 165 },
    { label: 'Topic', fieldName: 'primaryTopic', type: 'text', wrapText: true, initialWidth: 170 },
    { label: 'Turns', fieldName: 'turnCount', type: 'number', initialWidth: 78 },
    { label: 'Messages', fieldName: 'messageCount', type: 'number', initialWidth: 92 },
    { label: 'Result', fieldName: 'resultLabel', type: 'text', wrapText: true, initialWidth: 150 }
];

export default class AgentforceDeflectionDashboard extends LightningElement {
    @api title = 'Agentforce Deflection Telemetry';
    @api sessionInsightsUrlTemplate;

    dayOptions = DAYS_OPTIONS;

    @track dashboard;
    @track errorMessage;
    @track isLoading = true;

    selectedDays = '30';
    selectedChannel = 'ALL';
    selectedAgent = 'ALL';
    lastUpdatedLabel;

    connectedCallback() {
        this.loadDashboard();
    }

    async loadDashboard() {
        this.isLoading = true;
        this.errorMessage = null;

        try {
            const data = await getTelemetryDashboard({
                daysBack: Number(this.selectedDays),
                channelFilter: this.selectedChannel,
                agentFilter: this.selectedAgent
            });
            this.dashboard = this.normalizeDashboard(data);
            this.lastUpdatedLabel = new Date().toLocaleString();
        } catch (error) {
            this.dashboard = null;
            this.errorMessage = error?.body?.message || error?.message || 'Unable to load Agentforce telemetry.';
        } finally {
            this.isLoading = false;
        }
    }

    normalizeDashboard(data) {
        const safeData = data || {};
        const totalSessions = safeData.totalSessions || 0;
        const likelyDeflectionRate = safeData.likelyDeflectionRate || 0;
        const followUpRate = safeData.followUpRate || 0;
        const incidentSignalRate = safeData.incidentSignalRate || 0;
        const knowledgeSurfacedRate = safeData.knowledgeSurfacedRate || 0;
        const explicitSessionEndRate = safeData.explicitSessionEndRate || 0;
        const abandonedRate = safeData.abandonedRate || 0;
        const unresolvedRate = safeData.unresolvedRate || 0;

        return {
            ...safeData,
            channelOptions: safeData.channelOptions || [{ label: 'All', value: 'ALL' }],
            agentOptions: safeData.agentOptions || [{ label: 'All', value: 'ALL' }],
            summaryTiles: [
                {
                    key: 'sessions',
                    label: 'Total Sessions',
                    value: totalSessions,
                    iconName: 'utility:table',
                    themeClass: 'metric-tile',
                    helperText: 'All sessions included in the current filter scope.'
                },
                {
                    key: 'deflected',
                    label: 'Likely Deflected',
                    value: safeData.likelyDeflectedSessions || 0,
                    iconName: 'utility:check',
                    themeClass: 'metric-tile metric-tile_success',
                    helperText: 'No workflow, incident, or escalation signal was detected.'
                },
                {
                    key: 'incomplete',
                    label: 'Incomplete Sessions',
                    value: safeData.incompleteSessions || 0,
                    iconName: 'utility:warning',
                    themeClass: 'metric-tile metric-tile_warning',
                    helperText: `${safeData.abandonedSessions || 0} dropped / abandoned and ${safeData.unresolvedSessions || 0} unresolved.`
                },
                {
                    key: 'rate',
                    label: 'Proxy Deflection Rate',
                    value: likelyDeflectionRate,
                    iconName: 'utility:chart',
                    themeClass: 'metric-tile metric-tile_brand',
                    isPercent: true,
                    helperText: 'Likely deflected sessions divided by total sessions.'
                }
            ],
            supportingTiles: [
                {
                    key: 'followUp',
                    label: 'Operational Follow-up',
                    value: safeData.followUpSessions || 0,
                    helperText: `${this.formatPercent(followUpRate)} of sessions required escalation, workflow, or incident follow-up.`
                },
                {
                    key: 'abandoned',
                    label: 'Dropped / Abandoned',
                    value: safeData.abandonedSessions || 0,
                    helperText: `${this.formatPercent(abandonedRate)} of sessions ended quickly with little or no engagement.`
                },
                {
                    key: 'unresolved',
                    label: 'Unresolved',
                    value: safeData.unresolvedSessions || 0,
                    helperText: `${this.formatPercent(unresolvedRate)} of sessions ended without a clear closure signal.`
                },
                {
                    key: 'knowledge',
                    label: 'Knowledge Surfaced',
                    value: safeData.knowledgeSurfacedSessions || 0,
                    helperText: `${this.formatPercent(knowledgeSurfacedRate)} of sessions showed a knowledge, article, FAQ, or answer signal.`
                },
                {
                    key: 'explicitEnd',
                    label: 'Explicit Session Ends',
                    value: safeData.explicitSessionEndSessions || 0,
                    helperText: `${this.formatPercent(explicitSessionEndRate)} of sessions included an explicit end interaction.`
                },
                {
                    key: 'incidentActions',
                    label: 'Incident / Case Signals',
                    value: safeData.incidentActionSessions || 0,
                    helperText: `${this.formatPercent(incidentSignalRate)} of sessions triggered incident or case follow-up signals.`
                }
            ],
            channelMetrics: (safeData.channelMetrics || []).map((metric) => this.decorateBarMetric(metric, 'channel', 'totalSessions')),
            agentMetrics: (safeData.agentMetrics || []).map((metric) => this.decorateBarMetric(metric, 'agentApiName', 'totalSessions')),
            topicMetrics: (safeData.topicMetrics || []).map((metric) => this.decorateTopicMetric(metric)),
            recentSessions: (safeData.recentSessions || []).map((session) => {
                const sessionLink = this.buildSessionInsightsUrl(session);
                return {
                    ...session,
                    sessionLink,
                    sessionLinkLabel: 'Open in Insights',
                    sessionLinkDisabled: !sessionLink,
                    sessionLinkTooltip: this.buildSessionLinkTooltip(session),
                    channel: this.formatDisplayLabel(session.channel),
                    agentApiName: this.formatDisplayLabel(session.agentApiName),
                    primaryTopic: this.formatDisplayLabel(session.primaryTopic),
                    resultLabel: this.formatDisplayLabel(session.resultLabel)
                };
            }),
            followUpRate
        };
    }

    decorateBarMetric(metric, labelField, countField) {
        const count = metric?.[countField] || 0;
        const rate = metric?.likelyDeflectionRate || 0;
        const likelyDeflected = metric?.likelyDeflectedSessions || 0;
        const followUpSessions = metric?.followUpSessions || 0;
        const incompleteSessions = metric?.incompleteSessions || 0;
        const width = rate === 0 ? 0 : Math.max(4, Math.round(rate * 100));
        return {
            ...metric,
            label: this.formatDisplayLabel(metric?.[labelField]),
            countLabel: `${count} session${count === 1 ? '' : 's'}`,
            detailLabel: this.buildMetricDetailLabel({
                count,
                countNoun: 'sessions',
                likelyDeflected,
                followUpSessions,
                incompleteSessions
            }),
            barStyle: `width:${width}%;`,
            remainderStyle: `width:${Math.max(0, 100 - Math.round(rate * 100))}%;`
        };
    }

    decorateTopicMetric(metric) {
        const turns = metric?.totalTurns || 0;
        const rate = metric?.likelyDeflectionRate || 0;
        const likelyDeflected = metric?.likelyDeflectedSessions || 0;
        const followUpSessions = metric?.followUpSessions || 0;
        const incompleteSessions = metric?.incompleteSessions || 0;
        const width = rate === 0 ? 0 : Math.max(4, Math.round(rate * 100));
        return {
            ...metric,
            topic: this.formatDisplayLabel(metric?.topic),
            countLabel: `${turns} turn${turns === 1 ? '' : 's'}`,
            detailLabel: this.buildTopicDetailLabel({
                turns,
                totalSessions: metric?.totalSessions || 0,
                likelyDeflected,
                followUpSessions,
                incompleteSessions
            }),
            barStyle: `width:${width}%;`,
            remainderStyle: `width:${Math.max(0, 100 - Math.round(rate * 100))}%;`
        };
    }

    buildMetricDetailLabel({ count, countNoun, likelyDeflected, followUpSessions, incompleteSessions }) {
        const segments = [
            `${count} ${countNoun}`,
            `${likelyDeflected} likely deflected`
        ];

        if (followUpSessions > 0) {
            segments.push(`${followUpSessions} operational follow-up`);
        }

        if (incompleteSessions > 0) {
            segments.push(`${incompleteSessions} incomplete`);
        }

        return segments.join(' | ');
    }

    buildTopicDetailLabel({ turns, totalSessions, likelyDeflected, followUpSessions, incompleteSessions }) {
        const segments = [
            `${turns} turn${turns === 1 ? '' : 's'} across ${totalSessions} session${totalSessions === 1 ? '' : 's'}`,
            `${likelyDeflected} likely deflected`
        ];

        if (followUpSessions > 0) {
            segments.push(`${followUpSessions} operational follow-up`);
        }

        if (incompleteSessions > 0) {
            segments.push(`${incompleteSessions} incomplete`);
        }

        return segments.join(' | ');
    }

    formatDisplayLabel(value) {
        if (!value) {
            return 'Unknown';
        }

        let label = String(value).trim();

        if (!label) {
            return 'Unknown';
        }

        if (label === 'ALL') {
            return 'All';
        }

        if (label === 'NOT_SET') {
            return 'Not Set';
        }

        label = label.replace(/_[A-Za-z0-9]{12,18}$/, '');
        label = label.replace(/_/g, ' ');
        label = label.replace(/([a-z])([A-Z])/g, '$1 $2');
        label = label.replace(/\s+/g, ' ').trim();

        return label || 'Unknown';
    }

    formatPercent(value) {
        const numericValue = Number(value || 0) * 100;
        const roundedValue = Math.round(numericValue * 10) / 10;
        return `${Number.isInteger(roundedValue) ? roundedValue.toFixed(0) : roundedValue.toFixed(1)}%`;
    }

    buildSessionInsightsUrl(session) {
        if (!session?.sessionId) {
            return null;
        }

        const template = this.sessionInsightsUrlTemplate?.trim();
        if (template) {
            const replacements = {
                sessionId: session.sessionId,
                agentApiName: session.agentApiName,
                relatedVoiceCallId: session.relatedVoiceCallId,
                relatedMessagingSessionId: session.relatedMessagingSessionId,
                timeFilter: this.selectedDays
            };

            let resolvedUrl = template;
            Object.entries(replacements).forEach(([token, value]) => {
                const encodedValue = value ? encodeURIComponent(value) : '';
                resolvedUrl = resolvedUrl.replaceAll(`{${token}}`, encodedValue);
            });

            return /\{[A-Za-z0-9_]+\}/.test(resolvedUrl) ? null : resolvedUrl;
        }

        return this.buildDefaultSessionInsightsUrl(session);
    }

    buildDefaultSessionInsightsUrl(session) {
        try {
            const url = new URL(DEFAULT_SESSION_INSIGHTS_PATH, window.location.origin);
            url.searchParams.set('c__type', '2');
            url.searchParams.set('c__title', session.sessionId);
            url.searchParams.set('c__sessionId', session.sessionId);
            url.searchParams.set('c__timeFilter', this.selectedDays);

            if (session.agentApiName) {
                url.searchParams.set('c__agentApiName', session.agentApiName);
            }

            url.searchParams.set('c__icon', 'standard:live_chat');
            return url.toString();
        } catch (error) {
            return null;
        }
    }

    buildSessionLinkTooltip(session) {
        return `Open ${session?.sessionId || 'session'} in Agentforce Studio`;
    }

    handleDaysChange(event) {
        this.selectedDays = event.detail.value;
        this.loadDashboard();
    }

    handleChannelChange(event) {
        this.selectedChannel = event.detail.value;
        this.selectedAgent = 'ALL';
        this.loadDashboard();
    }

    handleAgentChange(event) {
        this.selectedAgent = event.detail.value;
        this.loadDashboard();
    }

    handleRefresh() {
        this.loadDashboard();
    }

    handleResetFilters() {
        this.selectedDays = '30';
        this.selectedChannel = 'ALL';
        this.selectedAgent = 'ALL';
        this.loadDashboard();
    }

    handleSessionRowAction(event) {
        const actionName = event?.detail?.action?.name;
        const row = event?.detail?.row;

        if (actionName !== 'openSession' || !row?.sessionLink) {
            return;
        }

        window.open(row.sessionLink, '_blank', 'noopener');
    }

    get hasData() {
        return this.dashboard && !this.dashboard.emptyStateMessage;
    }

    get hasEmptyState() {
        return this.dashboard && this.dashboard.emptyStateMessage;
    }

    get selectedChannelValue() {
        return this.dashboard?.selectedChannel || this.selectedChannel;
    }

    get selectedAgentValue() {
        return this.dashboard?.selectedAgent || this.selectedAgent;
    }

    get channelOptions() {
        return this.dashboard?.channelOptions || [{ label: 'All', value: 'ALL' }];
    }

    get agentOptions() {
        return this.dashboard?.agentOptions || [{ label: 'All', value: 'ALL' }];
    }

    get usesCustomSessionInsightsTemplate() {
        return Boolean(this.sessionInsightsUrlTemplate?.trim());
    }

    get sessionColumns() {
        return [
            SESSION_LINK_COLUMN,
            ...SESSION_DATA_COLUMNS
        ];
    }

    get methodologyNote() {
        return this.dashboard?.methodologyNote || 'Likely deflected is derived from raw Agentforce telemetry.';
    }

    get selectedWindowLabel() {
        return this.dayOptions.find((option) => option.value === this.selectedDays)?.label || 'Last 30 Days';
    }

    get selectedChannelLabel() {
        return this.selectedChannelValue === 'ALL' ? 'All Channels' : this.selectedChannelValue;
    }

    get selectedAgentLabel() {
        return this.selectedAgentValue === 'ALL' ? 'All Agents' : this.selectedAgentValue;
    }

    get recentSessionsCountLabel() {
        const rowCount = this.dashboard?.recentSessions?.length || 0;
        return `${rowCount} recent session${rowCount === 1 ? '' : 's'}`;
    }

    get recentSessionsPanelCopy() {
        if (this.usesCustomSessionInsightsTemplate) {
            return 'Latest sessions in the selected filter scope. Click a session ID to open it in Agentforce Studio using your configured route.';
        }

        return 'Latest sessions in the selected filter scope. Click a session ID to open it in Agentforce Studio.';
    }

    get pageSummary() {
        if (!this.dashboard) {
            return '';
        }

        const sessionCount = this.dashboard.totalSessions || 0;
        const likelyDeflected = this.dashboard.likelyDeflectedSessions || 0;
        const operationalFollowUp = this.dashboard.followUpSessions || 0;
        const abandonedSessions = this.dashboard.abandonedSessions || 0;
        const unresolvedSessions = this.dashboard.unresolvedSessions || 0;
        const knowledgeSurfaced = this.dashboard.knowledgeSurfacedSessions || 0;
        return `${sessionCount} sessions analyzed. ${likelyDeflected} remain likely deflected, ${operationalFollowUp} required operational follow-up, ${abandonedSessions} were dropped / abandoned, ${unresolvedSessions} were unresolved, and ${knowledgeSurfaced} surfaced knowledge or article guidance.`;
    }
}
