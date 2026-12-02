package dev.mobileagents.agenticai

data class UserSteeringDirective(
    val id: String,
    val instruction: String,
    val injectedAtStepId: String
)

data class DependencyWave(
    val waveIndex: Int,
    val subtaskIds: List<String>
)

object AgenticWavePlanner {
    fun computeParallelWaves(subtasks: List<AgentSubtaskNode>): List<DependencyWave> {
        val remaining = subtasks.toMutableList()
        val completedIds = mutableSetOf<String>()
        val waves = mutableListOf<DependencyWave>()
        var waveIndex = 0

        while (remaining.isNotEmpty()) {
            val ready = remaining.filter { node ->
                node.dependsOn.all { completedIds.contains(it) }
            }
            if (ready.isEmpty()) {
                val first = remaining.removeAt(0)
                completedIds.add(first.id)
                waves.add(DependencyWave(waveIndex, listOf(first.id)))
                waveIndex += 1
                continue
            }
            val readyIds = ready.map { it.id }
            waves.add(DependencyWave(waveIndex, readyIds))
            completedIds.addAll(readyIds)
            remaining.removeAll { readyIds.contains(it.id) }
            waveIndex += 1
        }
        return waves
    }
}

class InteractiveSteeringController {
    var isPausedByUser: Boolean = false
        private set
    private val steeringQueue = mutableListOf<UserSteeringDirective>()

    @Synchronized
    fun pause() {
        isPausedByUser = true
    }

    @Synchronized
    fun resume() {
        isPausedByUser = false
    }

    @Synchronized
    fun injectSteering(directive: UserSteeringDirective) {
        steeringQueue.add(directive)
    }

    @Synchronized
    fun drainSteeringDirectives(): List<UserSteeringDirective> {
        val copy = steeringQueue.toList()
        steeringQueue.clear()
        return copy
    }
}
