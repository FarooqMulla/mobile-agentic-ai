package dev.mobileagents.agenticai

import kotlin.math.roundToInt

class AgentProgressScreenStore {
    private var runId: String = ""
    private var userGoal: String = ""
    var isBackgroundMode: Boolean = false
        private set
    private val subtasks = mutableListOf<AgentSubtaskNode>()
    private var activeRole: SpecialistAgentRole = SpecialistAgentRole.SUPERVISOR
    private var headlineStatus: String = "Idle"
    private var liveTickerLine: String = "Waiting for goal"
    private val snapshotsHistory = mutableListOf<OnScreenProgressSnapshot>()

    @Synchronized
    fun beginRun(
        runId: String,
        userGoal: String,
        initialSubtasks: List<AgentSubtaskNode>
    ): OnScreenProgressSnapshot {
        this.runId = runId
        this.userGoal = userGoal
        this.isBackgroundMode = false
        this.subtasks.clear()
        this.subtasks.addAll(initialSubtasks.map { it.copy() })
        this.activeRole = SpecialistAgentRole.PLANNER
        this.headlineStatus = "Planning multi-agent workflow"
        this.liveTickerLine = "Supervisor spawned ${subtasks.size} specialist subtasks"
        return recordSnapshot()
    }

    @Synchronized
    fun markSubtaskRunning(subtaskId: String, detail: String): OnScreenProgressSnapshot {
        val node = subtasks.firstOrNull { it.id == subtaskId }
        if (node != null) {
            node.state = if (isBackgroundMode) {
                SubtaskExecutionState.RUNNING_BACKGROUND
            } else {
                SubtaskExecutionState.RUNNING_FOREGROUND
            }
            node.progressFraction = 0.5
            node.statusDetail = detail
            node.executedInBackground = isBackgroundMode
            activeRole = node.assignedRole
            headlineStatus = if (isBackgroundMode) {
                "Background ${activeRole.displayName}: ${node.title}"
            } else {
                "${activeRole.displayName}: ${node.title}"
            }
            liveTickerLine = detail
        }
        return recordSnapshot()
    }

    @Synchronized
    fun markSubtaskCompleted(subtaskId: String, output: String): OnScreenProgressSnapshot {
        val node = subtasks.firstOrNull { it.id == subtaskId }
        if (node != null) {
            node.state = SubtaskExecutionState.COMPLETED
            node.progressFraction = 1.0
            node.output = output
            node.statusDetail = "Done: $output"
            liveTickerLine = "✓ [${node.assignedRole.displayName}] $output"
        }
        return recordSnapshot()
    }

    @Synchronized
    fun transitionToBackgroundExecution(reason: String): OnScreenProgressSnapshot {
        isBackgroundMode = true
        headlineStatus = "Running in Background (ForegroundService + LiveUpdates Active)"
        liveTickerLine = reason
        return recordSnapshot()
    }

    @Synchronized
    fun returnToForegroundExecution(reason: String): OnScreenProgressSnapshot {
        isBackgroundMode = false
        headlineStatus = "Restored to On-Screen Foreground View"
        liveTickerLine = reason
        return recordSnapshot()
    }

    @Synchronized
    fun appendReplannedSubtask(
        subtask: AgentSubtaskNode,
        critique: String
    ): OnScreenProgressSnapshot {
        subtasks.add(subtask.copy())
        activeRole = SpecialistAgentRole.VERIFIER
        headlineStatus = "Critic Triggered Dynamic Replan"
        liveTickerLine = "Replan: $critique"
        return recordSnapshot()
    }

    @Synchronized
    fun markRunCompleted(summary: String): OnScreenProgressSnapshot {
        activeRole = SpecialistAgentRole.SUPERVISOR
        headlineStatus = summary
        liveTickerLine = "All specialist agents completed."
        return recordSnapshot()
    }

