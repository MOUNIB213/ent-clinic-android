import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/errors/firebase_unavailable_exception.dart';
import '../../core/utils/error_ui.dart';
import '../../models/attachment.dart';
import '../../models/visit.dart';
import '../../repositories/attachments_repository.dart';
import '../../repositories/visits_repository.dart';
import 'attachments_logic.dart';

/// Attachments section: lists a patient's files and uploads new ones.
///
/// Used in two places:
/// * the patient file screen ([patientId] only): shows ALL of the patient's
///   attachments; when adding, the user may link the file to one of the
///   patient's visits (optional).
/// * the visit detail screen ([visitId] set): shows only that visit's
///   attachments; new uploads are linked to the visit automatically.
///
/// Files are stored in Firebase Storage under
/// `attachments/<patientId>/<fileName>` via [AttachmentsRepository]. Files
/// larger than 10 MB are rejected with an Arabic error before any upload
/// starts. Tap opens the file with [url_launcher]; delete (with confirm)
/// removes the Storage file and the Firestore record.
class AttachmentsSection extends StatefulWidget {
  const AttachmentsSection({
    super.key,
    required this.patientId,
    this.visitId,
    this.attachmentsRepository,
    this.visitsRepository,
  });

  final String patientId;

  /// When set, the section is scoped to one visit.
  final String? visitId;

  final AttachmentsRepository? attachmentsRepository;
  final VisitsRepository? visitsRepository;

  @override
  State<AttachmentsSection> createState() => _AttachmentsSectionState();
}

class _AttachmentsSectionState extends State<AttachmentsSection> {
  late final AttachmentsRepository _repository =
      widget.attachmentsRepository ?? FirestoreAttachmentsRepository();
  late final VisitsRepository _visitsRepository =
      widget.visitsRepository ?? FirestoreVisitsRepository();

  /// Visit id → short label (date + diagnosis/complaint), for the
  /// "linked visit" line under each attachment.
  Map<String, String> _visitLabels = {};

  @override
  void initState() {
    super.initState();
    _loadVisitLabels();
  }

  Future<void> _loadVisitLabels() async {
    if (widget.visitId != null) return;
    try {
      final visits = await _visitsRepository.getByPatient(widget.patientId);
      if (!mounted) return;
      setState(() {
        _visitLabels = {
          for (final v in visits) v.id: _visitLabel(v),
        };
      });
    } on FirebaseUnavailableException {
      // Labels are a nicety; the list itself still loads from its stream.
    } catch (_) {
      // Same: never block the attachments list on the visit labels.
    }
  }

  String _visitLabel(Visit visit) {
    final title = visit.diagnosis.isNotEmpty
        ? visit.diagnosis
        : visit.complaint.isNotEmpty
            ? visit.complaint
            : 'استشارة';
    return '${visit.date} — $title';
  }

  Future<void> _open(Attachment attachment) async {
    if (attachment.downloadUrl.isEmpty) {
      if (mounted) {
        showErrorSnackBar(context, 'لا يوجد رابط تحميل لهذا الملف.');
      }
      return;
    }
    final uri = Uri.tryParse(attachment.downloadUrl);
    if (uri == null) {
      if (mounted) showErrorSnackBar(context, 'رابط الملف غير صالح.');
      return;
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      showErrorSnackBar(context, 'تعذّر فتح الملف.');
    }
  }

  Future<void> _confirmDelete(Attachment attachment) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'حذف المرفق',
      message:
          'سيتم حذف «${attachment.fileName}» نهائياً من التخزين ومن ملف المريض.',
      confirmLabel: 'حذف',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await _repository.delete(attachment.id);
      if (mounted) await showSuccessCheck(context, 'تم حذف المرفق.');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  /// Add flow: choose the source, pick the file, optionally link a visit,
  /// then upload with a real progress bar.
  Future<void> _add() async {
    final source = await showModalBottomSheet<_PickSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('صورة من المعرض'),
              onTap: () => Navigator.of(context).pop(_PickSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded),
              title: const Text('التقاط صورة بالكاميرا'),
              onTap: () => Navigator.of(context).pop(_PickSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.attach_file_rounded),
              title: const Text('ملف (PDF أو مستند...)'),
              onTap: () => Navigator.of(context).pop(_PickSource.file),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    String fileName;
    Uint8List bytes;
    try {
      switch (source) {
        case _PickSource.gallery:
        case _PickSource.camera:
          final picked = await ImagePicker().pickImage(
            source: source == _PickSource.gallery
                ? ImageSource.gallery
                : ImageSource.camera,
            imageQuality: 85,
          );
          if (picked == null) return;
          fileName = picked.name;
          bytes = await picked.readAsBytes();
        case _PickSource.file:
          final result = await FilePicker.platform.pickFiles(
            withData: true,
          );
          final file = result?.files.firstOrNull;
          if (file == null) return;
          final data = file.bytes;
          if (data == null) {
            if (mounted) {
              showErrorSnackBar(context, 'تعذّر قراءة الملف المختار.');
            }
            return;
          }
          fileName = file.name;
          bytes = data;
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, 'تعذّر اختيار الملف: $e');
      return;
    }

    if (bytes.length > maxAttachmentBytes) {
      if (mounted) {
        showErrorSnackBar(context, attachmentTooLargeMessage(bytes.length));
      }
      return;
    }

    // Link to a visit: fixed in the visit view; optional picker in the
    // patient view (loads the patient's visits first).
    String? visitId = widget.visitId;
    if (visitId == null && mounted) {
      final choice = await _pickVisit();
      if (!mounted) return;
      // Dismissed without choosing → abort the upload.
      if (choice == _cancelledVisitChoice) return;
      // '' means the user explicitly chose "no visit link".
      visitId = choice!.isEmpty ? null : choice;
    }

    await _upload(
      fileName: sanitizeFileName(fileName),
      bytes: bytes,
      visitId: visitId,
    );
  }

