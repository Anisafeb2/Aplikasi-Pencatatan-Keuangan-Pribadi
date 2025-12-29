import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'subcategory_page.dart';

class CategoryPage extends StatefulWidget {
  const CategoryPage({super.key});

  @override
  State<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends State<CategoryPage> {
  final supabase = Supabase.instance.client;

  // simpan id + name + type
  List<Map<String, dynamic>> categories = [];

  final TextEditingController _controller = TextEditingController();

  bool isLoading = false;

  // ====== WARNA KONSISTEN DENGAN SCREEN LAIN ======
  static const Color kBackgroundTop = Color(0xFFE0F2FF);
  static const Color kBackgroundBottom = Color(0xFFF9FAFB);
  static const Color kAccent = Color(0xFF22C55E);
  static const Color kAccentSoft = Color(0xFF1D4ED8);
  static const Color kTextPrimary = Color(0xFF0F172A);

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // ===================== AMBIL DATA DARI SUPABASE =====================
  Future<void> _loadCategories() async {
    try {
      setState(() => isLoading = true);

      final user = supabase.auth.currentUser;
      if (user == null) {
        _showSnackBar('Silakan login terlebih dahulu.');
        return;
      }

      final data = await supabase
          .from('categories')
          .select()
          .eq('user_id', user.id)
          .order('created_at');

      setState(() {
        categories = List<Map<String, dynamic>>.from(data);
      });
    } catch (e) {
      _showSnackBar('Gagal memuat kategori: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // ===================== ADD CATEGORY (INSERT) =====================
  void _addCategory() {
    _controller.clear();

    showDialog(
      context: context,
      builder: (_) => _buildDialog(
        title: "Tambah Kategori",
        primaryLabel: "Simpan",
        initialType: "Expense", // default
        onSave: (selectedType) async {
          final text = _controller.text.trim();
          if (text.isEmpty) return;

          try {
            final user = supabase.auth.currentUser;
            if (user == null) {
              _showSnackBar("User belum login");
              return;
            }

            final inserted = await supabase
                .from('categories')
                .insert({
                  'name': text,
                  'user_id': user.id,
                  'type': selectedType, // WAJIB, kolom NOT NULL
                })
                .select()
                .single();

            setState(() {
              categories.add(Map<String, dynamic>.from(inserted));
            });

            _showSnackBar('Kategori berhasil ditambahkan');
          } catch (e) {
            _showSnackBar('Gagal menambah kategori: $e');
          }
        },
      ),
    );
  }

  // ===================== EDIT CATEGORY (UPDATE) =====================
  void _editCategory(int index) {
    final category = categories[index];
    _controller.text = category['name'] ?? '';
    final currentType = category['type']?.toString() ?? 'Expense';

    showDialog(
      context: context,
      builder: (_) => _buildDialog(
        title: "Edit Kategori",
        primaryLabel: "Update",
        initialType: currentType,
        onSave: (selectedType) async {
          final text = _controller.text.trim();
          if (text.isEmpty) return;

          try {
            final id = category['id'];

            await supabase
                .from('categories')
                .update({
                  'name': text,
                  'type': selectedType,
                })
                .eq('id', id);

            setState(() {
              categories[index]['name'] = text;
              categories[index]['type'] = selectedType;
            });

            _showSnackBar('Kategori berhasil diubah');
          } catch (e) {
            _showSnackBar('Gagal mengubah kategori: $e');
          }
        },
      ),
    );
  }

  // ===================== DELETE CATEGORY =====================
  void _deleteCategory(int index) {
    final category = categories[index];

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        title: const Text(
          "Hapus Kategori",
          style: TextStyle(color: kTextPrimary),
        ),
        content: Text(
          "Yakin ingin menghapus '${category['name']}'?",
          style: const TextStyle(color: Colors.black87, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              "Batal",
              style: TextStyle(color: Colors.black54),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () async {
              try {
                await supabase
                    .from('categories')
                    .delete()
                    .eq('id', category['id']);

                setState(() {
                  categories.removeAt(index);
                });

                _showSnackBar('Kategori berhasil dihapus');
              } catch (e) {
                _showSnackBar('Gagal menghapus kategori: $e');
              }

              if (mounted) Navigator.pop(context);
            },
            child: const Text("Hapus"),
          ),
        ],
      ),
    );
  }

  // ===================== DIALOG CUSTOM (NAMA + TIPE) =====================
  Widget _buildDialog({
    required String title,
    required String primaryLabel,
    required String initialType,
    required Future<void> Function(String selectedType) onSave,
  }) {
    String selectedType = initialType;

    return StatefulBuilder(
      builder: (context, setStateDialog) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            title,
            style: const TextStyle(
              color: kTextPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _controller,
                style: const TextStyle(color: kTextPrimary),
                decoration: InputDecoration(
                  hintText: "Nama kategori",
                  hintStyle: const TextStyle(color: Colors.black38),
                  filled: true,
                  fillColor: const Color(0xFFF3F4F6),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide:
                        const BorderSide(color: Color(0xFFE5E7EB)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide:
                        const BorderSide(color: Color(0xFFE5E7EB)),
                  ),
                  focusedBorder: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(14)),
                    borderSide: BorderSide(
                      color: kAccentSoft,
                      width: 1.4,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "Tipe kategori",
                  style: TextStyle(
                    color: Colors.grey.shade700,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFFE5E7EB),
                    width: 1,
                  ),
                ),
                child: DropdownButton<String>(
                  value: selectedType,
                  isExpanded: true,
                  underline: const SizedBox(),
                  icon: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: kTextPrimary,
                  ),
                  style: const TextStyle(
                    color: kTextPrimary,
                    fontSize: 13,
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'Income',
                      child: Text('Income (Pemasukan)'),
                    ),
                    DropdownMenuItem(
                      value: 'Expense',
                      child: Text('Expense (Pengeluaran)'),
                    ),
                    DropdownMenuItem(
                      value: 'Both',
                      child: Text('Bisa Income & Expense'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setStateDialog(() {
                      selectedType = value;
                    });
                  },
                ),
              ),
            ],
          ),
          actionsPadding: const EdgeInsets.only(
            bottom: 10,
            right: 10,
            left: 10,
            top: 4,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                "Batal",
                style: TextStyle(color: Colors.black54),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: kAccentSoft,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () async {
                await onSave(selectedType);
                if (mounted) Navigator.pop(context);
              },
              child: Text(primaryLabel),
            ),
          ],
        );
      },
    );
  }

  void _showSnackBar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  // ===================== UI MAIN =====================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackgroundTop,
      appBar: AppBar(
        title: const Text(
          "Kategori",
          style: TextStyle(
            color: kTextPrimary,
            fontWeight: FontWeight.w700,
          ),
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
            ? const Center(
                child: CircularProgressIndicator(color: kAccentSoft),
              )
            : Column(
                children: [
                  // ===== HEADER CARD ELEGAN =====
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.06),
                            blurRadius: 14,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [kAccentSoft, kAccent],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: kAccent.withOpacity(0.35),
                                  blurRadius: 14,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.category_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  "Kelola Kategori",
                                  style: TextStyle(
                                    color: kTextPrimary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  "Buat grup pemasukan & pengeluaran sesuai kebutuhanmu.",
                                  style: TextStyle(
                                    color: Colors.black54,
                                    fontSize: 12,
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE0F2FE),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.list_rounded,
                                            size: 14,
                                            color: kAccentSoft,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            "${categories.length} kategori",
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
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 4),

                  // ===== LIST KATEGORI =====
                  Expanded(
                    child: categories.isEmpty
                        ? const _EmptyCategoryState()
                        : RefreshIndicator(
                            onRefresh: _loadCategories,
                            child: ListView.builder(
                              physics: const AlwaysScrollableScrollPhysics(),
                              itemCount: categories.length,
                              padding: const EdgeInsets.only(
                                left: 16,
                                right: 16,
                                bottom: 80,
                                top: 4,
                              ),
                              itemBuilder: (context, index) {
                                final category = categories[index];
                                final type =
                                    category['type']?.toString() ?? 'Expense';

                                return _CategoryCard(
                                  name: category['name'] ?? '',
                                  type: type,
                                  onTapJenis: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => SubcategoryPage(
                                          categoryId:
                                              category['id'].toString(),
                                          categoryName:
                                              category['name'] ?? '',
                                        ),
                                      ),
                                    );
                                  },
                                  onEdit: () => _editCategory(index),
                                  onDelete: () => _deleteCategory(index),
                                  typeBadge: _buildTypeBadge(type),
                                );
                              },
                            ),
                          ),
                  ),
                ],
              ),
      ),

      // FAB dengan gradient biar sama kayak Home/AddTransaction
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
          onPressed: _addCategory,
          child: const Icon(Icons.add_rounded, size: 28),
        ),
      ),
    );
  }

  // Badge kecil penanda tipe kategori
  Widget _buildTypeBadge(String type) {
    Color bg;
    Color textColor;
    IconData icon;

    switch (type) {
      case 'Income':
        bg = Colors.green.withOpacity(0.08);
        textColor = Colors.green.shade700;
        icon = Icons.arrow_downward_rounded;
        break;
      case 'Both':
        bg = kAccentSoft.withOpacity(0.08);
        textColor = kAccentSoft;
        icon = Icons.swap_vert_rounded;
        break;
      case 'Expense':
      default:
        bg = Colors.red.withOpacity(0.08);
        textColor = Colors.red.shade700;
        icon = Icons.arrow_upward_rounded;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: textColor),
          const SizedBox(width: 4),
          Text(
            type,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}

// ===================== WIDGET KECIL: EMPTY STATE =====================

class _EmptyCategoryState extends StatelessWidget {
  const _EmptyCategoryState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(
              Icons.inbox_rounded,
              size: 52,
              color: Colors.black26,
            ),
            SizedBox(height: 12),
            Text(
              "Belum ada kategori",
              style: TextStyle(
                color: _CategoryPageState.kTextPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 4),
            Text(
              "Tap tombol + di kanan bawah untuk menambah kategori sesuai kebutuhanmu.",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.black54,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ===================== WIDGET KECIL: CARD KATEGORI =====================

class _CategoryCard extends StatelessWidget {
  final String name;
  final String type;
  final VoidCallback onTapJenis;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final Widget typeBadge;

  const _CategoryCard({
    Key? key,
    required this.name,
    required this.type,
    required this.onTapJenis,
    required this.onEdit,
    required this.onDelete,
    required this.typeBadge,
  }) : super(key: key);

  Color _typeAccent() {
    switch (type) {
      case 'Income':
        return Colors.green.shade500;
      case 'Both':
        return _CategoryPageState.kAccentSoft;
      case 'Expense':
      default:
        return Colors.redAccent;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _typeAccent();

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border(
          left: BorderSide(
            color: accent.withOpacity(0.9),
            width: 4,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 10,
        ),
        leading: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: accent.withOpacity(0.08),
          ),
          child: Icon(
            Icons.label_rounded,
            color: accent,
            size: 19,
          ),
        ),
        title: Text(
          name,
          style: const TextStyle(
            color: _CategoryPageState.kTextPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4.0),
          child: typeBadge,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton.icon(
              onPressed: onTapJenis,
              style: TextButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                minimumSize: const Size(0, 0),
              ),
              icon: const Icon(
                Icons.view_list_rounded,
                size: 16,
              ),
              label: const Text(
                "Jenis",
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(
                Icons.edit_rounded,
                color: _CategoryPageState.kAccentSoft,
                size: 22,
              ),
              onPressed: onEdit,
            ),
            IconButton(
              icon: const Icon(
                Icons.delete_rounded,
                color: Colors.redAccent,
                size: 22,
              ),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
