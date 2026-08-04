import { LightningElement, api, track } from "lwc";
import getTelemetryDashboard from "@salesforce/apex/AgentforceTelemetryDashboardController.getTelemetryDashboard";

const DAYS_OPTIONS = [
  { label: "Last 7 Days", value: "7" },
  { label: "Last 30 Days", value: "30" },
  { label: "Last 90 Days", value: "90" }
];

const USAGE_SORT_OPTIONS = [
  { label: "Highest usage", value: "rate" },
  { label: "A–Z", value: "alphabetical" }
];

const ANALYTICS_TABS = ["overview", "effectiveness", "sessions"];
const ALL_SESSION_RESULTS = "ALL";
const FOLLOW_UP_RESULTS = new Set([
  "Incident / Case Signal",
  "Escalated",
  "Workflow Follow-up"
]);
const INCOMPLETE_RESULTS = new Set(["Dropped / Abandoned", "Unresolved"]);

const DISPLAY_LABEL_OVERRIDES = new Map([["scrt2embeddedmessaging", "Teams"]]);

const DEFAULT_SESSION_INSIGHTS_PATH =
  "/lightning/cmp/runtime_analytics_evf_aie__record";

const SESSION_LINK_COLUMN = {
  label: "Session Details",
  type: "button",
  typeAttributes: {
    label: { fieldName: "sessionLinkLabel" },
    name: "openSession",
    title: { fieldName: "sessionLinkTooltip" },
    tooltip: { fieldName: "sessionLinkTooltip" },
    variant: "base",
    disabled: { fieldName: "sessionLinkDisabled" }
  }
};

const SESSION_DATA_COLUMNS = [
  {
    label: "Started",
    fieldName: "startedAt",
    type: "date",
    sortable: true,
    typeAttributes: {
      year: "numeric",
      month: "short",
      day: "2-digit",
      hour: "2-digit",
      minute: "2-digit"
    }
  },
  {
    label: "Channel",
    fieldName: "channel",
    type: "text",
    sortable: true,
    wrapText: true
  },
  {
    label: "Agent",
    fieldName: "agentApiName",
    type: "text",
    sortable: true,
    wrapText: true
  },
  {
    label: "Topic",
    fieldName: "primaryTopic",
    type: "text",
    sortable: true,
    wrapText: true
  },
  {
    label: "Turns",
    fieldName: "turnCount",
    type: "number",
    sortable: true
  },
  {
    label: "Messages",
    fieldName: "messageCount",
    type: "number",
    sortable: true
  },
  {
    label: "Result",
    fieldName: "resultLabel",
    type: "text",
    sortable: true,
    wrapText: true
  }
];

export default class AgentforceDeflectionDashboard extends LightningElement {
  @api title = "Agentforce Analytics";
  @api sessionInsightsUrlTemplate;

  dayOptions = DAYS_OPTIONS;
  usageSortOptions = USAGE_SORT_OPTIONS;

  @track dashboard;
  @track errorMessage;
  @track isLoading = true;

