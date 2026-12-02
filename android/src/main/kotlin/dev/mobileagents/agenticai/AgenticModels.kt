package dev.mobileagents.agenticai

enum class SpecialistAgentRole(val displayName: String) {
    SUPERVISOR("Supervisor"),
    PLANNER("Planner"),
    RESEARCHER("Researcher"),
    EXECUTOR("Executor"),
    VERIFIER("Verifier")
}

enum class SubtaskExecutionState(val wireName: String) {
    QUEUED("queued"),
    RUNNING_FOREGROUND("running_foreground"),
    RUNNING_BACKGROUND("running_background"),
    AWAITING_APPROVAL("awaiting_approval"),
    REPLANNED("replanned"),
    COMPLETED("completed"),
    FAILED("failed")
}

enum class MobileExecutionSurface(val wireName: String) {
    IN_APP_FOREGROUND_SHEET("in_app_foreground_sheet"),
    IN_APP_FLOATING_PILL("in_app_floating_pill"),
    STATUS_BAR_ONGOING_CHIP("status_bar_ongoing_chip"),
    ANDROID16_LIVE_UPDATE_EXPANDED("android16_live_update_expanded"),
    LOCK_SCREEN_PROGRESS_NOTIFICATION("lock_screen_progress_notification"),
    FOREGROUND_SERVICE_WORKER("foreground_service_worker")
}

data class AgentSubtaskNode(
    val id: String,
    val title: String,
    val assignedRole: SpecialistAgentRole,
    val toolName: String,
    val dependsOn: List<String> = emptyList(),
    var state: SubtaskExecutionState = SubtaskExecutionState.QUEUED,
    var progressFraction: Double = 0.0,
    var statusDetail: String = "Queued",
    var output: String? = null,
    var executedInBackground: Boolean = false
)

data class CriticVerificationVerdict(
    val passed: Boolean,
    val score: Double,
    val critique: String,
    val remedialSubtask: AgentSubtaskNode? = null
)

data class LiveUpdateStatusBarChipFrame(
    val chipLeadingText: String,
    val chipTrailingPercentage: String,
    val expandedTitle: String,
    val expandedSubtitle: String,
    val activeAgentRole: SpecialistAgentRole,
    val isForegroundServiceActive: Boolean
)

data class ProgressSegmentBar(
    val role: SpecialistAgentRole,
    val completedUnits: Int,
    val totalUnits: Int,
    val semanticColorName: String
)

data class OnScreenProgressSnapshot(
    val runId: String,
    val userGoal: String,
    val isExecutingInBackground: Boolean,
    val activeSurfaces: List<MobileExecutionSurface>,
    val overallProgress: Double,
    val activeRole: SpecialistAgentRole,
    val headlineStatus: String,
    val liveTickerLine: String,
    val remainingETASeconds: Int,
    val subtasks: List<AgentSubtaskNode>,
    val segments: List<ProgressSegmentBar>,
    val liveUpdateChip: LiveUpdateStatusBarChipFrame
)
