/// Konfigurasi dibaca saat build lewat --dart-define.
/// Jangan pernah menaruh API Key Claude atau service_role key di sini.
class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const _storeName = String.fromEnvironment('STORE_NAME');

  static String get storeName => _storeName.isEmpty ? 'Toko Saya' : _storeName;

  static bool get hasSupabase =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
