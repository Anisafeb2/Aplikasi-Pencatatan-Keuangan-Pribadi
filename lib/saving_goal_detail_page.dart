import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'add_transaction_page.dart';

class SavingGoalDetailPage extends StatefulWidget {
  final Map<String, dynamic> goal;

  const SavingGoalDetailPage({
    super.key,
    required this.goal,
  });

  @override
  State<SavingGoalDetailPage> createState() => _SavingGoalDetailPageState();
}

class _SavingGoalDetailPageState extends State<SavingGoalDetailPage> {
  // ------------------------------------------------------------
  //                     CONSTANT STYLES
  // ------------------------------------------------------------
  static const Color kBackgroundTop = Color(0xFFE0F2FF);
  static const Color kBackgroundBottom = Color(0xFFF9FAFB);
  static const Color kAccent = Color(0xFF22C55E);
  static const Color kAccentSoft = Color(0xFF1D4ED8);
  static const Color kTextPrimary = Color(0xFF0F172A);

  static const String kSavingCategoryName = "Tabungan";

  bool _isLoading = true;
  List<Map<String, dynamic>> _transactions = [];
  double _savedAmount = 0;
  double _avgMonthlyForGoal = 0;

  @override
  void initState() {
    super.initState();
    _loadGoalDetail();
  }