  selectedDays = "30";
  selectedChannel = "ALL";
  selectedAgent = "ALL";
  activeTab = "overview";
  usageSortMode = "rate";
  effectivenessSortMode = "rate";
  sessionSearchTerm = "";
  selectedSessionResult = ALL_SESSION_RESULTS;
  sessionSortBy = "startedAt";
  sessionSortDirection = "desc";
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
      this.reconcileSessionResultFilter();
      this.lastUpdatedLabel = new Date().toLocaleString();
    } catch (error) {
      this.dashboard = null;
      this.errorMessage =
        error?.body?.message ||
        error?.message ||
        "Unable to load Agentforce telemetry.";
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
    const incompleteSessions = safeData.incompleteSessions || 0;
    const incompleteRate = this.calculateRate(
      incompleteSessions,
      totalSessions
    );

    return {
      ...safeData,
      channelOptions: this.formatFilterOptions(
        safeData.channelOptions || [{ label: "All", value: "ALL" }]
      ),
      agentOptions: this.formatFilterOptions(
        safeData.agentOptions || [{ label: "All", value: "ALL" }]
      ),
      summaryTiles: [
        this.decorateSummaryTile({
          key: "sessions",
          label: "Total Sessions",
          value: totalSessions,
          iconName: "utility:table",
          tone: "neutral",
          contextLabel: this.selectedWindowLabel,
          helperText: "All sessions included in the current filter scope."
        }),
        this.decorateSummaryTile(
          {
            key: "deflected",
            label: "Likely Deflected",
            value: safeData.likelyDeflectedSessions || 0,
            iconName: "utility:check",
            tone: "success",
            contextLabel: `${safeData.likelyDeflectedSessions || 0} of ${totalSessions} sessions`,
            helperText:
              "No workflow, incident, or escalation signal was detected."
          },
          likelyDeflectionRate
        ),
        this.decorateSummaryTile(
          {
            key: "followUp",
            label: "Operational Follow-up",
            value: safeData.followUpSessions || 0,
            iconName: "utility:forward",
            tone: "warning",
            contextLabel: `${this.formatPercent(followUpRate)} of sessions`,
            helperText:
              "Escalation, workflow, or incident follow-up was detected."
          },
          followUpRate
        ),
        this.decorateSummaryTile(
          {
            key: "incomplete",
            label: "Incomplete Sessions",
            value: incompleteSessions,
            iconName: "utility:warning",
            tone: "warning",
            contextLabel: `${this.formatPercent(incompleteRate)} of sessions`,
            helperText: `${safeData.abandonedSessions || 0} dropped / abandoned and ${safeData.unresolvedSessions || 0} unresolved.`
          },
          incompleteRate
        ),
        this.decorateSummaryTile(
          {
            key: "rate",
            label: "Proxy Deflection Rate",
            value: likelyDeflectionRate,
            iconName: "utility:chart",
            tone: "brand",
            isPercent: true,
            contextLabel: `${safeData.likelyDeflectedSessions || 0} likely deflected sessions`,
            helperText: "Likely deflected sessions divided by total sessions."
          },
          likelyDeflectionRate
        )
      ],
      supportingTiles: [
        {
          key: "abandoned",
          label: "Dropped / Abandoned",
          value: safeData.abandonedSessions || 0,
          rateLabel: this.formatPercent(abandonedRate),
          helperText: `${this.formatPercent(abandonedRate)} of sessions ended quickly with little or no engagement.`
        },
        {
          key: "unresolved",
          label: "Unresolved",
          value: safeData.unresolvedSessions || 0,
          rateLabel: this.formatPercent(unresolvedRate),
          helperText: `${this.formatPercent(unresolvedRate)} of sessions ended without a clear closure signal.`
        },
        {
          key: "knowledge",
          label: "Knowledge Surfaced",
          value: safeData.knowledgeSurfacedSessions || 0,
          rateLabel: this.formatPercent(knowledgeSurfacedRate),
          helperText: `${this.formatPercent(knowledgeSurfacedRate)} of sessions showed a knowledge, article, FAQ, or answer signal.`
        },
        {
          key: "explicitEnd",
          label: "Explicit Session Ends",
          value: safeData.explicitSessionEndSessions || 0,
          rateLabel: this.formatPercent(explicitSessionEndRate),
          helperText: `${this.formatPercent(explicitSessionEndRate)} of sessions included an explicit end interaction.`
        },
        {
          key: "incidentActions",
          label: "Incident / Case Signals",
          value: safeData.incidentActionSessions || 0,
          rateLabel: this.formatPercent(incidentSignalRate),
          helperText: `${this.formatPercent(incidentSignalRate)} of sessions triggered incident or case follow-up signals.`
        }
      ],
      channelMetrics: (safeData.channelMetrics || []).map((metric) =>
        this.decorateBarMetric(metric, "channel", "totalSessions")
      ),
      agentMetrics: (safeData.agentMetrics || []).map((metric) =>
        this.decorateBarMetric(metric, "agentApiName", "totalSessions")
      ),
      topicMetrics: (safeData.topicMetrics || []).map((metric) =>
        this.decorateTopicMetric(metric)
      ),
      recentSessions: (safeData.recentSessions || []).map((session) => {
        const sessionLink = this.buildSessionInsightsUrl(session);
        return {
          ...session,
          sessionLink,
          sessionLinkLabel: "Open in Insights",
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

  decorateSummaryTile(tile, rate) {
    const tone = tile.tone || "neutral";
    const hasMeter = rate !== undefined && rate !== null;
    const meterValue = hasMeter ? this.toPercentValue(rate) : 0;

    return {
      ...tile,
      iconClass: `metric-icon metric-icon_${tone}`,
      hasMeter,
      meterValue,
      meterStyle: `width:${meterValue}%;`,
      meterClass: `metric-meter__fill metric-meter__fill_${tone}`,
      meterAriaLabel: hasMeter
        ? `${tile.label}: ${this.formatPercent(rate)}`
        : null
    };
  }

  decorateBarMetric(metric, labelField, countField) {
    const count = metric?.[countField] || 0;
    const rate = metric?.likelyDeflectionRate || 0;
    const likelyDeflected = metric?.likelyDeflectedSessions || 0;
    const followUpSessions = metric?.followUpSessions || 0;
    const incompleteSessions = metric?.incompleteSessions || 0;
    const label = this.formatDisplayLabel(metric?.[labelField]);
    const barValue = this.toPercentValue(rate);
    return {
      ...metric,
      label,
      countLabel: `${count} session${count === 1 ? "" : "s"}`,
      detailLabel: this.buildMetricDetailLabel({
        count,
        countNoun: "sessions",
        likelyDeflected,
        followUpSessions,
        incompleteSessions
      }),
      barValue,
      barAriaLabel: `${label}: ${this.formatPercent(rate)} likely deflected`,
      barStyle: `width:${barValue}%;`
    };
  }

  decorateTopicMetric(metric) {
    const turns = metric?.totalTurns || 0;
    const rate = metric?.likelyDeflectionRate || 0;
    const likelyDeflected = metric?.likelyDeflectedSessions || 0;
    const followUpSessions = metric?.followUpSessions || 0;
    const incompleteSessions = metric?.incompleteSessions || 0;
    const topic = this.formatDisplayLabel(metric?.topic);
    const barValue = this.toPercentValue(rate);
    return {
      ...metric,
      topic,
      countLabel: `${turns} turn${turns === 1 ? "" : "s"}`,
      detailLabel: this.buildTopicDetailLabel({
        turns,
        totalSessions: metric?.totalSessions || 0,
        likelyDeflected,
        followUpSessions,
        incompleteSessions
      }),
      barValue,
      barAriaLabel: `${topic}: ${this.formatPercent(rate)} likely deflected`,
      barStyle: `width:${barValue}%;`
    };
  }

  buildMetricDetailLabel({
    count,
    countNoun,
    likelyDeflected,
    followUpSessions,
    incompleteSessions
  }) {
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

    return segments.join(" | ");
  }

  buildTopicDetailLabel({
    turns,
    totalSessions,
    likelyDeflected,
    followUpSessions,
    incompleteSessions
  }) {
    const segments = [
      `${turns} turn${turns === 1 ? "" : "s"} across ${totalSessions} session${totalSessions === 1 ? "" : "s"}`,
      `${likelyDeflected} likely deflected`
    ];

    if (followUpSessions > 0) {
      segments.push(`${followUpSessions} operational follow-up`);
    }

    if (incompleteSessions > 0) {
      segments.push(`${incompleteSessions} incomplete`);
    }

    return segments.join(" | ");
  }

  formatFilterOptions(options) {
    return (options || []).map((option) => ({
      ...option,
      label: this.formatDisplayLabel(option?.label || option?.value)
    }));
  }

  formatDisplayLabel(value) {
    if (!value) {
      return "Unknown";
    }

    let label = String(value).trim();

    if (!label) {
      return "Unknown";
    }

    if (label === "ALL") {
      return "All";
    }

    if (label === "NOT_SET") {
      return "Not Set";
    }

    const overrideLabel = this.getDisplayLabelOverride(label);
    if (overrideLabel) {
      return overrideLabel;
    }

    label = label.replace(/_[A-Za-z0-9]{12,18}$/, "");
    label = label.replace(/_/g, " ");
    label = label.replace(/([a-z])([A-Z])/g, "$1 $2");
    label = label.replace(/\s+/g, " ").trim();

    return label || "Unknown";
  }

  getDisplayLabelOverride(label) {
    const normalizedLabel = String(label || "")
      .toLowerCase()
      .replace(/[^a-z0-9]/g, "");
    return DISPLAY_LABEL_OVERRIDES.get(normalizedLabel);
  }

  formatPercent(value) {
    const numericValue = Number(value || 0) * 100;
    const roundedValue = Math.round(numericValue * 10) / 10;
    return `${Number.isInteger(roundedValue) ? roundedValue.toFixed(0) : roundedValue.toFixed(1)}%`;
  }

  calculateRate(numerator, denominator) {
    const safeDenominator = Number(denominator || 0);
    return safeDenominator > 0 ? Number(numerator || 0) / safeDenominator : 0;
  }

  toPercentValue(value) {
    const numericValue = Number(value || 0) * 100;
    return Math.round(Math.max(0, Math.min(100, numericValue)) * 10) / 10;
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
        const encodedValue = value ? encodeURIComponent(value) : "";
        resolvedUrl = resolvedUrl.replaceAll(`{${token}}`, encodedValue);
      });

      return /\{[A-Za-z0-9_]+\}/.test(resolvedUrl) ? null : resolvedUrl;
    }

    return this.buildDefaultSessionInsightsUrl(session);
  }

  buildDefaultSessionInsightsUrl(session) {
    try {
      const url = new URL(
        DEFAULT_SESSION_INSIGHTS_PATH,
        window.location.origin
      );
      url.searchParams.set("c__type", "2");
      url.searchParams.set("c__title", session.sessionId);
      url.searchParams.set("c__sessionId", session.sessionId);
      url.searchParams.set("c__timeFilter", this.selectedDays);

      if (session.agentApiName) {
        url.searchParams.set("c__agentApiName", session.agentApiName);
      }

      url.searchParams.set("c__icon", "standard:live_chat");
      return url.toString();
    } catch {
      return null;
    }
  }

  buildSessionLinkTooltip(session) {
    return `Open ${session?.sessionId || "session"} in Agentforce Studio`;
  }

  handleDaysChange(event) {
    this.selectedDays = event.detail.value;
    this.clearSessionFilters();
    this.loadDashboard();
  }

  handleChannelChange(event) {
    this.selectedChannel = event.detail.value;
    this.selectedAgent = "ALL";
    this.clearSessionFilters();
    this.loadDashboard();
  }

  handleAgentChange(event) {
    this.selectedAgent = event.detail.value;
    this.clearSessionFilters();
    this.loadDashboard();
  }

  handleRefresh() {
    this.loadDashboard();
  }

  handleResetFilters() {
    this.selectedDays = "30";
    this.selectedChannel = "ALL";
    this.selectedAgent = "ALL";
    this.clearSessionFilters();
    this.loadDashboard();
  }

  handleTabSelect(event) {
    const selectedTab = event.currentTarget?.dataset?.tab;
    if (ANALYTICS_TABS.includes(selectedTab)) {
      this.activeTab = selectedTab;
    }
  }

  handleTabKeydown(event) {
    if (!["ArrowLeft", "ArrowRight"].includes(event.key)) {
      return;
    }

    event.preventDefault();
    const currentIndex = ANALYTICS_TABS.indexOf(this.activeTab);
    const direction = event.key === "ArrowRight" ? 1 : -1;
    const nextIndex =
      (currentIndex + direction + ANALYTICS_TABS.length) %
      ANALYTICS_TABS.length;
    const nextTab = ANALYTICS_TABS[nextIndex];
    this.activeTab = nextTab;
    this.template.querySelector(`[data-tab="${nextTab}"]`)?.focus();
  }

  handleUsageSortChange(event) {
    this.usageSortMode = event.detail.value;
  }

  handleEffectivenessSortChange(event) {
    this.effectivenessSortMode = event.detail.value;
  }

  handleSessionSearch(event) {
    this.sessionSearchTerm = event.target?.value || "";
  }

  handleSessionResultChange(event) {
    this.selectedSessionResult = event.detail.value;
  }

  handleSessionSort(event) {
    this.sessionSortBy = event.detail.fieldName;
    this.sessionSortDirection = event.detail.sortDirection;
  }

  handleClearSessionFilters() {
    this.clearSessionFilters();
  }

  clearSessionFilters() {
    this.sessionSearchTerm = "";
    this.selectedSessionResult = ALL_SESSION_RESULTS;
  }

  reconcileSessionResultFilter() {
    if (this.selectedSessionResult === ALL_SESSION_RESULTS) {
      return;
    }

    const resultStillExists = (this.dashboard?.recentSessions || []).some(
      (session) => session.resultLabel === this.selectedSessionResult
    );

    if (!resultStillExists) {
      this.selectedSessionResult = ALL_SESSION_RESULTS;
    }
  }

  handleSessionRowAction(event) {
    const actionName = event?.detail?.action?.name;
    const row = event?.detail?.row;

    if (actionName !== "openSession" || !row?.sessionLink) {
      return;
    }

    window.open(row.sessionLink, "_blank", "noopener");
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
    return this.dashboard?.channelOptions || [{ label: "All", value: "ALL" }];
  }

  get agentOptions() {
    return this.dashboard?.agentOptions || [{ label: "All", value: "ALL" }];
  }

  get sortedChannelMetrics() {
    return this.sortRateMetrics(
      this.dashboard?.channelMetrics || [],
      this.usageSortMode
    );
  }

  get sortedAgentMetrics() {
    return this.sortRateMetrics(
      this.dashboard?.agentMetrics || [],
      this.usageSortMode
    );
  }

  get sortedTopicMetrics() {
    return this.sortRateMetrics(
      this.dashboard?.topicMetrics || [],
      this.effectivenessSortMode
    );
  }

  sortRateMetrics(metrics, sortMode) {
    return [...metrics].sort((firstMetric, secondMetric) => {
      const firstLabel = firstMetric.label || firstMetric.topic || "";
      const secondLabel = secondMetric.label || secondMetric.topic || "";
      const labelComparison = String(firstLabel).localeCompare(
        String(secondLabel),
        undefined,
        { numeric: true, sensitivity: "base" }
      );

      if (sortMode === "alphabetical") {
        return labelComparison;
      }

      const rateDifference =
        Number(secondMetric.likelyDeflectionRate || 0) -
        Number(firstMetric.likelyDeflectionRate || 0);
      const usageDifference =
        Number(secondMetric.totalSessions || 0) -
        Number(firstMetric.totalSessions || 0);
      return rateDifference || usageDifference || labelComparison;
    });
  }

  get usesCustomSessionInsightsTemplate() {
    return Boolean(this.sessionInsightsUrlTemplate?.trim());
  }

  get sessionColumns() {
    return [SESSION_LINK_COLUMN, ...SESSION_DATA_COLUMNS];
  }

  get sessionResultOptions() {
    const resultLabels = new Set(
      (this.dashboard?.recentSessions || [])
        .map((session) => session.resultLabel)
        .filter(Boolean)
    );

    return [
      { label: "All outcomes", value: ALL_SESSION_RESULTS },
      ...Array.from(resultLabels)
        .sort((first, second) => first.localeCompare(second))
        .map((resultLabel) => ({
          label: resultLabel,
          value: resultLabel
        }))
    ];
  }

  get filteredRecentSessions() {
    const normalizedSearchTerm = this.sessionSearchTerm.trim().toLowerCase();
    const filteredSessions = (this.dashboard?.recentSessions || []).filter(
      (session) => {
        const matchesResult =
          this.selectedSessionResult === ALL_SESSION_RESULTS ||
          session.resultLabel === this.selectedSessionResult;

        if (!matchesResult) {
          return false;
        }

        if (!normalizedSearchTerm) {
          return true;
        }

        return [
          session.sessionId,
          session.channel,
          session.agentApiName,
          session.primaryTopic,
          session.resultLabel
        ].some((value) =>
          String(value || "")
            .toLowerCase()
            .includes(normalizedSearchTerm)
        );
      }
    );

    const sortMultiplier = this.sessionSortDirection === "asc" ? 1 : -1;
    const sortField = this.sessionSortBy;
    return [...filteredSessions].sort((firstSession, secondSession) => {
      const firstValue = this.getSessionSortValue(firstSession, sortField);
      const secondValue = this.getSessionSortValue(secondSession, sortField);

      if (typeof firstValue === "number" && typeof secondValue === "number") {
        return (firstValue - secondValue) * sortMultiplier;
      }

      return (
        String(firstValue).localeCompare(String(secondValue), undefined, {
          numeric: true,
          sensitivity: "base"
        }) * sortMultiplier
      );
    });
  }

  getSessionSortValue(session, fieldName) {
    if (fieldName === "startedAt") {
      return new Date(session.startedAt || 0).getTime();
    }

    if (["turnCount", "messageCount"].includes(fieldName)) {
      return Number(session[fieldName] || 0);
    }

    return session[fieldName] || "";
  }

  get visibleSessionSummary() {
    const sessions = this.filteredRecentSessions;
    return [
      {
        key: "shown",
        label: "Shown",
        value: sessions.length
      },
      {
        key: "deflected",
        label: "Likely Deflected",
        value: sessions.filter(
          (session) => session.resultLabel === "Likely Deflected"
        ).length
      },
      {
        key: "followUp",
        label: "Follow-up",
        value: sessions.filter((session) =>
          FOLLOW_UP_RESULTS.has(session.resultLabel)
        ).length
      },
      {
        key: "incomplete",
        label: "Incomplete",
        value: sessions.filter((session) =>
          INCOMPLETE_RESULTS.has(session.resultLabel)
        ).length
      }
    ];
  }

  get hasSessionFilters() {
    return (
      Boolean(this.sessionSearchTerm.trim()) ||
      this.selectedSessionResult !== ALL_SESSION_RESULTS
    );
  }

  get hasVisibleSessions() {
    return this.filteredRecentSessions.length > 0;
  }

  get sessionCountSummary() {
    const totalSessions = this.dashboard?.recentSessions?.length || 0;
    if (this.hasSessionFilters) {
      return `Showing ${this.filteredRecentSessions.length} of ${totalSessions}`;
    }

    return `${totalSessions} recent session${totalSessions === 1 ? "" : "s"}`;
  }

  get isOverviewTab() {
    return this.activeTab === "overview";
  }

  get isEffectivenessTab() {
    return this.activeTab === "effectiveness";
  }

  get isSessionsTab() {
    return this.activeTab === "sessions";
  }

  get overviewTabClass() {
    return this.getTabClass("overview");
  }

  get effectivenessTabClass() {
    return this.getTabClass("effectiveness");
  }

  get sessionsTabClass() {
    return this.getTabClass("sessions");
  }

  getTabClass(tabName) {
    return `analytics-tab${this.activeTab === tabName ? " analytics-tab_active" : ""}`;
  }

  get methodologyNote() {
    return (
      this.dashboard?.methodologyNote ||
      "Likely deflected is derived from raw Agentforce telemetry."
    );
  }

  get selectedWindowLabel() {
    return (
      this.dayOptions.find((option) => option.value === this.selectedDays)
        ?.label || "Last 30 Days"
    );
  }

  get selectedChannelLabel() {
    return this.selectedChannelValue === "ALL"
      ? "All Channels"
      : this.formatDisplayLabel(this.selectedChannelValue);
  }

  get selectedAgentLabel() {
    return this.selectedAgentValue === "ALL"
      ? "All Agents"
      : this.formatDisplayLabel(this.selectedAgentValue);
  }

  get recentSessionsPanelCopy() {
    if (this.usesCustomSessionInsightsTemplate) {
      return "Latest sessions in the selected filter scope. Click a session ID to open it in Agentforce Studio using your configured route.";
    }

    return "Latest sessions in the selected filter scope. Click a session ID to open it in Agentforce Studio.";
  }

  get pageSummary() {
    if (!this.dashboard) {
      return "";
    }

    const sessionCount = this.dashboard.totalSessions || 0;
    const likelyDeflected = this.dashboard.likelyDeflectedSessions || 0;
    const operationalFollowUp = this.dashboard.followUpSessions || 0;
    const abandonedSessions = this.dashboard.abandonedSessions || 0;
    const unresolvedSessions = this.dashboard.unresolvedSessions || 0;
    const knowledgeSurfaced = this.dashboard.knowledgeSurfacedSessions || 0;
    return `${sessionCount} sessions analyzed. ${likelyDeflected} were likely deflected, ${operationalFollowUp} required operational follow-up, ${abandonedSessions} were dropped / abandoned, ${unresolvedSessions} were unresolved, and ${knowledgeSurfaced} surfaced knowledge or article guidance.`;
  }
}
