# ITSM Analytics Dashboard

A focused Salesforce DX repo for a reusable Agentforce analytics dashboard built for ITSM demo and observability stories.

This package surfaces raw Agentforce session telemetry from Data Cloud and presents it in a Lightning Web Component with outcome-based classification across channels, agents, subagents, and recent sessions.

## What This Includes

- `agentforceDeflectionDashboard` Lightning Web Component
- `AgentforceTelemetryDashboardController` Apex controller
- `AgentforceTelemetryDashCtrlTest` Apex test class
- Demo script and positioning notes in `docs/`

## Highlights

- Salesforce-native tabbed UI for Overview, Agent Effectiveness, and Session Explorer
- Overview channel and agent bars plus Agent Effectiveness subagent bars, sortable by deflection rate or name
- Responsive Session Explorer with live search, outcome filtering, sortable columns, and Agentforce Studio Insights links
- Data Cloud provenance for raw Agentforce telemetry and outcome-based session classification
- Jest coverage for rendering, navigation, sorting, filtering, and timeframe changes
- Lightweight SFDX layout so you can deploy only this asset

## Repo Structure

```text
force-app/main/default/classes/
force-app/main/default/lwc/agentforceDeflectionDashboard/
docs/AGENTFORCE_ANALYTICS_DASHBOARD_VIDEO_SCRIPT.md
sfdx-project.json
```

## Requirements

- Salesforce CLI `sf`
- API version `65.0` or later
- Salesforce org with Agentforce, Data Cloud, and telemetry/session tracing enabled
- Access to the telemetry DMOs used by the controller

## Data Sources

The Apex controller queries these Data Cloud DMOs directly:

- `ssot__AiAgentSession__dlm`
- `ssot__AiAgentInteraction__dlm`
- `ssot__AiAgentInteractionMessage__dlm`
- `ssot__AiAgentInteractionStep__dlm`
- `ssot__AiAgentSessionParticipant__dlm`

## Deploy

Deploy the full package:

```bash
sf project deploy start --source-dir force-app --target-org <your-org-alias>
```

Run the Apex test:

```bash
sf apex run test --tests AgentforceTelemetryDashCtrlTest --target-org <your-org-alias> --result-format human
```

## Add To A Page

After deployment:

1. Open Lightning App Builder.
2. Add `Agentforce Deflection Dashboard` to a Home, App, or Record page.
3. Optionally set the `Session Insights URL Template` property if you want custom deep links.

## Notes

- This repo is intentionally scoped to the analytics dashboard only.
- The dashboard uses telemetry-derived heuristics rather than a native "deflection" field.
- Standard Salesforce reporting does not cover these raw telemetry DMOs well, which is why this package uses Apex plus LWC.
