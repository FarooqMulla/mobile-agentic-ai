package dev.mobileagents.agenticai

// MARK: - 5-Layer Unified Mobile Agentic AI Architecture (Android Kotlin 2.0)

/** Layer 2: Execution target selected per agent subtask by the Hybrid Model Router. */
enum class AgenticModelTarget(val wireValue: String) {
    ON_DEVICE_SLM("on_device_slm"),
    CLOUD_FRONTIER_LLM("cloud_frontier_llm")
}

/**
 * Layer 2: Reversible PII Vault that strips emails before Cloud LLM dispatch
 * and rehydrates them on-device when the response returns.
 */
class AgenticReversiblePIIVault {
    private val placeholderToRaw = mutableMapOf<String, String>()
    private val rawToPlaceholder = mutableMapOf<String, String>()
    private var emailCounter = 0
    private val emailRegex = Regex("[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}")

    @Synchronized
    fun redact(text: String): Pair<String, Int> {
        val matches = emailRegex.findAll(text).toList()
        if (matches.isEmpty()) return text to 0

        var output = text
        var count = 0
        for (match in matches.reversed()) {
            val rawEmail = match.value
            val placeholder = rawToPlaceholder.getOrPut(rawEmail) {
                emailCounter += 1
                val token = "[PII_EMAIL_$emailCounter]"
                placeholderToRaw[token] = rawEmail
                token
            }
            output = output.replaceRange(match.range, placeholder)
            count += 1
        }
        return output to count
    }

    @Synchronized
    fun rehydrate(text: String): String {
        var restored = text
        for ((placeholder, raw) in placeholderToRaw) {
            restored = restored.replace(placeholder, raw)
        }
        return restored
    }
}

/** Layer 3: In-process Mobile MCP Tool call & Biometric Step-Up Audit Receipt. */
data class AgenticMCPToolAuditEntry(
    val sequenceIndex: Int,
    val subtaskId: String,
    val toolName: String,
    val requiresBiometricStepUp: Boolean,
    val biometricVerified: Boolean,
    val previousHashHex: String,
    val entryHashHex: String
)

/** Layer 4: Durable Write-Ahead Journal (WAL) checkpoint entry with 64-bit FNV-1a checksum. */
data class AgenticWALCheckpoint(
    val sequenceNumber: Int,
    val runId: String,
    val subtaskId: String,
    val assignedRole: SpecialistAgentRole,
    val modelTarget: AgenticModelTarget,
    val outputSummary: String,
    val executedInBackground: Boolean,
    val fnv1aChecksumHex: String
)

/** Complete 5-Layer execution report returned by [UnifiedFiveLayerAgenticRuntime]. */
data class FiveLayerAgenticExecutionReport(
    val runId: String,
    val wavesExecuted: List<DependencyWave>,
    val routedTargetsBySubtask: Map<String, AgenticModelTarget>,
    val piiTokensRedactedAndRehydrated: Int,
    val sanitizedCloudPayloads: List<String>,
    val mcpAuditTrail: List<AgenticMCPToolAuditEntry>,
    val walCheckpoints: List<AgenticWALCheckpoint>,
    val skippedCommittedSubtasksOnResume: List<String>,
    val sagaCompensationsExecuted: List<String>,
    val progressTimeline: List<OnScreenProgressSnapshot>,
    val finalHUDFrame: String
)

/** Deterministic 64-bit FNV-1a hash helper used by Layer 3 (Audit Ledger) and Layer 4 (Durable WAL). */
object AgenticFNV1aHasher {
    fun hexDigest(input: String): String {
        var hash = -0x340d631b7bdddcdbL // 0xcbf29ce484222325UL
        val prime = 0x100000001b3L
        for (byte in input.encodeToByteArray()) {
            hash = hash xor (byte.toLong() and 0xffL)
            hash *= prime
        }
        return hash.toULong().toString(16).padStart(16, '0')
    }
}

/**
 * End-to-End 5-Layer Mobile Agentic AI Runtime combining:
 * 1. Multi-Agent DAG Orchestration & Critic Self-Reflection (`Planner`, `Researcher`, `Executor`, `Verifier`)
 * 2. Hybrid On-Device SLM + Cloud Frontier LLM Routing with Reversible PII Vaulting
 * 3. In-Process Mobile MCP Tool Execution with Biometric Step-Up & Hash-Chained Audit Ledger
 * 4. Durable Write-Ahead Journal (WAL) Idempotent Crash Recovery & LIFO Saga Rollback
 * 5. Live Foreground & Background Surface Projection (Compose HUD + Android 16 LiveUpdates + Status Bar Chip)
 */
