import '../constants/api_constants.dart';
import '../services/supabase_service.dart';

/// Resolves a stored image reference to a full, loadable URL.
///
/// The admin panel sometimes stores a full `https://…` URL and sometimes just a
/// bucket-relative path like `/courses/microgreens.png`. This normalises both.
String? resolveCourseImageUrl(String? value) {
  final v = value?.trim();
  if (v == null || v.isEmpty) return null;
  if (v.startsWith('http://') || v.startsWith('https://')) return v;
  final path = v.startsWith('/') ? v.substring(1) : v;
  try {
    return SupabaseService.client.storage
        .from(ApiConstants.courseImagesBucket)
        .getPublicUrl(path);
  } catch (_) {
    return null;
  }
}
