import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'dart:math';

class ReportPage extends StatefulWidget {
  final List<Map<String, dynamic>> transactions;

  const ReportPage({super.key, required this.transactions});

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  // =====================================================
  //                  BRAND COLORS
  // =====================================================
  static const Color kBackgroundTop = Color(0xFFE0F2FF);
  static const Color kBackgroundBottom = Color(0xFFF9FAFB);
  static const Color kAccent = Color(0xFF22C55E);
  static const Color kAccentSoft = Color(0xFF1D4ED8);
  static const Color kTextPrimary = Color(0xFF0F172A);

  @override
  Widget build(BuildContext context) {
    final double income = _sumByType("Income");
    final double expense = _sumByType("Expense");
    final double balance = income - expense;

    return Scaffold(
      backgroundColor: kBackgroundTop,
      appBar: AppBar(
        backgroundColor: kBackgroundTop,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: kTextPrimary),
        title: const Text(
          "Laporan Keuangan",
          style: TextStyle(
            color: kTextPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 18,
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
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ============================
                // RINGKASAN
                // ============================
                _summaryCard(income, expense, balance),
                const SizedBox(height: 20),

                // ============================
                // GRAFIK PEMASUKAN & PENGELUARAN
                // ============================
                _sectionTitle("Grafik Bulanan: Income vs Expense"),
                const SizedBox(height: 10),
                _buildBarChart(),

                const SizedBox(height: 20),

                // ============================
                // GRAFIK KATEGORI
                // ============================
                _sectionTitle("Distribusi Kategori Pengeluaran"),
                const SizedBox(height: 10),
                _buildCategoryPieChart(),

                const SizedBox(height: 20),

                // ============================
                // PENGELUARAN TERBESAR
                // ============================
                _sectionTitle("Pengeluaran Terbesar Bulan Ini"),
                const SizedBox(height: 10),
                _largestExpenseCard(),

                const SizedBox(height: 20),

                // ============================
                // PERBANDINGAN BULAN KE BULAN
                // ============================
                _sectionTitle("Perbandingan Bulan ke Bulan"),
                const SizedBox(height: 10),
                _compareMonthCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // =====================================================
  //                 SECTION TITLE
  // =====================================================
  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: kTextPrimary,
      ),
    );
  }

  // =====================================================
  //                     RINGKASAN
  // =====================================================
  Widget _summaryCard(double inc, double exp, double bal) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [kAccentSoft, kAccent],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: kAccentSoft.withOpacity(0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Ringkasan Bulan Ini",
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          _summaryRow("Total Income", inc, Colors.lightGreenAccent),
          const SizedBox(height: 6),
          _summaryRow("Total Expense", exp, Colors.redAccent),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(color: Colors.white54, height: 1),
          ),
          _summaryRow("Balance", bal, Colors.white),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, double value, Color valueColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 13,
          ),
        ),
        Text(
          "Rp ${_formatRupiah(value)}",
          style: TextStyle(
            color: valueColor,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  // =====================================================
  //            BAR CHART (Income vs Expense)
  // =====================================================
  Widget _buildBarChart() {
    final double inc = _sumByType("Income");
    final double exp = _sumByType("Expense");
    final double maxValue = max(inc, exp);
    final double chartMaxY = maxValue <= 0 ? 1000 : maxValue * 1.2;

    return Container(
      height: 230,
      padding: const EdgeInsets.all(16),
      decoration: _box(),
      child: BarChart(
        BarChartData(
          minY: 0,
          maxY: chartMaxY,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (value) => FlLine(
              color: Colors.grey.withOpacity(0.15),
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 34,
                getTitlesWidget: (value, meta) => Text(
                  value == 0 ? "" : _shortNumber(value),
                  style: const TextStyle(
                    fontSize: 10,
                    color: Colors.black45,
                  ),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  String text = "";
                  if (value.toInt() == 0) text = "Income";
                  if (value.toInt() == 1) text = "Expense";
                  return Padding(
                    padding: const EdgeInsets.only(top: 4.0),
                    child: Text(
                      text,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: kTextPrimary,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          barGroups: [
            BarChartGroupData(
              x: 0,
              barRods: [
                BarChartRodData(
                  toY: inc,
                  width: 26,
                  borderRadius: BorderRadius.circular(6),
                  color: kAccent,
                ),
              ],
            ),
            BarChartGroupData(
              x: 1,
              barRods: [
                BarChartRodData(
                  toY: exp,
                  width: 26,
                  borderRadius: BorderRadius.circular(6),
                  color: Colors.redAccent,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // =====================================================
  //             PIE CHART KATEGORI PENGELUARAN
  // =====================================================
  Widget _buildCategoryPieChart() {
    final Map<String, double> catData = {};

    for (var t in widget.transactions) {
      if (t["type"] == "Expense") {
        final String cat = (t["category"] ?? "-").toString();
        final double amount = (t["amount"] as num).toDouble();
        catData[cat] = (catData[cat] ?? 0) + amount;
      }
    }

    if (catData.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: _box(),
        child: const Text(
          "Belum ada data pengeluaran.",
          style: TextStyle(
            color: kTextPrimary,
            fontSize: 13,
          ),
        ),
      );
    }

    final List<Color> palette = [
      const Color(0xFF1D4ED8),
      const Color(0xFF22C55E),
      const Color(0xFFF97316),
      const Color(0xFFEC4899),
      const Color(0xFF14B8A6),
      const Color(0xFF6366F1),
    ];

    final total = catData.values.fold<double>(0, (p, v) => p + v);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _box(),
      child: Column(
        children: [
          SizedBox(
            height: 200,
            child: PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 50,
                sections: catData.entries
                    .toList()
                    .asMap()
                    .entries
                    .map((entry) {
                  final index = entry.key;
                  final e = entry.value;
                  final value = e.value;
                  final percentage =
                      total == 0 ? 0 : (value / total * 100).toStringAsFixed(0);

                  return PieChartSectionData(
                    color: palette[index % palette.length],
                    value: value,
                    radius: 55,
                    title: "$percentage%",
                    titleStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Legend kategori
          Wrap(
            spacing: 10,
            runSpacing: 6,
            children: catData.entries
                .toList()
                .asMap()
                .entries
                .map((entry) {
              final index = entry.key;
              final e = entry.value;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: palette[index % palette.length],
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    e.key,
                    style: const TextStyle(
                      fontSize: 11,
                      color: kTextPrimary,
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // =====================================================
  //                PENGELUARAN TERBESAR
  // =====================================================
  Widget _largestExpenseCard() {
    final expenses =
        widget.transactions.where((t) => t["type"] == "Expense").toList();

    if (expenses.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: _box(),
        child: const Text(
          "Belum ada pengeluaran yang tercatat bulan ini.",
          style: TextStyle(fontSize: 13, color: kTextPrimary),
        ),
      );
    }

    // cari yang terbesar
    expenses.sort(
      (a, b) => (b["amount"] as num).compareTo(a["amount"] as num),
    );
    final maxExpense = expenses.first;

    final String title = (maxExpense["title"] ?? "-").toString();
    final String category = (maxExpense["category"] ?? "-").toString();
    final double amount = (maxExpense["amount"] as num).toDouble();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _box(),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.redAccent.withOpacity(0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.trending_down_rounded,
              color: Colors.redAccent,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: kTextPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  "Kategori: $category",
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.black54,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            "Rp ${_formatRupiah(amount)}",
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.redAccent,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  //         PERBANDINGAN BULAN KE BULAN
  // =====================================================
  Widget _compareMonthCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _box(),
      child: Column(
        children: [
          _compareRow("Income", Colors.green),
          const SizedBox(height: 12),
          _compareRow("Expense", Colors.redAccent),
        ],
      ),
    );
  }

  Widget _compareRow(String type, Color color) {
    final double lastMonth = _sumByMonth(type, -1);
    final double thisMonth = _sumByMonth(type, 0);

    final diff = thisMonth - lastMonth;
    final String sign = diff >= 0 ? "+" : "-";
    final double diffAbs = diff.abs();

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          type,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: kTextPrimary,
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              "Bulan ini: Rp ${_formatRupiah(thisMonth)}",
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              "Bulan lalu: Rp ${_formatRupiah(lastMonth)}",
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              "$sign Rp ${_formatRupiah(diffAbs)} dibanding bulan lalu",
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // =====================================================
  //                    DATA HELPERS
  // =====================================================
  double _sumByType(String type) {
    return widget.transactions
        .where((t) => t["type"] == type)
        .fold<double>(
          0,
          (prev, t) => prev + (t["amount"] as num).toDouble(),
        );
  }

  double _sumByMonth(String type, int monthOffset) {
    final now = DateTime.now();
    int month = now.month + monthOffset;
    int year = now.year;

    // handle mundur/maju tahun kalau offset -1 di bulan Januari
    while (month < 1) {
      month += 12;
      year -= 1;
    }
    while (month > 12) {
      month -= 12;
      year += 1;
    }

    return widget.transactions.where((t) {
      final dynamic rawDate = t["date"];
      DateTime d;
      if (rawDate is DateTime) {
        d = rawDate;
      } else if (rawDate is String) {
        d = DateTime.tryParse(rawDate) ?? now;
      } else {
        return false;
      }
      return d.month == month && d.year == year && t["type"] == type;
    }).fold<double>(
      0,
      (prev, t) => prev + (t["amount"] as num).toDouble(),
    );
  }

  String _formatRupiah(double value) {
    final str = value.toInt().toString();
    return str.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (m) => "${m[1]}.",
    );
  }

  String _shortNumber(double value) {
    if (value >= 1000000) {
      return "${(value / 1000000).toStringAsFixed(1)}jt";
    } else if (value >= 1000) {
      return "${(value / 1000).toStringAsFixed(0)}k";
    }
    return value.toInt().toString();
  }

  BoxDecoration _box() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.06),
          blurRadius: 12,
          offset: const Offset(0, 6),
        ),
      ],
    );
  }
}
