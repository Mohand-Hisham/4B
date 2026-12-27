import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../application/driver_setup_controller.dart';
import '../application/photo_picker.dart';
import 'secure_screen.dart';
import 'setup_form.dart';
import 'setup_text.dart';

/// D09, D10 and D46: the photos and the date of one document.
class DocumentPage extends StatelessWidget {
  const DocumentPage({required this.kind, super.key});

  final DocumentKind kind;

  @override
  Widget build(BuildContext context) => SecureScreen(
    child: SetupLoaded(builder: (_, setup) => _DocumentForm(kind, setup)),
  );
}

/// One side of the document. [path] is set once it is on the server, so a
/// retry doesn't send it twice.
class _Photo {
  Uint8List? bytes;
  String? path;
}

class _DocumentForm extends ConsumerStatefulWidget {
  const _DocumentForm(this.kind, this.setup);

  final DocumentKind kind;
  final DriverSetup setup;

  @override
  ConsumerState<_DocumentForm> createState() => _DocumentFormState();
}

class _DocumentFormState extends ConsumerState<_DocumentForm> with SetupForm {
  /// As it was when the page opened. Sending changes the application.
  late final _document = widget.setup.document(widget.kind);
  late final _photos = [_Photo(), if (widget.kind.twoSides) _Photo()];
  DateTime? _date;
  var _loading = false;

  bool get _rejected => _document.state == DocumentState.rejected;
  bool get _complete =>
      _photos.every((photo) => photo.bytes != null) &&
      (_date != null || widget.kind.date == DocumentDate.none);

  @override
  void initState() {
    super.initState();
    unawaited(ref.read(photoPickerProvider).discardLost());
  }

  Future<void> _addPhoto(_Photo photo) async {
    final text = AppLocalizations.of(context);
    final fromCamera = await showChoiceSheet<bool>(
      context,
      title: widget.kind.title(text),
      children: [
        for (final (camera, icon, title) in [
          (true, LucideIcons.camera, text.photoFromCamera),
          (false, LucideIcons.image, text.photoFromGallery),
        ])
          Builder(
            builder: (context) => ListRow(
              icon: icon,
              title: title,
              onTap: () => Navigator.of(context).pop(camera),
              inCard: false,
            ),
          ),
      ],
    );
    if (fromCamera == null || !mounted) return;
    setState(() {
      _loading = true;
      error = null;
    });
    Uint8List? bytes;
    String? problem;
    try {
      bytes = await ref.read(photoPickerProvider).pick(fromCamera: fromCamera);
    } on PhotoFailure catch (failure) {
      problem = switch (failure) {
        PhotoFailure.camera => text.photoCameraOff,
        PhotoFailure.unreadable => text.photoUnreadable,
      };
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      error = problem;
      if (bytes != null) {
        photo
          ..bytes = bytes
          ..path = null;
      }
    });
  }

  Future<void> _chooseDate() async {
    final today = widget.setup.today;
    final day = switch (widget.kind.date) {
      DocumentDate.issued => await chooseDay(
        current: _date,
        start: today,
        first: monthsBefore(today, widget.setup.criminalRecordMonths),
        last: today,
      ),
      _ => await chooseDay(
        current: _date,
        first: today,
        last: DateTime.utc(today.year + 15, today.month, today.day),
      ),
    };
    if (day == null || day == _date || !mounted) return;
    setState(() {
      _date = day;
      // The server may have saved the old date with these files, although the
      // answer got lost. It takes each file once, so they are sent again.
      for (final photo in _photos) {
        photo.path = null;
      }
    });
  }

  Future<void> _submit() async {
    final repository = ref.read(driverRepositoryProvider);
    final controller = ref.read(driverSetupProvider.notifier);
    final saved = await send(widget.setup, () async {
      try {
        for (final photo in _photos) {
          photo.path ??= await repository.uploadPhoto(
            widget.kind,
            photo.bytes!,
          );
        }
      } on DriverFailure catch (failure) {
        await controller.explain(failure);
        rethrow;
      }
      try {
        await controller.saveDocument(
          kind: widget.kind,
          frontPath: _photos.first.path!,
          backPath: widget.kind.twoSides ? _photos.last.path : null,
          date: _date,
        );
      } on DriverFailure catch (failure) {
        if (failure == DriverFailure.fileMissing) {
          for (final photo in _photos) {
            photo
              ..bytes = null
              ..path = null;
          }
        }
        rethrow;
      }
    });
    if (saved && mounted) leave();
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final kind = widget.kind;
    final date = _date;
    final waiting = busy || _loading;

    Widget box(_Photo photo, String title, String added) => Padding(
      padding: const EdgeInsets.only(bottom: FourBSpacing.s16),
      child: PhotoBox(
        title: photo.bytes == null ? title : added,
        hint: photo.bytes != null
            ? text.photoHintChange
            : _rejected
            ? text.photoHintRejected
            : text.photoHint,
        added: photo.bytes != null,
        onTap: waiting ? null : () => _addPhoto(photo),
      ),
    );

    return page(
      title: kind.title(text),
      submitLabel: _rejected ? text.sendAgain : text.saveDocument,
      onSubmit: _complete && !_loading ? _submit : null,
      children: [
        if (_rejected) ...[
          Notice(
            text.rejectedBecause(_document.rejectReason ?? ''),
            tone: Tone.danger,
          ),
          const SizedBox(height: FourBSpacing.s16),
        ],
        if (kind.twoSides) ...[
          box(_photos.first, text.frontSide, text.frontSideAdded),
          box(_photos.last, text.backSide, text.backSideAdded),
        ] else
          box(
            _photos.first,
            _rejected
                ? text.newPhoto
                : kind == DocumentKind.criminalRecord
                ? text.certificatePhoto
                : text.faceAndShoulders,
            text.photoAdded,
          ),
        if (_loading)
          Padding(
            padding: const EdgeInsets.only(bottom: FourBSpacing.s16),
            child: LinearProgressIndicator(semanticsLabel: text.photoPreparing),
          ),
        if (kind.date != DocumentDate.none) ...[
          PickerField(
            label: kind.date == DocumentDate.issued
                ? text.issueDateLabel
                : text.expiryDateLabel,
            icon: LucideIcons.calendar,
            placeholder: text.chooseDate,
            value: date == null ? null : dayText(context, date),
            helper: kind.date == DocumentDate.issued
                ? text.issueDateHelper(widget.setup.criminalRecordMonths)
                : null,
            onTap: waiting ? null : _chooseDate,
          ),
          const SizedBox(height: FourBSpacing.s16),
        ],
        Notice(
          kind == DocumentKind.photo
              ? text.photoPrivate
              : text.documentsPrivate,
          tone: Tone.info,
          icon: LucideIcons.shieldCheck,
        ),
      ],
    );
  }
}
