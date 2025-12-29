import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  // ---------- STYLE ----------
  static const Color kBackgroundTop = Color(0xFFE0F2FF);
  static const Color kBackgroundBottom = Color(0xFFF9FAFB);
  static const Color kAccentSoft = Color(0xFF1D4ED8);
  static const Color kAccent = Color(0xFF22C55E);
  static const Color kTextPrimary = Color(0xFF0F172A);

  final TextEditingController nameController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController addressController = TextEditingController();

  String? _email; // hanya tampil, tidak bisa diedit

  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentProfile();
  }

  @override
  void dispose() {
    nameController.dispose();
    phoneController.dispose();
    addressController.dispose();
    super.dispose();
  }

  // ---------- LOAD DATA DARI SUPABASE ----------
  Future<void> _loadCurrentProfile() async {
    setState(() => _isLoading = true);

    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;

      if (user == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Silakan login terlebih dahulu.")),
          );
          Navigator.pop(context);
        }
        return;
      }

      _email = user.email;

      String? name;
      String? phone;
      String? address;

      // 1) dari tabel profiles
      try {
        final res = await client
            .from('profiles')
            .select()
            .eq('id', user.id) // ganti ke 'user_id' kalau skema kamu beda
            .limit(1);

        if (res is List && res.isNotEmpty) {
          final profile = Map<String, dynamic>.from(res.first);
          name = profile['full_name']?.toString();
          phone = profile['phone']?.toString();
          address = profile['address']?.toString();
        }
      } catch (_) {
        // kalau tabel/kolom belum ada, abaikan saja
      }

      // 2) fallback ke metadata auth
      final meta = user.userMetadata;
      if (name == null && meta is Map<String, dynamic>) {
        name = meta['full_name']?.toString() ?? meta['name']?.toString();
      }

      setState(() {
        nameController.text = name ?? "";
        phoneController.text = phone ?? "";
        addressController.text = address ?? "";
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Gagal memuat profil: $e")),
        );
      }
    }
  }

  // ---------- SIMPAN PROFIL ----------
  Future<void> _saveProfile() async {
    final name = nameController.text.trim();
    final phone = phoneController.text.trim();
    final address = addressController.text.trim();

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Nama tidak boleh kosong")),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;

      if (user == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("User belum login")),
        );
        setState(() => _isSaving = false);
        return;
      }

      // upsert ke tabel profiles
      await client.from('profiles').upsert({
        'id': user.id, // kalau pakai 'user_id', ganti di sini ya
        'full_name': name,
        'phone': phone,
        'address': address,
        'updated_at': DateTime.now().toIso8601String(),
      });

      // update metadata auth (nama)
      await client.auth.updateUser(
        UserAttributes(
          data: {'full_name': name},
        ),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Profil berhasil diperbarui!")),
        );
        Navigator.pop(context, true); // biar ProfilePage bisa reload
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Gagal menyimpan profil: $e")),
        );
      }
      setState(() => _isSaving = false);
    }
  }

  // ---------- UI ----------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackgroundTop,
      appBar: AppBar(
        title: const Text(
          "Edit Profil",
          style: TextStyle(
            color: kTextPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: kBackgroundTop,
        elevation: 0,
        centerTitle: true,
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
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ---------- HEADER KECIL ----------
                        Row(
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
                                    color: Colors.black.withOpacity(0.12),
                                    blurRadius: 12,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.person_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Perbarui data profilmu",
                                    style: TextStyle(
                                      color: kTextPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    "Sesuaikan nama, nomor HP, dan alamat agar akunmu tetap up to date.",
                                    style: TextStyle(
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

                        const SizedBox(height: 20),

                        // ---------- CARD FORM ----------
                        Container(
                          padding: const EdgeInsets.all(18),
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildLabel("Nama Lengkap"),
                              _buildInput(
                                controller: nameController,
                                hint: "Masukkan nama kamu",
                              ),
                              const SizedBox(height: 16),

                              _buildLabel("Email (tidak dapat diubah)"),
                              TextFormField(
                                initialValue: _email ?? "-",
                                readOnly: true,
                                style: const TextStyle(
                                  color: Colors.black87,
                                  fontSize: 13,
                                ),
                                decoration: _inputDecoration().copyWith(
                                  fillColor: Colors.grey.shade100,
                                  suffixIcon: const Icon(
                                    Icons.lock_outline_rounded,
                                    size: 18,
                                    color: Colors.black38,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),

                              _buildLabel("Nomor HP"),
                              _buildInput(
                                controller: phoneController,
                                hint: "Contoh: 081234567890",
                                keyboardType: TextInputType.phone,
                              ),
                              const SizedBox(height: 16),

                              _buildLabel("Alamat"),
                              _buildInput(
                                controller: addressController,
                                hint: "Kota / alamat domisili",
                                maxLines: 2,
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 28),

                        // ---------- SAVE BUTTON ----------
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _isSaving ? null : _saveProfile,
                            style: ElevatedButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14),
                              backgroundColor: kAccentSoft,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              elevation: 4,
                            ),
                            child: _isSaving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor:
                                          AlwaysStoppedAnimation<Color>(
                                              Colors.white),
                                    ),
                                  )
                                : const Text(
                                    "Simpan Perubahan",
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  // ---------- HELPERS UI ----------
  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          color: kTextPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration() {
    return InputDecoration(
      filled: true,
      fillColor: Colors.grey.shade50,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: Color(0xFFE5E7EB),
          width: 1,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: Color(0xFFE5E7EB),
          width: 1,
        ),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(
          color: kAccentSoft,
          width: 1.4,
        ),
      ),
      hintStyle: const TextStyle(
        color: Colors.black38,
        fontSize: 13,
      ),
    );
  }

  Widget _buildInput({
    required TextEditingController controller,
    String? hint,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      style: const TextStyle(
        color: kTextPrimary,
        fontSize: 13,
      ),
      decoration: _inputDecoration().copyWith(hintText: hint),
    );
  }
}
