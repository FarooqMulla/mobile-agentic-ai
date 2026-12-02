import Foundation

// MARK: - Autonomous Multi-Agent Supervisor (Plan -> Research -> Execute -> Verify/Replan)

public protocol SpecialistSubAgentHandler: Sendable {
    func decomposeGoal(_ goal: String) async -> [AgentSubtaskNode]
    func executeSubtask(_ subtask: AgentSubtaskNode, priorOutputs: [String: String]) async -> String
    func verifyGoalCompletion(
        goal: String,
        subtasks: [AgentSubtaskNode],
        outputs: [String: String],
        replanCount: Int
    ) async -> CriticVerificationVerdict
}

public struct DefaultMobileAgenticTeam: SpecialistSubAgentHandler {
    public let requireRemedialStepOnFirstVerify: Bool

    public init(requireRemedialStepOnFirstVerify: Bool = true) {
        self.requireRemedialStepOnFirstVerify = requireRemedialStepOnFirstVerify
    }

    public func decomposeGoal(_ goal: String) async -> [AgentSubtaskNode] {
        [
            AgentSubtaskNode(
                id: "plan-1",
                title: "Build dependency DAG for goal",
                assignedRole: .planner,
                toolName: "planner.decompose_dag"
            ),
            AgentSubtaskNode(
                id: "research-1",
                title: "Gather calendar conflicts & contact context",
                assignedRole: .researcher,
                toolName: "calendar.scan_conflicts",
                dependsOn: ["plan-1"]
            ),
            AgentSubtaskNode(
                id: "exec-1",
                title: "Draft & schedule conflict-free meeting invite",
                assignedRole: .executor,
                toolName: "calendar.propose_slot",
                dependsOn: ["research-1"]
            )
        ]
    }

    public func executeSubtask(_ subtask: AgentSubtaskNode, priorOutputs: [String: String]) async -> String {
        switch subtask.assignedRole {
        case .planner:
            return "DAG(3 nodes) ready"
        case .researcher:
            return "Found 2pm free slot; attendee=alex@contoso.com"
        case .executor:
            return "Scheduled invite using [\(priorOutputs["research-1"] ?? "default")]"
        case .verifier:
            return "Verified attendee timezone & room link attached"
        case .supervisor:
            return "Supervised completion"
        }
    }

    public func verifyGoalCompletion(
        goal: String,
        subtasks: [AgentSubtaskNode],
        outputs: [String: String],
        replanCount: Int
    ) async -> CriticVerificationVerdict {
        if requireRemedialStepOnFirstVerify && replanCount == 0 {
            let remedial = AgentSubtaskNode(
                id: "replan-tz-check",
                title: "Verify attendee timezone & attach Teams link",
                assignedRole: .verifier,
                toolName: "timezone.validate_and_attach_link",
                dependsOn: ["exec-1"]
            )
            return CriticVerificationVerdict(
                passed: false,
                score: 0.72,
                critique: "Invite drafted, but attendee timezone offset and Teams meeting URL were not validated.",
                remedialSubtask: remedial
            )
        }
        return CriticVerificationVerdict(
            passed: true,
            score: 0.99,
            critique: "All constraints satisfied and verified."
        )
    }
}

public actor AgenticMobileOrchestrator {
    private let team: any SpecialistSubAgentHandler
    private let progressStore: AgentProgressScreenStore

    public init(
        team: any SpecialistSubAgentHandler = DefaultMobileAgenticTeam(),
        progressStore: AgentProgressScreenStore = AgentProgressScreenStore()
    ) {
        self.team = team
        self.progressStore = progressStore
    }

    public nonisolated var screenStore: AgentProgressScreenStore {
        progressStore
    }

    public func runGoal(
        runId: String,
        userGoal: String,
        backgroundAfterSubtaskId: String? = nil,
        foregroundBeforeVerification: Bool = false
    ) async -> [OnScreenProgressSnapshot] {
        var timeline: [OnScreenProgressSnapshot] = []
        var subtasks = await team.decomposeGoal(userGoal)
        var outputs: [String: String] = [:]

        let initialSnap = await progressStore.beginRun(
            runId: runId,
            userGoal: userGoal,
            subtasks: subtasks
        )
        timeline.append(initialSnap)

        var idx = 0
        var replanCount = 0

        while idx < subtasks.count {
            let current = subtasks[idx]
            let inBg = await progressStore.isBackgroundMode

            let startedSnap = await progressStore.markSubtaskRunning(
                subtaskId: current.id,
                detail: "[\(current.assignedRole.rawValue)] Calling \(current.toolName)..."
            )
            timeline.append(startedSnap)

            let output = await team.executeSubtask(current, priorOutputs: outputs)
            outputs[current.id] = output
            subtasks[idx].output = output
            subtasks[idx].state = .completed
            subtasks[idx].progressFraction = 1.0
            subtasks[idx].executedInBackground = inBg

            let completedSnap = await progressStore.markSubtaskCompleted(
                subtaskId: current.id,
                output: output
            )
            timeline.append(completedSnap)

            // Transition to background execution if requested (e.g., user locked phone or switched apps)
            if backgroundAfterSubtaskId == current.id {
                let bgSnap = await progressStore.transitionToBackgroundExecution(
                    reason: "App entered background — continuing via BGContinuedProcessingTask + Live Activity"
                )
                timeline.append(bgSnap)
            }

            idx += 1

            // When all planned subtasks finish, invoke the Critic/Verifier agent for self-reflection
            if idx == subtasks.count {
                if foregroundBeforeVerification {
                    let fgSnap = await progressStore.returnToForegroundExecution(
                        reason: "User tapped Dynamic Island / Live Activity to inspect verification"
                    )
                    timeline.append(fgSnap)
                }

                let verdict = await team.verifyGoalCompletion(
                    goal: userGoal,
                    subtasks: subtasks,
                    outputs: outputs,
                    replanCount: replanCount
                )

                if !verdict.passed, let remedial = verdict.remedialSubtask {
                    replanCount += 1
                    subtasks.append(remedial)
                    let replanSnap = await progressStore.appendReplannedSubtask(
                        remedial,
                        critique: verdict.critique
                    )
                    timeline.append(replanSnap)
                } else {
                    let finalSnap = await progressStore.markRunCompleted(
                        summary: "Goal achieved (\(subtasks.count) agentic steps, critic score \(Int(verdict.score * 100))%)"
                    )
                    timeline.append(finalSnap)
                }
            }
        }

        return timeline
    }
}
