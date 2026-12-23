/// Kotlin source files for the Memo — Notes Manager Android starter.
///
/// Memo is a complete, self-contained Jetpack Compose application:
///  - [MainActivity.kt]  : application entry point + theme
///  - [Note.kt]          : data model
///  - [NoteStore.kt]     : SharedPreferences JSON persistence + one-time sample data
///  - [MemoApp.kt]       : Material 3 UI (list, search, pin, categories, editor)
///
/// The application shares nothing with other starter templates except the
/// Nomad Android build infrastructure (Gradle scripts, manifest skeleton).
/// All sources use package `com.nomad.memo` and compile against the pinned
/// Nomad toolchain (AGP 8.7.3 / Kotlin 2.0.21 / Compose BOM 2024.12.01).
class MemoStarter {
  const MemoStarter._();

  /// File name -> Kotlin source, relative to the template package directory.
  static const Map<String, String> kotlinFiles = {
    'MainActivity.kt': _mainActivity,
    'Note.kt': _note,
    'NoteStore.kt': _noteStore,
    'MemoApp.kt': _memoApp,
  };

  static const String _mainActivity = r'''
package com.nomad.memo

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MemoTheme {
                MemoApp()
            }
        }
    }
}
''';

  static const String _note = r'''
package com.nomad.memo

/**
 * A single note in the Memo notes manager.
 */
data class Note(
    val id: String,
    val title: String,
    val content: String,
    val category: String,
    val pinned: Boolean,
    val updatedAt: Long
)
''';

  static const String _noteStore = r'''
package com.nomad.memo

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

/**
 * Local persistence for Memo notes.
 *
 * All notes are stored as a single JSON document in [SharedPreferences],
 * so data survives app restarts and device reboots without any external
 * dependency. Sample notes are seeded exactly once on the very first
 * launch and are never re-created afterwards: user changes always win.
 */
class NoteStore(context: Context) {

    private val prefs: SharedPreferences =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    /** Loads every note. Seeds sample data on the very first launch. */
    fun loadNotes(): MutableList<Note> {
        val raw = prefs.getString(KEY_NOTES, null)
        if (raw == null) {
            val seeded = seed()
            saveNotes(seeded)
            return seeded
        }
        return parse(raw)
    }

    /** Persists the full note list. */
    fun saveNotes(notes: List<Note>) {
        val array = JSONArray()
        for (note in notes) {
            array.put(
                JSONObject()
                    .put("id", note.id)
                    .put("title", note.title)
                    .put("content", note.content)
                    .put("category", note.category)
                    .put("pinned", note.pinned)
                    .put("updatedAt", note.updatedAt)
            )
        }
        prefs.edit().putString(KEY_NOTES, array.toString()).apply()
    }

    private fun parse(raw: String): MutableList<Note> {
        val notes = mutableListOf<Note>()
        try {
            val array = JSONArray(raw)
            for (i in 0 until array.length()) {
                val obj = array.getJSONObject(i)
                notes.add(
                    Note(
                        id = obj.getString("id"),
                        title = obj.optString("title", "Untitled"),
                        content = obj.optString("content", ""),
                        category = obj.optString("category", "Personal"),
                        pinned = obj.optBoolean("pinned", false),
                        updatedAt = obj.optLong("updatedAt", 0L)
                    )
                )
            }
        } catch (e: Exception) {
            return mutableListOf()
        }
        return notes
    }

    private fun seed(): MutableList<Note> {
        val now = System.currentTimeMillis()
        val day = 24L * 60L * 60L * 1000L
        fun newId() = UUID.randomUUID().toString()
        return mutableListOf(
            Note(
                id = newId(),
                title = "Welcome to Memo",
                content = "Memo keeps your notes on this device.\n\n" +
                    "• Create, edit and delete notes\n" +
                    "• Search across titles and content\n" +
                    "• Pin what matters to the top\n" +
                    "• Organize with categories\n\n" +
                    "Everything you change is saved automatically.",
                category = "Personal",
                pinned = true,
                updatedAt = now - day
            ),
            Note(
                id = newId(),
                title = "Grocery run",
                content = "• Oat milk\n• Eggs\n• Bananas\n• Coffee beans\n• Pasta\n• Olive oil",
                category = "Lists",
                pinned = false,
                updatedAt = now - day / 2
            ),
            Note(
                id = newId(),
                title = "Book club — Sunday session",
                content = "This month: 'Project Hail Mary'.\n\nDiscussion points:\n" +
                    "1. The friendship between Grace and Rocky\n" +
                    "2. Hard science fiction as a storytelling device\n" +
                    "3. Candidates for next month's pick",
                category = "Personal",
                pinned = false,
                updatedAt = now - 2 * day
            ),
            Note(
                id = newId(),
                title = "Standup highlights",
                content = "• Release 1.4 ships Thursday\n• Q3 roadmap review moved to Friday\n" +
                    "• Two open bugs triaged to the platform team\n• Onboarding docs refresh is done",
                category = "Work",
                pinned = false,
                updatedAt = now - 3 * day
            ),
            Note(
                id = newId(),
                title = "Weekend trail plan",
                content = "Saturday morning: 12 km loop at the lakeside trail.\n\n" +
                    "Bring water, trail mix, and the good shoes. Start early before the heat.",
                category = "Personal",
                pinned = false,
                updatedAt = now - 5 * day
            ),
            Note(
                id = newId(),
                title = "Hackathon ideas",
                content = "Shortlist:\n• Local-first habit tracker\n• Plant watering reminder\n" +
                    "• Offline flashcards for language learning\n\n" +
                    "Keep the scope tiny. Ship the demo, not the dream.",
                category = "Ideas",
                pinned = true,
                updatedAt = now - 6 * day
            )
        )
    }

    companion object {
        private const val PREFS_NAME = "memo_notes"
        private const val KEY_NOTES = "notes_json"
    }
}
''';