  // ------------------------------------------------------------
  //                     LOAD DATA
  // ------------------------------------------------------------
  Future<void> _loadGoalDetail() async {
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

      final data = await client
          .from('transactions')
          .select()
          .eq('user_id', user.id)
          .eq('category', kSavingCategoryName)
          .eq('saving_goal_id', widget.goal["id"])
          .order('date', ascending: false);

      final list = List<Map<String, dynamic>>.from(data);
      final total = _calcTotalSaved(list);
      final avgMonthly = _calcAvgMonthly(list);

      setState(() {
        _transactions = list;
        _savedAmount = total;
        _avgMonthlyForGoal = avgMonthly;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Gagal memuat detail goal: $e")),
        );
      }
    }
  }

  double _calcTotalSaved(List<Map<String, dynamic>> list) {
    double total = 0;
    for (final t in list) {
      final amountRaw = t["amount"];
      final num amountNum =
          (amountRaw is num) ? amountRaw : num.tryParse("$amountRaw") ?? 0;

      // Expense = setor (tambah tabungan), Income = tarik (kurangi tabungan)
      if (t["type"] == "Expense") {
        total += amountNum.toDouble();
      } else if (t["type"] == "Income") {
        total -= amountNum.toDouble();
      }
    }
    return total;
  }

  double _calcAvgMonthly(List<Map<String, dynamic>> list) {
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

  DateTime _parseDate(dynamic value) {
    if (value is DateTime) return value.toLocal();
    if (value is String) {
      try {
        return DateTime.parse(value).toLocal();
      } catch (_) {}
    }
    return DateTime.now();
  }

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

  String _formatRupiah(num value) {
    final str = value.toInt().toString();
    return str.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (m) => "${m[1]}.",
    );
  }

  // ------------------------------------------------------------
  //                          BUILD
  // ------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final targetRaw = widget.goal["target_amount"];
    final num targetNum =
        (targetRaw is num) ? targetRaw : num.tryParse("$targetRaw") ?? 0;
    final double target = targetNum.toDouble();

    final double safeSaved = _savedAmount < 0 ? 0 : _savedAmount;
    final double progress =
        target <= 0 ? 0.0 : (safeSaved / target).clamp(0.0, 1.0);

    final deadlineRaw = widget.goal["deadline"];
    DateTime? deadline;
    if (deadlineRaw != null) {
      deadline = _parseDate(deadlineRaw);
    }

    final iconEmoji = widget.goal["icon_emoji"]?.toString() ?? "💰";
    final name = widget.goal["name"]?.toString() ?? "Goal Tabungan";

    // estimasi selesai
    String estimationText = "Belum cukup data untuk estimasi.";
    if (target > 0 && safeSaved >= target) {
      estimationText = "Goal sudah tercapai 🎉";
    } else if (target > 0 && _avgMonthlyForGoal > 0 && safeSaved < target) {
      final remaining = target - safeSaved;
      final monthsNeeded = (remaining / _avgMonthlyForGoal).ceil();
      final estDate = DateTime.now().add(Duration(days: 30 * monthsNeeded));
      const monthsName = [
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
      final estLabel =
          "${monthsName[estDate.month - 1]} ${estDate.year.toString()}";

      estimationText =
          "Dengan rata-rata Rp ${_formatRupiah(_avgMonthlyForGoal)} / bulan,\n"
          "estimasi tercapai sekitar $estLabel.";
    }

    // status badge kecil
    String statusText = "Berjalan";
    Color statusColor = kAccentSoft;
    if (target > 0 && safeSaved >= target) {
      statusText = "Selesai";
      statusColor = Colors.green;
    } else if (deadline != null &&
        deadline.isBefore(DateTime.now()) &&
        safeSaved < target) {
      statusText = "Tertinggal";
      statusColor = Colors.redAccent;
    }

    return Scaffold(
      backgroundColor: kBackgroundTop,
      appBar: AppBar(
        backgroundColor: kBackgroundTop,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: kTextPrimary),
        title: Text(
          name,
          style: const TextStyle(
            color: kTextPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
      ),

      // FAB: catat transaksi untuk goal ini
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => AddTransactionPage(
                initialCategory: kSavingCategoryName,           // "Tabungan"
                initialType: "Expense",                         // default: setor
                initialSavingGoalId: widget.goal["id"].toString(),
              ),
            ),
          );
          if (result != null) {
            await _loadGoalDetail(); // refresh progres & riwayat setelah tambah
          }
        },
        backgroundColor: kAccentSoft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: const Text(
          "Catat transaksi",
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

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
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeaderCard(
                        iconEmoji: iconEmoji,
                        name: name,
                        safeSaved: safeSaved,
                        target: target,
                        progress: progress,
                        deadline: deadline,
                        statusText: statusText,
                        statusColor: statusColor,
                        estimationText: estimationText,
                      ),
                      const SizedBox(height: 18),
                      _buildSummaryInfoRow(safeSaved, target),
                      const SizedBox(height: 22),
                      const Text(
                        "Riwayat Transaksi",
                        style: TextStyle(
                          color: kTextPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildTransactionsList(),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  // ------------------------------------------------------------
  //                       WIDGETS UI
  // ------------------------------------------------------------

  Widget _buildHeaderCard({
    required String iconEmoji,
    required String name,
    required double safeSaved,
    required double target,
    required double progress,
    required DateTime? deadline,
    required String statusText,
    required Color statusColor,
    required String estimationText,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // top row: icon + name + status badge
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                iconEmoji,
                style: const TextStyle(fontSize: 30),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: kTextPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Pantau progres tabunganmu untuk goal ini.",
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // nominal
          Text(
            "Rp ${_formatRupiah(safeSaved)} / Rp ${_formatRupiah(target)}",
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: kTextPrimary,
            ),
          ),
          const SizedBox(height: 10),

          // progress bar
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              minHeight: 10,
              value: progress.isNaN ? 0 : progress,
              backgroundColor: const Color(0xFFE5E7EB),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(kAccentSoft),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "${(progress * 100).clamp(0, 100).toStringAsFixed(0)}% tercapai",
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.black54,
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
                        fontSize: 11,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
            ],
          ),

          const SizedBox(height: 10),
          const Divider(),
          const SizedBox(height: 8),

          Text(
            estimationText,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.black87,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryInfoRow(double safeSaved, double target) {
    final double remaining = (target - safeSaved).clamp(0, target);
    return Row(
      children: [
        Expanded(
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Terkumpul",
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "Rp ${_formatRupiah(safeSaved)}",
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: kTextPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Sisa target",
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "Rp ${_formatRupiah(remaining)}",
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: kAccentSoft,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTransactionsList() {
    if (_transactions.isEmpty) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 4),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Text(
          "Belum ada transaksi untuk goal ini.\nMulai catat setoran pertamamu ✨",
          style: TextStyle(
            fontSize: 12,
            color: kTextPrimary,
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _transactions.length,
      itemBuilder: (context, index) {
        final t = _transactions[index];
        final bool isSetor = t["type"] == "Expense";
        final date = _parseDate(t["date"]);
        final amountRaw = t["amount"];
        final num amountNum =
            (amountRaw is num) ? amountRaw : num.tryParse("$amountRaw") ?? 0;

        final sign = isSetor ? "+" : "-";
        final nominal = _formatRupiah(amountNum.abs());

        return Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            leading: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: isSetor
                      ? const [Color(0xFF22C55E), Color(0xFF16A34A)]
                      : const [Color(0xFFF97373), Color(0xFFEF4444)],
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
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: kTextPrimary,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _formatDate(date),
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.black54,
                  ),
                ),
                if (t["note"] != null && t["note"].toString().isNotEmpty)
                  Text(
                    t["note"].toString(),
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.black54,
                    ),
                  ),
              ],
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
    );
  }
}
