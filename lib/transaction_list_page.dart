import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TransactionListPage extends StatefulWidget {
  const TransactionListPage({super.key});

  @override
  State<TransactionListPage> createState() => _TransactionListPageState();
}

class _TransactionListPageState extends State<TransactionListPage> {
  // 🔹 data transaksi dari Supabase
  List<Map<String, dynamic>> _transactions = [];
  bool _isLoading = true;

  // 🔹 FILTER STATE
  String selectedPeriod = "Bulan Ini";      // 🔁 default: Bulan Ini
  String selectedCategory = "Semua";
  String selectedSort = "Tanggal Terbaru";

  // 🔹 bulan yang dipilih untuk filter "Per Bulan"
  DateTime _selectedMonthForFilter =
      DateTime(DateTime.now().year, DateTime.now().month);

  // 🔹 kategori filter (akan di-update dari data)
  List<String> categories = [
    "Semua",
  ];

  // Warna konsisten dengan screen lain
  static const Color kBackgroundTop = Color(0xFFE0F2FF);
  static const Color kBackgroundBottom = Color(0xFFF9FAFB);
  static const Color kAccent = Color(0xFF22C55E);
  static const Color kAccentSoft = Color(0xFF1D4ED8);
  static const Color kTextPrimary =  Color(0xFF0F172A);

  @override
  void initState() {
    super.initState();
    _loadTransactions();
  }

