import { createElement } from "lwc";
import AgentforceDeflectionDashboard from "c/agentforceDeflectionDashboard";
import getTelemetryDashboard from "@salesforce/apex/AgentforceTelemetryDashboardController.getTelemetryDashboard";

jest.mock(
  "@salesforce/apex/AgentforceTelemetryDashboardController.getTelemetryDashboard",
  () => ({ default: jest.fn() }),
  { virtual: true }
);

const DASHBOARD_RESPONSE = {
  totalSessions: 10,
  likelyDeflectedSessions: 6,
  followUpSessions: 2,
  incompleteSessions: 2,
  abandonedSessions: 1,
  unresolvedSessions: 1,
  knowledgeSurfacedSessions: 4,
  explicitSessionEndSessions: 3,
  incidentActionSessions: 1,
  likelyDeflectionRate: 0.6,
  followUpRate: 0.2,
  abandonedRate: 0.1,
  unresolvedRate: 0.1,
  knowledgeSurfacedRate: 0.4,
  explicitSessionEndRate: 0.3,
  incidentSignalRate: 0.1,
  selectedChannel: "ALL",
  selectedAgent: "ALL",
  channelOptions: [
    { label: "All", value: "ALL" },
    { label: "Slack", value: "Slack" }
  ],
  agentOptions: [
    { label: "All", value: "ALL" },
    { label: "IT_Service_Employee", value: "IT_Service_Employee" }
  ],
  channelMetrics: [
    {
      channel: "Slack",
      totalSessions: 10,
      likelyDeflectedSessions: 6,
      followUpSessions: 2,
      incompleteSessions: 2,
      likelyDeflectionRate: 0.6
    },
    {
      channel: "Teams",
      totalSessions: 20,
      likelyDeflectedSessions: 20,
      followUpSessions: 6,
      incompleteSessions: 4,
      likelyDeflectionRate: 1
    }
  ],
  agentMetrics: [
    {
      agentApiName: "IT_Service_Employee",
      totalSessions: 10,
      likelyDeflectedSessions: 6,
      followUpSessions: 2,
      incompleteSessions: 2,
      likelyDeflectionRate: 0.6
    },
    {
      agentApiName: "Zeta_Agent",
      totalSessions: 20,
      likelyDeflectedSessions: 20,
      followUpSessions: 6,
      incompleteSessions: 4,
      likelyDeflectionRate: 1
    }
  ],
  topicMetrics: [
    {
      topic: "Account_Access_Management",
      totalTurns: 20,
      totalSessions: 8,
      likelyDeflectedSessions: 5,
      followUpSessions: 2,
      incompleteSessions: 1,
      likelyDeflectionRate: 0.625
    },
    {
      topic: "Zebra_Support",
      totalTurns: 8,
      totalSessions: 8,
      likelyDeflectedSessions: 8,
      followUpSessions: 0,
      incompleteSessions: 0,
      likelyDeflectionRate: 1
    }
  ],
  recentSessions: [
    {
      sessionId: "session-001",
      startedAt: "2026-07-30T15:00:00.000Z",
      channel: "Slack",
      agentApiName: "IT_Service_Employee",
      primaryTopic: "Account_Access_Management",
      turnCount: 3,
      messageCount: 6,
      resultLabel: "Likely Deflected"
    },
    {
      sessionId: "session-002",
      startedAt: "2026-07-30T14:00:00.000Z",
      channel: "Teams",
      agentApiName: "Collaboration_Agent",
      primaryTopic: "Other",
      turnCount: 1,
      messageCount: 2,
      resultLabel: "Unresolved"
    }
  ],
  methodologyNote: "Likely deflected is derived from raw Agentforce telemetry."
};

const flushPromises = async () => {
  await Promise.resolve();
  await Promise.resolve();
  await Promise.resolve();
};

function createComponent() {
  const element = createElement("c-agentforce-deflection-dashboard", {
    is: AgentforceDeflectionDashboard
  });
  document.body.appendChild(element);
  return element;
}

