/// Kotlin source files for the Penny — Expense Tracker Android starter.
///
/// Penny is a complete, self-contained Jetpack Compose application:
///  - [MainActivity.kt]      : application entry point + theme
///  - [Transaction.kt]       : data model + transaction types
///  - [TransactionStore.kt]  : SharedPreferences JSON persistence + seeded sample data
///  - [PennyApp.kt]          : Material 3 UI (summary, list, breakdown, add/edit)
///
/// The application shares nothing with other starter templates except the
/// Nomad Android build infrastructure (Gradle scripts, manifest skeleton).
/// All sources use package `com.nomad.penny` and compile against the pinned
/// Nomad toolchain (AGP 8.7.3 / Kotlin 2.0.21 / Compose BOM 2024.12.01).
class PennyStarter {
  const PennyStarter._();

  /// File name -> Kotlin source, relative to the template package directory.
  static const Map<String, String> kotlinFiles = {
    'MainActivity.kt': _mainActivity,
    'Transaction.kt': _transaction,
    'TransactionStore.kt': _transactionStore,
    'PennyApp.kt': _pennyApp,
  };

  static const String _mainActivity = r'''
package com.nomad.penny

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            PennyTheme {
                PennyApp()
            }
        }
    }
}
''';

  static const String _transaction = r'''
package com.nomad.penny

enum class TransactionType {
    INCOME,
    EXPENSE
}

data class Transaction(
    val id: String,
    val title: String,
    val amount: Double,
    val type: TransactionType,
    val category: String,
    val dateMillis: Long
)
''';

  static const String _transactionStore = r'''
package com.nomad.penny

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

/**
 * Local persistence for Penny transactions.
 *
 * Stored as a JSON document in [SharedPreferences].
 * Sample transactions are seeded once on first launch and never re-created.
 */
class TransactionStore(context: Context) {

    private val prefs: SharedPreferences =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun loadTransactions(): MutableList<Transaction> {
        val raw = prefs.getString(KEY_TRANSACTIONS, null)
        if (raw == null) {
            val seeded = seed()
            saveTransactions(seeded)
            return seeded
        }
        return parse(raw)
    }

    fun saveTransactions(items: List<Transaction>) {
        val array = JSONArray()
        for (item in items) {
            array.put(
                JSONObject()
                    .put("id", item.id)
                    .put("title", item.title)
                    .put("amount", item.amount)
                    .put("type", item.type.name)
                    .put("category", item.category)
                    .put("dateMillis", item.dateMillis)
            )
        }
        prefs.edit().putString(KEY_TRANSACTIONS, array.toString()).apply()
    }

    private fun parse(raw: String): MutableList<Transaction> {
        val list = mutableListOf<Transaction>()
        try {
            val array = JSONArray(raw)
            for (i in 0 until array.length()) {
                val obj = array.getJSONObject(i)
                list.add(
                    Transaction(
                        id = obj.getString("id"),
                        title = obj.optString("title", "Untitled"),
                        amount = obj.optDouble("amount", 0.0),
                        type = try {
                            TransactionType.valueOf(obj.optString("type", "EXPENSE"))
                        } catch (e: Exception) {
                            TransactionType.EXPENSE
                        },
                        category = obj.optString("category", "General"),
                        dateMillis = obj.optLong("dateMillis", 0L)
                    )
                )
            }
        } catch (e: Exception) {
            return mutableListOf()
        }
        return list
    }

    private fun seed(): MutableList<Transaction> {
        val now = System.currentTimeMillis()
        val day = 24L * 60L * 60L * 1000L
        fun newId() = UUID.randomUUID().toString()

        return mutableListOf(
            Transaction(
                id = newId(),
                title = "Monthly Salary",
                amount = 3200.0,
                type = TransactionType.INCOME,
                category = "Salary",
                dateMillis = now - 1 * day
            ),
            Transaction(
                id = newId(),
                title = "Apartment Rent",
                amount = 950.0,
                type = TransactionType.EXPENSE,
                category = "Housing",
                dateMillis = now - 2 * day
            ),
            Transaction(
                id = newId(),
                title = "Supermarket Grocery",
                amount = 142.50,
                type = TransactionType.EXPENSE,
                category = "Food",
                dateMillis = now - 3 * day
            ),
            Transaction(
                id = newId(),
                title = "Freelance Design Gig",
                amount = 450.0,
                type = TransactionType.INCOME,
                category = "Freelance",
                dateMillis = now - 4 * day
            ),
            Transaction(
                id = newId(),
                title = "Electric & Water Bill",
                amount = 85.20,
                type = TransactionType.EXPENSE,
                category = "Utilities",
                dateMillis = now - 5 * day
            ),
            Transaction(
                id = newId(),
                title = "Metro Monthly Pass",
                amount = 60.0,
                type = TransactionType.EXPENSE,
                category = "Transport",
                dateMillis = now - 6 * day
            ),
            Transaction(
                id = newId(),
                title = "Dinner with Friends",
                amount = 48.0,
                type = TransactionType.EXPENSE,
                category = "Entertainment",
                dateMillis = now - 7 * day
            )
        )
    }

    companion object {
        private const val PREFS_NAME = "penny_expenses"
        private const val KEY_TRANSACTIONS = "transactions_json"
    }
}
''';

