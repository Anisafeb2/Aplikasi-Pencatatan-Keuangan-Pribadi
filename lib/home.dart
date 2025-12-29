import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'login.dart';
import 'add_transaction_page.dart';
import 'transaction_list_page.dart';
import 'pages/report_page.dart';
import 'CategoryPage.dart';
import 'profile_page.dart';
import 'tabung_page.dart';

// ------------------------------------------------------------
//                     CONSTANT STYLES
// ------------------------------------------------------------
const Color kBackgroundStart = Color(0xFF020617);
const Color kBackgroundEnd = Color(0xFF020617);
const Color kCardDark = Color(0xFF0B1220);
const Color kAccent = Color(0xFF22C55E); // hijau premium
const Color kAccentSoft = Color(0xFF1D4ED8); // biru premium

class HomeScreen extends StatefulWidget {

  final String userName;

  const HomeScreen({
    super.key,
    required this.userName,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  
  List<Map<String, dynamic>> allTransactions = [];

  double _currentBalance = 0;

  int tambahClicks = 0;
  int tabungClicks = 0;
  int laporanClicks = 0;
  int kategoriClicks = 0;

  @override
  void initState() {
    super.initState();
    _loadInitialTransactionsAndBalance();
  }

  void increment(String type) {
    setState(() {
      if (type == "tambah") tambahClicks++;
      if (type == "tabung") tabungClicks++;
      if (type == "laporan") laporanClicks++;
      if (type == "kategori") kategoriClicks++;
    });

    print("➡️ Klik $type:"
        " Tambah=$tambahClicks |"
        " Tabung=$tabungClicks |"
        " Laporan=$laporanClicks |"
        " Kategori=$kategoriClicks |");
  }

  // 🔹 helper: format tanggal simple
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

  // 🔹 helper: parse date yang mungkin String/DateTime/null
  DateTime _parseDate(dynamic raw) {
    if (raw is DateTime) return raw;
    if (raw is String) {
      return DateTime.tryParse(raw) ?? DateTime.now();
    }
    return DateTime.now();
  }

  // 🔹 helper: format rupiah
  String _formatRupiah(num value) {
    final str = value.toInt().toString();
    return str.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (m) => "${m[1]}.",
    );
  }

  // 🔹 helper: map dari row Supabase ke format yang dipakai Home
  Map<String, dynamic> _mapSupabaseToLocal(Map<String, dynamic> row) {
    final date = _parseDate(row['date']);
    final amountRaw = row['amount'];
    final num amountNum =
        (amountRaw is num) ? amountRaw : num.tryParse("$amountRaw") ?? 0;

    return {
      "title": row['title'] ?? '',
      "type": row['type'] ?? 'Expense',
      "amount": amountNum.toDouble(),
      "category": row['category'] ?? '-',
      "date": date,
    };
  }

  // 🔹 load transaksi awal + hitung saldo dari Supabase
  Future<void> _loadInitialTransactionsAndBalance() async {
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;

      if (user == null) return;

      final data = await client
          .from('transactions')
          .select()
          .eq('user_id', user.id)
          .order('date', ascending: false);

      final list = List<Map<String, dynamic>>.from(data);

      // mapping untuk list "Transaksi Terbaru"
      final mappedList = list.map(_mapSupabaseToLocal).toList();

      // hitung saldo = Income - Expense
      double balance = 0;
      for (final row in list) {
        final amountRaw = row['amount'];
        final num amountNum =
            (amountRaw is num) ? amountRaw : num.tryParse("$amountRaw") ?? 0;
        final type = row['type']?.toString() ?? 'Expense';

        if (type == 'Income') {
          balance += amountNum.toDouble();
        } else {
          balance -= amountNum.toDouble();
        }
      }

      setState(() {
        allTransactions = mappedList.length > 4
            ? mappedList.sublist(0, 4)
            : mappedList;
        _currentBalance = balance;
      });
    } catch (e) {
      debugPrint("Gagal load transaksi awal: $e");
    }
  }

