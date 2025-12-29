import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'add_transaction_page.dart';
import 'add_saving_goal_page.dart';
import 'saving_goal_detail_page.dart';

class TabungPage extends StatefulWidget {
  const TabungPage({super.key});

  @override
  State<TabungPage> createState() => _TabungPageState();
}

class _TabungPageState extends State<TabungPage> {
  // ------------------------------------------------------------
  //                     CONSTANT STYLES
  // ------------------------------------------------------------
  static const Color kBackgroundTop = Color(0xFFE0F2FF);
  static const Color kBackgroundBottom = Color(0xFFF9FAFB);
  static const Color kAccent = Color(0xFF22C55E);
  static const Color kAccentSoft = Color(0xFF1D4ED8);
  static const Color kTextPrimary = Color(0xFF0F172A);

  // nama kategori tabungan di Supabase
  static const String kSavingCategoryName = "Tabungan";

  bool _isLoading = true;

  // transaksi tabungan (setor / tarik)
  List<Map<String, dynamic>> _savings = [];

  // daftar goal tabungan
  List<Map<String, dynamic>> _goals = [];

  // ringkasan
  double _totalSaved = 0; // total saldo tabungan (gabungan semua goal)
  double _totalGoalTarget = 0; // total target semua goal
  int _activeGoalCount = 0; // jumlah goal aktif

  // insight
  double _thisMonthSaved = 0;
  double _avgMonthlySaved = 0;
  String? _mostActiveGoalName;

  // fallback jika belum ada goal (target default)
  double _defaultGoal = 5000000;

  @override
  void initState() {
    super.initState();
    _loadSavingsAndGoals();
  }

