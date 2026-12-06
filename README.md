# MobileAgenticAI (`mobile-agentic-ai`)

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE) ![Swift 6](https://img.shields.io/badge/Swift-6-orange.svg) ![Kotlin 2.0](https://img.shields.io/badge/Kotlin-2.0-purple.svg) ![Platforms](https://img.shields.io/badge/platforms-iOS%20%7C%20Android-lightgrey.svg)

> **Flagship Agentic AI + Live On-Screen & Background Progress SDK for iOS (Swift 6 / SwiftUI) & Android (Kotlin / Jetpack Compose):**  
> Orchestrates autonomous **Multi-Agent Teams (`Supervisor`, `Planner`, `Researcher`, `Executor`, `Verifier/Critic`)** with self-reflection and dynamic replanning while projecting **real-time progress on-screen** (Floating Background Pill, Multi-Segment Progress Sheet, SwiftUI `AgenticBackgroundProgressBannerView`) and **on system background surfaces** (iOS Dynamic Island + Lock Screen Live Activities / Android 16 `LiveUpdates` + Status Bar Ongoing Chip) whenever the agent continues running in the background.

> **Status: reference implementation (v0.1.0).** The core logic is plain Swift (Foundation) and plain Kotlin (JVM) with unit tests. Platform integrations such as Dynamic Island and Live Activities, Android 16 LiveUpdates, on-device and cloud model calls, and biometric prompts are modeled as types and simulated in the tests; your app connects them to the real system APIs.
>
> **Free and open source:** released under the [MIT License](LICENSE), so you can use it in personal and commercial apps.

---

## What Makes This Truly "Agentic AI" on Mobile? (The 5-Layer Architecture)

Unlike a single-turn chatbot or a simple tool-calling wrapper, `MobileAgenticAI` (`UnifiedFiveLayerAgenticRuntime` + `AgenticMobileOrchestrator`) implements a complete **5-Layer Autonomous Multi-Agent Architecture** purpose-built for iOS and Android constraints:

| Layer | Core Subsystem (`iOS Swift 6` & `Android Kotlin 2.0`) | What It Does on Mobile |
| :--- | :--- | :--- |
| **Layer 1: Multi-Agent DAG & Critic Loop** | `AgenticMobileOrchestrator`, `AgenticWavePlanner`, `InteractiveSteeringController` | Decomposes user goals into a typed dependency DAG (`Planner` → `Researcher` → `Executor` → `Verifier/Critic`), schedules independent subtasks in parallel topological waves (Kahn's algorithm), accepts live user steering mid-run, and dynamically injects remedial subtasks (`replan-tz-check`) when the Critic detects a gap. |
| **Layer 2: Hybrid SLM/Cloud Model Routing & PII Vault** | `AgenticModelTarget`, `AgenticReversiblePIIVault` | Routes low-latency/private subtasks to on-device SLMs (`FoundationModels`, `MLX`, `Gemini Nano AICore`, `ExecuTorch`) and escalates complex subtasks to Cloud Frontier LLMs after stripping personal identifiers (`alex@contoso.com` → `[PII_EMAIL_1]`) and rehydrating responses strictly in device RAM. |
| **Layer 3: In-Process Mobile MCP & Biometric Audit Gate** | `AgenticMCPToolAuditEntry`, `AgenticFNV1aHasher` | Executes native device tools (`mcp.calendar.*`, `mcp.timezone.*`) in-process, enforces hardware biometric step-up (`FaceID` / `TouchID` / `BiometricPrompt`) for high-risk mutations, and chains every tool invocation into a tamper-evident 64-bit FNV-1a audit ledger (`verifyAuditLedgerIntegrity()`). |
| **Layer 4: Durable Write-Ahead Journal (WAL) & Saga Rollback** | `AgenticWALCheckpoint`, `UnifiedFiveLayerAgenticRuntime` | Checkpoints every completed subtask to an append-only FNV-1a WAL so OS watchdog kills resume idempotently (`skippedCommittedSubtasksOnResume`) without duplicate side-effects, and runs reverse-order LIFO Saga compensations (`compensated:research-1`, `compensated:plan-1`) if a mutation fails. |
| **Layer 5: Foreground & Background Progress Surface Projection** | `AgentProgressScreenStore`, `AgenticBackgroundProgressBannerView` | Projects real-time multi-agent progress onto SwiftUI / Jetpack Compose in-app sheets + 4-role segmented bars in the foreground, and automatically activates **iOS Dynamic Island + Lock Screen Live Activities** and **Android 16 `LiveUpdates` + Status Bar Ongoing Chips** when running in the background. |

---

## How & Why This Is Useful for Mobile (iOS & Android)

| Mobile Constraint / Challenge | Why Traditional Chat UIs Fail for Agentic AI | How `mobile-agentic-ai` Solves It on iOS & Android |
| :--- | :--- | :--- |
| **Multi-Agent Workflows Take 10–60 Seconds** | A spinning loading indicator in a chat bubble gives the user zero visibility into *which* specialist agent is working or how far along the plan is. | Projects a real-time **4-Role Segmented Progress Bar (`Planner`, `Researcher`, `Executor`, `Verifier`)**, live tool ticker, ETA countdown, and subtask DAG checklist onto the screen. |
| **User Switches Apps While Agents Work in Background** | Once the user leaves the app, they cannot tell if the background agent is still working, stuck, or finished. | Automatically transitions to **iOS Dynamic Island (`DynamicIslandFrame`) + Lock Screen Live Activity** and **Android 16 `LiveUpdates` (`LiveUpdateStatusBarChipFrame`) + Ongoing Status Bar Chip**, tagging background subtasks with `[BG]`. |
| **Single-Pass Plans Miss Edge Cases** | An executor agent might schedule a cross-team meeting without checking recipient timezones. | The **`Verifier (Critic)`** agent inspects outputs against user constraints (`CriticVerificationVerdict`), dynamically injects a remedial subtask (`replan-tz-check`), and re-runs until verified. |
| **User Wants to Steer the Agent Mid-Run** | Users have to cancel the entire run and start over if they want to change a detail (e.g., *"Use Teams instead of Zoom"*). | `InteractiveSteeringController` lets the user pause, resume, or inject a live steering directive directly from the on-screen progress sheet without restarting completed subtasks. |

### Real-World Mobile Use Cases
- **Autonomous Meeting & Travel Coordinator:** Decomposes goal (`Planner`), scans calendar conflicts and contacts in parallel waves (`AgenticWavePlanner` + `Researcher`), drafts the invite (`Executor`), self-corrects missing timezone checks (`Verifier`), and displays live progress in the iOS Dynamic Island and Android 16 Status Bar Chip while the user is in another app.
- **Background Research & Executive Briefing:** Runs multi-step research in the background while projecting step-by-step completion percentages (`25% → 50% → 75% → 100%`) onto the Lock Screen.

---

## 1. End-to-End Flow Diagram (5-Layer Mobile Agentic AI Stack)

```mermaid
%%{init: {'flowchart': {'curve': 'basis', 'nodeSpacing': 38, 'rankSpacing': 46}, 'theme': 'base', 'themeVariables': {'fontFamily': 'system-ui, -apple-system, sans-serif', 'lineColor': '#64748b'}}}%%
flowchart TD
    classDef entry fill:#0f172a,stroke:#38bdf8,stroke-width:2.5px,color:#f8fafc,rx:20,ry:20;
    classDef process fill:#1e293b,stroke:#818cf8,stroke-width:2px,color:#f8fafc,rx:14,ry:14;
    classDef bg fill:#2e1065,stroke:#c084fc,stroke-width:2px,color:#f3e8ff,rx:14,ry:14;
    classDef guard fill:#1e1b4b,stroke:#f59e0b,stroke-width:2px,color:#fef3c7,rx:14,ry:14;
    classDef error fill:#3f1d2e,stroke:#f43f5e,stroke-width:2px,color:#ffe4e6,rx:14,ry:14;
    classDef success fill:#064e3b,stroke:#10b981,stroke-width:2.5px,color:#ecfdf5,rx:20,ry:20;

    Goal(["📱 User Goal on Mobile"]):::entry ==> WALRestore("💾 Layer 4: Read AgenticWALCheckpoint<br/>Skip Already-Committed Subtasks on Resume"):::process
    WALRestore ==> Plan("🗺️ Layer 1: Planner + AgenticWavePlanner<br/>Build Subtask DAG & Parallel Topological Waves"):::process
    Plan ==> Steer{"🎛️ InteractiveSteeringController<br/>Paused or User Steering Directive?"}:::guard

    Steer -.->|"Paused by User"| WaitResume("⏸️ Hold Subtask Dispatch Until Resumed"):::guard
    WaitResume -.-> Steer
    Steer ==>|"Ready"| Router{"🧠 Layer 2: Hybrid Model Router<br/>On-Device SLM vs. Cloud Frontier LLM?"}:::guard

    Router ==>|"Low-Latency Local"| LocalSLM("🤖 Execute on On-Device SLM<br/>(Zero Network Egress)"):::process
    Router ==>|"Cloud Escalation"| PIIVault("🛡️ AgenticReversiblePIIVault<br/>Redact alex@contoso.com ──► [PII_EMAIL_1]<br/>Execute on Cloud LLM & Rehydrate Locally"):::guard

    LocalSLM ==> MCPGate("🔐 Layer 3: In-Process Mobile MCP + Biometric Gate<br/>Verify FaceID / BiometricPrompt for High-Risk Tools<br/>Append 64-Bit FNV-1a Audit Chain Entry"):::process
    PIIVault ==> MCPGate

    MCPGate -.->|"Mutation Failure"| Saga(["🔄 Layer 4: Reverse-Order LIFO Saga Rollback<br/>Compensate Previously Completed Steps"]):::error
    MCPGate ==> WALCommit("💾 Layer 4: Commit AgenticWALCheckpoint<br/>(64-Bit FNV-1a Integrity Hash)"):::process

    WALCommit ==> ExecMode{"📲 Layer 5: App in Foreground<br/>or Background?"}:::guard
    ExecMode ==>|"Foreground"| FGSurface("📱 On-Screen Surfaces:<br/>• SwiftUI AgenticBackgroundProgressBannerView<br/>• Compose AgentProgressScreenStore<br/>• 4-Role Segmented Bar + Live Tool Ticker"):::process
    ExecMode ==>|"Background"| BGSurface("🌙 System Background Surfaces:<br/>• iOS: Dynamic Island (Compact/Expanded) + Live Activity<br/>• Android: Status Bar Chip + Android 16 LiveUpdates"):::bg

    FGSurface ==> Critic{"🔍 Layer 1: Verifier / Critic Agent<br/>All Subtasks Verified?"}:::guard
    BGSurface ==> Critic

    Critic -.->|"Gap Detected (Score &lt; 0.90)<br/>Missing Timezone Validation"| Replan("🔄 Dynamic Replanning:<br/>Inject Remedial Subtask (replan-tz-check)<br/>into Active DAG"):::guard
    Replan -.-> Steer
    Critic ==>|"Verified (Score &gt;= 0.90)"| Done(["✅ 100% Complete • Audit Chain & WAL Verified"]):::success
```

---

## 2. Chronological Sequence Diagram

```mermaid
sequenceDiagram
    autonumber
    actor User as Mobile User
    participant Screen as AgentProgressScreenStore (On-Screen + Dynamic Island / LiveUpdate)
    participant Sup as Supervisor + WavePlanner
    participant Plan as Planner Agent
    participant Res as Researcher Agent
    participant Exec as Executor Agent
    participant Critic as Verifier / Critic Agent

    User->>Sup: executeGoal("Coordinate architecture review with Alex across timezones")
    Sup->>Plan: Decompose goal into dependency DAG (subtask-1, subtask-2, subtask-3)
    Plan-->>Sup: DAG(3 nodes) ready -> Wave 0: [subtask-1], Wave 1: [subtask-2], Wave 2: [subtask-3]
    Sup->>Screen: Publish Snapshot #1 (FG • Planner Done • 33% • Surfaces: [InAppSheet, FloatingPill])

    Note over User,Screen: User swipes to Home Screen -> Orchestrator transitions to Background Mode!
    Sup->>Screen: transitionExecutionMode(isRunningInBackground = true)
    Screen-->>User: Activate iOS Dynamic Island "(BG•Researcher | 50%)" & Android Status Bar Chip "BG•Res 50%"

    Sup->>Res: Execute subtask-2 in Background ("calendar.scan_conflicts")
    Res-->>Sup: Output: "2 free slots found" (tagged executedInBackground = true)
    Sup->>Exec: Execute subtask-3 in Background ("calendar.draft_invite")
    Exec-->>Sup: Output: "Invite drafted" (tagged executedInBackground = true)

    Note over User,Screen: User returns to App -> Critic evaluates output quality
    Sup->>Critic: Evaluate outputs against "across timezones" constraint
    Critic-->>Sup: Verdict(passed=false, score=0.62, missing="Recipient timezone offset not verified", remedialNode="replan-tz-check")

    Sup->>Screen: Append remedial subtask "replan-tz-check" & publish Replanning Snapshot
    Sup->>Res: Execute "replan-tz-check" ("timezone.resolve_offset")
    Res-->>Sup: Output: "Verified PST/EST overlap"
    Sup->>Critic: Re-verify updated outputs
    Critic-->>Sup: Verdict(passed=true, score=0.98)
    Sup->>Screen: Publish Final Snapshot (100% Complete • ETA 0s)
```

---

## 3. Video Walkthrough & Visualization Explanation

![MobileAgenticAI Animated Walkthrough](assets/walkthrough.gif)

> 🎬 **Full HD Video Format:** [▶️ Watch / Download `assets/walkthrough.mp4` (1280×720 H.264 Video)](assets/walkthrough.mp4)

### Stage-by-Stage Video Walkthrough
1. **Stage 1 — Planner & Topological Wave DAG (`Planner` + `AgenticWavePlanner`):** Decomposes the user's goal into a 3-node dependency DAG, computes parallel execution waves via Kahn's algorithm, and renders the initial `33%` foreground sheet and floating mini-pill.
2. **Stage 2 — Live Background Surface Projection (`AgentProgressScreenStore`):** When the user switches apps, automatically projects live progress to the **iOS Dynamic Island (`(BG•Researcher | 50%)`) + Lock Screen Live Activity** and **Android 16 Status Bar Chip (`[BG•Res 50%]`) + `LiveUpdates` notification**.
3. **Stage 3 — Background Researcher & Executor Execution:** Completes `calendar.scan_conflicts` and `calendar.draft_invite` in the background, tagging both nodes with `[BG]` and advancing the 4-role segmented bar (`PLAN` / `RSRCH` / `EXEC` / `CRITIC`).
4. **Stage 4 — Critic Self-Reflection & Dynamic Replanning (`Verifier` Agent):** Evaluates the completed outputs against the `"across timezones"` goal constraint, detects missing PST/EST timezone verification (`confidenceScore = 0.62 < 0.90`), and dynamically appends remedial node `replan-tz-check` into the live DAG.
5. **Stage 5 — Verified 100% Completion Across All Surfaces:** Executes `timezone.resolve_offset`, passes the Critic's second verification (`confidenceScore = 0.98`), and updates all foreground and background surfaces to `100%` (`ETA: 0s`).

---

## Installation

### iOS (Swift Package Manager)

In Xcode, choose **File > Add Package Dependencies** and enter `https://github.com/FarooqMulla/mobile-agentic-ai.git`, or add it to `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/FarooqMulla/mobile-agentic-ai.git", branch: "main")
],
targets: [
    .target(name: "YourApp", dependencies: [
        .product(name: "MobileAgenticAI", package: "mobile-agentic-ai")
    ])
]
```

### Android (Gradle)

The Kotlin module is a plain JVM library, so any Android or Kotlin project can use it. Until it is published to a Maven repository, clone this repo next to your project and include it as a composite build:

```kotlin
// settings.gradle.kts
includeBuild("../mobile-agentic-ai/android")

// app/build.gradle.kts
dependencies {
    implementation("dev.mobileagents:mobile-agentic-ai:0.1.0")
}
```

---

## Quick Start & Code Examples (iOS Swift 6 & Android Kotlin 2.0)

### iOS (Swift 6) — Running the Unified 5-Layer Agentic AI Runtime

```swift
import MobileAgenticAI

let runtime = UnifiedFiveLayerAgenticRuntime()

// 1. Run (or resume after an OS kill) a full 5-Layer Agentic workflow
let report = await runtime.executeOrResumeGoal(
    runId: "agentic-mobile-run-1",
    userGoal: "Schedule architecture review with alex@contoso.com across timezones",
    isOnline: true,
    biometricStepUpApproved: true
)

// Layer 2: PII was redacted before Cloud LLM dispatch and rehydrated on-device
print("Cloud payloads sent:", report.sanitizedCloudPayloads) // Uses [PII_EMAIL_1]

// Layer 3: Tamper-evident 64-bit FNV-1a MCP tool & biometric audit chain
print("Audit ledger valid:", await runtime.verifyAuditLedgerIntegrity()) // true

// Layer 4: Durable Write-Ahead Journal checkpoints (4 subtasks including Critic replan)
print("WAL checkpoints:", report.walCheckpoints.count) // 4

// Layer 5: Render live On-Screen HUD + Dynamic Island frame
print(report.finalHUDFrame)
```

### Android (Kotlin 2.0) — Running the Unified 5-Layer Agentic AI Runtime

```kotlin
import dev.mobileagents.agenticai.UnifiedFiveLayerAgenticRuntime

val runtime = UnifiedFiveLayerAgenticRuntime()

val report = runtime.executeOrResumeGoal(
    runId = "agentic-mobile-run-1",
    userGoal = "Schedule architecture review with alex@contoso.com across timezones",
    isOnline = true,
    biometricStepUpApproved = true
)

println("Cloud payloads sent: ${report.sanitizedCloudPayloads}") // Uses [PII_EMAIL_1]
println("Audit ledger valid: ${runtime.verifyAuditLedgerIntegrity()}") // true
println("WAL checkpoints: ${report.walCheckpoints.size}") // 4
println(report.finalHUDFrame)
```

---

## Repository Structure

```text
mobile-agentic-ai/
├── README.md
├── Package.swift                                    # Swift Package Manager manifest (sources live in ios/)
├── .gitignore
├── validate.sh
├── assets/
│   ├── walkthrough.mp4                              # 1280x720 H.264 5-stage animated video walkthrough
│   └── walkthrough.gif                              # Inline looping animated walkthrough
├── ios/
│   ├── Package.swift
│   ├── Sources/MobileAgenticAI/
│   │   ├── AgenticModels.swift                      # Roles, DAG nodes, Dynamic Island & Segment models
│   │   ├── MultiAgentSupervisor.swift               # Plan -> Research -> Execute -> Critic Replan loop
│   │   ├── AgenticInterventionAndWaveRunner.swift   # Kahn's topological wave planner & live user steering
│   │   ├── OnScreenAndBackgroundProgressUI.swift    # SwiftUI View + Dynamic Island + Live HUD Renderer
│   │   └── UnifiedFiveLayerAgenticRuntime.swift     # Complete 5-Layer Unified Agentic AI Runtime (Swift 6)
│   └── Tests/MobileAgenticAITests/
│       └── MobileAgenticAITests.swift
└── android/
    ├── settings.gradle.kts
    ├── build.gradle.kts
    ├── gradlew
    ├── src/main/kotlin/dev/mobileagents/agenticai/
    │   ├── AgenticModels.kt
    │   ├── MultiAgentSupervisor.kt
    │   ├── AgenticInterventionAndWaveRunner.kt
    │   ├── OnScreenAndBackgroundProgressUI.kt
    │   └── UnifiedFiveLayerAgenticRuntime.kt        # Complete 5-Layer Unified Agentic AI Runtime (Kotlin 2.0)
    └── src/test/kotlin/dev/mobileagents/agenticai/
        └── MobileAgenticAITest.kt
```

---

## Validation

```bash
./validate.sh
```

- **iOS:** `cd ios && xcrun swift test`
- **Android:** `cd android && ./gradlew test`

---

## License

This project is free and open source under the [MIT License](LICENSE). You may use, copy, modify, merge, publish, distribute, sublicense and sell copies of the software, including in commercial apps, as long as the copyright notice and license text are kept. The software is provided "as is", without warranty of any kind.

## Contributing

Issues and pull requests are welcome. Please run `./validate.sh` before opening a pull request so both the Swift and Kotlin test suites pass.
