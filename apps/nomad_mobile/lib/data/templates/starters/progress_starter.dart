/// Kotlin source files for the Progress — Learning & Skill Tracker Android starter.
///
/// Progress is a complete, self-contained Jetpack Compose application:
///  - [MainActivity.kt]    : application entry point + theme
///  - [LearningModels.kt]  : Goal, Milestone, and StudySession data models
///  - [ProgressStore.kt]   : SharedPreferences JSON persistence + seeded sample data
///  - [ProgressApp.kt]     : Material 3 UI (dashboard, goals, milestones, study sessions)
///
/// The application shares nothing with other starter templates except the
/// Nomad Android build infrastructure (Gradle scripts, manifest skeleton).
/// All sources use package `com.nomad.progress` and compile against the pinned
/// Nomad toolchain (AGP 8.7.3 / Kotlin 2.0.21 / Compose BOM 2024.12.01).
class ProgressStarter {
  const ProgressStarter._();

  /// File name -> Kotlin source, relative to the template package directory.
  static const Map<String, String> kotlinFiles = {
    'MainActivity.kt': _mainActivity,
    'LearningModels.kt': _models,
    'ProgressStore.kt': _progressStore,
    'ProgressApp.kt': _progressApp,
  };

  static const String _mainActivity = r'''
package com.nomad.progress

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            ProgressTheme {
                ProgressApp()
            }
        }
    }
}
''';

  static const String _models = r'''
package com.nomad.progress

data class Milestone(
    val id: String,
    val title: String,
    val isCompleted: Boolean
)

data class Goal(
    val id: String,
    val title: String,
    val category: String,
    val targetHours: Double,
    val completedHours: Double,
    val milestones: List<Milestone>
)

data class StudySession(
    val id: String,
    val goalId: String,
    val goalTitle: String,
    val durationMinutes: Int,
    val notes: String,
    val dateMillis: Long
)
''';

