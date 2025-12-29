import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'tabung_page.dart';

class SubcategoryPage extends StatefulWidget {
  final String categoryId;
  final String categoryName;

  const SubcategoryPage({
    super.key,
    required this.categoryId,
    required this.categoryName,
  });

  @override
  State<SubcategoryPage> createState() => _SubcategoryPageState();
}

class _SubcategoryPageState extends State<SubcategoryPage> {
  final supabase = Supabase.instance.client;

  List<Map<String, dynamic>> items = [];
  bool isLoading = false;

  final TextEditingController _controller = TextEditingController();

  // warna ikutin yang lain
  static const Color kBackgroundTop = Color(0xFFE0F2FF);
  static const Color kBackgroundBottom = Color(0xFFF9FAFB);
  static const Color kAccent = Color(0xFF22C55E);
  static const Color kAccentSoft = Color(0xFF1D4ED8);
  static const Color kTextPrimary = Color(0xFF0F172A);

  bool get _isTabungan => widget.categoryName.trim().toLowerCase() == 'tabungan';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (_isTabungan) {
      await _loadActiveGoals();
    } else {
      await _loadSubcategories();
    }
  }

  Future<void> _loadSubcategories() async {
    try {
      setState(() => isLoading = true);

      final data = await supabase
          .from('subcategories')
          .select()
          .eq('category_id', widget.categoryId)
          .order('created_at');

      setState(() {
        items = List<Map<String, dynamic>>.from(data);
      });
    } catch (e) {
      _showSnackBar("Gagal memuat jenis: $e");
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // ============================================================
  // TABUNGAN MODE: “Jenis” diambil dari GOAL yang masih aktif
  // aktif = total_saved < target_amount (dan optional deadline belum lewat)
  // total_saved dihitung dari transaksi:
  //   category == "Tabungan" AND saving_goal_id == goal.id
  //   Expense = setor (+), Income = tarik (-)
  // ============================================================
  Future<void> _loadActiveGoals() async {
    try {
      setState(() => isLoading = true);

      final user = supabase.auth.currentUser;
      if (user == null) {
        _showSnackBar("Sesi habis. Silakan login ulang.");
        return;
      }

      // 1) ambil goals user
      final goalsRaw = await supabase
          .from('saving_goals') // ✅ tabel goal kamu
          .select('id, name, target_amount, deadline, icon_emoji, created_at')
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      final goals = List<Map<String, dynamic>>.from(goalsRaw);

      if (goals.isEmpty) {
        setState(() => items = []);
        return;
      }

      final goalIds = goals.map((g) => g['id']).toList();

      // 2) ambil semua transaksi tabungan untuk goals tsb (sekali query)
      final txRaw = await supabase
          .from('transactions')
          .select('saving_goal_id, type, amount')
          .eq('user_id', user.id)
          .eq('category', 'Tabungan')
          .inFilter('saving_goal_id', goalIds);

      final txList = List<Map<String, dynamic>>.from(txRaw);

      // 3) hitung total saved per goal
      final Map<dynamic, double> savedByGoal = {};
      for (final t in txList) {
        final gid = t['saving_goal_id'];
        final amountRaw = t['amount'];
        final num amountNum =
            (amountRaw is num) ? amountRaw : num.tryParse("$amountRaw") ?? 0;

        final type = (t['type'] ?? 'Expense').toString();
        final delta =
            (type == 'Expense') ? amountNum.toDouble() : -amountNum.toDouble();

        savedByGoal[gid] = (savedByGoal[gid] ?? 0) + delta;
      }

      // 4) filter aktif
      final now = DateTime.now();
      DateTime? _parseDate(dynamic v) {
        if (v == null) return null;
        if (v is DateTime) return v.toLocal();
        try {
          return DateTime.parse(v.toString()).toLocal();
        } catch (_) {
          return null;
        }
      }

      final activeGoals = goals.where((g) {
        final gid = g['id'];
        final saved = (savedByGoal[gid] ?? 0);
        final safeSaved = saved < 0 ? 0 : saved;

        final targetRaw = g['target_amount'];
        final num targetNum =
            (targetRaw is num) ? targetRaw : num.tryParse("$targetRaw") ?? 0;
        final target = targetNum.toDouble();

        final notCompleted = (target <= 0) ? true : safeSaved < target;

        // OPTIONAL: kalau deadline lewat dianggap tidak aktif, aktifkan ini:
        final deadline = _parseDate(g['deadline']);
        final deadlineOk = deadline == null ? true : !deadline.isBefore(now);

        return notCompleted && deadlineOk;
      }).toList();

      setState(() {
        items = activeGoals;
      });
    } catch (e) {
      _showSnackBar("Gagal memuat goal aktif: $e");
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // =============== TAMBAH / EDIT / HAPUS ===============
  void _addSubcategory() {
    if (_isTabungan) {
      // Tabungan: arahkan bikin goal baru
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const TabungPage()),
      ).then((_) => _loadData());
      return;
    }

    _controller.clear();
    _showSubcategoryDialog(
      title: "Tambah Jenis",
      primaryLabel: "Simpan",
      onSave: () async {
        final text = _controller.text.trim();
        if (text.isEmpty) return;

        try {
          final inserted = await supabase
              .from('subcategories')
              .insert({
                'category_id': widget.categoryId,
                'name': text,
              })
              .select()
              .single();

          setState(() {
            items.add(Map<String, dynamic>.from(inserted));
          });

          _showSnackBar("Jenis berhasil ditambahkan");
        } catch (e) {
          _showSnackBar("Gagal menambah jenis: $e");
        }
      },
    );
  }

  void _editItem(int index) {
    if (_isTabungan) {
      _showSnackBar("Jenis tabungan mengikuti Goal aktif. Edit dari halaman Tabungan/Goal.");
      return;
    }

    final subcat = items[index];
    _controller.text = subcat['name'] ?? '';

    _showSubcategoryDialog(
      title: "Edit Jenis",
      primaryLabel: "Update",
      onSave: () async {
        final text = _controller.text.trim();
        if (text.isEmpty) return;

        try {
          await supabase
              .from('subcategories')
              .update({'name': text})
              .eq('id', subcat['id']);

          setState(() {
            items[index]['name'] = text;
          });

          _showSnackBar("Jenis berhasil diubah");
        } catch (e) {
          _showSnackBar("Gagal mengubah jenis: $e");
        }
      },
    );
  }

  void _deleteItem(int index) {
    if (_isTabungan) {
      _showSnackBar("Goal tabungan sebaiknya dinonaktifkan/dihapus dari halaman Tabungan/Goal.");
      return;
    }

    final subcat = items[index];

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text("Hapus Jenis", style: TextStyle(color: kTextPrimary)),
        content: Text(
          "Yakin ingin menghapus '${subcat['name']}'?",
          style: const TextStyle(color: Colors.black87, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Batal", style: TextStyle(color: Colors.black54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () async {
              try {
                await supabase.from('subcategories').delete().eq('id', subcat['id']);
                setState(() => items.removeAt(index));
                _showSnackBar("Jenis berhasil dihapus");
              } catch (e) {
                _showSnackBar("Gagal menghapus jenis: $e");
              }
              if (mounted) Navigator.pop(context);
            },
            child: const Text("Hapus"),
          ),
        ],
      ),
    );
  }

  // =============== DIALOG ===============
  void _showSubcategoryDialog({
    required String title,
    required String primaryLabel,
    required Future<void> Function() onSave,
  }) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          title,
          style: const TextStyle(color: kTextPrimary, fontWeight: FontWeight.w700),
        ),
        content: TextField(
          controller: _controller,
          style: const TextStyle(color: kTextPrimary),
          decoration: InputDecoration(
            hintText: "Nama jenis (contoh: Gaji Bulanan)",
            hintStyle: const TextStyle(color: Colors.black38),
            filled: true,
            fillColor: const Color(0xFFF3F4F6),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
            ),
            focusedBorder: const OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(14)),
              borderSide: BorderSide(color: kAccentSoft, width: 1.4),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
        actionsPadding: const EdgeInsets.only(bottom: 10, right: 10, left: 10, top: 4),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Batal", style: TextStyle(color: Colors.black54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: kAccentSoft,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () async {
              await onSave();
              if (mounted) Navigator.pop(context);
            },
            child: Text(primaryLabel),
          ),
        ],
      ),
    );
  }

  void _showSnackBar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // =============== UI MAIN ===============
  @override
  Widget build(BuildContext context) {
    final title = _isTabungan
        ? "Goal Aktif - ${widget.categoryName}"
        : "Jenis - ${widget.categoryName}";

    return Scaffold(
      backgroundColor: kBackgroundTop,
      appBar: AppBar(
        title: Text(
          title,
          style: const TextStyle(color: kTextPrimary, fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
        backgroundColor: kBackgroundTop,
        elevation: 0,
        iconTheme: const IconThemeData(color: kTextPrimary),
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
        child: isLoading
            ? const Center(child: CircularProgressIndicator(color: kAccentSoft))
            : items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0),
                      child: Text(
                        _isTabungan
                            ? "Belum ada goal tabungan yang aktif.\nTap tombol + untuk membuat goal."
                            : "Belum ada jenis untuk kategori ini.\nTap tombol + di bawah untuk menambah.",
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: kTextPrimary, fontSize: 13),
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: items.length,
                    padding: const EdgeInsets.only(left: 16, right: 16, bottom: 80, top: 8),
                    itemBuilder: (context, index) {
                      final row = items[index];
                      final name = (row['name'] ?? '').toString();
                      final emoji = (row['icon_emoji'] ?? '💰').toString();

                      return Container(
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.06),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: kAccentSoft.withOpacity(0.08),
                            ),
                            child: Text(emoji, style: const TextStyle(fontSize: 16)),
                          ),
                          title: Text(
                            name,
                            style: const TextStyle(
                              color: kTextPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          trailing: _isTabungan
                              ? const Icon(Icons.chevron_right_rounded, color: Colors.black38)
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.edit_rounded, color: kAccentSoft, size: 22),
                                      onPressed: () => _editItem(index),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_rounded, color: Colors.redAccent, size: 22),
                                      onPressed: () => _deleteItem(index),
                                    ),
                                  ],
                                ),
                          onTap: _isTabungan
                              ? () {
                                  // dikembalikan ke halaman sebelumnya (mis. AddTransactionPage)
                                  Navigator.pop(context, {
                                    'mode': 'goal',
                                    'goal_id': row['id'],
                                    'goal_name': name,
                                  });
                                }
                              : null,
                        ),
                      );
                    },
                  ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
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
          onPressed: _addSubcategory,
          child: const Icon(Icons.add_rounded, size: 28),
        ),
      ),
    );
  }
}