describe("c-agentforce-deflection-dashboard", () => {
  beforeEach(() => {
    getTelemetryDashboard.mockResolvedValue(DASHBOARD_RESPONSE);
  });

  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it("renders the Salesforce-style overview from telemetry", async () => {
    const element = createComponent();
    await flushPromises();

    expect(getTelemetryDashboard).toHaveBeenCalledWith({
      daysBack: 30,
      channelFilter: "ALL",
      agentFilter: "ALL"
    });
    expect(
      element.shadowRoot.querySelector(".analytics-title").textContent
    ).toBe("Agentforce Analytics");
    expect(element.shadowRoot.querySelectorAll(".metric-card")).toHaveLength(5);
    expect(element.shadowRoot.querySelectorAll(".bar-row")).toHaveLength(4);
  });

  it("sorts channel and agent charts by descending rate or label", async () => {
    const element = createComponent();
    await flushPromises();

    const chartColumns = element.shadowRoot.querySelectorAll(".chart-column");
    expect(chartColumns[0].querySelector(".bar-row__label").textContent).toBe(
      "Teams"
    );
    expect(chartColumns[1].querySelector(".bar-row__label").textContent).toBe(
      "Zeta Agent"
    );

    element.shadowRoot.querySelector('[data-id="usage-sort"]').dispatchEvent(
      new CustomEvent("change", {
        detail: { value: "alphabetical" }
      })
    );
    await flushPromises();

    expect(chartColumns[0].querySelector(".bar-row__label").textContent).toBe(
      "Slack"
    );
    expect(chartColumns[1].querySelector(".bar-row__label").textContent).toBe(
      "IT Service Employee"
    );
  });

  it("switches between effectiveness and session views", async () => {
    const element = createComponent();
    await flushPromises();

    element.shadowRoot.querySelector('[data-tab="effectiveness"]').click();
    await flushPromises();

    expect(element.shadowRoot.querySelectorAll(".support-card")).toHaveLength(
      5
    );
    expect(element.shadowRoot.querySelector(".topic-row")).not.toBeNull();

    element.shadowRoot.querySelector('[data-tab="sessions"]').click();
    await flushPromises();

    const datatable = element.shadowRoot.querySelector("lightning-datatable");
    expect(datatable).not.toBeNull();
    expect(datatable.data).toHaveLength(2);
    expect(
      datatable.columns.every(
        (column) =>
          !Object.prototype.hasOwnProperty.call(column, "initialWidth")
      )
    ).toBe(true);
  });

  it("sorts effectiveness bars by descending rate or label", async () => {
    const element = createComponent();
    await flushPromises();
    element.shadowRoot.querySelector('[data-tab="effectiveness"]').click();
    await flushPromises();

    expect(
      element.shadowRoot.querySelector(".topic-row .bar-row__label").textContent
    ).toBe("Zebra Support");

    element.shadowRoot
      .querySelector('[data-id="effectiveness-sort"]')
      .dispatchEvent(
        new CustomEvent("change", {
          detail: { value: "alphabetical" }
        })
      );
    await flushPromises();

    expect(
      element.shadowRoot.querySelector(".topic-row .bar-row__label").textContent
    ).toBe("Account Access Management");
  });

  it("searches and filters recent sessions without another Apex request", async () => {
    const element = createComponent();
    await flushPromises();
    element.shadowRoot.querySelector('[data-tab="sessions"]').click();
    await flushPromises();

    const search = element.shadowRoot.querySelector(
      '[data-id="session-search"]'
    );
    search.value = "collaboration";
    search.dispatchEvent(new CustomEvent("input"));
    await flushPromises();

    let datatable = element.shadowRoot.querySelector("lightning-datatable");
    expect(datatable.data).toHaveLength(1);
    expect(datatable.data[0].sessionId).toBe("session-002");
    expect(getTelemetryDashboard).toHaveBeenCalledTimes(1);

    const resultFilter = element.shadowRoot.querySelector(
      '[data-id="session-result-filter"]'
    );
    resultFilter.dispatchEvent(
      new CustomEvent("change", {
        detail: { value: "Likely Deflected" }
      })
    );
    await flushPromises();

    datatable = element.shadowRoot.querySelector("lightning-datatable");
    expect(datatable).toBeNull();
    expect(
      element.shadowRoot.querySelector(".session-empty-state")
    ).not.toBeNull();
  });

  it("reloads the dashboard when the timeframe changes", async () => {
    const element = createComponent();
    await flushPromises();

    const timeframe = element.shadowRoot.querySelector(
      '[data-id="timeframe-filter"]'
    );
    timeframe.dispatchEvent(
      new CustomEvent("change", { detail: { value: "7" } })
    );
    await flushPromises();

    expect(getTelemetryDashboard).toHaveBeenLastCalledWith({
      daysBack: 7,
      channelFilter: "ALL",
      agentFilter: "ALL"
    });
  });
});
