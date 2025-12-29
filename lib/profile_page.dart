import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'edit_profile_page.dart';
import 'login.dart'; // ✅ tambahan: untuk redirect setelah logout

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  // ------------------------------------------------------------
  //                     CONSTANT STYLES
  // ------------------------------------------------------------
  static const Color kBackgroundTop = Color(0xFFE0F2FF);
  static const Color kBackgroundBottom = Color(0xFFF9FAFB);
  static const Color kAccentSoft = Color(0xFF1D4ED8);
  static const Color kAccent = Color(0xFF22C55E);
  static const Color kTextPrimary = Color(0xFF0F172A);

  bool _isLoading = true;
  bool _isSigningOut = false; // ✅ biar tombol logout tidak kepencet berkali-kali

  String? _name;
  String? _email;
  String? _phone;
  String? _address;
  DateTime? _joinedAt;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  // ------------------------------------------------------------
  //                     NAV HELPER
  // ------------------------------------------------------------
  void _goToLoginClearStack() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()), // ✅ sesuaikan jika beda nama
      (route) => false,
    );
  }

  // ------------------------------------------------------------
  //                     LOAD PROFILE
  // ------------------------------------------------------------
  Future<void> _loadProfile() async {
    setState(() => _isLoading = true);

    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;

      // ✅ kalau user sudah logout / session hilang, langsung lempar ke login
      if (user == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Sesi kamu sudah habis. Silakan login lagi.")),
        );
        _goToLoginClearStack();
        return;
      }

      final String? email = user.email;

      // createdAt Supabase adalah String ISO
      DateTime? joinedAt;
      try {
        joinedAt = DateTime.parse(user.createdAt).toLocal();
      } catch (_) {
        joinedAt = null;
      }

      String? name;
      String? phone;
      String? address;

      // 1) coba dari tabel profiles
      try {
        final data = await client
            .from('profiles')
            .select()
            .eq('id', user.id) // ganti ke 'user_id' kalau skema kamu beda
            .limit(1);

        if (data is List && data.isNotEmpty) {
          final profile = Map<String, dynamic>.from(data.first);
          name = profile['full_name']?.toString();
          phone = profile['phone']?.toString();
          address = profile['address']?.toString();
        }
      } catch (_) {
        // kalau tabel/kolom belum ada, skip
      }

      // 2) fallback ke metadata auth
      String? metaName;
      final meta = user.userMetadata;
      if (meta is Map<String, dynamic>) {
        metaName = meta['full_name']?.toString() ?? meta['name']?.toString();
      }

      if (!mounted) return;
      setState(() {
        _email = email;
        _name = name ?? metaName ?? "Pengguna";
        _phone = phone;
        _address = address;
        _joinedAt = joinedAt;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Gagal memuat profil: $e")),
      );
    }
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

  // ------------------------------------------------------------
  //                           BUILD
  // ------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final String initial =
        (_name != null && _name!.isNotEmpty) ? _name![0].toUpperCase() : "U";

    return Scaffold(
      backgroundColor: kBackgroundTop,
      appBar: AppBar(
        title: const Text(
          "Profil Pengguna",
          style: TextStyle(
            color: kTextPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
        backgroundColor: kBackgroundTop,
        centerTitle: true,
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
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  child: Column(
                    children: [
                      const SizedBox(height: 12),

                      // ------------------- AVATAR SIMPLE + NAMA -------------------
                      Center(
                        child: Column(
                          children: [
                            Container(
                              width: 90,
                              height: 90,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  colors: [kAccentSoft, kAccent],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.16),
                                    blurRadius: 16,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Text(
                                  initial,
                                  style: const TextStyle(
                                    fontSize: 34,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _name ?? "Pengguna",
                              style: const TextStyle(
                                fontSize: 20,
                                color: kTextPrimary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _email ?? "-",
                              style: const TextStyle(
                                color: Colors.black54,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // ------------------- CARD INFO -------------------
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.06),
                              blurRadius: 14,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            _profileItem(Icons.phone, "No. HP", _phone ?? "-"),
                            const Divider(color: Color(0xFFE5E7EB)),
                            _profileItem(Icons.location_on, "Alamat", _address ?? "-"),
                            const Divider(color: Color(0xFFE5E7EB)),
                            _profileItem(
                              Icons.calendar_today,
                              "Bergabung",
                              _joinedAt != null ? _formatDate(_joinedAt!) : "-",
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // ------------------- MENU PENGATURAN -------------------
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          "Pengaturan Akun",
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      _menuButton(
                        icon: Icons.edit,
                        title: "Edit Profil",
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const EditProfilePage()),
                          ).then((_) => _loadProfile());
                        },
                      ),
                      _menuButton(
                        icon: Icons.lock,
                        title: "Keamanan & Password",
                        onTap: () {},
                      ),
                      _menuButton(
                        icon: Icons.notifications,
                        title: "Notifikasi",
                        onTap: () {},
                      ),
                      _menuButton(
                        icon: Icons.info_outline_rounded,
                        title: "Tentang Aplikasi",
                        onTap: () {},
                      ),

                      const SizedBox(height: 28),

                      // ------------------- TOMBOL LOGOUT -------------------
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: const BorderSide(color: Colors.redAccent),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _isSigningOut
                              ? null
                              : () async {
                                  setState(() => _isSigningOut = true);
                                  try {
                                    final client = Supabase.instance.client;
                                    await client.auth.signOut();

                                    if (!mounted) return;
                                    _goToLoginClearStack(); // ✅ hapus semua stack + balik login
                                  } catch (e) {
                                    if (!mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text("Gagal logout: $e")),
                                    );
                                    setState(() => _isSigningOut = false);
                                  }
                                },
                          child: _isSigningOut
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Text(
                                  "Logout",
                                  style: TextStyle(
                                    fontSize: 15,
                                    color: Colors.redAccent,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  // ------------------------------------------------------------
  //                     SMALL UI HELPERS
  // ------------------------------------------------------------
  Widget _profileItem(IconData icon, String title, String value) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: kAccentSoft.withOpacity(0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: kAccentSoft, size: 18),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.black45,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  color: kTextPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _menuButton({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: kAccentSoft.withOpacity(0.08),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: kAccentSoft, size: 20),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: kTextPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        trailing: const Icon(
          Icons.arrow_forward_ios,
          color: Colors.black38,
          size: 16,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        onTap: onTap,
      ),
    );
  }
}