  // 🔹 dipakai FAB & QuickAction "Tambah"
  Future<void> _openAddTransaction() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const AddTransactionPage(),
      ),
    );

    if (result is Map<String, dynamic>) {
      setState(() {
        final mapped = _mapSupabaseToLocal(result);

        // Masukkan di paling atas list
        allTransactions.insert(0, mapped);

        // Batas 4 transaksi terbaru
        if (allTransactions.length > 4) {
          allTransactions = allTransactions.sublist(0, 4);
        }

        // update saldo sesuai transaksi baru
        final double amount = mapped['amount'] as double;
        final String type = mapped['type']?.toString() ?? 'Expense';

        if (type == 'Income') {
          _currentBalance += amount;
        } else {
          _currentBalance -= amount;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final todayLabel = _formatDate(DateTime.now());
    const double targetSavings = 5000000;
    final double progress = targetSavings <= 0
        ? 0.0
        : (_currentBalance / targetSavings).clamp(0.0, 1.0);
    final int progressPercent = (progress * 100).clamp(0, 100).round();

    return Scaffold(
      backgroundColor: const Color(0xFFE0F2FF),
      extendBody: true,

      // ===================== APP BAR =====================
      appBar: AppBar(
        backgroundColor: const Color(0xFFE0F2FF),
        elevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
        toolbarHeight: 72,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 56,
              width: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.12),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Image.asset(
                'assets/logo_quantify.png',
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Quantify',
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontWeight: FontWeight.w800,
                fontSize: 20,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(999),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 8,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: IconButton(
                icon: const Icon(
                  Icons.person_rounded,
                  color: Color(0xFF0F172A),
                  size: 22,
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ProfilePage(),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),

      // ===================== BODY =====================
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFFE0F2FF),
              Color(0xFFF4F6FB),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ---------------- Header Profile ----------------
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hai ${widget.userName},',
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Ringkasan keuanganmu hari ini siap dilihat.',
                        style: TextStyle(
                          color: Colors.black54,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(999),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.06),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.calendar_today_rounded,
                                  size: 13,
                                  color: Color(0xFF6B7280),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  todayLabel,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF4B5563),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // ---------------- Card Saldo ----------------
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF0F172A),
                          Color(0xFF1D4ED8),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF1D4ED8).withOpacity(0.35),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                children: const [
                                  Icon(
                                    Icons.account_balance_wallet_rounded,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Saldo Saat Ini',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.16),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                children: const [
                                  Icon(
                                    Icons.trending_up_rounded,
                                    size: 16,
                                    color: Colors.greenAccent,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Stabil',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Rp ${_formatRupiah(_currentBalance)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Total saldo dari seluruh transaksi yang kamu catat.',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.78),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 18),
                        
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ---------------- Quick Action Menu ----------------
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _QuickAction(
                        icon: Icons.add,
                        label: "Tambah",
                        color: Colors.blueAccent,
                        onTap: () {
                          increment("tambah");
                          _openAddTransaction();
                        },
                      ),
                      _QuickAction(
  icon: Icons.savings_rounded,
  label: "Tabung",
  color: Colors.teal,
  onTap: () async {
    increment("tabung");

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const TabungPage(),
      ),
    );

    // ✅ begitu balik dari TabungPage, refresh saldo & transaksi terbaru
    await _loadInitialTransactionsAndBalance();
  },
),

                      _QuickAction(
                        icon: Icons.bar_chart_rounded,
                        label: "Laporan",
                        color: Colors.green,
                        onTap: () {
                          increment("laporan");
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ReportPage(
                                transactions: allTransactions,
                              ),
                            ),
                          );
                        },
                      ),
                      _QuickAction(
                        icon: Icons.category_rounded,
                        label: "Kategori",
                        color: Colors.orange,
                        onTap: () {
                          increment("kategori");
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const CategoryPage(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),

                  const SizedBox(height: 26),

                  // ---------------- Title Transaksi ----------------
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Transaksi Terbaru',
                        style: TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: kAccentSoft,
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const TransactionListPage(),
                            ),
                          );
                        },
                        icon: const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                        ),
                        label: const Text(
                          'Lihat semua',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // ---------------- LIST TRANSAKSI DINAMIS ----------------
                  if (allTransactions.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: const Text(
                        "Belum ada transaksi.\nTap tombol Tambah untuk mencatat transaksi pertamamu.",
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF4B5563),
                          height: 1.4,
                        ),
                      ),
                    )
                  else
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: allTransactions.length,
                      itemBuilder: (context, index) {
                        final tx = allTransactions[index];
                        final isIncome = tx['type'] == 'Income';
                        final date = _parseDate(tx['date']);
                        final amountRaw = tx['amount'] ?? 0;

                        final num amountNum = (amountRaw is num)
                            ? amountRaw
                            : num.tryParse("$amountRaw") ?? 0;

                        final sign = isIncome ? '+' : '-';
                        final nominalStr = amountNum.toInt().toString();
                        final formattedNominal = nominalStr.replaceAllMapped(
                          RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
                          (m) => "${m[1]}.",
                        );
                        final amountText = "$sign Rp $formattedNominal";

                        return _TransactionTile(
                          title: tx['title']?.toString() ?? '',
                          subtitle: _formatDate(date),
                          amount: amountText,
                          isIncome: isIncome,
                        );
                      },
                    ),

                  const SizedBox(height: 16),

                  Center(
                    child: Text(
                      'Tap "Tambah" atau tombol (+) di bawah untuk mencatat transaksi baru.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.black45,
                        fontSize: 12,
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ),
      ),

      // ===================== FAB & BOTTOM NAV =====================
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [kAccentSoft, kAccent],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: kAccent.withOpacity(0.45),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: FloatingActionButton(
          elevation: 0,
          backgroundColor: Colors.transparent,
          onPressed: () {
            increment("tambah");
            _openAddTransaction();
          },
          child: const Icon(Icons.add_rounded, size: 30),
        ),
      ),

      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 12,
              offset: Offset(0, -2),
            ),
          ],
        ),
        child: BottomAppBar(
          color: Colors.transparent,
          elevation: 0,
          shape: const CircularNotchedRectangle(),
          notchMargin: 6,
          child: SizedBox(
            height: 64,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _BottomNavItem(
                  icon: Icons.home_rounded,
                  label: "Beranda",
                  isActive: true,
                  onTap: () {},
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 28),
                  child: _BottomNavItem(
                    icon: Icons.wallet_travel_rounded,
                    label: "Transaksi",
                    isActive: false,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const TransactionListPage(),
                        ),
                      );
                    },
                  ),
                ),
                _BottomNavItem(
                  icon: Icons.pie_chart_rounded,
                  label: "Laporan",
                  isActive: false,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ReportPage(
                          transactions: allTransactions,
                        ),
                      ),
                    );
                  },
                ),
                _BottomNavItem(
                  icon: Icons.person_rounded,
                  label: "Profil",
                  isActive: false,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ProfilePage(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------
// ---------------------- HELPER WIDGETS ----------------------
// ------------------------------------------------------------

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  const _QuickAction({
    Key? key,
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.10),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: color.withOpacity(0.35),
                width: 0.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.18),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Icon(
              icon,
              color: color,
              size: 22,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final String amount;
  final bool isIncome;

  const _TransactionTile({
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.isIncome,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF020617),
            Color(0xFF020617),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.25),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isIncome
                  ? const [Color(0xFF22C55E), Color(0xFF16A34A)]
                  : const [Color(0xFFF97373), Color(0xFFEF4444)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(
            isIncome
                ? Icons.arrow_downward_rounded
                : Icons.arrow_upward_rounded,
            color: Colors.white,
            size: 18,
          ),
        ),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(
            color: Colors.white54,
            fontSize: 11,
          ),
        ),
        trailing: Text(
          amount,
          style: TextStyle(
            color: isIncome ? kAccent : Colors.redAccent,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _BottomNavItem({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color activeColor = const Color(0xFF0F172A);
    final Color inactiveColor = Colors.black38;

    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 22,
              color: isActive ? activeColor : inactiveColor,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: isActive ? activeColor : inactiveColor,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
