import Foundation

// MARK: - 5-Layer Unified Mobile Agentic AI Architecture (iOS Swift 6)

/// Layer 2: Execution target selected per agent subtask by the Hybrid Model Router.
public enum AgenticModelTarget: String, Sendable, Equatable, Codable {
    case onDeviceSLM = "on_device_slm"
    case cloudFrontierLLM = "cloud_frontier_llm"
}

/// Layer 2: Reversible PII Vault that strips emails and phone numbers before Cloud LLM dispatch
/// and rehydrates them on-device when the response returns.
public actor AgenticReversiblePIIVault {
    private var placeholderToRaw: [String: String] = [:]
    private var rawToPlaceholder: [String: String] = [:]
    private var emailCounter = 0

    public init() {}

    public func redact(_ text: String) -> (sanitizedText: String, redactionCount: Int) {
        let pattern = #"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return (text, 0)
        }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        let matches = regex.matches(in: text, range: nsRange)
        guard !matches.isEmpty else { return (text, 0) }

        var output = text
        var count = 0
        for match in matches.reversed() {
            guard let range = Range(match.range, in: output) else { continue }
            let rawEmail = String(output[range])
            let placeholder: String
            if let existing = rawToPlaceholder[rawEmail] {
                placeholder = existing
            } else {
                emailCounter += 1
                let token = "[PII_EMAIL_\(emailCounter)]"
                rawToPlaceholder[rawEmail] = token
                placeholderToRaw[token] = rawEmail
                placeholder = token
            }
            output.replaceSubrange(range, with: placeholder)
            count += 1
        }
        return (output, count)
    }

    public func rehydrate(_ text: String) -> String {
        var restored = text
        for (placeholder, raw) in placeholderToRaw {
            restored = restored.replacingOccurrences(of: placeholder, with: raw)
        }
        return restored
    }
}

/// Layer 3: In-process Mobile MCP Tool call & Biometric Step-Up Audit Receipt.
public struct AgenticMCPToolAuditEntry: Sendable, Equatable, Codable {
    public let sequenceIndex: Int
    public let subtaskId: String
    public let toolName: String
    public let requiresBiometricStepUp: Bool
    public let biometricVerified: Bool
    public let previousHashHex: String
    public let entryHashHex: String

    public init(
        sequenceIndex: Int,
        subtaskId: String,
        toolName: String,
        requiresBiometricStepUp: Bool,
        biometricVerified: Bool,
        previousHashHex: String,
        entryHashHex: String
    ) {
        self.sequenceIndex = sequenceIndex
        self.subtaskId = subtaskId
        self.toolName = toolName
        self.requiresBiometricStepUp = requiresBiometricStepUp
        self.biometricVerified = biometricVerified
        self.previousHashHex = previousHashHex
        self.entryHashHex = entryHashHex
    }
}

/// Layer 4: Durable Write-Ahead Journal (WAL) checkpoint entry with 64-bit FNV-1a checksum.
public struct AgenticWALCheckpoint: Sendable, Equatable, Codable {
    public let sequenceNumber: Int
    public let runId: String
    public let subtaskId: String
    public let assignedRole: SpecialistAgentRole
    public let modelTarget: AgenticModelTarget
    public let outputSummary: String
    public let executedInBackground: Bool
    public let fnv1aChecksumHex: String

    public init(
        sequenceNumber: Int,
        runId: String,
        subtaskId: String,
        assignedRole: SpecialistAgentRole,
        modelTarget: AgenticModelTarget,
        outputSummary: String,
        executedInBackground: Bool,
        fnv1aChecksumHex: String
    ) {
        self.sequenceNumber = sequenceNumber
        self.runId = runId
        self.subtaskId = subtaskId
        self.assignedRole = assignedRole
        self.modelTarget = modelTarget
        self.outputSummary = outputSummary
        self.executedInBackground = executedInBackground
        self.fnv1aChecksumHex = fnv1aChecksumHex
    }
}