  static const String _progressStore = r'''
package com.nomad.progress

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

class ProgressStore(context: Context) {

    private val prefs: SharedPreferences =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun loadData(): Pair<MutableList<Goal>, MutableList<StudySession>> {
        val goalsRaw = prefs.getString(KEY_GOALS, null)
        val sessionsRaw = prefs.getString(KEY_SESSIONS, null)

        if (goalsRaw == null || sessionsRaw == null) {
            val (goals, sessions) = seed()
            saveData(goals, sessions)
            return Pair(goals, sessions)
        }

        return Pair(parseGoals(goalsRaw), parseSessions(sessionsRaw))
    }

    fun saveData(goals: List<Goal>, sessions: List<StudySession>) {
        val goalsArr = JSONArray()
        for (g in goals) {
            val mArr = JSONArray()
            for (m in g.milestones) {
                mArr.put(
                    JSONObject()
                        .put("id", m.id)
                        .put("title", m.title)
                        .put("isCompleted", m.isCompleted)
                )
            }
            goalsArr.put(
                JSONObject()
                    .put("id", g.id)
                    .put("title", g.title)
                    .put("category", g.category)
                    .put("targetHours", g.targetHours)
                    .put("completedHours", g.completedHours)
                    .put("milestones", mArr)
            )
        }

        val sessArr = JSONArray()
        for (s in sessions) {
            sessArr.put(
                JSONObject()
                    .put("id", s.id)
                    .put("goalId", s.goalId)
                    .put("goalTitle", s.goalTitle)
                    .put("durationMinutes", s.durationMinutes)
                    .put("notes", s.notes)
                    .put("dateMillis", s.dateMillis)
            )
        }

        prefs.edit()
            .putString(KEY_GOALS, goalsArr.toString())
            .putString(KEY_SESSIONS, sessArr.toString())
            .apply()
    }

    private fun parseGoals(raw: String): MutableList<Goal> {
        val list = mutableListOf<Goal>()
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val obj = arr.getJSONObject(i)
                val mArr = obj.optJSONArray("milestones") ?: JSONArray()
                val mList = mutableListOf<Milestone>()
                for (j in 0 until mArr.length()) {
                    val mObj = mArr.getJSONObject(j)
                    mList.add(
                        Milestone(
                            id = mObj.getString("id"),
                            title = mObj.optString("title", ""),
                            isCompleted = mObj.optBoolean("isCompleted", false)
                        )
                    )
                }
                list.add(
                    Goal(
                        id = obj.getString("id"),
                        title = obj.optString("title", "Untitled Goal"),
                        category = obj.optString("category", "General"),
                        targetHours = obj.optDouble("targetHours", 10.0),
                        completedHours = obj.optDouble("completedHours", 0.0),
                        milestones = mList
                    )
                )
            }
        } catch (e: Exception) {
            return mutableListOf()
        }
        return list
    }

    private fun parseSessions(raw: String): MutableList<StudySession> {
        val list = mutableListOf<StudySession>()
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val obj = arr.getJSONObject(i)
                list.add(
                    StudySession(
                        id = obj.getString("id"),
                        goalId = obj.optString("goalId", ""),
                        goalTitle = obj.optString("goalTitle", "Study Session"),
                        durationMinutes = obj.optInt("durationMinutes", 30),
                        notes = obj.optString("notes", ""),
                        dateMillis = obj.optLong("dateMillis", 0L)
                    )
                )
            }
        } catch (e: Exception) {
            return mutableListOf()
        }
        return list
    }

    private fun seed(): Pair<MutableList<Goal>, MutableList<StudySession>> {
        val now = System.currentTimeMillis()
        val day = 24L * 60L * 60L * 1000L

        val g1Id = UUID.randomUUID().toString()
        val g2Id = UUID.randomUUID().toString()
        val g3Id = UUID.randomUUID().toString()

        val goals = mutableListOf(
            Goal(
                id = g1Id,
                title = "Kotlin & Jetpack Compose",
                category = "Mobile Dev",
                targetHours = 40.0,
                completedHours = 18.5,
                milestones = listOf(
                    Milestone(UUID.randomUUID().toString(), "Compose Basics & Layouts", true),
                    Milestone(UUID.randomUUID().toString(), "State Management & remember", true),
                    Milestone(UUID.randomUUID().toString(), "Navigation & Material 3", false),
                    Milestone(UUID.randomUUID().toString(), "Local Storage & SharedPreferences", false)
                )
            ),
            Goal(
                id = g2Id,
                title = "System Design & Architecture",
                category = "Engineering",
                targetHours = 30.0,
                completedHours = 12.0,
                milestones = listOf(
                    Milestone(UUID.randomUUID().toString(), "Load Balancers & Caching", true),
                    Milestone(UUID.randomUUID().toString(), "Sharding & Database Replication", true),
                    Milestone(UUID.randomUUID().toString(), "Message Queues & Microservices", false)
                )
            ),
            Goal(
                id = g3Id,
                title = "Spanish Language Basics",
                category = "Language",
                targetHours = 25.0,
                completedHours = 6.0,
                milestones = listOf(
                    Milestone(UUID.randomUUID().toString(), "Common Greetings & Phrases", true),
                    Milestone(UUID.randomUUID().toString(), "Present Tense Conjugations", false),
                    Milestone(UUID.randomUUID().toString(), "10-minute Conversational Fluency", false)
                )
            )
        )

        val sessions = mutableListOf(
            StudySession(
                id = UUID.randomUUID().toString(),
                goalId = g1Id,
                goalTitle = "Kotlin & Jetpack Compose",
                durationMinutes = 90,
                notes = "Studied Scaffold, TopAppBar, and LazyColumn item key optimization.",
                dateMillis = now - 1 * day
            ),
            StudySession(
                id = UUID.randomUUID().toString(),
                goalId = g2Id,
                goalTitle = "System Design & Architecture",
                durationMinutes = 60,
                notes = "Read chapter on consistent hashing algorithms and virtual nodes.",
                dateMillis = now - 2 * day
            ),
            StudySession(
                id = UUID.randomUUID().toString(),
                goalId = g1Id,
                goalTitle = "Kotlin & Jetpack Compose",
                durationMinutes = 120,
                notes = "Built interactive custom cards with State Hoisting.",
                dateMillis = now - 3 * day
            ),
            StudySession(
                id = UUID.randomUUID().toString(),
                goalId = g3Id,
                goalTitle = "Spanish Language Basics",
                durationMinutes = 45,
                notes = "Practiced vocabulary on travel and food orders.",
                dateMillis = now - 4 * day
            )
        )

        return Pair(goals, sessions)
    }

    companion object {
        private const val PREFS_NAME = "progress_learning"
        private const val KEY_GOALS = "goals_json"
        private const val KEY_SESSIONS = "sessions_json"
    }
}
''';

