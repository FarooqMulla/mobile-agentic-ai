import Testing
@testable import MobileAgenticAI

@Suite("MobileAgenticAI Tests")
struct MobileAgenticAITests {

    @Test("Executes multi-agent Plan-Research-Execute-Verify workflow with background handoff and on-screen progress rendering")
    func executesFullAgenticLoopWithBackgroundAndOnScreenProgress() async {
        let orchestrator = AgenticMobileOrchestrator(
            team: DefaultMobileAgenticTeam(requireRemedialStepOnFirstVerify: true)
        )

        let timeline = await orchestrator.runGoal(
            runId: "agentic-run-1",
            userGoal: "Coordinate cross-team architecture review with Alex",
            backgroundAfterSubtaskId: "plan-1",
            foregroundBeforeVerification: true
        )

        // Verify background transition happened after plan-1
        let bgSnapshots = timeline.filter { $0.isExecutingInBackground }
        #expect(!bgSnapshots.isEmpty)
        #expect(bgSnapshots.first?.activeSurfaces.contains(.lockScreenLiveActivity) == true)
        #expect(bgSnapshots.first?.activeSurfaces.contains(.dynamicIslandExpanded) == true)
        #expect(bgSnapshots.first?.dynamicIsland.compactLeadingText.hasPrefix("BG•") == true)

        // Verify researcher & executor subtasks actually ran while in background
        let finalSnapshot = timeline.last!
        #expect(finalSnapshot.overallProgress == 1.0)
        let researchNode = finalSnapshot.subtasks.first { $0.id == "research-1" }
        let execNode = finalSnapshot.subtasks.first { $0.id == "exec-1" }
        #expect(researchNode?.executedInBackground == true)
        #expect(execNode?.executedInBackground == true)

        // Verify Critic/Verifier triggered dynamic replanning (added 4th subtask)
        #expect(finalSnapshot.subtasks.count == 4)
        #expect(finalSnapshot.subtasks.last?.id == "replan-tz-check")
        #expect(finalSnapshot.subtasks.last?.assignedRole == .verifier)

        // Verify on-screen HUD frame rendering shows progress bar, Dynamic Island, and [BG] tags
        let renderedHUD = AgentProgressScreenStore.renderOnScreenHUDFrame(finalSnapshot)
        #expect(renderedHUD.contains("100%"))
        #expect(renderedHUD.contains("[Researcher]"))
        #expect(renderedHUD.contains("[BG]"))
        #expect(renderedHUD.contains("[Verifier]"))
    }

    @Test("Computes parallel execution waves and handles live user steering directives")
    func computesParallelWavesAndUserSteering() async {
        let nodes = [
            AgentSubtaskNode(id: "plan", title: "Plan", assignedRole: .planner, toolName: "p"),
            AgentSubtaskNode(id: "res-cal", title: "Cal", assignedRole: .researcher, toolName: "c", dependsOn: ["plan"]),
            AgentSubtaskNode(id: "res-mail", title: "Mail", assignedRole: .researcher, toolName: "m", dependsOn: ["plan"]),
            AgentSubtaskNode(id: "exec", title: "Exec", assignedRole: .executor, toolName: "e", dependsOn: ["res-cal", "res-mail"])
        ]
        let waves = AgenticWavePlanner.computeParallelWaves(for: nodes)
        #expect(waves.count == 3)
        #expect(waves[0].subtaskIds == ["plan"])
        #expect(waves[1].subtaskIds == ["res-cal", "res-mail"])
        #expect(waves[2].subtaskIds == ["exec"])

        let steering = InteractiveSteeringController()
        await steering.pause()
        #expect(await steering.isPausedByUser == true)
        await steering.injectSteering(UserSteeringDirective(id: "s1", instruction: "Prefer afternoon slots", injectedAtStepId: "res-cal"))
        await steering.resume()
        #expect(await steering.isPausedByUser == false)
        let drained = await steering.drainSteeringDirectives()
        #expect(drained.count == 1)
        #expect(drained[0].instruction == "Prefer afternoon slots")
    }

    @Test("Executes complete 5-Layer Unified Agentic AI stack with hybrid PII routing, MCP biometric audit chain, WAL crash recovery, and Saga rollback")
    func executesUnifiedFiveLayerAgenticStackEndToEnd() async {
        let runtime = UnifiedFiveLayerAgenticRuntime()

        // 1. Simulate OS kill after research-1 (2 subtasks committed to WAL)
        let partialReport = await runtime.executeOrResumeGoal(
            runId: "five-layer-run-1",
            userGoal: "Schedule architecture review with alex@contoso.com across timezones",
            isOnline: true,
            biometricStepUpApproved: true,
            simulateOSKillAfterSubtaskId: "research-1"
        )
        #expect(partialReport.walCheckpoints.count == 2)

        // 2. Resume after OS kill — plan-1 and research-1 are skipped from WAL, exec-1 and Critic replan-tz-check run
        let resumedReport = await runtime.executeOrResumeGoal(
            runId: "five-layer-run-1",
            userGoal: "Schedule architecture review with alex@contoso.com across timezones",
            isOnline: true,
            biometricStepUpApproved: true
        )
        #expect(resumedReport.skippedCommittedSubtasksOnResume == ["plan-1", "research-1"])
        #expect(resumedReport.walCheckpoints.count == 4)
        #expect(resumedReport.routedTargetsBySubtask["plan-1"] == .onDeviceSLM)
        #expect(resumedReport.routedTargetsBySubtask["exec-1"] == .cloudFrontierLLM)
        #expect(resumedReport.piiTokensRedactedAndRehydrated == 2)
        #expect(resumedReport.sanitizedCloudPayloads.allSatisfy { !$0.contains("alex@contoso.com") && $0.contains("[PII_EMAIL_1]") })
        #expect(resumedReport.walCheckpoints.last?.outputSummary.contains("alex@contoso.com") == true)
        #expect(await runtime.verifyAuditLedgerIntegrity() == true)
        #expect(resumedReport.finalHUDFrame.contains("100%"))

        // 3. Verify LIFO Saga rollback when a multi-step device mutation fails at exec-1
        let sagaReport = await runtime.executeOrResumeGoal(
            runId: "five-layer-saga-run",
            userGoal: "Schedule review with alex@contoso.com",
            simulateSagaFailureOnSubtaskId: "exec-1"
        )
        #expect(sagaReport.sagaCompensationsExecuted == ["compensated:research-1", "compensated:plan-1"])
    }
}