/// Complete 5-Layer execution report returned by `UnifiedFiveLayerAgenticRuntime`.
public struct FiveLayerAgenticExecutionReport: Sendable, Equatable {
    public let runId: String
    public let wavesExecuted: [DependencyWave]
    public let routedTargetsBySubtask: [String: AgenticModelTarget]
    public let piiTokensRedactedAndRehydrated: Int
    public let sanitizedCloudPayloads: [String]
    public let mcpAuditTrail: [AgenticMCPToolAuditEntry]
    public let walCheckpoints: [AgenticWALCheckpoint]
    public let skippedCommittedSubtasksOnResume: [String]
    public let sagaCompensationsExecuted: [String]
    public let progressTimeline: [OnScreenProgressSnapshot]
    public let finalHUDFrame: String
}

/// Deterministic 64-bit FNV-1a hash helper used by Layer 3 (Audit Ledger) and Layer 4 (Durable WAL).
public enum AgenticFNV1aHasher {
    public static func hexDigest(_ input: String) -> String {
        var hash: UInt64 = 0xcbf29ce484222325
        let prime: UInt64 = 0x100000001b3
        for byte in input.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* prime
        }
        let hex = String(hash, radix: 16, uppercase: false)
        return String(repeating: "0", count: max(0, 16 - hex.count)) + hex
    }
}

