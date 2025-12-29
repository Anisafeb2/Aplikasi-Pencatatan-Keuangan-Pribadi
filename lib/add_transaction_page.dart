import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AddTransactionPage extends StatefulWidget {
  /// null => tambah, ada data => edit
  final Map<String, dynamic>? initialData;

  final String? initialCategory;      
  final String? initialType;          
  final String? initialSavingGoalId;  

  const AddTransactionPage({
    super.key,
    this.initialData,
    this.initialCategory,
    this.initialType,
    this.initialSavingGoalId,
  });

  @override
  State<AddTransactionPage> createState() => _AddTransactionPageState();
}

class _AddTransactionPageState extends State<AddTransactionPage> {
  final TextEditingController amountController = TextEditingController();
  final TextEditingController noteController = TextEditingController();
  final TextEditingController titleController = TextEditingController();

  String selectedType = "Income";

  String? selectedCategory;      // nama kategori
  String? selectedSubcategory;   // nama jenis (untuk non-Tabungan)

  /// id goal tabungan (uuid), opsional
  String? _savingGoalId;

  // ---------- Categories ----------
  List<Map<String, dynamic>> _categoryRows = [];
  List<String> categories = []; // ✅ sudah DIFILTER berdasarkan selectedType
  bool categoriesLoading = true;

  // ---------- Subcategories (untuk non-Tabungan) ----------
  List<String> subcategories = [];
  bool subcategoriesLoading = false;

  // ---------- Goals (untuk Tabungan) ----------
  bool goalsLoading = false;
  List<Map<String, dynamic>> _goalRows = [];
  List<String> goalNames = [];
  String? selectedGoalName;

  static const Color kBackgroundTop = Color(0xFFE0F2FF);
  static const Color kBackgroundBottom = Color(0xFFF9FAFB);
  static const Color kAccent = Color(0xFF22C55E);
  static const Color kAccentSoft = Color(0xFF1D4ED8);
  static const Color kTextPrimary = Color(0xFF0F172A);

  bool get isEdit => widget.initialData != null;

  DateTime? _selectedDate;
  String? _initialSubcategoryFromEdit;

  bool get isTabunganCategory =>
      (selectedCategory ?? '').trim().toLowerCase() == 'tabungan';

  String _norm(String? s) => (s ?? '').trim().toLowerCase();

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();

    // default dari parameter (kalau dipanggil dari TabungPage / DetailGoal)
    selectedType = widget.initialType ?? "Income";
    selectedCategory = widget.initialCategory;
    _savingGoalId = widget.initialSavingGoalId;

    // kalau edit, override dengan data dari transaksi
    _initFormIfEdit();