  static const String _pennyApp = r'''
package com.nomad.penny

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
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.ShoppingCart
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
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
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID

private val ExpenseCategories = listOf("Food", "Housing", "Transport", "Utilities", "Entertainment", "Shopping", "General")
private val IncomeCategories = listOf("Salary", "Freelance", "Investment", "Gift", "Other")

private val PennyColors = lightColorScheme(
    primary = Color(0xFF059669),
    onPrimary = Color(0xFFFFFFFF),
    primaryContainer = Color(0xFFD1FAE5),
    onPrimaryContainer = Color(0xFF064E3B),
    secondary = Color(0xFF0D9488),
    surfaceVariant = Color(0xFFE6F4EA)
)

@Composable
fun PennyTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = PennyColors) {
        content()
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PennyApp() {
    val context = LocalContext.current
    val store = remember { TransactionStore(context) }
    val transactions = remember { mutableStateListOf<Transaction>().apply { addAll(store.loadTransactions()) } }
    var editingTransaction by remember { mutableStateOf<Transaction?>(null) }
    var isAddingNew by remember { mutableStateOf(false) }
    var selectedTab by remember { mutableIntStateOf(0) }

    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val scope = rememberCoroutineScope()

    fun persist() {
        store.saveTransactions(transactions.toList())
    }

    val totalIncome = transactions.filter { it.type == TransactionType.INCOME }.sumOf { it.amount }
    val totalExpense = transactions.filter { it.type == TransactionType.EXPENSE }.sumOf { it.amount }
    val balance = totalIncome - totalExpense

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("Penny", fontWeight = FontWeight.Bold) },
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = MaterialTheme.colorScheme.primaryContainer
                )
            )
        },
        floatingActionButton = {
            FloatingActionButton(onClick = { isAddingNew = true }) {
                Icon(Icons.Default.Add, contentDescription = "Add transaction")
            }
        }
    ) { padding ->
        Column(
            modifier = Modifier
                .padding(padding)
                .fillMaxSize()
        ) {
            SummaryCard(balance = balance, income = totalIncome, expense = totalExpense)

            TabRow(selectedTabIndex = selectedTab) {
                Tab(
                    selected = selectedTab == 0,
                    onClick = { selectedTab = 0 },
                    text = { Text("Transactions") }
                )
                Tab(
                    selected = selectedTab == 1,
                    onClick = { selectedTab = 1 },
                    text = { Text("Breakdown") }
                )
            }

            if (selectedTab == 0) {
                if (transactions.isEmpty()) {
                    EmptyTransactionsView()
                } else {
                    LazyColumn(
                        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 12.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        items(
                            transactions.sortedByDescending { it.dateMillis },
                            key = { it.id }
                        ) { item ->
                            TransactionRow(item = item, onClick = { editingTransaction = item })
                        }
                    }
                }
            } else {
                BreakdownView(transactions = transactions, totalExpense = totalExpense)
            }
        }
    }

    if (isAddingNew || editingTransaction != null) {
        val target = editingTransaction
        TransactionEditorSheet(
            transaction = target,
            onDismiss = {
                scope.launch { sheetState.hide() }.invokeOnCompletion {
                    isAddingNew = false
                    editingTransaction = null
                }
            },
            onSave = { title, amount, type, category ->
                if (target == null) {
                    transactions.add(
                        0,
                        Transaction(
                            id = UUID.randomUUID().toString(),
                            title = title,
                            amount = amount,
                            type = type,
                            category = category,
                            dateMillis = System.currentTimeMillis()
                        )
                    )
                } else {
                    val idx = transactions.indexOfFirst { it.id == target.id }
                    if (idx >= 0) {
                        transactions[idx] = target.copy(
                            title = title,
                            amount = amount,
                            type = type,
                            category = category
                        )
                    }
                }
                persist()
                scope.launch { sheetState.hide() }.invokeOnCompletion {
                    isAddingNew = false
                    editingTransaction = null
                }
            },
            onDelete = {
                if (target != null) {
                    transactions.removeAll { it.id == target.id }
                    persist()
                }
                scope.launch { sheetState.hide() }.invokeOnCompletion {
                    isAddingNew = false
                    editingTransaction = null
                }
            }
        )
    }
}

@Composable
fun SummaryCard(balance: Double, income: Double, expense: Double) {
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .padding(16.dp),
        colors = CardDefaults.cardColors(
            containerColor = MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.6f)
        )
    ) {
        Column(modifier = Modifier.padding(18.dp)) {
            Text(
                text = "Current Balance",
                style = MaterialTheme.typography.labelMedium,
                color = MaterialTheme.colorScheme.onPrimaryContainer.copy(alpha = 0.8f)
            )
            Text(
                text = "$%.2f".format(Locale.US, balance),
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
                    Text(
                        text = "Total Income",
                        style = MaterialTheme.typography.labelSmall,
                        color = Color(0xFF047857)
                    )
                    Text(
                        text = "+$%.2f".format(Locale.US, income),
                        style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.SemiBold,
                        color = Color(0xFF047857)
                    )
                }
                Column(horizontalAlignment = Alignment.End) {
                    Text(
                        text = "Total Expense",
                        style = MaterialTheme.typography.labelSmall,
                        color = Color(0xFFB91C1C)
                    )
                    Text(
                        text = "-$%.2f".format(Locale.US, expense),
                        style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.SemiBold,
                        color = Color(0xFFB91C1C)
                    )
                }
            }
        }
    }
}

@Composable
fun TransactionRow(item: Transaction, onClick: () -> Unit) {
    val isIncome = item.type == TransactionType.INCOME
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .clickable { onClick() }
    ) {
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
                    .background(if (isIncome) Color(0xFFD1FAE5) else Color(0xFFFEE2E2)),
                contentAlignment = Alignment.Center
            ) {
                Text(
                    text = item.category.take(1).uppercase(Locale.getDefault()),
                    fontWeight = FontWeight.Bold,
                    color = if (isIncome) Color(0xFF047857) else Color(0xFFB91C1C)
                )
            }
            Spacer(modifier = Modifier.width(12.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = item.title,
                    style = MaterialTheme.typography.bodyLarge,
                    fontWeight = FontWeight.SemiBold,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
                Text(
                    text = "${item.category} • ${formatDate(item.dateMillis)}",
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            Text(
                text = "${if (isIncome) "+" else "-"}$%.2f".format(Locale.US, item.amount),
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.Bold,
                color = if (isIncome) Color(0xFF047857) else Color(0xFFB91C1C)
            )
        }
    }
}

@Composable
fun BreakdownView(transactions: List<Transaction>, totalExpense: Double) {
    val expenseList = transactions.filter { it.type == TransactionType.EXPENSE }
    val grouped = expenseList.groupBy { it.category }
        .mapValues { it.value.sumOf { tx -> tx.amount } }
        .toList()
        .sortedByDescending { it.second }

    if (grouped.isEmpty()) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(32.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center
        ) {
            Text("No expense transactions recorded yet.")
        }
    } else {
        LazyColumn(
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            items(grouped) { (cat, amount) ->
                val progress = if (totalExpense > 0) (amount / totalExpense).toFloat() else 0f
                val percent = (progress * 100).toInt()
                Card(modifier = Modifier.fillMaxWidth()) {
                    Column(modifier = Modifier.padding(14.dp)) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween
                        ) {
                            Text(text = cat, fontWeight = FontWeight.SemiBold)
                            Text(text = "$%.2f ($percent%%)".format(Locale.US, amount))
                        }
                        Spacer(modifier = Modifier.height(8.dp))
                        LinearProgressIndicator(
                            progress = { progress },
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(8.dp)
                                .clip(RoundedCornerShape(4.dp))
                        )
                    }
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun TransactionEditorSheet(
    transaction: Transaction?,
    onDismiss: () -> Unit,
    onSave: (title: String, amount: Double, type: TransactionType, category: String) -> Unit,
    onDelete: () -> Unit
) {
    val isNew = transaction == null
    var title by remember { mutableStateOf(transaction?.title.orEmpty()) }
    var amountText by remember { mutableStateOf(transaction?.amount?.toString() ?: "") }
    var type by remember { mutableStateOf(transaction?.type ?: TransactionType.EXPENSE) }
    var category by remember {
        mutableStateOf(
            transaction?.category
                ?: if (type == TransactionType.EXPENSE) ExpenseCategories.first() else IncomeCategories.first()
        )
    }
    var confirmDelete by remember { mutableStateOf(false) }

    val categories = if (type == TransactionType.EXPENSE) ExpenseCategories else IncomeCategories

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
                    text = if (isNew) "Add Transaction" else "Edit Transaction",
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

            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                FilterChip(
                    selected = type == TransactionType.EXPENSE,
                    onClick = {
                        type = TransactionType.EXPENSE
                        category = ExpenseCategories.first()
                    },
                    label = { Text("Expense") },
                    modifier = Modifier.weight(1f)
                )
                FilterChip(
                    selected = type == TransactionType.INCOME,
                    onClick = {
                        type = TransactionType.INCOME
                        category = IncomeCategories.first()
                    },
                    label = { Text("Income") },
                    modifier = Modifier.weight(1f)
                )
            }

            Spacer(modifier = Modifier.height(12.dp))
            OutlinedTextField(
                value = title,
                onValueChange = { title = it },
                label = { Text("Description / Title") },
                singleLine = true,
                modifier = Modifier.fillMaxWidth()
            )
            Spacer(modifier = Modifier.height(10.dp))
            OutlinedTextField(
                value = amountText,
                onValueChange = { amountText = it },
                label = { Text("Amount ($)") },
                singleLine = true,
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                modifier = Modifier.fillMaxWidth()
            )
            Spacer(modifier = Modifier.height(12.dp))
            Text(text = "Category", style = MaterialTheme.typography.labelMedium)
            Spacer(modifier = Modifier.height(6.dp))
            Row(
                modifier = Modifier.horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                categories.forEach { cat ->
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
            Spacer(modifier = Modifier.height(20.dp))
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                TextButton(onClick = onDismiss) { Text("Cancel") }
                Spacer(modifier = Modifier.width(8.dp))
                TextButton(
                    onClick = {
                        val parsed = amountText.toDoubleOrNull() ?: 0.0
                        if (parsed > 0.0 && title.isNotBlank()) {
                            onSave(title.trim(), parsed, type, category)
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
            title = { Text("Delete transaction?") },
            text = { Text("This entry will be permanently removed.") },
            confirmButton = {
                TextButton(onClick = onDelete) { Text("Delete", color = Color.Red) }
            },
            dismissButton = {
                TextButton(onClick = { confirmDelete = false }) { Text("Cancel") }
            }
        )
    }
}

@Composable
fun EmptyTransactionsView() {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(32.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        Icon(
            imageVector = Icons.Default.ShoppingCart,
            contentDescription = null,
            tint = MaterialTheme.colorScheme.primary,
            modifier = Modifier.size(48.dp)
        )
        Spacer(modifier = Modifier.height(12.dp))
        Text(
            text = "No transactions yet",
            style = MaterialTheme.typography.titleMedium,
            fontWeight = FontWeight.SemiBold
        )
        Spacer(modifier = Modifier.height(4.dp))
        Text(
            text = "Tap the + button to record income or expenses.",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center
        )
    }
}

private fun formatDate(epochMillis: Long): String {
    if (epochMillis <= 0L) return ""
    return SimpleDateFormat("MMM d, yyyy", Locale.getDefault()).format(Date(epochMillis))
}
''';
}
