import Foundation
#if canImport(SwiftUI)
import SwiftUI
#endif

// MARK: - On-Screen & Background Progress Store + HUD / SwiftUI Views

public actor AgentProgressScreenStore {
    private var runId: String = ""
    private var userGoal: String = ""
    public private(set) var isBackgroundMode: Bool = false
    private var subtasks: [AgentSubtaskNode] = []
    private var activeRole: SpecialistAgentRole = .supervisor
    private var headlineStatus: String = "Idle"
    private var liveTickerLine: String = "Waiting for goal"
    private var snapshotsHistory: [OnScreenProgressSnapshot] = []

    public init() {}

    public func beginRun(
        runId: String,
        userGoal: String,
        subtasks: [AgentSubtaskNode]
    ) -> OnScreenProgressSnapshot {
        self.runId = runId
        self.userGoal = userGoal
        self.isBackgroundMode = false
        self.subtasks = subtasks
        self.activeRole = .planner
        self.headlineStatus = "Planning multi-agent workflow"
        self.liveTickerLine = "Supervisor spawned \(subtasks.count) specialist subtasks"
        return recordSnapshot()
    }

    public func markSubtaskRunning(subtaskId: String, detail: String) -> OnScreenProgressSnapshot {
        if let index = subtasks.firstIndex(where: { $0.id == subtaskId }) {
            subtasks[index].state = isBackgroundMode ? .runningInBackground : .runningInForeground
            subtasks[index].progressFraction = 0.5
            subtasks[index].statusDetail = detail
            subtasks[index].executedInBackground = isBackgroundMode
            activeRole = subtasks[index].assignedRole
            headlineStatus = isBackgroundMode
                ? "Background \(activeRole.rawValue): \(subtasks[index].title)"
                : "\(activeRole.rawValue): \(subtasks[index].title)"
            liveTickerLine = detail
        }
        return recordSnapshot()
    }

    public func markSubtaskCompleted(subtaskId: String, output: String) -> OnScreenProgressSnapshot {
        if let index = subtasks.firstIndex(where: { $0.id == subtaskId }) {
            subtasks[index].state = .completed
            subtasks[index].progressFraction = 1.0
            subtasks[index].output = output
            subtasks[index].statusDetail = "Done: \(output)"
            liveTickerLine = "✓ [\(subtasks[index].assignedRole.rawValue)] \(output)"
        }
        return recordSnapshot()
    }

    public func transitionToBackgroundExecution(reason: String) -> OnScreenProgressSnapshot {
        isBackgroundMode = true
        headlineStatus = "Running in Background (Live Activity + Dynamic Island Active)"
        liveTickerLine = reason
        return recordSnapshot()
    }

    public func returnToForegroundExecution(reason: String) -> OnScreenProgressSnapshot {
        isBackgroundMode = false
        headlineStatus = "Restored to On-Screen Foreground View"
        liveTickerLine = reason
        return recordSnapshot()
    }

    public func appendReplannedSubtask(
        _ subtask: AgentSubtaskNode,
        critique: String
    ) -> OnScreenProgressSnapshot {
        subtasks.append(subtask)
        activeRole = .verifier
        headlineStatus = "Critic Triggered Dynamic Replan"
        liveTickerLine = "Replan: \(critique)"
        return recordSnapshot()
    }

    public func markRunCompleted(summary: String) -> OnScreenProgressSnapshot {
        activeRole = .supervisor
        headlineStatus = summary
        liveTickerLine = "All specialist agents completed."
        return recordSnapshot()
    }

    public func latestSnapshot() -> OnScreenProgressSnapshot? {
        snapshotsHistory.last
    }

    private func recordSnapshot() -> OnScreenProgressSnapshot {
        let total = max(1, subtasks.count)
        let progressSum = subtasks.reduce(0.0) { $0 + $1.progressFraction }
        let overall = min(1.0, max(0.0, progressSum / Double(total)))
        let remainingSteps = subtasks.filter { $0.state != .completed }.count
        let eta = remainingSteps * 4

        let surfaces: [MobileExecutionSurface] = isBackgroundMode
            ? [.inAppFloatingPill, .dynamicIslandCompact, .dynamicIslandExpanded, .lockScreenLiveActivity, .backgroundContinuedTask]
            : [.inAppForegroundSheet, .inAppFloatingPill, .dynamicIslandCompact]

        let orderedRoles: [SpecialistAgentRole] = [.planner, .researcher, .executor, .verifier]
        let segments: [ProgressSegmentBar] = orderedRoles.map { role in
            let roleTasks = subtasks.filter { $0.assignedRole == role }
            let doneCount = roleTasks.filter { $0.state == .completed }.count
            let color: String
            switch role {
            case .planner: color = "indigo"
            case .researcher: color = "teal"
            case .executor: color = "blue"
            case .verifier: color = "emerald"
            case .supervisor: color = "purple"
            }
            return ProgressSegmentBar(
                role: role,
                completedUnits: doneCount,
                totalUnits: roleTasks.count,
                semanticColorName: color
            )
        }

        let pctString = "\(Int((overall * 100.0).rounded()))%"
        let island = DynamicIslandFrame(
            compactLeadingText: isBackgroundMode ? "BG•\(activeRole.rawValue)" : activeRole.rawValue,
            compactTrailingPercentage: pctString,
            minimalBadge: pctString,
            expandedTitle: headlineStatus,
            expandedSubtitle: liveTickerLine,
            activeAgentRole: activeRole,
            isBackgroundTaskActive: isBackgroundMode
        )

        let snap = OnScreenProgressSnapshot(
            runId: runId,
            userGoal: userGoal,
            isExecutingInBackground: isBackgroundMode,
            activeSurfaces: surfaces,
            overallProgress: overall,
            activeRole: activeRole,
            headlineStatus: headlineStatus,
            liveTickerLine: liveTickerLine,
            remainingETASeconds: eta,
            subtasks: subtasks,
            segments: segments,
            dynamicIsland: island
        )
        snapshotsHistory.append(snap)
        return snap
    }

    /// Renders a visual ASCII representation of the on-screen HUD + Dynamic Island / Background Banner
    public static func renderOnScreenHUDFrame(_ snapshot: OnScreenProgressSnapshot) -> String {
        let filled = Int((snapshot.overallProgress * 20.0).rounded())
        let empty = max(0, 20 - filled)
        let bar = String(repeating: "█", count: filled) + String(repeating: "░", count: empty)
        let pct = Int((snapshot.overallProgress * 100.0).rounded())
        let modeBadge = snapshot.isExecutingInBackground
            ? "[BACKGROUND MODE • LIVE ACTIVITY + DYNAMIC ISLAND]"
            : "[ON-SCREEN FOREGROUND HUD]"

        var lines: [String] = []
        lines.append("┌────────────────────────────────────────────────────────────────────┐")
        lines.append("│ Dynamic Island: (\(snapshot.dynamicIsland.compactLeadingText) | \(snapshot.dynamicIsland.compactTrailingPercentage))   \(modeBadge)")
        lines.append("├────────────────────────────────────────────────────────────────────┤")
        lines.append("│ Goal: \(snapshot.userGoal)")
        lines.append("│ Status: \(snapshot.headlineStatus)")
        lines.append("│ Progress: [\(bar)] \(pct)% (ETA: \(snapshot.remainingETASeconds)s)")
        lines.append("│ Ticker: \(snapshot.liveTickerLine)")
        lines.append("├────────────────────────────────────────────────────────────────────┤")
        for task in snapshot.subtasks {
            let icon: String
            switch task.state {
            case .completed: icon = "✅"
            case .runningInBackground: icon = "🌙"
            case .runningInForeground: icon = "⚡"
            case .awaitingApproval: icon = "🔒"
            case .replanned: icon = "🔄"
            case .queued: icon = "⏳"
            case .failed: icon = "❌"
            }
            let bgTag = task.executedInBackground ? " [BG]" : ""
            lines.append("│ \(icon) [\(task.assignedRole.rawValue)] \(task.title)\(bgTag) — \(task.statusDetail)")
        }
        lines.append("└────────────────────────────────────────────────────────────────────┘")
        return lines.joined(separator: "\n")
    }
}

#if canImport(SwiftUI)
@available(iOS 17.0, macOS 14.0, *)
public struct AgenticBackgroundProgressBannerView: View {
    public let snapshot: OnScreenProgressSnapshot

    public init(snapshot: OnScreenProgressSnapshot) {
        self.snapshot = snapshot
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(snapshot.dynamicIsland.compactLeadingText)
                    .font(.caption.bold())
                Spacer()
                if snapshot.isExecutingInBackground {
                    Text("BACKGROUND ACTIVE")
                        .font(.caption2.bold())
                }
                Text(snapshot.dynamicIsland.compactTrailingPercentage)
                    .font(.caption.monospacedDigit())
            }
            ProgressView(value: snapshot.overallProgress)
            Text(snapshot.headlineStatus)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
            Text(snapshot.liveTickerLine)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(12)
    }
}
#endif
