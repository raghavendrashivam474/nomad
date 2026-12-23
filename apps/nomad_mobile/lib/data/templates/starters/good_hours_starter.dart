/// Kotlin source files for the GoodHours — Volunteer Activity Tracker Android starter.
///
/// GoodHours is a complete, self-contained Jetpack Compose application:
///  - [MainActivity.kt]     : application entry point + theme
///  - [VolunteerModels.kt]  : Opportunity and ActivityRecord data models
///  - [VolunteerStore.kt]   : SharedPreferences JSON persistence + seeded sample data
///  - [GoodHoursApp.kt]     : Material 3 UI (summary, opportunities, local registration, hours log)
///
/// The application shares nothing with other starter templates except the
/// Nomad Android build infrastructure (Gradle scripts, manifest skeleton).
/// All sources use package `com.nomad.goodhours` and compile against the pinned
/// Nomad toolchain (AGP 8.7.3 / Kotlin 2.0.21 / Compose BOM 2024.12.01).
class GoodHoursStarter {
  const GoodHoursStarter._();

  /// File name -> Kotlin source, relative to the template package directory.
  static const Map<String, String> kotlinFiles = {
    'MainActivity.kt': _mainActivity,
    'VolunteerModels.kt': _models,
    'VolunteerStore.kt': _volunteerStore,
    'GoodHoursApp.kt': _goodHoursApp,
  };

  static const String _mainActivity = r'''
package com.nomad.goodhours

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            GoodHoursTheme {
                GoodHoursApp()
            }
        }
    }
}
''';

  static const String _models = r'''
package com.nomad.goodhours

data class Opportunity(
    val id: String,
    val title: String,
    val organization: String,
    val category: String,
    val dateDescription: String,
    val location: String,
    val requiredHours: Double,
    val spotsLeft: Int,
    val isRegistered: Boolean
)

data class ActivityRecord(
    val id: String,
    val opportunityTitle: String,
    val organization: String,
    val hoursLogged: Double,
    val completedDateMillis: Long,
    val notes: String
)
''';

