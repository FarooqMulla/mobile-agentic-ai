import Foundation

// MARK: - Multi-Agent Roles, Subtask Graph & Execution Modes

public enum SpecialistAgentRole: String, Sendable, Codable, CaseIterable, Equatable {
    case supervisor = "Supervisor"
    case planner = "Planner"
    case researcher = "Researcher"
    case executor = "Executor"
    case verifier = "Verifier"
}

public enum SubtaskExecutionState: String, Sendable, Codable, Equatable {
    case queued
    case runningInForeground = "running_foreground"
    case runningInBackground = "running_background"
    case awaitingApproval = "awaiting_approval"
    case replanned
    case completed
    case failed
}

public enum MobileExecutionSurface: String, Sendable, Codable, Equatable {
    case inAppForegroundSheet = "in_app_foreground_sheet"
    case inAppFloatingPill = "in_app_floating_pill"
    case dynamicIslandCompact = "dynamic_island_compact"
    case dynamicIslandExpanded = "dynamic_island_expanded"
    case lockScreenLiveActivity = "lock_screen_live_activity"
    case backgroundContinuedTask = "bg_continued_processing_task"
}

public struct AgentSubtaskNode: Sendable, Codable, Equatable, Identifiable {
    public let id: String
    public let title: String
    public let assignedRole: SpecialistAgentRole
    public let toolName: String
    public let dependsOn: [String]
    public var state: SubtaskExecutionState
    public var progressFraction: Double
    public var statusDetail: String
    public var output: String?
    public var executedInBackground: Bool

    public init(
        id: String,
        title: String,
        assignedRole: SpecialistAgentRole,
        toolName: String,
        dependsOn: [String] = [],
        state: SubtaskExecutionState = .queued,
        progressFraction: Double = 0.0,
        statusDetail: String = "Queued",
        output: String? = nil,
        executedInBackground: Bool = false
    ) {
        self.id = id
        self.title = title
        self.assignedRole = assignedRole
        self.toolName = toolName
        self.dependsOn = dependsOn
        self.state = state
        self.progressFraction = progressFraction
        self.statusDetail = statusDetail
        self.output = output
        self.executedInBackground = executedInBackground
    }
}

public struct CriticVerificationVerdict: Sendable, Codable, Equatable {
    public let passed: Bool
    public let score: Double
    public let critique: String
    public let remedialSubtask: AgentSubtaskNode?

    public init(
        passed: Bool,
        score: Double,
        critique: String,
        remedialSubtask: AgentSubtaskNode? = nil
    ) {
        self.passed = passed
        self.score = score
        self.critique = critique
        self.remedialSubtask = remedialSubtask
    }
}

public struct DynamicIslandFrame: Sendable, Codable, Equatable {
    public let compactLeadingText: String
    public let compactTrailingPercentage: String
    public let minimalBadge: String
    public let expandedTitle: String
    public let expandedSubtitle: String
    public let activeAgentRole: SpecialistAgentRole
    public let isBackgroundTaskActive: Bool
}

public struct ProgressSegmentBar: Sendable, Codable, Equatable {
    public let role: SpecialistAgentRole
    public let completedUnits: Int
    public let totalUnits: Int
    public let semanticColorName: String
}

public struct OnScreenProgressSnapshot: Sendable, Codable, Equatable {
    public let runId: String
    public let userGoal: String
    public let isExecutingInBackground: Bool
    public let activeSurfaces: [MobileExecutionSurface]
    public let overallProgress: Double
    public let activeRole: SpecialistAgentRole
    public let headlineStatus: String
    public let liveTickerLine: String
    public let remainingETASeconds: Int
    public let subtasks: [AgentSubtaskNode]
    public let segments: [ProgressSegmentBar]
    public let dynamicIsland: DynamicIslandFrame
}