  static const String _memoApp = r'''
package com.nomad.memo

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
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
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Create
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID

private const val NEW_NOTE_ID = "__new__"
private val Categories = listOf("Personal", "Work", "Ideas", "Lists")

private val MemoColors = lightColorScheme(
    primary = Color(0xFFD97706),
    onPrimary = Color(0xFFFFFFFF),
    primaryContainer = Color(0xFFFFF1D6),
    onPrimaryContainer = Color(0xFF4A2E04),
    secondary = Color(0xFFB45309),
    surfaceVariant = Color(0xFFF4EDE2)
)

@Composable
fun MemoTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = MemoColors) {
        content()
    }
}

@Composable
fun MemoApp() {
    val context = LocalContext.current
    val store = remember { NoteStore(context) }
    val notes = remember { mutableStateListOf<Note>().apply { addAll(store.loadNotes()) } }
    var editingId by remember { mutableStateOf<String?>(null) }

    fun persist() {
        store.saveNotes(notes.toList())
    }

    val currentId = editingId
    if (currentId == null) {
        NotesListScreen(
            notes = notes,
            onOpenNote = { id -> editingId = id },
            onCreateNote = { editingId = NEW_NOTE_ID }
        )
    } else {
        val existing = notes.firstOrNull { it.id == currentId }
        NoteEditorScreen(
            note = existing,
            isNew = existing == null,
            onSave = { title, content, category, pinned ->
                if (existing == null) {
                    notes.add(
                        0,
                        Note(
                            id = UUID.randomUUID().toString(),
                            title = title,
                            content = content,
                            category = category,
                            pinned = pinned,
                            updatedAt = System.currentTimeMillis()
                        )
                    )
                } else {
                    val index = notes.indexOfFirst { it.id == existing.id }
                    if (index >= 0) {
                        notes[index] = existing.copy(
                            title = title,
                            content = content,
                            category = category,
                            pinned = pinned,
                            updatedAt = System.currentTimeMillis()
                        )
                    }
                }
                persist()
                editingId = null
            },
            onDelete = {
                if (existing != null) {
                    notes.removeAll { it.id == existing.id }
                    persist()
                }
                editingId = null
            },
            onExit = { editingId = null }
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun NotesListScreen(
    notes: List<Note>,
    onOpenNote: (String) -> Unit,
    onCreateNote: () -> Unit,
) {
    var query by remember { mutableStateOf("") }
    val q = query.trim().lowercase(Locale.getDefault())
    val visible = notes.filter { note ->
        q.isEmpty() ||
            note.title.lowercase(Locale.getDefault()).contains(q) ||
            note.content.lowercase(Locale.getDefault()).contains(q) ||
            note.category.lowercase(Locale.getDefault()).contains(q)
    }.sortedWith(
        compareByDescending<Note> { it.pinned }.thenByDescending { it.updatedAt }
    )
    val pinned = visible.filter { it.pinned }
    val others = visible.filter { !it.pinned }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("Memo", fontWeight = FontWeight.Bold) },
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = MaterialTheme.colorScheme.primaryContainer
                )
            )
        },
        floatingActionButton = {
            FloatingActionButton(onClick = onCreateNote) {
                Icon(Icons.Default.Add, contentDescription = "New note")
            }
        }
    ) { padding ->
        Column(
            modifier = Modifier
                .padding(padding)
                .fillMaxSize()
        ) {
            OutlinedTextField(
                value = query,
                onValueChange = { query = it },
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp, vertical = 10.dp),
                placeholder = { Text("Search notes") },
                leadingIcon = { Icon(Icons.Default.Search, contentDescription = null) },
                singleLine = true
            )
            when {
                notes.isEmpty() -> EmptyState(
                    title = "No notes yet",
                    message = "Tap the + button to write your first note."
                )
                visible.isEmpty() -> EmptyState(
                    title = "No results",
                    message = "No notes match \"${query.trim()}\"."
                )
                else -> LazyColumn(
                    contentPadding = PaddingValues(
                        start = 16.dp, end = 16.dp, top = 4.dp, bottom = 96.dp
                    ),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    if (pinned.isNotEmpty()) {
                        item(key = "header_pinned") { SectionHeader("Pinned") }
                        items(pinned, key = { it.id }) { note ->
                            NoteCard(note = note, onOpenNote = onOpenNote)
                        }
                    }
                    if (others.isNotEmpty()) {
                        item(key = "header_notes") { SectionHeader("Other notes") }
                        items(others, key = { it.id }) { note ->
                            NoteCard(note = note, onOpenNote = onOpenNote)
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun SectionHeader(label: String) {
    Text(
        text = label,
        style = MaterialTheme.typography.labelLarge,
        color = MaterialTheme.colorScheme.primary,
        fontWeight = FontWeight.SemiBold,
        modifier = Modifier.padding(top = 8.dp, bottom = 2.dp)
    )
}

@Composable
private fun NoteCard(note: Note, onOpenNote: (String) -> Unit) {
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .clickable { onOpenNote(note.id) },
        colors = CardDefaults.cardColors(
            containerColor = if (note.pinned) {
                MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.35f)
            } else {
                MaterialTheme.colorScheme.surface
            }
        )
    ) {
        Column(modifier = Modifier.padding(14.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    text = note.title.ifBlank { "Untitled" },
                    style = MaterialTheme.typography.titleMedium,
                    fontWeight = FontWeight.SemiBold,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f)
                )
                if (note.pinned) {
                    Spacer(modifier = Modifier.width(6.dp))
                    Icon(
                        imageVector = Icons.Default.Star,
                        contentDescription = "Pinned",
                        tint = MaterialTheme.colorScheme.primary,
                        modifier = Modifier.size(18.dp)
                    )
                }
            }
            if (note.content.isNotBlank()) {
                Spacer(modifier = Modifier.height(4.dp))
                Text(
                    text = note.content,
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis
                )
            }
            Spacer(modifier = Modifier.height(10.dp))
            Text(
                text = note.category + "  •  " + formatDate(note.updatedAt),
                style = MaterialTheme.typography.labelSmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
        }
    }
}

@Composable
private fun EmptyState(title: String, message: String) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(horizontal = 32.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        Icon(
            imageVector = Icons.Default.Create,
            contentDescription = null,
            tint = MaterialTheme.colorScheme.primary,
            modifier = Modifier.size(48.dp)
        )
        Spacer(modifier = Modifier.height(12.dp))
        Text(
            text = title,
            style = MaterialTheme.typography.titleMedium,
            fontWeight = FontWeight.SemiBold,
            textAlign = TextAlign.Center
        )
        Spacer(modifier = Modifier.height(4.dp))
        Text(
            text = message,
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun NoteEditorScreen(
    note: Note?,
    isNew: Boolean,
    onSave: (title: String, content: String, category: String, pinned: Boolean) -> Unit,
    onDelete: () -> Unit,
    onExit: () -> Unit,
) {
    var title by remember { mutableStateOf(note?.title.orEmpty()) }
    var content by remember { mutableStateOf(note?.content.orEmpty()) }
    var category by remember { mutableStateOf(note?.category ?: Categories.first()) }
    var pinned by remember { mutableStateOf(note?.pinned ?: false) }
    var confirmDelete by remember { mutableStateOf(false) }

    BackHandler(onBack = onExit)

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(if (isNew) "New note" else "Edit note") },
                navigationIcon = {
                    IconButton(onClick = onExit) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back")
                    }
                },
                actions = {
                    TextButton(
                        onClick = {
                            onSave(
                                title.trim().ifBlank { "Untitled" },
                                content.trim(),
                                category,
                                pinned
                            )
                        }
                    ) { Text("Save") }
                    if (!isNew) {
                        IconButton(onClick = { confirmDelete = true }) {
                            Icon(Icons.Default.Delete, contentDescription = "Delete note")
                        }
                    }
                }
            )
        }
    ) { padding ->
        Column(
            modifier = Modifier
                .padding(padding)
                .fillMaxSize()
                .padding(16.dp)
        ) {
            OutlinedTextField(
                value = title,
                onValueChange = { title = it },
                label = { Text("Title") },
                singleLine = true,
                modifier = Modifier.fillMaxWidth()
            )
            Spacer(modifier = Modifier.height(12.dp))
            OutlinedTextField(
                value = content,
                onValueChange = { content = it },
                label = { Text("Note") },
                modifier = Modifier
                    .fillMaxWidth()
                    .weight(1f)
            )
            Spacer(modifier = Modifier.height(12.dp))
            Text(
                text = "Category",
                style = MaterialTheme.typography.labelMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
            Spacer(modifier = Modifier.height(6.dp))
            Row(
                modifier = Modifier.horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Categories.forEach { option ->
                    FilterChip(
                        selected = category == option,
                        onClick = { category = option },
                        label = { Text(option) },
                        leadingIcon = if (category == option) {
                            {
                                Icon(
                                    Icons.Default.Check,
                                    contentDescription = null,
                                    modifier = Modifier.size(16.dp)
                                )
                            }
                        } else {
                            null
                        }
                    )
                }
                FilterChip(
                    selected = pinned,
                    onClick = { pinned = !pinned },
                    label = { Text(if (pinned) "Pinned" else "Pin note") },
                    leadingIcon = if (pinned) {
                        {
                            Icon(
                                Icons.Default.Star,
                                contentDescription = null,
                                modifier = Modifier.size(16.dp)
                            )
                        }
                    } else {
                        null
                    }
                )
            }
        }
    }

    if (confirmDelete) {
        AlertDialog(
            onDismissRequest = { confirmDelete = false },
            title = { Text("Delete note?") },
            text = { Text("This note will be removed permanently.") },
            confirmButton = {
                TextButton(onClick = onDelete) { Text("Delete") }
            },
            dismissButton = {
                TextButton(onClick = { confirmDelete = false }) { Text("Cancel") }
            }
        )
    }
}

private fun formatDate(epochMillis: Long): String {
    if (epochMillis <= 0L) return ""
    return SimpleDateFormat("MMM d, yyyy", Locale.getDefault()).format(Date(epochMillis))
}
''';
}
