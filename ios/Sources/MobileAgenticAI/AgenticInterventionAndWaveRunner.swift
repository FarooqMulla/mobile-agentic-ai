import Foundation

// MARK: - Interactive User Steering, Pause/Resume & Parallel Dependency Wave Planner

public struct UserSteeringDirective: Sendable, Codable, Equatable {
    public let id: String
    public let instruction: String
    public let injectedAtStepId: String

    public init(id: String, instruction: String, injectedAtStepId: String) {
        self.id = id
        self.instruction = instruction
        self.injectedAtStepId = injectedAtStepId
    }
}

public struct DependencyWave: Sendable, Equatable {
    public let waveIndex: Int
    public let subtaskIds: [String]
}

public struct AgenticWavePlanner: Sendable {
    public init() {}

    /// Computes parallel execution waves from subtask `dependsOn` edges using Kahn's topological layering.
    public static func computeParallelWaves(for subtasks: [AgentSubtaskNode]) -> [DependencyWave] {
        var remaining = subtasks
        var completedIds: Set<String> = []
        var waves: [DependencyWave] = []
        var waveIndex = 0

        while !remaining.isEmpty {
            let ready = remaining.filter { node in
                node.dependsOn.allSatisfy { completedIds.contains($0) }
            }
            if ready.isEmpty {
                // Fallback if a cycle exists: schedule next single node
                let first = remaining.removeFirst()
                completedIds.insert(first.id)
                waves.append(DependencyWave(waveIndex: waveIndex, subtaskIds: [first.id]))
                waveIndex += 1
                continue
            }
            let readyIds = ready.map(\.id)
            waves.append(DependencyWave(waveIndex: waveIndex, subtaskIds: readyIds))
            for id in readyIds {
                completedIds.insert(id)
            }
            remaining.removeAll { readyIds.contains($0.id) }
            waveIndex += 1
        }
        return waves
    }
}

public actor InteractiveSteeringController {
    public private(set) var isPausedByUser: Bool = false
    public private(set) var steeringQueue: [UserSteeringDirective] = []

    public init() {}

    public func pause() {
        isPausedByUser = true
    }

    public func resume() {
        isPausedByUser = false
    }

    public func injectSteering(_ directive: UserSteeringDirective) {
        steeringQueue.append(directive)
    }

    public func drainSteeringDirectives() -> [UserSteeringDirective] {
        let items = steeringQueue
        steeringQueue.removeAll()
        return items
    }
}
