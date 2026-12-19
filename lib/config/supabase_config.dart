import 'package:flutter/foundation.dart';

class SupabaseConfig {
  SupabaseConfig._();

  static const String _envUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _envPublishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  static const String _envAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static String get url => _envUrl.isNotEmpty 
      ? _envUrl 
      : 'https://lzwyhwtcfladzjhsimsm.supabase.co';

  /// Deep-link callback URI registered in AndroidManifest.xml, Info.plist,
  /// and Supabase Dashboard -> Authentication -> URL Configuration -> Redirect URLs.
  static const String mobileRedirectUrl = 'io.ridewise://login-callback';

  static String? get redirectUrl {
    if (!kIsWeb) return mobileRedirectUrl;
    final uri = Uri.base;
    if (uri.hasScheme && (uri.scheme == 'http' || uri.scheme == 'https')) {
      return uri.origin;
    }
    return null;
  }

  /// Uses the modern `sb_publishable_...` key when provided, falling back to
  /// `SUPABASE_ANON_KEY` for backward compatibility.
  static String get publishableKey {
    if (_envPublishableKey.isNotEmpty) return _envPublishableKey;
    if (_envAnonKey.isNotEmpty) return _envAnonKey;
    return 'sb_publishable_AJPA3G88QPIM-NKE66bT6w_X4EhayLg';
  }

  static bool get isConfigured =>
      url.trim().isNotEmpty && publishableKey.trim().isNotEmpty;
}