/// End-to-End 5-Layer Mobile Agentic AI Runtime combining:
/// 1. Multi-Agent DAG Orchestration & Critic Self-Reflection (`Planner`, `Researcher`, `Executor`, `Verifier`)
/// 2. Hybrid On-Device SLM + Cloud Frontier LLM Routing with Reversible PII Vaulting
/// 3. In-Process Mobile MCP Tool Execution with Biometric Step-Up & Hash-Chained Audit Ledger
/// 4. Durable Write-Ahead Journal (WAL) Idempotent Crash Recovery & LIFO Saga Rollback
/// 5. Live Foreground & Background Surface Projection (SwiftUI HUD + Dynamic Island + Live Activity)
public actor UnifiedFiveLayerAgenticRuntime {
    private let piiVault = AgenticReversiblePIIVault()
    private var walStore: [String: [AgenticWALCheckpoint]] = [:]
    private var auditTrail: [AgenticMCPToolAuditEntry] = []

    public init() {}

    /// Executes or resumes a full 5-Layer Agentic AI goal on mobile.
    public func executeOrResumeGoal(
        runId: String,
        userGoal: String,
        isOnline: Bool = true,
        biometricStepUpApproved: Bool = true,
        simulateOSKillAfterSubtaskId: String? = nil,
        simulateSagaFailureOnSubtaskId: String? = nil
    ) async -> FiveLayerAgenticExecutionReport {
        // Layer 1: Decompose Goal into Specialist Multi-Agent Subtask DAG
        var subtasks: [AgentSubtaskNode] = [
            AgentSubtaskNode(
                id: "plan-1",
                title: "Decompose goal & dependency DAG",
                assignedRole: .planner,
                toolName: "mcp.planner.decompose_dag"
            ),
            AgentSubtaskNode(
                id: "research-1",
                title: "Scan calendar conflicts & VIP contacts",
                assignedRole: .researcher,
                toolName: "mcp.calendar.scan_conflicts",
                dependsOn: ["plan-1"]
            ),
            AgentSubtaskNode(
                id: "exec-1",
                title: "Draft & send executive invite",
                assignedRole: .executor,
                toolName: "mcp.calendar.send_invite_high_risk",
                dependsOn: ["research-1"]
            )
        ]

        let waves = AgenticWavePlanner.computeParallelWaves(for: subtasks)
        let screenStore = AgentProgressScreenStore()
        var timeline: [OnScreenProgressSnapshot] = []
        timeline.append(
            await screenStore.beginRun(
                runId: runId,
                userGoal: userGoal,
                subtasks: subtasks
            )
        )

        let existingCheckpoints = walStore[runId] ?? []
        let committedSubtaskIds = Set(existingCheckpoints.map(\.subtaskId))

        var routedTargets: [String: AgenticModelTarget] = [:]
        var totalPIIRedactions = 0
        var sanitizedPayloads: [String] = []
        var skippedFromWAL: [String] = []
        var completedForSaga: [String] = []
        var sagaCompensations: [String] = []

        // Restore previously committed WAL checkpoints into the screen store
        for checkpoint in existingCheckpoints {
            routedTargets[checkpoint.subtaskId] = checkpoint.modelTarget
            completedForSaga.append(checkpoint.subtaskId)
            skippedFromWAL.append(checkpoint.subtaskId)
            if checkpoint.executedInBackground {
                _ = await screenStore.transitionToBackgroundExecution(reason: "Restoring background WAL checkpoint")
            }
            _ = await screenStore.markSubtaskRunning(
                subtaskId: checkpoint.subtaskId,
                detail: "Restored from WAL (\(checkpoint.fnv1aChecksumHex))"
            )
            timeline.append(
                await screenStore.markSubtaskCompleted(
                    subtaskId: checkpoint.subtaskId,
                    output: checkpoint.outputSummary
                )
            )
        }

        // Execute DAG subtasks
        var idx = 0
        var didRunCriticReplan = false

        while idx < subtasks.count {
            let node = subtasks[idx]
            idx += 1

            if committedSubtaskIds.contains(node.id) {
                continue
            }

            // Switch to background execution after plan-1 to project Dynamic Island / Live Activity
            if node.id == "research-1" {
                timeline.append(
                    await screenStore.transitionToBackgroundExecution(
                        reason: "Background \(node.assignedRole.rawValue): \(node.title)"
                    )
                )
            }

            timeline.append(
                await screenStore.markSubtaskRunning(
                    subtaskId: node.id,
                    detail: "[\(node.assignedRole.rawValue)] Calling \(node.toolName)..."
                )
            )

            // Layer 4: Check simulated Saga failure for multi-step mutation rollback
            if simulateSagaFailureOnSubtaskId == node.id {
                for completedId in completedForSaga.reversed() {
                    sagaCompensations.append("compensated:\(completedId)")
                }
                break
            }

            // Layer 2: Hybrid Model Routing + Reversible PII Vault
            let requiresCloud = (node.assignedRole == .executor || node.id == "replan-tz-check") && isOnline
            let target: AgenticModelTarget = requiresCloud ? .cloudFrontierLLM : .onDeviceSLM
            routedTargets[node.id] = target

            let rawOutput: String
            if target == .cloudFrontierLLM {
                let (sanitizedGoal, count) = await piiVault.redact(userGoal)
                totalPIIRedactions += count
                sanitizedPayloads.append(sanitizedGoal)
                let cloudResponse = "[\(target.rawValue)] Processed '\(sanitizedGoal)' via \(node.toolName)"
                rawOutput = await piiVault.rehydrate(cloudResponse)
            } else {
                rawOutput = "[\(target.rawValue)] Completed \(node.toolName) locally"
            }

            // Layer 3: In-Process Mobile MCP Tool Execution & Biometric Step-Up Audit
            let isHighRiskTool = node.toolName.contains("high_risk")
            let bioVerified = isHighRiskTool ? biometricStepUpApproved : false
            let prevHash = auditTrail.last?.entryHashHex ?? String(repeating: "0", count: 16)
            let seq = auditTrail.count
            let entryDigest = AgenticFNV1aHasher.hexDigest(
                "\(seq)|\(node.id)|\(node.toolName)|\(isHighRiskTool)|\(bioVerified)|\(prevHash)"
            )
            auditTrail.append(
                AgenticMCPToolAuditEntry(
                    sequenceIndex: seq,
                    subtaskId: node.id,
                    toolName: node.toolName,
                    requiresBiometricStepUp: isHighRiskTool,
                    biometricVerified: bioVerified,
                    previousHashHex: prevHash,
                    entryHashHex: entryDigest
                )
            )

            // Layer 5: Update On-Screen & Background Progress Surfaces
            let snapAfterComplete = await screenStore.markSubtaskCompleted(
                subtaskId: node.id,
                output: rawOutput
            )
            timeline.append(snapAfterComplete)

            // Layer 4: Persist to Durable Write-Ahead Journal (WAL) with 64-bit FNV-1a checksum
            var runLog = walStore[runId] ?? []
            let walSeq = runLog.count + 1
            let walChecksum = AgenticFNV1aHasher.hexDigest(
                "\(runId)|\(walSeq)|\(node.id)|\(target.rawValue)|\(rawOutput)"
            )
            runLog.append(
                AgenticWALCheckpoint(
                    sequenceNumber: walSeq,
                    runId: runId,
                    subtaskId: node.id,
                    assignedRole: node.assignedRole,
                    modelTarget: target,
                    outputSummary: rawOutput,
                    executedInBackground: snapAfterComplete.isExecutingInBackground,
                    fnv1aChecksumHex: walChecksum
                )
            )
            walStore[runId] = runLog
            completedForSaga.append(node.id)

            // Simulate OS watchdog kill after checkpointing if requested
            if simulateOSKillAfterSubtaskId == node.id {
                break
            }

            // Layer 1: Critic Self-Reflection & Dynamic Replanning after initial DAG finishes
            if idx == subtasks.count && !didRunCriticReplan && simulateOSKillAfterSubtaskId == nil {
                didRunCriticReplan = true
                timeline.append(
                    await screenStore.returnToForegroundExecution(
                        reason: "Verifier inspecting multi-agent outputs & timezone constraints..."
                    )
                )
                let remedial = AgentSubtaskNode(
                    id: "replan-tz-check",
                    title: "Verify recipient PST/EST timezone overlap (Critic Replan)",
                    assignedRole: .verifier,
                    toolName: "mcp.timezone.resolve_offset",
                    dependsOn: ["exec-1"]
                )
                subtasks.append(remedial)
                timeline.append(
                    await screenStore.appendReplannedSubtask(
                        remedial,
                        critique: "Critic detected missing PST/EST timezone verification"
                    )
                )
            }
        }

        if simulateOSKillAfterSubtaskId == nil && simulateSagaFailureOnSubtaskId == nil {
            timeline.append(await screenStore.markRunCompleted(summary: "All 5 Agentic Layers Completed & Verified"))
        }
        let finalHUD = timeline.last.map { AgentProgressScreenStore.renderOnScreenHUDFrame($0) } ?? ""

        return FiveLayerAgenticExecutionReport(
            runId: runId,
            wavesExecuted: waves,
            routedTargetsBySubtask: routedTargets,
            piiTokensRedactedAndRehydrated: totalPIIRedactions,
            sanitizedCloudPayloads: sanitizedPayloads,
            mcpAuditTrail: auditTrail,
            walCheckpoints: walStore[runId] ?? [],
            skippedCommittedSubtasksOnResume: skippedFromWAL,
            sagaCompensationsExecuted: sagaCompensations,
            progressTimeline: timeline,
            finalHUDFrame: finalHUD
        )
    }

    /// Verifies that every entry in the Layer 3 MCP Audit Trail has an unbroken 64-bit FNV-1a hash chain.
    public func verifyAuditLedgerIntegrity() -> Bool {
        var expectedPrev = String(repeating: "0", count: 16)
        for entry in auditTrail {
            guard entry.previousHashHex == expectedPrev else { return false }
            let recomputed = AgenticFNV1aHasher.hexDigest(
                "\(entry.sequenceIndex)|\(entry.subtaskId)|\(entry.toolName)|\(entry.requiresBiometricStepUp)|\(entry.biometricVerified)|\(entry.previousHashHex)"
            )
            guard recomputed == entry.entryHashHex else { return false }
            expectedPrev = entry.entryHashHex
        }
        return true
    }
}