class UnifiedFiveLayerAgenticRuntime {
    private val piiVault = AgenticReversiblePIIVault()
    private val walStore = mutableMapOf<String, MutableList<AgenticWALCheckpoint>>()
    private val auditTrail = mutableListOf<AgenticMCPToolAuditEntry>()

    @Synchronized
    fun executeOrResumeGoal(
        runId: String,
        userGoal: String,
        isOnline: Boolean = true,
        biometricStepUpApproved: Boolean = true,
        simulateOSKillAfterSubtaskId: String? = null,
        simulateSagaFailureOnSubtaskId: String? = null
    ): FiveLayerAgenticExecutionReport {
        val subtasks = mutableListOf(
            AgentSubtaskNode(
                id = "plan-1",
                title = "Decompose goal & dependency DAG",
                assignedRole = SpecialistAgentRole.PLANNER,
                toolName = "mcp.planner.decompose_dag"
            ),
            AgentSubtaskNode(
                id = "research-1",
                title = "Scan calendar conflicts & VIP contacts",
                assignedRole = SpecialistAgentRole.RESEARCHER,
                toolName = "mcp.calendar.scan_conflicts",
                dependsOn = listOf("plan-1")
            ),
            AgentSubtaskNode(
                id = "exec-1",
                title = "Draft & send executive invite",
                assignedRole = SpecialistAgentRole.EXECUTOR,
                toolName = "mcp.calendar.send_invite_high_risk",
                dependsOn = listOf("research-1")
            )
        )

        val waves = AgenticWavePlanner.computeParallelWaves(subtasks)
        val screenStore = AgentProgressScreenStore()
        val timeline = mutableListOf<OnScreenProgressSnapshot>()
        timeline.add(
            screenStore.beginRun(
                runId = runId,
                userGoal = userGoal,
                initialSubtasks = subtasks
            )
        )

        val existingCheckpoints = walStore[runId]?.toList() ?: emptyList()
        val committedSubtaskIds = existingCheckpoints.map { it.subtaskId }.toSet()

        val routedTargets = mutableMapOf<String, AgenticModelTarget>()
        var totalPIIRedactions = 0
        val sanitizedPayloads = mutableListOf<String>()
        val skippedFromWAL = mutableListOf<String>()
        val completedForSaga = mutableListOf<String>()
        val sagaCompensations = mutableListOf<String>()

        for (checkpoint in existingCheckpoints) {
            routedTargets[checkpoint.subtaskId] = checkpoint.modelTarget
            completedForSaga.add(checkpoint.subtaskId)
            skippedFromWAL.add(checkpoint.subtaskId)
            if (checkpoint.executedInBackground) {
                screenStore.transitionToBackgroundExecution(reason = "Restoring background WAL checkpoint")
            }
            screenStore.markSubtaskRunning(
                subtaskId = checkpoint.subtaskId,
                detail = "Restored from WAL (${checkpoint.fnv1aChecksumHex})"
            )
            timeline.add(
                screenStore.markSubtaskCompleted(
                    subtaskId = checkpoint.subtaskId,
                    output = checkpoint.outputSummary
                )
            )
        }

        var idx = 0
        var didRunCriticReplan = false

        while (idx < subtasks.size) {
            val node = subtasks[idx]
            idx += 1

            if (committedSubtaskIds.contains(node.id)) {
                continue
            }

            if (node.id == "research-1") {
                timeline.add(
                    screenStore.transitionToBackgroundExecution(
                        reason = "Background ${node.assignedRole.displayName}: ${node.title}"
                    )
                )
            }

            timeline.add(
                screenStore.markSubtaskRunning(
                    subtaskId = node.id,
                    detail = "[${node.assignedRole.displayName}] Calling ${node.toolName}..."
                )
            )

            if (simulateSagaFailureOnSubtaskId == node.id) {
                for (completedId in completedForSaga.asReversed()) {
                    sagaCompensations.add("compensated:$completedId")
                }
                break
            }

            val requiresCloud = (node.assignedRole == SpecialistAgentRole.EXECUTOR || node.id == "replan-tz-check") && isOnline
            val target = if (requiresCloud) AgenticModelTarget.CLOUD_FRONTIER_LLM else AgenticModelTarget.ON_DEVICE_SLM
            routedTargets[node.id] = target

            val rawOutput = if (target == AgenticModelTarget.CLOUD_FRONTIER_LLM) {
                val (sanitizedGoal, count) = piiVault.redact(userGoal)
                totalPIIRedactions += count
                sanitizedPayloads.add(sanitizedGoal)
                val cloudResponse = "[${target.wireValue}] Processed '$sanitizedGoal' via ${node.toolName}"
                piiVault.rehydrate(cloudResponse)
            } else {
                "[${target.wireValue}] Completed ${node.toolName} locally"
            }

            val isHighRiskTool = node.toolName.contains("high_risk")
            val bioVerified = if (isHighRiskTool) biometricStepUpApproved else false
            val prevHash = auditTrail.lastOrNull()?.entryHashHex ?: "0".repeat(16)
            val seq = auditTrail.size
            val entryDigest = AgenticFNV1aHasher.hexDigest(
                "$seq|${node.id}|${node.toolName}|$isHighRiskTool|$bioVerified|$prevHash"
            )
            auditTrail.add(
                AgenticMCPToolAuditEntry(
                    sequenceIndex = seq,
                    subtaskId = node.id,
                    toolName = node.toolName,
                    requiresBiometricStepUp = isHighRiskTool,
                    biometricVerified = bioVerified,
                    previousHashHex = prevHash,
                    entryHashHex = entryDigest
                )
            )

            val snapAfterComplete = screenStore.markSubtaskCompleted(
                subtaskId = node.id,
                output = rawOutput
            )
            timeline.add(snapAfterComplete)

            val runLog = walStore.getOrPut(runId) { mutableListOf() }
            val walSeq = runLog.size + 1
            val walChecksum = AgenticFNV1aHasher.hexDigest(
                "$runId|$walSeq|${node.id}|${target.wireValue}|$rawOutput"
            )
            runLog.add(
                AgenticWALCheckpoint(
                    sequenceNumber = walSeq,
                    runId = runId,
                    subtaskId = node.id,
                    assignedRole = node.assignedRole,
                    modelTarget = target,
                    outputSummary = rawOutput,
                    executedInBackground = snapAfterComplete.isExecutingInBackground,
                    fnv1aChecksumHex = walChecksum
                )
            )
            completedForSaga.add(node.id)

            if (simulateOSKillAfterSubtaskId == node.id) {
                break
            }

            if (idx == subtasks.size && !didRunCriticReplan && simulateOSKillAfterSubtaskId == null) {
                didRunCriticReplan = true
                timeline.add(
                    screenStore.returnToForegroundExecution(
                        reason = "Verifier inspecting multi-agent outputs & timezone constraints..."
                    )
                )
                val remedial = AgentSubtaskNode(
                    id = "replan-tz-check",
                    title = "Verify recipient PST/EST timezone overlap (Critic Replan)",
                    assignedRole = SpecialistAgentRole.VERIFIER,
                    toolName = "mcp.timezone.resolve_offset",
                    dependsOn = listOf("exec-1")
                )
                subtasks.add(remedial)
                timeline.add(
                    screenStore.appendReplannedSubtask(
                        subtask = remedial,
                        critique = "Critic detected missing PST/EST timezone verification"
                    )
                )
            }
        }

        if (simulateOSKillAfterSubtaskId == null && simulateSagaFailureOnSubtaskId == null) {
            timeline.add(screenStore.markRunCompleted(summary = "All 5 Agentic Layers Completed & Verified"))
        }
        val finalHUD = timeline.lastOrNull()?.let { AgentProgressScreenStore.renderOnScreenHUDFrame(it) } ?: ""

        return FiveLayerAgenticExecutionReport(
            runId = runId,
            wavesExecuted = waves,
            routedTargetsBySubtask = routedTargets,
            piiTokensRedactedAndRehydrated = totalPIIRedactions,
            sanitizedCloudPayloads = sanitizedPayloads,
            mcpAuditTrail = auditTrail.toList(),
            walCheckpoints = walStore[runId]?.toList() ?: emptyList(),
            skippedCommittedSubtasksOnResume = skippedFromWAL,
            sagaCompensationsExecuted = sagaCompensations,
            progressTimeline = timeline,
            finalHUDFrame = finalHUD
        )
    }

    @Synchronized
    fun verifyAuditLedgerIntegrity(): Boolean {
        var expectedPrev = "0".repeat(16)
        for (entry in auditTrail) {
            if (entry.previousHashHex != expectedPrev) return false
            val recomputed = AgenticFNV1aHasher.hexDigest(
                "${entry.sequenceIndex}|${entry.subtaskId}|${entry.toolName}|${entry.requiresBiometricStepUp}|${entry.biometricVerified}|${entry.previousHashHex}"
            )
            if (recomputed != entry.entryHashHex) return false
            expectedPrev = entry.entryHashHex
        }
        return true
    }
}
