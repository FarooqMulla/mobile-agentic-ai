package dev.mobileagents.agenticai

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class MobileAgenticAITest {

    @Test
    fun executesFullAgenticLoopWithBackgroundAndOnScreenProgress() {
        val orchestrator = AgenticMobileOrchestrator(
            team = DefaultMobileAgenticTeam(requireRemedialStepOnFirstVerify = true)
        )

        val timeline = orchestrator.runGoal(
            runId = "agentic-run-1",
            userGoal = "Coordinate cross-team architecture review with Alex",
            backgroundAfterSubtaskId = "plan-1",
            foregroundBeforeVerification = true
        )

        val bgSnapshots = timeline.filter { it.isExecutingInBackground }
        assertTrue(bgSnapshots.isNotEmpty())
        assertTrue(bgSnapshots.first().activeSurfaces.contains(MobileExecutionSurface.ANDROID16_LIVE_UPDATE_EXPANDED))
        assertTrue(bgSnapshots.first().activeSurfaces.contains(MobileExecutionSurface.LOCK_SCREEN_PROGRESS_NOTIFICATION))
        assertTrue(bgSnapshots.first().liveUpdateChip.chipLeadingText.startsWith("BG•"))

        val finalSnapshot = timeline.last()
        assertEquals(1.0, finalSnapshot.overallProgress)
        val researchNode = finalSnapshot.subtasks.first { it.id == "research-1" }
        val execNode = finalSnapshot.subtasks.first { it.id == "exec-1" }
        assertTrue(researchNode.executedInBackground)
        assertTrue(execNode.executedInBackground)

        assertEquals(4, finalSnapshot.subtasks.size)
        assertEquals("replan-tz-check", finalSnapshot.subtasks.last().id)
        assertEquals(SpecialistAgentRole.VERIFIER, finalSnapshot.subtasks.last().assignedRole)

        val renderedHUD = AgentProgressScreenStore.renderOnScreenHUDFrame(finalSnapshot)
        assertTrue(renderedHUD.contains("100%"))
        assertTrue(renderedHUD.contains("[Researcher]"))
        assertTrue(renderedHUD.contains("[BG]"))
        assertTrue(renderedHUD.contains("[Verifier]"))
    }

    @Test
    fun computesParallelWavesAndUserSteering() {
        val nodes = listOf(
            AgentSubtaskNode(id = "plan", title = "Plan", assignedRole = SpecialistAgentRole.PLANNER, toolName = "p"),
            AgentSubtaskNode(id = "res-cal", title = "Cal", assignedRole = SpecialistAgentRole.RESEARCHER, toolName = "c", dependsOn = listOf("plan")),
            AgentSubtaskNode(id = "res-mail", title = "Mail", assignedRole = SpecialistAgentRole.RESEARCHER, toolName = "m", dependsOn = listOf("plan")),
            AgentSubtaskNode(id = "exec", title = "Exec", assignedRole = SpecialistAgentRole.EXECUTOR, toolName = "e", dependsOn = listOf("res-cal", "res-mail"))
        )
        val waves = AgenticWavePlanner.computeParallelWaves(nodes)
        assertEquals(3, waves.size)
        assertEquals(listOf("plan"), waves[0].subtaskIds)
        assertEquals(listOf("res-cal", "res-mail"), waves[1].subtaskIds)
        assertEquals(listOf("exec"), waves[2].subtaskIds)

        val steering = InteractiveSteeringController()
        steering.pause()
        assertTrue(steering.isPausedByUser)
        steering.injectSteering(UserSteeringDirective("s1", "Prefer afternoon slots", "res-cal"))
        steering.resume()
        assertEquals(false, steering.isPausedByUser)
        val drained = steering.drainSteeringDirectives()
        assertEquals(1, drained.size)
        assertEquals("Prefer afternoon slots", drained[0].instruction)
    }

    @Test
    fun executesUnifiedFiveLayerAgenticStackEndToEnd() {
        val runtime = UnifiedFiveLayerAgenticRuntime()

        // 1. Simulate OS kill after research-1 (2 subtasks committed to WAL)
        val partialReport = runtime.executeOrResumeGoal(
            runId = "five-layer-run-1",
            userGoal = "Schedule architecture review with alex@contoso.com across timezones",
            isOnline = true,
            biometricStepUpApproved = true,
            simulateOSKillAfterSubtaskId = "research-1"
        )
        assertEquals(2, partialReport.walCheckpoints.size)

        // 2. Resume after OS kill — plan-1 and research-1 are skipped from WAL, exec-1 and Critic replan-tz-check run
        val resumedReport = runtime.executeOrResumeGoal(
            runId = "five-layer-run-1",
            userGoal = "Schedule architecture review with alex@contoso.com across timezones",
            isOnline = true,
            biometricStepUpApproved = true
        )
        assertEquals(listOf("plan-1", "research-1"), resumedReport.skippedCommittedSubtasksOnResume)
        assertEquals(4, resumedReport.walCheckpoints.size)
        assertEquals(AgenticModelTarget.ON_DEVICE_SLM, resumedReport.routedTargetsBySubtask["plan-1"])
        assertEquals(AgenticModelTarget.CLOUD_FRONTIER_LLM, resumedReport.routedTargetsBySubtask["exec-1"])
        assertEquals(2, resumedReport.piiTokensRedactedAndRehydrated)
        assertTrue(resumedReport.sanitizedCloudPayloads.all { !it.contains("alex@contoso.com") && it.contains("[PII_EMAIL_1]") })
        assertTrue(resumedReport.walCheckpoints.last().outputSummary.contains("alex@contoso.com"))
        assertTrue(runtime.verifyAuditLedgerIntegrity())
        assertTrue(resumedReport.finalHUDFrame.contains("100%"))

        // 3. Verify LIFO Saga rollback when a multi-step device mutation fails at exec-1
        val sagaReport = runtime.executeOrResumeGoal(
            runId = "five-layer-saga-run",
            userGoal = "Schedule review with alex@contoso.com",
            simulateSagaFailureOnSubtaskId = "exec-1"
        )
        assertEquals(listOf("compensated:research-1", "compensated:plan-1"), sagaReport.sagaCompensationsExecuted)
    }
}
