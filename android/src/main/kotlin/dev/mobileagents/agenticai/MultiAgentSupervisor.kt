package dev.mobileagents.agenticai

interface SpecialistSubAgentHandler {
    fun decomposeGoal(goal: String): List<AgentSubtaskNode>
    fun executeSubtask(subtask: AgentSubtaskNode, priorOutputs: Map<String, String>): String
    fun verifyGoalCompletion(
        goal: String,
        subtasks: List<AgentSubtaskNode>,
        outputs: Map<String, String>,
        replanCount: Int
    ): CriticVerificationVerdict
}

class DefaultMobileAgenticTeam(
    private val requireRemedialStepOnFirstVerify: Boolean = true
) : SpecialistSubAgentHandler {

    override fun decomposeGoal(goal: String): List<AgentSubtaskNode> = listOf(
        AgentSubtaskNode(
            id = "plan-1",
            title = "Build dependency DAG for goal",
            assignedRole = SpecialistAgentRole.PLANNER,
            toolName = "planner.decompose_dag"
        ),
        AgentSubtaskNode(
            id = "research-1",
            title = "Gather calendar conflicts & contact context",
            assignedRole = SpecialistAgentRole.RESEARCHER,
            toolName = "calendar.scan_conflicts",
            dependsOn = listOf("plan-1")
        ),
        AgentSubtaskNode(
            id = "exec-1",
            title = "Draft & schedule conflict-free meeting invite",
            assignedRole = SpecialistAgentRole.EXECUTOR,
            toolName = "calendar.propose_slot",
            dependsOn = listOf("research-1")
        )
    )

    override fun executeSubtask(
        subtask: AgentSubtaskNode,
        priorOutputs: Map<String, String>
    ): String = when (subtask.assignedRole) {
        SpecialistAgentRole.PLANNER -> "DAG(3 nodes) ready"
        SpecialistAgentRole.RESEARCHER -> "Found 2pm free slot; attendee=alex@contoso.com"
        SpecialistAgentRole.EXECUTOR -> "Scheduled invite using [${priorOutputs["research-1"] ?: "default"}]"
        SpecialistAgentRole.VERIFIER -> "Verified attendee timezone & room link attached"
        SpecialistAgentRole.SUPERVISOR -> "Supervised completion"
    }

    override fun verifyGoalCompletion(
        goal: String,
        subtasks: List<AgentSubtaskNode>,
        outputs: Map<String, String>,
        replanCount: Int
    ): CriticVerificationVerdict {
        if (requireRemedialStepOnFirstVerify && replanCount == 0) {
            val remedial = AgentSubtaskNode(
                id = "replan-tz-check",
                title = "Verify attendee timezone & attach Teams link",
                assignedRole = SpecialistAgentRole.VERIFIER,
                toolName = "timezone.validate_and_attach_link",
                dependsOn = listOf("exec-1")
            )
            return CriticVerificationVerdict(
                passed = false,
                score = 0.72,
                critique = "Invite drafted, but attendee timezone offset and Teams meeting URL were not validated.",
                remedialSubtask = remedial
            )
        }
        return CriticVerificationVerdict(
            passed = true,
            score = 0.99,
            critique = "All constraints satisfied and verified."
        )
    }
}

class AgenticMobileOrchestrator(
    private val team: SpecialistSubAgentHandler = DefaultMobileAgenticTeam(),
    val progressStore: AgentProgressScreenStore = AgentProgressScreenStore()
) {
    fun runGoal(
        runId: String,
        userGoal: String,
        backgroundAfterSubtaskId: String? = null,
        foregroundBeforeVerification: Boolean = false
    ): List<OnScreenProgressSnapshot> {
        val timeline = mutableListOf<OnScreenProgressSnapshot>()
        val subtasks = team.decomposeGoal(userGoal).toMutableList()
        val outputs = linkedMapOf<String, String>()

        timeline.add(progressStore.beginRun(runId, userGoal, subtasks))

        var idx = 0
        var replanCount = 0

        while (idx < subtasks.size) {
            val current = subtasks[idx]
            val inBg = progressStore.isBackgroundMode

            timeline.add(
                progressStore.markSubtaskRunning(
                    subtaskId = current.id,
                    detail = "[${current.assignedRole.displayName}] Calling ${current.toolName}..."
                )
            )

            val output = team.executeSubtask(current, outputs)
            outputs[current.id] = output
            current.output = output
            current.state = SubtaskExecutionState.COMPLETED
            current.progressFraction = 1.0
            current.executedInBackground = inBg

            timeline.add(progressStore.markSubtaskCompleted(current.id, output))

            if (backgroundAfterSubtaskId == current.id) {
                timeline.add(
                    progressStore.transitionToBackgroundExecution(
                        "App entered background — continuing via ForegroundService + Android 16 LiveUpdates"
                    )
                )
            }

            idx += 1

            if (idx == subtasks.size) {
                if (foregroundBeforeVerification) {
                    timeline.add(
                        progressStore.returnToForegroundExecution(
                            "User tapped Status Bar Chip / LiveUpdate notification to inspect verification"
                        )
                    )
                }

                val verdict = team.verifyGoalCompletion(userGoal, subtasks, outputs, replanCount)
                if (!verdict.passed && verdict.remedialSubtask != null) {
                    replanCount += 1
                    subtasks.add(verdict.remedialSubtask)
                    timeline.add(
                        progressStore.appendReplannedSubtask(verdict.remedialSubtask, verdict.critique)
                    )
                } else {
                    timeline.add(
                        progressStore.markRunCompleted(
                            "Goal achieved (${subtasks.size} agentic steps, critic score ${(verdict.score * 100).toInt()}%)"
                        )
                    )
                }
            }
        }

        return timeline
    }
}