  static const String _progressApp = r'''
package com.nomad.progress

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Checkbox
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Tab
import androidx.compose.material3.TabRow
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID

private val Categories = listOf("Mobile Dev", "Engineering", "Language", "Design", "General")

private val ProgressColors = lightColorScheme(
    primary = Color(0xFF4F46E5),
    onPrimary = Color(0xFFFFFFFF),
    primaryContainer = Color(0xFFEEF2FF),
    onPrimaryContainer = Color(0xFF312E81),
    secondary = Color(0xFF6366F1),
    surfaceVariant = Color(0xFFF5F3FF)
)

@Composable
fun ProgressTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = ProgressColors) {
        content()
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ProgressApp() {
    val context = LocalContext.current
    val store = remember { ProgressStore(context) }
    val (loadedGoals, loadedSessions) = remember { store.loadData() }

    val goals = remember { mutableStateListOf<Goal>().apply { addAll(loadedGoals) } }
    val sessions = remember { mutableStateListOf<StudySession>().apply { addAll(loadedSessions) } }

    var selectedTab by remember { mutableIntStateOf(0) }
    var isAddingGoal by remember { mutableStateOf(false) }
    var editingGoal by remember { mutableStateOf<Goal?>(null) }
    var sessionTargetGoal by remember { mutableStateOf<Goal?>(null) }

    fun persist() {
        store.saveData(goals.toList(), sessions.toList())
    }

    val totalHours = goals.sumOf { it.completedHours }
    val targetTotal = goals.sumOf { it.targetHours }
    val overallPercent = if (targetTotal > 0) ((totalHours / targetTotal) * 100).toInt().coerceIn(0, 100) else 0

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("Progress", fontWeight = FontWeight.Bold) },
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = MaterialTheme.colorScheme.primaryContainer
                )
            )
        },
        floatingActionButton = {
            FloatingActionButton(onClick = { isAddingGoal = true }) {
                Icon(Icons.Default.Add, contentDescription = "Add Goal")
            }
        }
    ) { padding ->
        Column(
            modifier = Modifier
                .padding(padding)
                .fillMaxSize()
        ) {
            DashboardCard(
                activeGoalsCount = goals.size,
                totalHours = totalHours,
                overallPercent = overallPercent
            )

            TabRow(selectedTabIndex = selectedTab) {
                Tab(
                    selected = selectedTab == 0,
                    onClick = { selectedTab = 0 },
                    text = { Text("Learning Goals") }
                )
                Tab(
                    selected = selectedTab == 1,
                    onClick = { selectedTab = 1 },
                    text = { Text("Study Sessions") }
                )
            }

            if (selectedTab == 0) {
                if (goals.isEmpty()) {
                    EmptyProgressView(title = "No goals yet", subtitle = "Tap + to create your first learning goal.")
                } else {
                    LazyColumn(
                        contentPadding = PaddingValues(16.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        items(goals, key = { it.id }) { goal ->
                            GoalCard(
                                goal = goal,
                                onEdit = { editingGoal = goal },
                                onLogSession = { sessionTargetGoal = goal },
                                onToggleMilestone = { mId ->
                                    val gIdx = goals.indexOfFirst { it.id == goal.id }
                                    if (gIdx >= 0) {
                                        val updatedM = goal.milestones.map {
                                            if (it.id == mId) it.copy(isCompleted = !it.isCompleted) else it
                                        }
                                        goals[gIdx] = goal.copy(milestones = updatedM)
                                        persist()
                                    }
                                }
                            )
                        }
                    }
                }
            } else {
                if (sessions.isEmpty()) {
                    EmptyProgressView(title = "No sessions logged", subtitle = "Log a study session from any active goal.")
                } else {
                    LazyColumn(
                        contentPadding = PaddingValues(16.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        items(sessions.sortedByDescending { it.dateMillis }, key = { it.id }) { sess ->
                            SessionRow(sess = sess)
                        }
                    }
                }
            }
        }
    }

    if (isAddingGoal || editingGoal != null) {
        val target = editingGoal
        GoalEditorSheet(
            goal = target,
            onDismiss = {
                isAddingGoal = false
                editingGoal = null
            },
            onSave = { title, category, targetHrs, milestones ->
                if (target == null) {
                    goals.add(
                        0,
                        Goal(
                            id = UUID.randomUUID().toString(),
                            title = title,
                            category = category,
                            targetHours = targetHrs,
                            completedHours = 0.0,
                            milestones = milestones
                        )
                    )
                } else {
                    val idx = goals.indexOfFirst { it.id == target.id }
                    if (idx >= 0) {
                        goals[idx] = target.copy(
                            title = title,
                            category = category,
                            targetHours = targetHrs,
                            milestones = milestones
                        )
                    }
                }
                persist()
                isAddingGoal = false
                editingGoal = null
            },
            onDelete = {
                if (target != null) {
                    goals.removeAll { it.id == target.id }
                    persist()
                }
                isAddingGoal = false
                editingGoal = null
            }
        )
    }

    if (sessionTargetGoal != null) {
        val g = sessionTargetGoal!!
        SessionLoggerSheet(
            goal = g,
            onDismiss = { sessionTargetGoal = null },
            onSave = { minutes, notes ->
                sessions.add(
                    0,
                    StudySession(
                        id = UUID.randomUUID().toString(),
                        goalId = g.id,
                        goalTitle = g.title,
                        durationMinutes = minutes,
                        notes = notes,
                        dateMillis = System.currentTimeMillis()
                    )
                )
                val gIdx = goals.indexOfFirst { it.id == g.id }
                if (gIdx >= 0) {
                    val addedHrs = minutes / 60.0
                    goals[gIdx] = g.copy(completedHours = g.completedHours + addedHrs)
                }
                persist()
                sessionTargetGoal = null
            }
        )
    }
}

@Composable
fun DashboardCard(activeGoalsCount: Int, totalHours: Double, overallPercent: Int) {
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .padding(16.dp),
        colors = CardDefaults.cardColors(
            containerColor = MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.65f)
        )
    ) {
        Column(modifier = Modifier.padding(18.dp)) {
            Text(
                text = "Overall Learning Progress",
                style = MaterialTheme.typography.labelMedium,
                color = MaterialTheme.colorScheme.onPrimaryContainer.copy(alpha = 0.8f)
            )
            Text(
                text = "$overallPercent%",
                style = MaterialTheme.typography.headlineLarge,
                fontWeight = FontWeight.Bold,
                color = MaterialTheme.colorScheme.onPrimaryContainer
            )
            Spacer(modifier = Modifier.height(14.dp))
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Column {
                    Text("Active Goals", style = MaterialTheme.typography.labelSmall)
                    Text("$activeGoalsCount", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                }
                Column(horizontalAlignment = Alignment.End) {
                    Text("Total Time", style = MaterialTheme.typography.labelSmall)
                    Text("%.1f hrs".format(Locale.US, totalHours), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                }
            }
        }
    }
}

@Composable
fun GoalCard(
    goal: Goal,
    onEdit: () -> Unit,
    onLogSession: () -> Unit,
    onToggleMilestone: (String) -> Unit
) {
    val progress = if (goal.targetHours > 0) (goal.completedHours / goal.targetHours).toFloat().coerceIn(0f, 1f) else 0f
    val percent = (progress * 100).toInt()

    Card(modifier = Modifier.fillMaxWidth()) {
        Column(modifier = Modifier.padding(16.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(text = goal.title, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                    Text(text = goal.category, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.primary)
                }
                IconButton(onClick = onEdit) {
                    Icon(Icons.Default.Edit, contentDescription = "Edit Goal", modifier = Modifier.size(18.dp))
                }
            }
            Spacer(modifier = Modifier.height(10.dp))
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Text(text = "%.1f / %.1f hrs".format(Locale.US, goal.completedHours, goal.targetHours), style = MaterialTheme.typography.bodySmall)
                Text(text = "$percent%", style = MaterialTheme.typography.bodySmall, fontWeight = FontWeight.Bold)
            }
            Spacer(modifier = Modifier.height(6.dp))
            LinearProgressIndicator(
                progress = { progress },
                modifier = Modifier
                    .fillMaxWidth()
                    .height(8.dp)
                    .clip(RoundedCornerShape(4.dp))
            )

            if (goal.milestones.isNotEmpty()) {
                Spacer(modifier = Modifier.height(12.dp))
                Text("Milestones", style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.SemiBold)
                goal.milestones.forEach { m ->
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable { onToggleMilestone(m.id) },
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Checkbox(checked = m.isCompleted, onCheckedChange = { onToggleMilestone(m.id) })
                        Text(
                            text = m.title,
                            style = MaterialTheme.typography.bodyMedium,
                            color = if (m.isCompleted) MaterialTheme.colorScheme.outline else MaterialTheme.colorScheme.onSurface
                        )
                    }
                }
            }

            Spacer(modifier = Modifier.height(8.dp))
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                TextButton(onClick = onLogSession) {
                    Icon(Icons.Default.DateRange, contentDescription = null, modifier = Modifier.size(16.dp))
                    Spacer(modifier = Modifier.width(4.dp))
                    Text("+ Log Study Session")
                }
            }
        }
    }
}

@Composable
fun SessionRow(sess: StudySession) {
    Card(modifier = Modifier.fillMaxWidth()) {
        Row(
            modifier = Modifier
                .padding(14.dp)
                .fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Box(
                modifier = Modifier
                    .size(40.dp)
                    .clip(CircleShape)
                    .background(Color(0xFFEEF2FF)),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Default.CheckCircle, contentDescription = null, tint = Color(0xFF4F46E5), modifier = Modifier.size(20.dp))
            }
            Spacer(modifier = Modifier.width(12.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(text = sess.goalTitle, fontWeight = FontWeight.SemiBold, style = MaterialTheme.typography.bodyLarge)
                if (sess.notes.isNotBlank()) {
                    Text(text = sess.notes, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
                Text(text = formatDate(sess.dateMillis), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.outline)
            }
            Text(text = "${sess.durationMinutes} min", fontWeight = FontWeight.Bold, color = Color(0xFF4F46E5))
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GoalEditorSheet(
    goal: Goal?,
    onDismiss: () -> Unit,
    onSave: (title: String, category: String, targetHours: Double, milestones: List<Milestone>) -> Unit,
    onDelete: () -> Unit
) {
    val isNew = goal == null
    var title by remember { mutableStateOf(goal?.title.orEmpty()) }
    var category by remember { mutableStateOf(goal?.category ?: Categories.first()) }
    var targetText by remember { mutableStateOf(goal?.targetHours?.toString() ?: "20.0") }
    var milestonesText by remember {
        mutableStateOf(goal?.milestones?.joinToString("\n") { it.title }.orEmpty())
    }
    var confirmDelete by remember { mutableStateOf(false) }

    ModalBottomSheet(onDismissRequest = onDismiss) {
        Column(
            modifier = Modifier
                .padding(horizontal = 20.dp, vertical = 12.dp)
                .fillMaxWidth()
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = if (isNew) "Create Learning Goal" else "Edit Goal",
                    style = MaterialTheme.typography.titleLarge,
                    fontWeight = FontWeight.Bold
                )
                if (!isNew) {
                    IconButton(onClick = { confirmDelete = true }) {
                        Icon(Icons.Default.Delete, contentDescription = "Delete", tint = Color.Red)
                    }
                }
            }
            Spacer(modifier = Modifier.height(12.dp))
            OutlinedTextField(
                value = title,
                onValueChange = { title = it },
                label = { Text("Goal Title (e.g. Kotlin Mastery)") },
                singleLine = true,
                modifier = Modifier.fillMaxWidth()
            )
            Spacer(modifier = Modifier.height(10.dp))
            OutlinedTextField(
                value = targetText,
                onValueChange = { targetText = it },
                label = { Text("Target Study Hours") },
                singleLine = true,
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                modifier = Modifier.fillMaxWidth()
            )
            Spacer(modifier = Modifier.height(10.dp))
            Text("Category", style = MaterialTheme.typography.labelMedium)
            Spacer(modifier = Modifier.height(4.dp))
            Row(
                modifier = Modifier.horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Categories.forEach { cat ->
                    FilterChip(
                        selected = category == cat,
                        onClick = { category = cat },
                        label = { Text(cat) },
                        leadingIcon = if (category == cat) {
                            { Icon(Icons.Default.Check, contentDescription = null, modifier = Modifier.size(16.dp)) }
                        } else null
                    )
                }
            }
            Spacer(modifier = Modifier.height(10.dp))
            OutlinedTextField(
                value = milestonesText,
                onValueChange = { milestonesText = it },
                label = { Text("Milestones (one per line)") },
                modifier = Modifier.fillMaxWidth()
            )
            Spacer(modifier = Modifier.height(16.dp))
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                TextButton(onClick = onDismiss) { Text("Cancel") }
                Spacer(modifier = Modifier.width(8.dp))
                TextButton(
                    onClick = {
                        val hrs = targetText.toDoubleOrNull() ?: 10.0
                        if (title.isNotBlank()) {
                            val existingMap = goal?.milestones?.associateBy { it.title } ?: emptyMap()
                            val mList = milestonesText.split("\n")
                                .map { it.trim() }
                                .filter { it.isNotEmpty() }
                                .map { line ->
                                    existingMap[line] ?: Milestone(UUID.randomUUID().toString(), line, false)
                                }
                            onSave(title.trim(), category, hrs, mList)
                        }
                    }
                ) { Text("Save", fontWeight = FontWeight.Bold) }
            }
            Spacer(modifier = Modifier.height(16.dp))
        }
    }

    if (confirmDelete) {
        AlertDialog(
            onDismissRequest = { confirmDelete = false },
            title = { Text("Delete learning goal?") },
            text = { Text("This goal and its tracked hours will be removed.") },
            confirmButton = {
                TextButton(onClick = onDelete) { Text("Delete", color = Color.Red) }
            },
            dismissButton = {
                TextButton(onClick = { confirmDelete = false }) { Text("Cancel") }
            }
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SessionLoggerSheet(
    goal: Goal,
    onDismiss: () -> Unit,
    onSave: (minutes: Int, notes: String) -> Unit
) {
    var minutesText by remember { mutableStateOf("45") }
    var notes by remember { mutableStateOf("") }

    ModalBottomSheet(onDismissRequest = onDismiss) {
        Column(
            modifier = Modifier
                .padding(horizontal = 20.dp, vertical = 12.dp)
                .fillMaxWidth()
        ) {
            Text("Log Study Session", style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
            Text("for ${goal.title}", style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.primary)
            Spacer(modifier = Modifier.height(12.dp))
            OutlinedTextField(
                value = minutesText,
                onValueChange = { minutesText = it },
                label = { Text("Duration (minutes)") },
                singleLine = true,
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                modifier = Modifier.fillMaxWidth()
            )
            Spacer(modifier = Modifier.height(10.dp))
            OutlinedTextField(
                value = notes,
                onValueChange = { notes = it },
                label = { Text("Session Notes / Takeaways") },
                modifier = Modifier.fillMaxWidth()
            )
            Spacer(modifier = Modifier.height(16.dp))
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                TextButton(onClick = onDismiss) { Text("Cancel") }
                Spacer(modifier = Modifier.width(8.dp))
                TextButton(
                    onClick = {
                        val mins = minutesText.toIntOrNull() ?: 0
                        if (mins > 0) {
                            onSave(mins, notes.trim())
                        }
                    }
                ) { Text("Save Session", fontWeight = FontWeight.Bold) }
            }
            Spacer(modifier = Modifier.height(16.dp))
        }
    }
}

@Composable
fun EmptyProgressView(title: String, subtitle: String) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(32.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        Icon(Icons.Default.Star, contentDescription = null, tint = MaterialTheme.colorScheme.primary, modifier = Modifier.size(48.dp))
        Spacer(modifier = Modifier.height(12.dp))
        Text(text = title, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
        Spacer(modifier = Modifier.height(4.dp))
        Text(text = subtitle, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = TextAlign.Center)
    }
}

private fun formatDate(epochMillis: Long): String {
    if (epochMillis <= 0L) return ""
    return SimpleDateFormat("MMM d, yyyy", Locale.getDefault()).format(Date(epochMillis))
}
''';
}