  static const String _volunteerStore = r'''
package com.nomad.goodhours

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

class VolunteerStore(context: Context) {

    private val prefs: SharedPreferences =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun loadData(): Pair<MutableList<Opportunity>, MutableList<ActivityRecord>> {
        val oppsRaw = prefs.getString(KEY_OPPORTUNITIES, null)
        val recsRaw = prefs.getString(KEY_RECORDS, null)

        if (oppsRaw == null || recsRaw == null) {
            val (opps, recs) = seed()
            saveData(opps, recs)
            return Pair(opps, recs)
        }

        return Pair(parseOpportunities(oppsRaw), parseRecords(recsRaw))
    }

    fun saveData(opps: List<Opportunity>, recs: List<ActivityRecord>) {
        val oppsArr = JSONArray()
        for (o in opps) {
            oppsArr.put(
                JSONObject()
                    .put("id", o.id)
                    .put("title", o.title)
                    .put("organization", o.organization)
                    .put("category", o.category)
                    .put("dateDescription", o.dateDescription)
                    .put("location", o.location)
                    .put("requiredHours", o.requiredHours)
                    .put("spotsLeft", o.spotsLeft)
                    .put("isRegistered", o.isRegistered)
            )
        }

        val recsArr = JSONArray()
        for (r in recs) {
            recsArr.put(
                JSONObject()
                    .put("id", r.id)
                    .put("opportunityTitle", r.opportunityTitle)
                    .put("organization", r.organization)
                    .put("hoursLogged", r.hoursLogged)
                    .put("completedDateMillis", r.completedDateMillis)
                    .put("notes", r.notes)
            )
        }

        prefs.edit()
            .putString(KEY_OPPORTUNITIES, oppsArr.toString())
            .putString(KEY_RECORDS, recsArr.toString())
            .apply()
    }

    private fun parseOpportunities(raw: String): MutableList<Opportunity> {
        val list = mutableListOf<Opportunity>()
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val obj = arr.getJSONObject(i)
                list.add(
                    Opportunity(
                        id = obj.getString("id"),
                        title = obj.optString("title", "Volunteer Activity"),
                        organization = obj.optString("organization", "Community Initiative"),
                        category = obj.optString("category", "Community"),
                        dateDescription = obj.optString("dateDescription", "Flexible"),
                        location = obj.optString("location", "City Area"),
                        requiredHours = obj.optDouble("requiredHours", 3.0),
                        spotsLeft = obj.optInt("spotsLeft", 5),
                        isRegistered = obj.optBoolean("isRegistered", false)
                    )
                )
            }
        } catch (e: Exception) {
            return mutableListOf()
        }
        return list
    }

    private fun parseRecords(raw: String): MutableList<ActivityRecord> {
        val list = mutableListOf<ActivityRecord>()
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val obj = arr.getJSONObject(i)
                list.add(
                    ActivityRecord(
                        id = obj.getString("id"),
                        opportunityTitle = obj.optString("opportunityTitle", "Volunteering"),
                        organization = obj.optString("organization", "Community Partner"),
                        hoursLogged = obj.optDouble("hoursLogged", 2.0),
                        completedDateMillis = obj.optLong("completedDateMillis", 0L),
                        notes = obj.optString("notes", "")
                    )
                )
            }
        } catch (e: Exception) {
            return mutableListOf()
        }
        return list
    }

    private fun seed(): Pair<MutableList<Opportunity>, MutableList<ActivityRecord>> {
        val now = System.currentTimeMillis()
        val day = 24L * 60L * 60L * 1000L

        val opps = mutableListOf(
            Opportunity(
                id = UUID.randomUUID().toString(),
                title = "Weekend Community Food Pantry",
                organization = "City Harvest Hub",
                category = "Hunger Relief",
                dateDescription = "Every Saturday, 9:00 AM - 1:00 PM",
                location = "Downtown Community Center",
                requiredHours = 4.0,
                spotsLeft = 4,
                isRegistered = true
            ),
            Opportunity(
                id = UUID.randomUUID().toString(),
                title = "Youth Code Camp Mentorship",
                organization = "Future Builders Foundation",
                category = "Education",
                dateDescription = "Wednesdays, 4:00 PM - 6:30 PM",
                location = "Public Library Tech Lab",
                requiredHours = 2.5,
                spotsLeft = 2,
                isRegistered = true
            ),
            Opportunity(
                id = UUID.randomUUID().toString(),
                title = "Lakeside Park Tree Planting",
                organization = "Green Urban Network",
                category = "Environment",
                dateDescription = "Sunday, Oct 12, 8:00 AM",
                location = "North Shore Park Trail",
                requiredHours = 3.5,
                spotsLeft = 8,
                isRegistered = false
            ),
            Opportunity(
                id = UUID.randomUUID().toString(),
                title = "Senior Center Digital Literacy",
                organization = "Silver Tech Alliance",
                category = "Elderly Care",
                dateDescription = "Fridays, 2:00 PM - 4:00 PM",
                location = "Meadowview Seniors Home",
                requiredHours = 2.0,
                spotsLeft = 3,
                isRegistered = false
            )
        )

        val records = mutableListOf(
            ActivityRecord(
                id = UUID.randomUUID().toString(),
                opportunityTitle = "Weekend Community Food Pantry",
                organization = "City Harvest Hub",
                hoursLogged = 4.0,
                completedDateMillis = now - 3 * day,
                notes = "Assisted with sorting fresh produce and distributing 120 family grocery kits."
            ),
            ActivityRecord(
                id = UUID.randomUUID().toString(),
                opportunityTitle = "Youth Code Camp Mentorship",
                organization = "Future Builders Foundation",
                hoursLogged = 2.5,
                completedDateMillis = now - 6 * day,
                notes = "Mentored 4 middle school students on fundamental logic and basic web pages."
            ),
            ActivityRecord(
                id = UUID.randomUUID().toString(),
                opportunityTitle = "Animal Shelter Morning Care",
                organization = "Paws & Hope Sanctuary",
                hoursLogged = 3.0,
                completedDateMillis = now - 10 * day,
                notes = "Helped clean shelter enclosures and walked 5 rescue dogs."
            )
        )

        return Pair(opps, records)
    }

    companion object {
        private const val PREFS_NAME = "goodhours_volunteer"
        private const val KEY_OPPORTUNITIES = "opportunities_json"
        private const val KEY_RECORDS = "records_json"
    }
}
''';

