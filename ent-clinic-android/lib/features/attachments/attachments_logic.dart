// Pure attachment helpers (no Firebase access) — unit-tested in
// test/w7_integration_test.dart. The [AttachmentsSection] widget enforces
// these rules before any upload starts.

/// Maximum attachment size: 10 MB, matching the web dashboard limit.
const int maxAttachmentBytes = 10 * 1024 * 1024;

/// True when [bytes] exceeds the 10 MB attachment limit.
bool isAttachmentTooLarge(int bytes) => bytes > maxAttachmentBytes;

/// Arabic error shown when a picked file exceeds the 10 MB limit.
String attachmentTooLargeMessage(int bytes) =>
    'حجم الملف (${formatFileSize(bytes)}) يتجاوز الحد المسموح (10 م.ب). '
    'اختر ملفاً أصغر.';

/// Human-readable file size (Arabic units).
String formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes ب';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} ك.ب';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} م.ب';
}

/// Best-guess MIME type from a file name extension. Unknown extensions
/// fall back to `application/octet-stream`; Firebase Storage still stores
/// the file, only the content-type hint is generic.
String mimeTypeForFileName(String fileName) {
  final ext = fileName.split('.').last.toLowerCase();
  return switch (ext) {
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'gif' => 'image/gif',
    'webp' => 'image/webp',
    'pdf' => 'application/pdf',
    'doc' => 'application/msword',
    'docx' =>
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'xls' => 'application/vnd.ms-excel',
    'xlsx' =>
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'txt' => 'text/plain',
    _ => 'application/octet-stream',
  };
}

/// File-name safe for a Firebase Storage path segment: strips directory
/// separators and trims whitespace. The repository stores files under
/// `attachments/<patientId>/<fileName>`.
String sanitizeFileName(String fileName) {
  final base = fileName.split('/').last.split('\\').last.trim();
  return base.isEmpty ? 'ملف' : base;
}