  /// Visit picker for the patient view. Returns the chosen visit id,
  /// `''` for "no visit link", or [_cancelledVisitChoice] when the dialog
  /// is dismissed without choosing.
  Future<String?> _pickVisit() async {
    List<Visit> visits = [];
    try {
      visits = await _visitsRepository.getByPatient(widget.patientId);
    } on FirebaseUnavailableException catch (e) {
      if (mounted) showErrorSnackBar(context, e);
      return _cancelledVisitChoice;
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
      return _cancelledVisitChoice;
    }
    if (!mounted) return _cancelledVisitChoice;
    final result = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('ربط الملف باستشارة (اختياري)'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.of(context).pop(''),
            child: const Text('بدون ربط باستشارة'),
          ),
          for (final visit in visits)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(visit.id),
              child: Text(_visitLabel(visit)),
            ),
        ],
      ),
    );
    return result ?? _cancelledVisitChoice;
  }

  Future<void> _upload({
    required String fileName,
    required Uint8List bytes,
    String? visitId,
  }) async {
    final progress = ValueNotifier<double>(0);
    if (!mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('جارٍ رفع الملف...'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(fileName),
              const SizedBox(height: 12),
              ValueListenableBuilder<double>(
                valueListenable: progress,
                builder: (context, value, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LinearProgressIndicator(value: value),
                    const SizedBox(height: 8),
                    Text('${(value * 100).round()}٪'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    try {
      await _repository.uploadFile(
        patientId: widget.patientId,
        visitId: visitId,
        fileName: fileName,
        mimeType: mimeTypeForFileName(fileName),
        bytes: bytes,
        onProgress: (value) => progress.value = value,
      );
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        await showSuccessCheck(context, 'تم رفع «$fileName» بنجاح.');
      }
    } on FirebaseUnavailableException catch (e) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        showErrorSnackBar(context, e);
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        showErrorSnackBar(context, 'تعذّر رفع الملف: $e');
      }
    } finally {
      progress.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'المرفقات',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            TextButton.icon(
              onPressed: _add,
              icon: const Icon(Icons.attach_file_rounded),
              label: const Text('إضافة مرفق'),
            ),
          ],
        ),
        StreamBuilder<List<Attachment>>(
          stream: _repository.watchByPatient(widget.patientId),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _SectionError(
                message: friendlyErrorMessage(snapshot.error!),
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            var attachments = snapshot.data ?? const <Attachment>[];
            if (widget.visitId != null) {
              attachments = attachments
                  .where((a) => a.visitId == widget.visitId)
                  .toList();
            }
            if (attachments.isEmpty) {
              return const _SectionEmpty(
                message: 'لا توجد مرفقات بعد.',
              );
            }
            return Column(
              children: attachments.map((attachment) {
                final isImage =
                    attachment.mimeType.startsWith('image/');
                final isPdf = attachment.mimeType == 'application/pdf';
                final date = attachment.createdAt.length >= 10
                    ? attachment.createdAt.substring(0, 10)
                    : attachment.createdAt;
                final visitLabel = attachment.visitId == null
                    ? null
                    : _visitLabels[attachment.visitId];
                return Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    leading: Icon(
                      isImage
                          ? Icons.image_rounded
                          : isPdf
                              ? Icons.picture_as_pdf_rounded
                              : Icons.insert_drive_file_rounded,
                    ),
                    title: Text(attachment.fileName),
                    subtitle: Text(
                      [
                        formatFileSize(attachment.sizeBytes),
                        if (date.isNotEmpty) date,
                        if (visitLabel != null) 'استشارة: $visitLabel',
                      ].join('  •  '),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_rounded),
                      tooltip: 'حذف',
                      onPressed: () => _confirmDelete(attachment),
                    ),
                    onTap: () => _open(attachment),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

const String _cancelledVisitChoice = '\u0000cancelled\u0000';

enum _PickSource { gallery, camera, file }

class _SectionEmpty extends StatelessWidget {
  const _SectionEmpty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(message, style: Theme.of(context).textTheme.bodyMedium),
    );
  }
}

class _SectionError extends StatelessWidget {
  const _SectionError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(message, style: TextStyle(color: Theme.of(context).colorScheme.error)),
    );
  }
}