    private fun recordSnapshot(): OnScreenProgressSnapshot {
        val total = subtasks.size.coerceAtLeast(1)
        val progressSum = subtasks.sumOf { it.progressFraction }
        val overall = (progressSum / total.toDouble()).coerceIn(0.0, 1.0)
        val remainingSteps = subtasks.count { it.state != SubtaskExecutionState.COMPLETED }
        val eta = remainingSteps * 4

        val surfaces = if (isBackgroundMode) {
            listOf(
                MobileExecutionSurface.IN_APP_FLOATING_PILL,
                MobileExecutionSurface.STATUS_BAR_ONGOING_CHIP,
                MobileExecutionSurface.ANDROID16_LIVE_UPDATE_EXPANDED,
                MobileExecutionSurface.LOCK_SCREEN_PROGRESS_NOTIFICATION,
                MobileExecutionSurface.FOREGROUND_SERVICE_WORKER
            )
        } else {
            listOf(
                MobileExecutionSurface.IN_APP_FOREGROUND_SHEET,
                MobileExecutionSurface.IN_APP_FLOATING_PILL,
                MobileExecutionSurface.STATUS_BAR_ONGOING_CHIP
            )
        }

        val segments = listOf(
            SpecialistAgentRole.PLANNER to "indigo",
            SpecialistAgentRole.RESEARCHER to "teal",
            SpecialistAgentRole.EXECUTOR to "blue",
            SpecialistAgentRole.VERIFIER to "emerald"
        ).map { (role, color) ->
            val roleTasks = subtasks.filter { it.assignedRole == role }
            val doneCount = roleTasks.count { it.state == SubtaskExecutionState.COMPLETED }
            ProgressSegmentBar(role, doneCount, roleTasks.size, color)
        }

        val pctString = "${(overall * 100.0).roundToInt()}%"
        val chip = LiveUpdateStatusBarChipFrame(
            chipLeadingText = if (isBackgroundMode) "BG•${activeRole.displayName}" else activeRole.displayName,
            chipTrailingPercentage = pctString,
            expandedTitle = headlineStatus,
            expandedSubtitle = liveTickerLine,
            activeAgentRole = activeRole,
            isForegroundServiceActive = isBackgroundMode
        )

        val snapshot = OnScreenProgressSnapshot(
            runId = runId,
            userGoal = userGoal,
            isExecutingInBackground = isBackgroundMode,
            activeSurfaces = surfaces,
            overallProgress = overall,
            activeRole = activeRole,
            headlineStatus = headlineStatus,
            liveTickerLine = liveTickerLine,
            remainingETASeconds = eta,
            subtasks = subtasks.map { it.copy() },
            segments = segments,
            liveUpdateChip = chip
        )
        snapshotsHistory.add(snapshot)
        return snapshot
    }

    companion object {
        fun renderOnScreenHUDFrame(snapshot: OnScreenProgressSnapshot): String {
            val filled = (snapshot.overallProgress * 20.0).roundToInt()
            val empty = (20 - filled).coerceAtLeast(0)
            val bar = "█".repeat(filled) + "░".repeat(empty)
            val pct = (snapshot.overallProgress * 100.0).roundToInt()
            val modeBadge = if (snapshot.isExecutingInBackground) {
                "[BACKGROUND MODE • FOREGROUND SERVICE + LIVE UPDATES]"
            } else {
                "[ON-SCREEN FOREGROUND HUD]"
            }

            val lines = mutableListOf<String>()
            lines.add("┌────────────────────────────────────────────────────────────────────┐")
            lines.add("│ Status Chip: (${snapshot.liveUpdateChip.chipLeadingText} | ${snapshot.liveUpdateChip.chipTrailingPercentage})   $modeBadge")
            lines.add("├────────────────────────────────────────────────────────────────────┤")
            lines.add("│ Goal: ${snapshot.userGoal}")
            lines.add("│ Status: ${snapshot.headlineStatus}")
            lines.add("│ Progress: [$bar] $pct% (ETA: ${snapshot.remainingETASeconds}s)")
            lines.add("│ Ticker: ${snapshot.liveTickerLine}")
            lines.add("├────────────────────────────────────────────────────────────────────┤")
            for (task in snapshot.subtasks) {
                val icon = when (task.state) {
                    SubtaskExecutionState.COMPLETED -> "✅"
                    SubtaskExecutionState.RUNNING_BACKGROUND -> "🌙"
                    SubtaskExecutionState.RUNNING_FOREGROUND -> "⚡"
                    SubtaskExecutionState.AWAITING_APPROVAL -> "🔒"
                    SubtaskExecutionState.REPLANNED -> "🔄"
                    SubtaskExecutionState.QUEUED -> "⏳"
                    SubtaskExecutionState.FAILED -> "❌"
                }
                val bgTag = if (task.executedInBackground) " [BG]" else ""
                lines.add("│ $icon [${task.assignedRole.displayName}] ${task.title}$bgTag — ${task.statusDetail}")
            }
            lines.add("└────────────────────────────────────────────────────────────────────┘")
            return lines.joinToString("\n")
        }
    }
}