  static const String _goodHoursApp = r'''
package com.nomad.goodhours

import androidx.compose.foundation.background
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
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AccountBox
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.DateRange
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.LocationOn
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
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

private val GoodHoursColors = lightColorScheme(
    primary = Color(0xFFE11D48),
    onPrimary = Color(0xFFFFFFFF),
    primaryContainer = Color(0xFFFFE4E6),
    onPrimaryContainer = Color(0xFF881337),
    secondary = Color(0xFFBE123C),
    surfaceVariant = Color(0xFFFFF1F2)
)

@Composable
fun GoodHoursTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = GoodHoursColors) {
        content()
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GoodHoursApp() {
    val context = LocalContext.current
    val store = remember { VolunteerStore(context) }
    val (loadedOpps, loadedRecs) = remember { store.loadData() }

    val opportunities = remember { mutableStateListOf<Opportunity>().apply { addAll(loadedOpps) } }
    val records = remember { mutableStateListOf<ActivityRecord>().apply { addAll(loadedRecs) } }

    var selectedTab by remember { mutableIntStateOf(0) }
    var loggingOpp by remember { mutableStateOf<Opportunity?>(null) }

    fun persist() {
        store.saveData(opportunities.toList(), records.toList())
    }

    val totalHours = records.sumOf { it.hoursLogged }
    val registeredCount = opportunities.count { it.isRegistered }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("GoodHours", fontWeight = FontWeight.Bold) },
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = MaterialTheme.colorScheme.primaryContainer
                )
            )
        }
    ) { padding ->
        Column(
            modifier = Modifier
                .padding(padding)
                .fillMaxSize()
        ) {
            VolunteerSummaryCard(
                totalHours = totalHours,
                completedCount = records.size,
                registeredCount = registeredCount
            )

            TabRow(selectedTabIndex = selectedTab) {
                Tab(
                    selected = selectedTab == 0,
                    onClick = { selectedTab = 0 },
                    text = { Text("Opportunities") }
                )
                Tab(
                    selected = selectedTab == 1,
                    onClick = { selectedTab = 1 },
                    text = { Text("My Activity Log") }
                )
            }

            if (selectedTab == 0) {
                LazyColumn(
                    contentPadding = PaddingValues(16.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    items(opportunities, key = { it.id }) { opp ->
                        OpportunityCard(
                            opportunity = opp,
                            onToggleRegistration = {
                                val idx = opportunities.indexOfFirst { it.id == opp.id }
                                if (idx >= 0) {
                                    val current = opportunities[idx]
                                    opportunities[idx] = current.copy(isRegistered = !current.isRegistered)
                                    persist()
                                }
                            },
                            onLogHours = { loggingOpp = opp }
                        )
                    }
                }
            } else {
                if (records.isEmpty()) {
                    EmptyVolunteerView()
                } else {
                    LazyColumn(
                        contentPadding = PaddingValues(16.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        items(records.sortedByDescending { it.completedDateMillis }, key = { it.id }) { rec ->
                            RecordCard(rec = rec)
                        }
                    }
                }
            }
        }
    }

    if (loggingOpp != null) {
        val target = loggingOpp!!
        LogHoursSheet(
            opportunity = target,
            onDismiss = { loggingOpp = null },
            onSave = { hours, notes ->
                records.add(
                    0,
                    ActivityRecord(
                        id = UUID.randomUUID().toString(),
                        opportunityTitle = target.title,
                        organization = target.organization,
                        hoursLogged = hours,
                        completedDateMillis = System.currentTimeMillis(),
                        notes = notes
                    )
                )
                persist()
                loggingOpp = null
            }
        )
    }
}

@Composable
fun VolunteerSummaryCard(totalHours: Double, completedCount: Int, registeredCount: Int) {
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .padding(16.dp),
        colors = CardDefaults.cardColors(
            containerColor = MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.7f)
        )
    ) {
        Column(modifier = Modifier.padding(18.dp)) {
            Text(
                text = "Total Contribution",
                style = MaterialTheme.typography.labelMedium,
                color = MaterialTheme.colorScheme.onPrimaryContainer.copy(alpha = 0.8f)
            )
            Text(
                text = "%.1f Hours".format(Locale.US, totalHours),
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
                    Text("Activities Completed", style = MaterialTheme.typography.labelSmall)
                    Text("$completedCount", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                }
                Column(horizontalAlignment = Alignment.End) {
                    Text("Registered Opportunities", style = MaterialTheme.typography.labelSmall)
                    Text("$registeredCount", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
                }
            }
        }
    }
}

@Composable
fun OpportunityCard(
    opportunity: Opportunity,
    onToggleRegistration: () -> Unit,
    onLogHours: () -> Unit
) {
    Card(modifier = Modifier.fillMaxWidth()) {
        Column(modifier = Modifier.padding(16.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.Top
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = opportunity.title,
                        style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.Bold
                    )
                    Text(
                        text = opportunity.organization,
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.primary,
                        fontWeight = FontWeight.SemiBold
                    )
                }
                Box(
                    modifier = Modifier
                        .clip(CircleShape)
                        .background(MaterialTheme.colorScheme.primaryContainer)
                        .padding(horizontal = 8.dp, vertical = 4.dp)
                ) {
                    Text(
                        text = opportunity.category,
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onPrimaryContainer
                    )
                }
            }
            Spacer(modifier = Modifier.height(8.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Default.DateRange, contentDescription = null, modifier = Modifier.size(14.dp), tint = MaterialTheme.colorScheme.outline)
                Spacer(modifier = Modifier.width(4.dp))
                Text(text = opportunity.dateDescription, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.outline)
            }
            Spacer(modifier = Modifier.height(4.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Default.LocationOn, contentDescription = null, modifier = Modifier.size(14.dp), tint = MaterialTheme.colorScheme.outline)
                Spacer(modifier = Modifier.width(4.dp))
                Text(text = opportunity.location, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.outline)
            }
            Spacer(modifier = Modifier.height(12.dp))
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = "${opportunity.requiredHours} hrs required • ${opportunity.spotsLeft} spots",
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            Spacer(modifier = Modifier.height(10.dp))
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.End,
                verticalAlignment = Alignment.CenterVertically
            ) {
                if (opportunity.isRegistered) {
                    OutlinedButton(onClick = onToggleRegistration) {
                        Text("Cancel")
                    }
                    Spacer(modifier = Modifier.width(8.dp))
                    Button(
                        onClick = onLogHours,
                        colors = ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.primary)
                    ) {
                        Text("Record Hours")
                    }
                } else {
                    Button(onClick = onToggleRegistration) {
                        Text("Register Locally")
                    }
                }
            }
        }
    }
}

@Composable
fun RecordCard(rec: ActivityRecord) {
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
                    .background(Color(0xFFFFE4E6)),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Default.CheckCircle, contentDescription = null, tint = Color(0xFFE11D48), modifier = Modifier.size(20.dp))
            }
            Spacer(modifier = Modifier.width(12.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(text = rec.opportunityTitle, fontWeight = FontWeight.SemiBold, style = MaterialTheme.typography.bodyLarge)
                Text(text = rec.organization, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.primary)
                if (rec.notes.isNotBlank()) {
                    Spacer(modifier = Modifier.height(2.dp))
                    Text(text = rec.notes, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
                Text(text = formatDate(rec.completedDateMillis), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.outline)
            }
            Text(
                text = "+%.1f hrs".format(Locale.US, rec.hoursLogged),
                fontWeight = FontWeight.Bold,
                color = Color(0xFFE11D48),
                style = MaterialTheme.typography.titleMedium
            )
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LogHoursSheet(
    opportunity: Opportunity,
    onDismiss: () -> Unit,
    onSave: (hours: Double, notes: String) -> Unit
) {
    var hoursText by remember { mutableStateOf(opportunity.requiredHours.toString()) }
    var notes by remember { mutableStateOf("") }

    ModalBottomSheet(onDismissRequest = onDismiss) {
        Column(
            modifier = Modifier
                .padding(horizontal = 20.dp, vertical = 12.dp)
                .fillMaxWidth()
        ) {
            Text("Record Volunteer Hours", style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
            Text(opportunity.title, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.primary)
            Spacer(modifier = Modifier.height(14.dp))
            OutlinedTextField(
                value = hoursText,
                onValueChange = { hoursText = it },
                label = { Text("Hours Contributed") },
                singleLine = true,
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                modifier = Modifier.fillMaxWidth()
            )
            Spacer(modifier = Modifier.height(10.dp))
            OutlinedTextField(
                value = notes,
                onValueChange = { notes = it },
                label = { Text("Activity Notes / Impact Summary") },
                modifier = Modifier.fillMaxWidth()
            )
            Spacer(modifier = Modifier.height(18.dp))
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                TextButton(onClick = onDismiss) { Text("Cancel") }
                Spacer(modifier = Modifier.width(8.dp))
                Button(
                    onClick = {
                        val hrs = hoursText.toDoubleOrNull() ?: 0.0
                        if (hrs > 0.0) {
                            onSave(hrs, notes.trim())
                        }
                    }
                ) { Text("Save Record", fontWeight = FontWeight.Bold) }
            }
            Spacer(modifier = Modifier.height(16.dp))
        }
    }
}

@Composable
fun EmptyVolunteerView() {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(32.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        Icon(Icons.Default.Favorite, contentDescription = null, tint = MaterialTheme.colorScheme.primary, modifier = Modifier.size(48.dp))
        Spacer(modifier = Modifier.height(12.dp))
        Text(text = "No activities logged yet", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
        Spacer(modifier = Modifier.height(4.dp))
        Text(text = "Register for an opportunity and record your volunteer hours.", style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = TextAlign.Center)
    }
}

private fun formatDate(epochMillis: Long): String {
    if (epochMillis <= 0L) return ""
    return SimpleDateFormat("MMM d, yyyy", Locale.getDefault()).format(Date(epochMillis))
}
''';
}