  // ------------------------------------------------------------
  //                     LOAD DATA
  // ------------------------------------------------------------
  Future<void> _loadSavingsAndGoals() async {
    setState(() => _isLoading = true);

    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;

      if (user == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Silakan login terlebih dahulu.")),
          );
        }
        setState(() => _isLoading = false);
        return;
      }

      // 1) Ambil goal tabungan
      final goalsData = await client
          .from('saving_goals')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: true);

      final goalsList = List<Map<String, dynamic>>.from(goalsData);

      // 2) Ambil transaksi kategori Tabungan
      final txData = await client
          .from('transactions')
          .select()
          .eq('user_id', user.id)
          .eq('category', kSavingCategoryName)
          .order('date', ascending: false);

      final txList = List<Map<String, dynamic>>.from(txData);

      final totalSaved = _calcTotalSaved(txList);
      final totalTarget = _calcTotalTarget(goalsList);
      final thisMonthSaved = _calcThisMonthSaved(txList);
      final avgMonthlySaved = _calcAvgMonthlySaved(txList);
      final mostActiveGoal = _findMostActiveGoalName(txList, goalsList);

      setState(() {
        _goals = goalsList;
        _savings = txList;

        _totalSaved = totalSaved;
        _totalGoalTarget = totalTarget;
        _activeGoalCount = goalsList.length;

        _thisMonthSaved = thisMonthSaved;
        _avgMonthlySaved = avgMonthlySaved;
        _mostActiveGoalName = mostActiveGoal;

        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Gagal memuat tabungan: $e")),
        );
      }
    }
  }

  // total saldo tabungan (setor - tarik)
  double _calcTotalSaved(List<Map<String, dynamic>> list) {
    double total = 0;
    for (final t in list) {
      final amountRaw = t["amount"];
      final num amountNum =
          (amountRaw is num) ? amountRaw : num.tryParse("$amountRaw") ?? 0;

      //  - Expense di kategori Tabungan = SETOR (nabung) -> +amount
      //  - Income di kategori Tabungan  = TARIK (ambil) -> -amount
      if (t["type"] == "Expense") {
        total += amountNum.toDouble();
      } else if (t["type"] == "Income") {
        total -= amountNum.toDouble();
      }
    }
    return total;
  }

  // total target semua goal
  double _calcTotalTarget(List<Map<String, dynamic>> goals) {
    double total = 0;
    for (final g in goals) {
      final raw = g["target_amount"];
      final num n = (raw is num) ? raw : num.tryParse("$raw") ?? 0;
      total += n.toDouble();
    }
    return total;
  }

  // total nabung bulan ini (net)
  double _calcThisMonthSaved(List<Map<String, dynamic>> list) {
    if (list.isEmpty) return 0;
    final now = DateTime.now();
    final ymNow = DateTime(now.year, now.month);

    double total = 0;
    for (final t in list) {
      final date = _parseDate(t["date"]);
      final ym = DateTime(date.year, date.month);
      if (ym != ymNow) continue;

      final amountRaw = t["amount"];
      final num amountNum =
          (amountRaw is num) ? amountRaw : num.tryParse("$amountRaw") ?? 0;

      if (t["type"] == "Expense") {
        total += amountNum.toDouble();
      } else if (t["type"] == "Income") {
        total -= amountNum.toDouble();
      }
    }
    return total;
  }

  // rata-rata nabung per bulan (net)
  double _calcAvgMonthlySaved(List<Map<String, dynamic>> list) {
    if (list.isEmpty) return 0;
    final Map<String, double> perMonth = {};

    for (final t in list) {
      final date = _parseDate(t["date"]);
      final key = "${date.year}-${date.month.toString().padLeft(2, '0')}";

      final amountRaw = t["amount"];
      final num amountNum =
          (amountRaw is num) ? amountRaw : num.tryParse("$amountRaw") ?? 0;

      double delta = 0;
      if (t["type"] == "Expense") {
        delta = amountNum.toDouble();
      } else if (t["type"] == "Income") {
        delta = -amountNum.toDouble();
      }

      perMonth[key] = (perMonth[key] ?? 0) + delta;
    }

    if (perMonth.isEmpty) return 0;
    final sum = perMonth.values.fold<double>(0, (p, v) => p + v);
    return sum / perMonth.length;
  }

  // goal yang paling sering diisi
  String? _findMostActiveGoalName(
    List<Map<String, dynamic>> transactions,
    List<Map<String, dynamic>> goals,
  ) {
    if (goals.isEmpty) return null;

    final Map<dynamic, int> counter = {};

    for (final t in transactions) {
      final goalId = t["saving_goal_id"];
      if (goalId == null) continue;
      counter[goalId] = (counter[goalId] ?? 0) + 1;
    }

    if (counter.isEmpty) return null;

    dynamic topGoalId;
    int topCount = 0;
    counter.forEach((id, count) {
      if (count > topCount) {
        topCount = count;
        topGoalId = id;
      }
    });

    if (topGoalId == null) return null;

    for (final g in goals) {
      if (g["id"] == topGoalId) {
        return g["name"]?.toString();
      }
    }
    return null;
  }

  // total saldo untuk 1 goal (pakai _savings + saving_goal_id)
  double _calcGoalSaved(String goalId) {
    double total = 0;
    for (final t in _savings) {
      final txGoalId = t["saving_goal_id"];
      if (txGoalId == null) continue;
      if (txGoalId.toString() != goalId) continue;

      final amountRaw = t["amount"];
      final num amountNum =
          (amountRaw is num) ? amountRaw : num.tryParse("$amountRaw") ?? 0;

      if (t["type"] == "Expense") {
        total += amountNum.toDouble();
      } else if (t["type"] == "Income") {
        total -= amountNum.toDouble();
      }
    }
    return total;
  }

  // ------------------------------------------------------------
  //                     FORMATTER
  // ------------------------------------------------------------

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des'
    ];
    final d = date.day.toString().padLeft(2, '0');
    final m = months[date.month - 1];
    final y = date.year.toString();
    return '$d $m $y';
  }

  DateTime _parseDate(dynamic value) {
    if (value is DateTime) return value.toLocal();
    if (value is String) {
      try {
        return DateTime.parse(value).toLocal();
      } catch (_) {}
    }
    return DateTime.now();
  }

  String _formatRupiah(num value) {
    final str = value.toInt().toString();
    return str.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (m) => "${m[1]}.",
    );
  }

  // ------------------------------------------------------------
  //                     ACTIONS
  // ------------------------------------------------------------

  Future<void> _addSavingTransaction() async {
    // disiapkan kalau nanti mau dipakai lagi
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const AddTransactionPage(),
      ),
    );

    if (result is Map<String, dynamic>) {
      await _loadSavingsAndGoals();
    } else {
      await _loadSavingsAndGoals();
    }
  }

  Future<void> _addSavingGoal() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const AddSavingGoalPage(),
      ),
    );

    if (result == true) {
      await _loadSavingsAndGoals();
    }
  }

  // ------------------------------------------------------------
  //                     BUILD
  // ------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final double totalTargetForProgress =
        _totalGoalTarget > 0 ? _totalGoalTarget : _defaultGoal;

    final double progress = totalTargetForProgress <= 0
        ? 0.0
        : (_totalSaved / totalTargetForProgress).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: kBackgroundTop,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: kTextPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Tabungan",
          style: TextStyle(
            color: kTextPrimary,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
      ),
      floatingActionButton: _buildFabActions(),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [kBackgroundTop, kBackgroundBottom],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _loadSavingsAndGoals,
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    children: [
                      const SizedBox(height: 4),
                      // HEADER TEXT
                      const Text(
                        "Ringkasan tabungan kamu",
                        style: TextStyle(
                          color: kTextPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "Lihat progres semua tujuan tabungan dalam satu halaman.",
                        style: TextStyle(
                          color: Colors.grey.shade700,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // SUMMARY TABUNGAN
                      _buildSummaryCard(progress, totalTargetForProgress),

                      const SizedBox(height: 16),

                      // DAFTAR GOAL TABUNGAN
                      _buildGoalsSection(),

                      const SizedBox(height: 12),

                      // STATISTIK / INSIGHT
                      _buildInsightCard(),

                      const SizedBox(height: 12),

                      // LIST TRANSAKSI TABUNGAN
                      _buildTransactionsSection(),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  //                     WIDGETS
  // ------------------------------------------------------------

  Widget _buildSummaryCard(double progress, double totalTarget) {
    final safeTotal = _totalSaved < 0 ? 0 : _totalSaved;
    final int percent = (progress * 100).clamp(0, 100).toInt();
    final bool hasGoals = _goals.isNotEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 16,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          // Row atas: text + ring progress
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Ringkasan Tabungan",
                      style: TextStyle(
                        color: kTextPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "Total saldo tabungan",
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Rp ${_formatRupiah(safeTotal)}",
                      style: const TextStyle(
                        color: kTextPrimary,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // circular progress kecil di kanan
              Column(
                children: [
                  SizedBox(
                    height: 54,
                    width: 54,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          value: progress.isNaN ? 0 : progress,
                          strokeWidth: 5,
                          backgroundColor: const Color(0xFFE5E7EB),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                              kAccentSoft),
                        ),
                        Center(
                          child: Text(
                            "$percent%",
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: kTextPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Progress\nkeseluruhan",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasGoals
                          ? "Total target semua goal"
                          : "Target default tabungan",
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      "Rp ${_formatRupiah(totalTarget)}",
                      style: const TextStyle(
                        color: kTextPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0ECFF),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.flag_rounded,
                      size: 14,
                      color: kAccentSoft,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      "$_activeGoalCount goal aktif",
                      style: const TextStyle(
                        fontSize: 11,
                        color: kAccentSoft,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGoalsSection() {
    if (_goals.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 12,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: kAccentSoft.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.flag_outlined, color: kAccentSoft),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                "Belum ada goal tabungan.\nBuat tujuan seperti 'Dana Darurat', 'Liburan', atau 'Gadget'.",
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: Colors.grey.shade700,
                ),
              ),
            ),
            TextButton(
              onPressed: _addSavingGoal,
              child: const Text(
                "Tambah",
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: kAccentSoft,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Goal tabungan",
          style: TextStyle(
            color: kTextPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 8),
        ListView.builder(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _goals.length,
          itemBuilder: (context, index) {
            final g = _goals[index];
            final name = g["name"]?.toString() ?? "Goal ${index + 1}";
            final goalId = g["id"].toString();

            final targetRaw = g["target_amount"];
            final num targetNum = (targetRaw is num)
                ? targetRaw
                : num.tryParse("$targetRaw") ?? 0;
            final target = targetNum.toDouble();

            final current = _calcGoalSaved(goalId);
            final progress =
                target <= 0 ? 0.0 : (current / target).clamp(0.0, 1.0);

            final deadlineRaw = g["deadline"];
            DateTime? deadline;
            if (deadlineRaw != null) {
              deadline = _parseDate(deadlineRaw);
            }

            // status badge
            String statusText = "On Track";
            Color statusColor = kAccentSoft;

            if (target > 0 && current >= target) {
              statusText = "Sudah tercapai";
              statusColor = Colors.green;
            } else if (deadline != null &&
                deadline.isBefore(DateTime.now()) &&
                current < target) {
              statusText = "Tertinggal";
              statusColor = Colors.redAccent;
            }

            final iconEmoji = g["icon_emoji"]?.toString() ?? "💰";

            return GestureDetector(
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SavingGoalDetailPage(goal: g),
                  ),
                );
                await _loadSavingsAndGoals();
              },
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // title + badge
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Text(
                              iconEmoji,
                              style: const TextStyle(fontSize: 20),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              name,
                              style: const TextStyle(
                                color: kTextPrimary,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                statusText == "Sudah tercapai"
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_checked,
                                size: 12,
                                color: statusColor,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                statusText,
                                style: TextStyle(
                                  color: statusColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "Terkumpul: Rp ${_formatRupiah(current)} / Rp ${_formatRupiah(target)}",
                      style: const TextStyle(
                        color: kTextPrimary,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        minHeight: 8,
                        value: progress.isNaN ? 0 : progress,
                        backgroundColor: const Color(0xFFE5E7EB),
                        valueColor:
                            const AlwaysStoppedAnimation<Color>(kAccent),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "${(progress * 100).clamp(0, 100).toStringAsFixed(0)}% tercapai",
                          style: const TextStyle(
                            color: Colors.black54,
                            fontSize: 11,
                          ),
                        ),
                        if (deadline != null)
                          Row(
                            children: [
                              const Icon(
                                Icons.schedule_rounded,
                                size: 14,
                                color: Colors.black45,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                "Target: ${_formatDate(deadline)}",
                                style: const TextStyle(
                                  color: Colors.black54,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildInsightCard() {
    if (_savings.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0B1220), Color(0xFF111827)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Insight tabungan",
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildInsightItem(
                  title: "Bulan ini",
                  value: "Rp ${_formatRupiah(_thisMonthSaved)}",
                  icon: Icons.calendar_month_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildInsightItem(
                  title: "Rata-rata / bulan",
                  value: _avgMonthlySaved > 0
                      ? "Rp ${_formatRupiah(_avgMonthlySaved)}"
                      : "-",
                  icon: Icons.trending_up_rounded,
                ),
              ),
            ],
          ),
          if (_mostActiveGoalName != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.08),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.star_rounded,
                    size: 16,
                    color: Colors.amber,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "Goal yang paling sering kamu isi: $_mostActiveGoalName",
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInsightItem({
    required String title,
    required String value,
    required IconData icon,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 16, color: Colors.white),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTransactionsSection() {
    if (_savings.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: const Text(
          "Belum ada transaksi tabungan.\nCatat setoran tabungan dari halaman goal atau transaksi utama.",
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            color: kTextPrimary,
            height: 1.4,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Riwayat transaksi tabungan",
            style: TextStyle(
              color: kTextPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            "Setoran dan penarikan terakhir dari kategori Tabungan.",
            style: const TextStyle(
              color: Colors.black54,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _savings.length,
            separatorBuilder: (_, __) => Divider(
              height: 1,
              color: Colors.grey.shade200,
            ),
            itemBuilder: (context, index) {
              final t = _savings[index];
              final isSetor = t["type"] == "Expense";
              final date = _parseDate(t["date"]);
              final amountRaw = t["amount"];
              final num amountNum = (amountRaw is num)
                  ? amountRaw
                  : num.tryParse("$amountRaw") ?? 0;

              final sign = isSetor ? "+" : "-";
              final nominal = _formatRupiah(amountNum.abs());

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: isSetor
                            ? const [
                                Color(0xFF22C55E),
                                Color(0xFF16A34A),
                              ]
                            : const [
                                Color(0xFFF97373),
                                Color(0xFFEF4444),
                              ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Icon(
                      isSetor
                          ? Icons.south_west_rounded
                          : Icons.north_east_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  title: Text(
                    t["title"]?.toString() ??
                        (isSetor ? "Setor tabungan" : "Tarik tabungan"),
                    style: const TextStyle(
                      color: kTextPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  subtitle: Text(
                    _formatDate(date),
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 11,
                    ),
                  ),
                  trailing: Text(
                    "$sign Rp $nominal",
                    style: TextStyle(
                      color: isSetor ? Colors.green : Colors.redAccent,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFabActions() {
    return FloatingActionButton(
      backgroundColor: kAccentSoft,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      onPressed: () {
        showModalBottomSheet(
          context: context,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          builder: (context) {
            return SafeArea(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const Text(
                      "Aksi tabungan",
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildActionItem(
                      icon: Icons.flag_rounded,
                      title: "Tambah goal tabungan",
                      subtitle: "Buat tujuan baru (liburan, dana darurat, dll)",
                      onTap: () {
                        Navigator.pop(context);
                        _addSavingGoal();
                      },
                    ),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            );
          },
        );
      },
      child: const Icon(Icons.add_rounded, color: Colors.white),
    );
  }

  Widget _buildActionItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: kAccentSoft.withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: kAccentSoft, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(
          fontSize: 11,
          color: Colors.black54,
        ),
      ),
      onTap: onTap,
    );
  }
}