    _loadCategories();
  }

  @override
  void dispose() {
    amountController.dispose();
    noteController.dispose();
    titleController.dispose();
    super.dispose();
  }

  // =============== INIT EDIT ===============

  void _initFormIfEdit() {
    if (!isEdit) return;

    final data = widget.initialData!;
    titleController.text = data['title']?.toString() ?? '';
    noteController.text = data['note']?.toString() ?? '';
    amountController.text = data['amount']?.toString() ?? '';
    selectedType = data['type']?.toString() ?? selectedType;
    selectedCategory = data['category']?.toString() ?? selectedCategory;
    _initialSubcategoryFromEdit = data['subcategory']?.toString();
    _savingGoalId = data['saving_goal_id']?.toString() ?? _savingGoalId;
    _selectedDate = _parseDate(data['date']) ?? _selectedDate;
  }

  DateTime? _parseDate(dynamic rawDate) {
    if (rawDate == null) return null;
    if (rawDate is DateTime) return rawDate;
    if (rawDate is String) return DateTime.tryParse(rawDate);
    return null;
  }

  // =============== FILTER CATEGORIES BY TYPE ===============

  List<String> _categoriesForSelectedType() {
    final want = _norm(selectedType); // income/expense
    return _categoryRows
        .where((r) => _norm(r['type']?.toString()) == want)
        .map((r) => r['name'] as String)
        .toList();
  }

  void _applyCategoryByType({bool keepIfValid = true}) {
    final filteredNames = _categoriesForSelectedType();

    String? newSelected = selectedCategory;

    if (filteredNames.isEmpty) {
      newSelected = null;
    } else {
      if (!keepIfValid ||
          newSelected == null ||
          !filteredNames.contains(newSelected)) {
        // kalau initialCategory valid, pakai itu
        if (widget.initialCategory != null &&
            filteredNames.contains(widget.initialCategory)) {
          newSelected = widget.initialCategory;
        } else {
          newSelected = filteredNames.first;
        }
      }
    }

    setState(() {
      categories = filteredNames; // ✅ dropdown pakai hasil filter
      selectedCategory = newSelected;

      // reset pilihan "Jenis"
      selectedSubcategory = null;
      subcategories = [];

      // kalau bukan tabungan, goal direset biar gak nyangkut
      if (!isTabunganCategory) {
        selectedGoalName = null;
        _goalRows = [];
        goalNames = [];
        // NOTE: _savingGoalId akan tetap dipakai sesuai logic kamu sebelumnya (di dropdown category)
        // tapi untuk aman kalau bukan tabungan, kita kosongkan juga:
        _savingGoalId = null;
      }
    });
  }

  // =============== LOAD CATEGORIES ===============

  Future<void> _loadCategories() async {
    setState(() => categoriesLoading = true);

    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null) {
        setState(() => categoriesLoading = false);
        return;
      }

      final data = await client
          .from('categories')
          .select('id, name, type')
          .eq('user_id', user.id)
          .order('created_at');

      final fetched = List<Map<String, dynamic>>.from(data);

      setState(() {
        _categoryRows = fetched;
        categoriesLoading = false;
      });

      // ✅ filter kategori sesuai selectedType
      _applyCategoryByType(keepIfValid: true);

      // ✅ setelah kategori siap, load "Jenis" sesuai kategori
      if (isTabunganCategory) {
        await _loadGoals(initialGoalId: widget.initialSavingGoalId);
      } else {
        await _loadSubcategories(initialFromEdit: _initialSubcategoryFromEdit);
      }
    } catch (e) {
      setState(() => categoriesLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Gagal memuat kategori: $e")),
      );
    }
  }

  Map<String, dynamic>? _findCategoryRow(String? name) {
    if (name == null) return null;
    for (final row in _categoryRows) {
      if (row['name'] == name) return row;
    }
    return null;
  }

  // =============== LOAD SUBCATEGORIES (JENIS) ===============

  Future<void> _loadSubcategories({String? initialFromEdit}) async {
    final client = Supabase.instance.client;
    final catRow = _findCategoryRow(selectedCategory);

    // kalau belum ada kategori terpilih, kosongkan jenis
    if (catRow == null) {
      setState(() {
        subcategories = [];
        selectedSubcategory = null;
      });
      return;
    }

    final catId = catRow['id'];
    setState(() => subcategoriesLoading = true);

    try {
      final data = await client
          .from('subcategories')
          .select('name')
          .eq('category_id', catId)
          .order('created_at');

      final fetched = List<Map<String, dynamic>>.from(data);
      final names = fetched.map((e) => e['name'] as String).toList();

      String? newSelected;

      if (names.isEmpty) {
        newSelected = null;
      } else if (initialFromEdit != null && names.contains(initialFromEdit)) {
        newSelected = initialFromEdit;
      } else if (selectedSubcategory != null &&
          names.contains(selectedSubcategory)) {
        newSelected = selectedSubcategory;
      } else {
        newSelected = names.first;
      }

      setState(() {
        subcategories = names;
        selectedSubcategory = newSelected;
        subcategoriesLoading = false;
      });
    } catch (e) {
      setState(() => subcategoriesLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Gagal memuat jenis: $e")),
      );
    }
  }

  // =============== LOAD GOALS (UNTUK TABUNGAN) ===============

  String _goalDisplayName(Map<String, dynamic> r) {
    final v = r['title'] ?? r['name'] ?? r['goal_name'] ?? r['nama'];
    return (v ?? 'Goal').toString();
  }

  Future<void> _loadGoals({String? initialGoalId}) async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;

    setState(() => goalsLoading = true);

    try {
      final data = await client
          .from('saving_goals')
          .select() // aman, karena kita nggak tau nama kolom judul goal
          .eq('user_id', user.id)
          .order('created_at');

      final fetched = List<Map<String, dynamic>>.from(data);
      final names = fetched.map(_goalDisplayName).toList();

      // set pilihan goal berdasarkan saving_goal_id kalau ada
      String? newSelectedName = selectedGoalName;

      final String? targetId = initialGoalId ?? _savingGoalId;
      if (targetId != null) {
        final match =
            fetched.where((g) => g['id']?.toString() == targetId).toList();
        if (match.isNotEmpty) newSelectedName = _goalDisplayName(match.first);
      }

      // fallback kalau belum ada pilihan
      if (newSelectedName == null && names.isNotEmpty) {
        newSelectedName = names.first;
        _savingGoalId = fetched.first['id']?.toString();
      }

      setState(() {
        _goalRows = fetched;
        goalNames = names;
        selectedGoalName = newSelectedName;
        goalsLoading = false;
      });
    } catch (e) {
      setState(() => goalsLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Gagal memuat goal tabungan: $e")),
      );
    }
  }

  // =============== SAVE TRANSACTION ===============

  Future<void> _saveTransaction() async {
    final title = titleController.text.trim();
    final amount = double.tryParse(amountController.text) ?? 0.0;
    final note = noteController.text.trim();
    final category = selectedCategory;
    final jenis = selectedSubcategory; // untuk non-tabungan
    final dateToSave = _selectedDate ?? DateTime.now();

    if (title.isEmpty || amount == 0 || category == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Judul, jumlah, dan kategori wajib diisi")),
      );
      return;
    }

    // ✅ kalau tabungan, wajib pilih goal
    if (isTabunganCategory && (_savingGoalId == null || _savingGoalId!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Pilih goal tabungan dulu")),
      );
      return;
    }

    // ✅ kalau bukan tabungan dan subcategories ada, wajib pilih jenis
    if (!isTabunganCategory && subcategories.isNotEmpty && jenis == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Silakan pilih jenis transaksi")),
      );
      return;
    }

    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;

      if (user == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("User belum login")),
        );
        return;
      }

      if (isEdit) {
        final updated = await client
            .from('transactions')
            .update({
              'title': title,
              'category': category,
              // kalau tabungan, subcategory tidak dipakai
              'subcategory': isTabunganCategory ? null : jenis,
              'type': selectedType,
              'amount': amount,
              'note': note,
              'date': dateToSave.toIso8601String(),
              'saving_goal_id': isTabunganCategory ? _savingGoalId : null,
            })
            .eq('id', widget.initialData!['id'])
            .select()
            .single();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Transaksi berhasil diupdate")),
        );
        Navigator.pop(context, updated);
      } else {
        final inserted = await client
            .from('transactions')
            .insert({
              'title': title,
              'category': category,
              'subcategory': isTabunganCategory ? null : jenis,
              'type': selectedType,
              'amount': amount,
              'note': note,
              'date': dateToSave.toIso8601String(),
              'user_id': user.id,
              'saving_goal_id': isTabunganCategory ? _savingGoalId : null,
            })
            .select()
            .single();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Transaksi berhasil disimpan!")),
        );
        Navigator.pop(context, inserted);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Gagal menyimpan: $e")),
      );
    }
  }

  // =============== DATE PICKER ===============

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial = _selectedDate ?? now;

    final result = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 5),
    );

    if (result != null) {
      setState(() {
        _selectedDate = result;
      });
    }
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '-';
    const months = [
      'Jan','Feb','Mar','Apr','Mei','Jun','Jul','Agu','Sep','Okt','Nov','Des'
    ];
    final d = date.day.toString().padLeft(2, '0');
    final m = months[date.month - 1];
    final y = date.year.toString();
    return '$d $m $y';
  }

  // =============== UI ===============

  @override
  Widget build(BuildContext context) {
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
        title: Text(
          isEdit ? "Edit Transaksi" : "Tambah Transaksi",
          style: const TextStyle(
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
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // HEADER CARD
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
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
                      child: Icon(
                        isEdit ? Icons.edit_calendar_rounded : Icons.add_chart_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEdit ? "Perbarui transaksi kamu" : "Catat transaksi baru",
                            style: const TextStyle(
                              color: kTextPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isEdit
                                ? "Sesuaikan detail transaksi agar laporan tetap akurat."
                                : "Isi data pemasukan atau pengeluaranmu dengan lengkap.",
                            style: const TextStyle(
                              color: Colors.black54,
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              const Text(
                "Tipe Transaksi",
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: kTextPrimary,
                ),
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  _buildTypeChip("Income", Icons.arrow_downward_rounded, Colors.green),
                  const SizedBox(width: 12),
                  _buildTypeChip("Expense", Icons.arrow_upward_rounded, Colors.red),
                ],
              ),

              const SizedBox(height: 24),

              // CARD FORM
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    _buildTextField(
                      controller: titleController,
                      label: "Judul",
                      hint: "Contoh: Gaji Bulanan",
                    ),
                    const SizedBox(height: 20),

                    // KATEGORI
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        "Kategori",
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: kTextPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),

                    if (categoriesLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8.0),
                        child: LinearProgressIndicator(),
                      )
                    else if (categories.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Color(0xFFE5E7EB), width: 1),
                        ),
                        child: const Text(
                          "Belum ada kategori untuk tipe transaksi ini.\nTambahkan dulu di menu Kategori.",
                          style: TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                      )
                    else
                      _buildCategoryDropdown(),

                    const SizedBox(height: 20),

                    // JENIS / GOAL
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        "Jenis",
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: kTextPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),

                    if (isTabunganCategory) ...[
                      if (goalsLoading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8.0),
                          child: LinearProgressIndicator(),
                        )
                      else if (goalNames.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Color(0xFFE5E7EB), width: 1),
                          ),
                          child: const Text(
                            "Belum ada goal tabungan.\nBuat dulu goal di menu Tabung.",
                            style: TextStyle(fontSize: 12, color: Colors.black54),
                          ),
                        )
                      else
                        _buildGoalDropdown(),
                    ] else ...[
                      if (subcategoriesLoading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8.0),
                          child: LinearProgressIndicator(),
                        )
                      else if (subcategories.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Color(0xFFE5E7EB), width: 1),
                          ),
                          child: const Text(
                            "Belum ada jenis untuk kategori ini.\nAtur di menu Kategori > Jenis.",
                            style: TextStyle(fontSize: 12, color: Colors.black54),
                          ),
                        )
                      else
                        _buildSubcategoryDropdown(),
                    ],

                    const SizedBox(height: 20),

                    // TANGGAL
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        "Tanggal",
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: kTextPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),

                    InkWell(
                      onTap: _pickDate,
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Color(0xFFE5E7EB), width: 1),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.calendar_today_rounded,
                                  size: 18,
                                  color: kAccentSoft,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _formatDate(_selectedDate),
                                  style: const TextStyle(
                                    color: kTextPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: Colors.black45,
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    _buildTextField(
                      controller: amountController,
                      label: "Jumlah",
                      hint: "Masukkan nominal",
                      keyboard: TextInputType.number,
                      prefix: const Text(
                        "Rp ",
                        style: TextStyle(
                          color: kTextPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    _buildTextField(
                      controller: noteController,
                      label: "Catatan",
                      hint: "Contoh: lembur, makan siang, pulsa...",
                      maxLines: 2,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              // BUTTONS
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: kAccentSoft, width: 1.3),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        "Batal",
                        style: TextStyle(
                          fontSize: 14,
                          color: kAccentSoft,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [kAccentSoft, kAccent],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: kAccent.withOpacity(0.4),
                              blurRadius: 16,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: ElevatedButton(
                          onPressed: _saveTransaction,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            isEdit ? "Update" : "Simpan",
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =============== SMALL UI HELPERS ===============

  Widget _buildCategoryDropdown() {
    final currentValue =
        (selectedCategory != null && categories.contains(selectedCategory))
            ? selectedCategory!
            : (categories.isNotEmpty ? categories.first : null);

    final bool isCategoryLocked =
        widget.initialCategory != null && !isEdit; // kalau datang dari Tabungan

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB), width: 1),
      ),
      child: DropdownButton<String>(
        value: currentValue,
        isExpanded: true,
        underline: const SizedBox(),
        borderRadius: BorderRadius.circular(16),
        icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.black54),
        items: categories
            .map(
              (c) => DropdownMenuItem<String>(
                value: c,
                child: Text(
                  c,
                  style: const TextStyle(color: kTextPrimary, fontSize: 14),
                ),
              ),
            )
            .toList(),
        onChanged: isCategoryLocked
            ? null
            : (v) async {
                if (v == null) return;

                setState(() {
                  selectedCategory = v;
                  selectedSubcategory = null;

                  // kalau user ganti kategori, transaksi jadi bukan tabungan,
                  // jadi kita lepas dari goal (sesuai kode kamu)
                  if (selectedCategory != widget.initialCategory) {
                    _savingGoalId = null;
                    selectedGoalName = null;
                  }
                });

                if (isTabunganCategory) {
                  await _loadGoals(initialGoalId: widget.initialSavingGoalId);
                } else {
                  await _loadSubcategories();
                }
              },
      ),
    );
  }

  Widget _buildSubcategoryDropdown() {
    final currentValue =
        (selectedSubcategory != null && subcategories.contains(selectedSubcategory))
            ? selectedSubcategory!
            : (subcategories.isNotEmpty ? subcategories.first : null);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB), width: 1),
      ),
      child: DropdownButton<String>(
        value: currentValue,
        isExpanded: true,
        underline: const SizedBox(),
        borderRadius: BorderRadius.circular(16),
        icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.black54),
        items: subcategories
            .map(
              (c) => DropdownMenuItem<String>(
                value: c,
                child: Text(
                  c,
                  style: const TextStyle(color: kTextPrimary, fontSize: 14),
                ),
              ),
            )
            .toList(),
        onChanged: (v) {
          if (v == null) return;
          setState(() {
            selectedSubcategory = v;
          });
        },
      ),
    );
  }

  Widget _buildGoalDropdown() {
    final currentValue =
        (selectedGoalName != null && goalNames.contains(selectedGoalName))
            ? selectedGoalName!
            : (goalNames.isNotEmpty ? goalNames.first : null);

    final bool lockGoal = widget.initialSavingGoalId != null && !isEdit;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB), width: 1),
      ),
      child: DropdownButton<String>(
        value: currentValue,
        isExpanded: true,
        underline: const SizedBox(),
        borderRadius: BorderRadius.circular(16),
        icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.black54),
        items: goalNames
            .map(
              (g) => DropdownMenuItem<String>(
                value: g,
                child: Text(
                  g,
                  style: const TextStyle(color: kTextPrimary, fontSize: 14),
                ),
              ),
            )
            .toList(),
        onChanged: lockGoal
            ? null
            : (v) {
                if (v == null) return;
                final idx = goalNames.indexOf(v);
                final id = (idx >= 0 && idx < _goalRows.length)
                    ? _goalRows[idx]['id']?.toString()
                    : null;

                setState(() {
                  selectedGoalName = v;
                  _savingGoalId = id;
                });
              },
      ),
    );
  }

  Widget _buildTypeChip(String type, IconData icon, Color color) {
    final bool active = selectedType == type;

    return ChoiceChip(
      selectedColor: color.withOpacity(0.12),
      backgroundColor: Colors.white,
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: active ? color : Colors.black45),
          const SizedBox(width: 6),
          Text(
            type,
            style: TextStyle(
              color: active ? kTextPrimary : Colors.black87,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
      selected: active,
      onSelected: (_) async {
        setState(() => selectedType = type);

        // ✅ filter kategori sesuai type yg dipilih
        _applyCategoryByType(keepIfValid: false);

        // ✅ load jenis sesuai kategori terpilih
        if (isTabunganCategory) {
          await _loadGoals(initialGoalId: widget.initialSavingGoalId);
        } else {
          await _loadSubcategories();
        }
      },
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: active ? color.withOpacity(0.5) : Colors.grey.shade300,
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    TextInputType keyboard = TextInputType.text,
    int maxLines = 1,
    Widget? prefix,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: kTextPrimary,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboard,
          maxLines: maxLines,
          decoration: InputDecoration(
            hintText: hint,
            prefix: prefix,
            hintStyle: const TextStyle(color: Colors.black38, fontSize: 13),
            filled: true,
            fillColor: Colors.grey.shade50,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFFE5E7EB), width: 1),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFFE5E7EB), width: 1),
            ),
            focusedBorder: const OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(16)),
              borderSide: BorderSide(color: kAccentSoft, width: 1.4),
            ),
          ),
        ),
      ],
    );
  }
}
