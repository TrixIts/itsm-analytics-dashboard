# Agentforce Analytics Dashboard Video Script

## 3-5 Minute Script (~500 words)

**[SCREEN: Dashboard overview — summary tiles visible]**

> Hey everyone. Quick video to show something I built that's been coming up a lot in demos.
>
> The question I kept getting from customers was: *how do I know how well Agentforce is actually working?* I'd usually pull up the Intelligence Hub or Agentforce Studio Insights — and those are solid — but for a specific ITSM deflection story, they didn't quite get there. The customers wanted to know: is the agent actually deflecting incidents? How often? Which subagents? Which channel?
>
> The raw data is all there in Data Cloud. The problem is standard Salesforce reports can't query those telemetry DMOs, and I didn't want to stand up a Tableau license just for a dashboard. So I built one in an LWC.

**[SCREEN: Scroll through the full dashboard slowly]**

> This queries the Agentforce session telemetry directly — same underlying data as Agentforce Observability — and classifies every session into one of six outcomes: **Likely Deflected**, **Escalated**, **Dropped or Abandoned**, **Unresolved**, **Operational Follow-up**, or **Incident Signal**.
>
> And I want to be clear about what "deflected" actually means here. True deflection is never creating that incident in the first place. You *can* have Agentforce create and auto-close an incident — yes, that's totally possible — but the real value proposition is the agent resolves it so cleanly that nothing ever gets logged. That's what we're measuring.

**[SCREEN: Use the Channel filter — switch to Slack]**

> You can filter by channel — Voice, Slack, or Web — and by agent. So if you're running multiple agents in a demo, like an IT employee agent and an HR agent, you can break them out separately.
>
> Here on Slack, you can see what's actually happening. Software provisioning is coming up a lot. Account access and password resets. These are real sessions from my demo org — no dummy data. It's a good signal of where the agent is getting used and what's resonating.

**[SCREEN: Scroll down to Recent Sessions, click "Open in Insights" on a row]**

> And the cherry on top — each session links directly back into Agentforce Studio Insights, so you can click through and see the full conversation trace right from this dashboard. No copy-pasting session IDs.

**[SCREEN: Back to full dashboard]**

> The whole thing is in a GitHub repo with deploy instructions. The main prereqs are Data Cloud set up — which you should have if you went through the ITSM org setup — plus session tracing and the Einstein audit pieces enabled.
>
> I think this lands really well. Every customer I've shown it to has engaged with it immediately because it makes the "is this actually working?" question answerable.
>
> Link is in the repo. Happy to help you get it set up. And I mean it when I say — send feedback. If there's a signal you'd want to see here, or something you wouldn't show a customer and why, I want to know. We're all figuring this out together.

---

## 45-Second Script

**[SCREEN: Dashboard overview with summary tiles visible]**

> One of the first questions customers ask when they see Agentforce is: how do I know it's actually working?
>
> Standard Salesforce reports can't query the raw Agentforce session data sitting in Data Cloud, so I built this.

**[SCREEN: Scroll to "Deflection by Channel"]**

> This is a custom LWC that queries the Agentforce session telemetry DMOs directly, using the same underlying observability data, and classifies every session into one of six outcomes: likely deflected, escalated, dropped, unresolved, workflow follow-up, or incident signal.

**[SCREEN: Filter to Slack, Voice, or Web and show Recent Sessions]**

> You can filter by channel, including Voice, Slack, and Web, and see exactly how each session resolved. No fake data, and no need to auto-create records just to measure success. This is real telemetry.

**[SCREEN: Point to Knowledge Surfaced and Explicit Session Ends tiles]**

> It also highlights positive signals like knowledge surfaced, and flags sessions that ended explicitly or abruptly so you can tell the difference between a clean resolution and an incomplete experience.

**[SCREEN: Full dashboard view]**

> The whole thing deploys with a lightweight Salesforce DX package, so you can drop it onto a home page and tell a clear deflection story in your next Agentforce demo.

## Short Caption

Custom Agentforce Analytics dashboard built with Apex + LWC on top of raw Data Cloud session telemetry. It shows cross-channel deflection, incomplete sessions, knowledge surfaced, and operational follow-up without relying on standard reports.

## Data Sources

- `ssot__AIAgentSession__dlm`
- `ssot__AIAgentInteraction__dlm`
- `ssot__AIAgentInteractionMessage__dlm`
- `ssot__AiAgentInteractionStep__dlm`
- `ssot__AiAgentSessionParticipant__dlm`

## Demo Callouts

- Multi-channel: Voice/PSTN, Slack, Web
- Built because standard Salesforce reporting on the raw telemetry model is limited
- Uses Apex heuristics to classify outcomes, not just binary deflected vs escalated
- Best for SE demos where you need a credible analytics story quickly