  // ======================================================
  // LOAD DATA DARI SUPABASE
  // ======================================================
  Future<void> _loadTransactions() async {
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;

      if (user == null) {
        setState(() {
          _isLoading = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Silakan login terlebih dahulu.")),
          );
        }
        return;
      }

      final data = await client
          .from('transactions')
          .select()
          .eq('user_id', user.id)
          .order('date', ascending: false);

      final list = List<Map<String, dynamic>>.from(data);

      // kumpulkan kategori unik
      final Set<String> catSet = {};
      for (var t in list) {
        final c = t['category'];
        if (c is String && c.isNotEmpty) {
          catSet.add(c);
        }
      }

      setState(() {
        _transactions = list;
        categories = ["Semua", ...catSet.toList()..sort()];
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Gagal memuat transaksi: $e")),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> filtered = _filterTransactions();

    // summary total
    final income = _calcTotal(filtered, "Income");
    final expense = _calcTotal(filtered, "Expense");
    final net = income - expense;

    return Scaffold(
      backgroundColor: kBackgroundTop,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: kBackgroundTop,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: kTextPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Daftar Transaksi",
          style: TextStyle(
            color: kTextPrimary,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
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
            : _transactions.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 24.0),
                      child: Text(
                        "Belum ada transaksi.\nTambahkan dulu dari halaman Beranda.",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: kTextPrimary,
                        ),
                      ),
                    ),
                  )
                : Column(
                    children: [
                      _buildFilters(),

                      const SizedBox(height: 10),

                      // SUMMARY CARD
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16.0, vertical: 4),
                        child: _buildSummaryCard(income, expense, net),
                      ),

                      const SizedBox(height: 6),

                      /// =========================
                      /// TABEL TRANSAKSI
                      /// =========================
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12.0, vertical: 4),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.06),
                                    blurRadius: 12,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: SingleChildScrollView(
                                  child: DataTable(
                                    headingRowHeight: 42,
                                    dataRowHeight: 48,
                                    dividerThickness: 0.7,
                                    headingRowColor:
                                        MaterialStateProperty.all(
                                      const Color(0xFFF3F4F6),
                                    ),
                                    dataRowColor: MaterialStateProperty.all(
                                      Colors.white,
                                    ),
                                    headingTextStyle: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: kTextPrimary,
                                      fontSize: 12,
                                    ),
                                    columnSpacing: 28,
                                    showBottomBorder: false,
                                    columns: const [
                                      DataColumn(label: Text("Judul")),
                                      DataColumn(label: Text("Kategori")),
                                      DataColumn(label: Text("Tipe")),
                                      DataColumn(
                                        label: Align(
                                          alignment: Alignment.centerRight,
                                          child: Text("Nominal"),
                                        ),
                                        numeric: true,
                                      ),
                                      DataColumn(label: Text("Tanggal")),
                                    ],
                                    rows: filtered.map((data) {
                                      final isIncome =
                                          data["type"] == "Income";
                                      final date = _parseDate(data["date"]);

                                      final amountRaw = data["amount"];
                                      final num amountNum =
                                          (amountRaw is num)
                                              ? amountRaw
                                              : num.tryParse(
                                                      "$amountRaw") ??
                                                  0;
                                      final sign = isIncome ? '+' : '-';
                                      final nominal =
                                          _formatRupiah(amountNum);

                                      return DataRow(
                                        cells: [
                                          DataCell(Text(
                                            data["title"]?.toString() ?? "-",
                                            style: const TextStyle(
                                              color: kTextPrimary,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          )),
                                          DataCell(Text(
                                            data["category"]?.toString() ??
                                                "-",
                                            style:
                                                const TextStyle(fontSize: 12),
                                          )),
                                          DataCell(
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4),
                                              decoration: BoxDecoration(
                                                color: (isIncome
                                                        ? Colors.green
                                                        : Colors.redAccent)
                                                    .withOpacity(0.08),
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    isIncome
                                                        ? Icons
                                                            .arrow_downward_rounded
                                                        : Icons
                                                            .arrow_upward_rounded,
                                                    size: 14,
                                                    color: isIncome
                                                        ? Colors.green
                                                        : Colors.redAccent,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    data["type"]
                                                            ?.toString() ??
                                                        "-",
                                                    style: TextStyle(
                                                      color: isIncome
                                                          ? Colors.green
                                                          : Colors.redAccent,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          DataCell(
                                            Align(
                                              alignment:
                                                  Alignment.centerRight,
                                              child: Text(
                                                "$sign Rp $nominal",
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                  color: isIncome
                                                      ? Colors.green
                                                      : Colors.redAccent,
                                                ),
                                              ),
                                            ),
                                          ),
                                          DataCell(
                                            Text(
                                              _formatDate(date),
                                              style:
                                                  const TextStyle(fontSize: 12),
                                            ),
                                          ),
                                        ],
                                      );
                                    }).toList(),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 10),

                      /// TOMBOL KEMBALI
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        child: SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              side: const BorderSide(
                                color: kAccentSoft,
                                width: 1.5,
                              ),
                            ),
                            onPressed: () => Navigator.pop(context),
                            child: const Text(
                              "Kembali",
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: kAccentSoft,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  // ======================================================
  // SUMMARY CARD
  // ======================================================
  Widget _buildSummaryCard(double income, double expense, double net) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildSummaryItem(
            label: "Pemasukan",
            value: income,
            color: Colors.green,
            icon: Icons.arrow_downward_rounded,
          ),
          Container(
            width: 1,
            height: 40,
            margin: const EdgeInsets.symmetric(horizontal: 12),
            color: Colors.grey.shade200,
          ),
          _buildSummaryItem(
            label: "Pengeluaran",
            value: expense,
            color: Colors.redAccent,
            icon: Icons.arrow_upward_rounded,
          ),
          Container(
            width: 1,
            height: 40,
            margin: const EdgeInsets.symmetric(horizontal: 12),
            color: Colors.grey.shade200,
          ),
          _buildSummaryItem(
            label: "Saldo Bersih",
            value: net,
            color: net >= 0 ? kAccentSoft : Colors.redAccent,
            icon: Icons.account_balance_wallet_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryItem({
    required String label,
    required double value,
    required Color color,
    required IconData icon,
  }) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            "Rp ${_formatRupiah(value)}",
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // ======================================================
  // FILTER PANEL (Periode, Kategori, Sort)
  // ======================================================
  Widget _buildFilters() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [kAccentSoft, kAccent],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // header kecil
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.filter_alt_rounded,
                  size: 16,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                "Filter transaksi",
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 🔹 Periode (sekarang ada opsi "Per Bulan")
          _filterRow(
            icon: Icons.today_rounded,
            label: "Periode",
            items: const [
              "Semua",
              "Hari Ini",
              "Minggu Ini",
              "Bulan Ini",
              "Per Bulan",
            ],
            value: selectedPeriod,
            onChanged: (v) => setState(() => selectedPeriod = v),
          ),
          const SizedBox(height: 10),

          // 🔹 Pilih bulan kalau mode "Per Bulan"
          if (selectedPeriod == "Per Bulan") ...[
            GestureDetector(
              onTap: _pickMonth,
              child: Container(
                margin: const EdgeInsets.only(left: 40, top: 4),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.calendar_month_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _formatMonthYear(_selectedMonthForFilter),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: Colors.white70,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],

          _filterRow(
            icon: Icons.category_rounded,
            label: "Kategori",
            items: categories,
            value: selectedCategory,
            onChanged: (v) => setState(() => selectedCategory = v),
          ),
          const SizedBox(height: 10),

          _filterRow(
            icon: Icons.sort_rounded,
            label: "Urutkan",
            items: const [
              "Tanggal Terbaru",
              "Tanggal Terlama",
              "Nominal Terbesar",
              "Nominal Terkecil",
            ],
            value: selectedSort,
            onChanged: (v) => setState(() => selectedSort = v),
          ),
        ],
      ),
    );
  }

  Widget _filterRow({
    required IconData icon,
    required String label,
    required List<String> items,
    required String value,
    required Function(String) onChanged,
  }) {
    return Row(
      children: [
        // icon di kiri
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.16),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: Colors.white, size: 16),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 4),
              _buildDropdown(
                value: value,
                items: items,
                onChanged: onChanged,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDropdown({
    required String value,
    required List<String> items,
    required Function(String) onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.12),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: DropdownButton<String>(
        value: value,
        isExpanded: true,
        underline: const SizedBox(),
        borderRadius: BorderRadius.circular(14),
        icon: const Icon(
          Icons.keyboard_arrow_down_rounded,
          size: 18,
        ),
        style: const TextStyle(
          color: kTextPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        items: items
            .map(
              (c) => DropdownMenuItem<String>(
                value: c,
                child: Text(c),
              ),
            )
            .toList(),
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    );
  }

  // ======================================================
  // UTIL
  // ======================================================
  DateTime _parseDate(dynamic value) {
    if (value is DateTime) return value;
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (_) {}
    }
    return DateTime.now();
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
    ];
    final d = date.day.toString().padLeft(2, '0');
    final m = months[date.month - 1];
    final y = date.year.toString();
    return '$d $m $y';
  }

  String _formatMonthYear(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
    ];
    final m = months[date.month - 1];
    final y = date.year.toString();
    return "$m $y";
  }

  String _formatRupiah(num value) {
    final str = value.toInt().toString();
    return str.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (m) => "${m[1]}.",
    );
  }

  double _calcTotal(List<Map<String, dynamic>> list, String type) {
    double total = 0;
    for (final t in list) {
      if (t["type"] == type) {
        final amountRaw = t["amount"];
        final num amountNum =
            (amountRaw is num) ? amountRaw : num.tryParse("$amountRaw") ?? 0;
        total += amountNum.toDouble();
      }
    }
    return total;
  }

  // 🔹 filter logika, termasuk filter "Per Bulan"
  List<Map<String, dynamic>> _filterTransactions() {
    final DateTime now = DateTime.now();

    List<Map<String, dynamic>> list = _transactions.where((t) {
      final DateTime d = _parseDate(t["date"]);

      if (selectedPeriod == "Semua") {
        return true;
      }

      if (selectedPeriod == "Hari Ini") {
        return d.day == now.day && d.month == now.month && d.year == now.year;
      }

      if (selectedPeriod == "Minggu Ini") {
        return now.difference(d).inDays <= 7 &&
            d.isBefore(now.add(const Duration(days: 1)));
      }

      if (selectedPeriod == "Bulan Ini") {
        return d.month == now.month && d.year == now.year;
      }

      if (selectedPeriod == "Per Bulan") {
        return d.month == _selectedMonthForFilter.month &&
            d.year == _selectedMonthForFilter.year;
      }

      return true;
    }).toList();

    if (selectedCategory != "Semua") {
      list = list.where((t) => t["category"] == selectedCategory).toList();
    }

    if (selectedSort == "Tanggal Terbaru") {
      list.sort(
        (a, b) => _parseDate(b["date"]).compareTo(_parseDate(a["date"])),
      );
    } else if (selectedSort == "Tanggal Terlama") {
      list.sort(
        (a, b) => _parseDate(a["date"]).compareTo(_parseDate(b["date"])),
      );
    } else if (selectedSort == "Nominal Terbesar") {
      list.sort((a, b) {
        final num aNum =
            (a["amount"] is num) ? a["amount"] : num.tryParse("${a["amount"]}") ?? 0;
        final num bNum =
            (b["amount"] is num) ? b["amount"] : num.tryParse("${b["amount"]}") ?? 0;
        return bNum.compareTo(aNum);
      });
    } else if (selectedSort == "Nominal Terkecil") {
      list.sort((a, b) {
        final num aNum =
            (a["amount"] is num) ? a["amount"] : num.tryParse("${a["amount"]}") ?? 0;
        final num bNum =
            (b["amount"] is num) ? b["amount"] : num.tryParse("${b["amount"]}") ?? 0;
        return aNum.compareTo(bNum);
      });
    }

    return list;
  }

  // 🔹 pilih bulan untuk filter "Per Bulan"
  Future<void> _pickMonth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedMonthForFilter,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 5),
      helpText: "Pilih bulan",
    );

    if (picked != null) {
      setState(() {
        _selectedMonthForFilter = DateTime(picked.year, picked.month);
      });
    }
  }
}
