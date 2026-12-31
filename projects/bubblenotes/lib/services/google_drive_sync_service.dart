import 'dart:convert';

import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

import '../models/note_document.dart';
import 'note_storage.dart';

class DriveSyncResult {
  final bool success;
  final String message;
  final bool quotaExceeded;

  const DriveSyncResult({
    required this.success,
    required this.message,
    this.quotaExceeded = false,
  });
}

class DriveBnoteEntry {
  final String fileId;
  final String name;
  final DateTime? modifiedTime;
  final int? sizeBytes;
  final String? bubbleNotesDocId;

  const DriveBnoteEntry({
    required this.fileId,
    required this.name,
    this.modifiedTime,
    this.sizeBytes,
    this.bubbleNotesDocId,
  });

  String get displayTitle => name.toLowerCase().endsWith('.bnote')
      ? name.substring(0, name.length - 6)
      : name;
}

class GoogleDriveSyncService {
  static const _appFolderName = 'Bubble Notes';
  static const _mimeType = 'application/json';
  static const _scopes = <String>[drive.DriveApi.driveFileScope];

  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  GoogleSignInAccount? _currentUser;
  GoogleSignInClientAuthorization? _authorization;
  http.Client? _httpClient;

  GoogleSignInAccount? get currentUser => _currentUser;

  Future<void> initialize() async {
    try {
      await _googleSignIn.initialize();
      _currentUser = await _googleSignIn.attemptLightweightAuthentication();
      if (_currentUser != null) {
        _authorization = await _googleSignIn.authorizationClient
            .authorizeScopes(_scopes);
      }
    } catch (_) {
      _currentUser = null;
      _authorization = null;
    }
  }

  Future<GoogleSignInAccount?> signIn() async {
    _closeClient();
    final account = await _googleSignIn.authenticate(scopeHint: _scopes);
    _currentUser = account;
    _authorization = await account.authorizationClient.authorizeScopes(_scopes);
    return account;
  }

  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
    } finally {
      _currentUser = null;
      _authorization = null;
      _closeClient();
    }
  }

  Future<http.Client?> _client() async {
    var authz = _authorization;
    authz ??= await _googleSignIn.authorizationClient.authorizationForScopes(
      _scopes,
    );
    if (authz == null) return null;
    _authorization = authz;
    return _httpClient ??= authz.authClient(scopes: _scopes);
  }

  void _closeClient() {
    _httpClient?.close();
    _httpClient = null;
  }

  void dispose() {
    _closeClient();
    _authorization = null;
    _currentUser = null;
  }

  Future<drive.DriveApi?> _api() async {
    final client = await _client();
    if (client == null) return null;
    return drive.DriveApi(client);
  }

  Future<String?> _findVisibleFolder(drive.DriveApi api) async {
    final existing = await api.files.list(
      spaces: 'drive',
      q: "name = '$_appFolderName' and mimeType = 'application/vnd.google-apps.folder' and 'root' in parents and trashed = false",
      $fields: 'files(id, name)',
    );
    if (existing.files != null && existing.files!.isNotEmpty) {
      return existing.files!.first.id;
    }
    return null;
  }

  Future<String?> _ensureVisibleFolder(drive.DriveApi api) async {
    final existingId = await _findVisibleFolder(api);
    if (existingId != null) return existingId;

    final created = await api.files.create(
      drive.File(
        name: _appFolderName,
        mimeType: 'application/vnd.google-apps.folder',
        parents: ['root'],
      ),
      $fields: 'id',
    );
    return created.id;
  }

  String _bnoteFileName(NoteDocument doc) {
    final safe = doc.titolo.trim().replaceAll(RegExp(r'[^\w\s-]'), '_');
    final base = safe.isEmpty ? 'Senza_titolo' : safe;
    return '$base.bnote';
  }

  Future<List<DriveBnoteEntry>> listBnoteFiles() async {
    final api = await _api();
    if (api == null) return const [];

    final res = await api.files.list(
      spaces: 'drive',
      q: "name contains '.bnote' and trashed = false",
      orderBy: 'modifiedTime desc',
      $fields: 'files(id, name, modifiedTime, size, appProperties)',
    );

    final files = res.files ?? const <drive.File>[];
    return files
        .where(
          (f) =>
              f.id != null && (f.name ?? '').toLowerCase().endsWith('.bnote'),
        )
        .map(
          (f) => DriveBnoteEntry(
            fileId: f.id!,
            name: f.name ?? 'Senza_titolo.bnote',
            modifiedTime: f.modifiedTime,
            sizeBytes: int.tryParse(f.size ?? ''),
            bubbleNotesDocId: f.appProperties?['bubbleNotesId'],
          ),
        )
        .toList();
  }

  Future<NoteDocument?> downloadBnoteFile(DriveBnoteEntry entry) async {
    final api = await _api();
    if (api == null) return null;

    final response = await api.files.get(
      entry.fileId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    );
    if (response is! drive.Media) return null;
    final media = response;
    final bytes = await media.stream.fold<List<int>>(
      <int>[],
      (a, b) => a..addAll(b),
    );
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic>) return null;
      final doc = await NoteStorage.fromPortableJson(decoded);
      doc.driveFileId = entry.fileId;
      return doc;
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<DriveSyncResult> uploadDocument(NoteDocument doc) async {
    final api = await _api();
    if (api == null) {
      return const DriveSyncResult(
        success: false,
        message: 'Accesso Google non disponibile',
      );
    }
    try {
      final folderId = await _ensureVisibleFolder(api);
      final fileName = _bnoteFileName(doc);
      final payload = utf8.encode(
        jsonEncode(await NoteStorage.toPortableJson(doc)),
      );

      String? targetFileId = doc.driveFileId;
      if (targetFileId == null) {
        final byProp = await api.files.list(
          spaces: 'drive',
          q: "appProperties has { key='bubbleNotesId' and value='${doc.id}' } and trashed = false",
          $fields: 'files(id)',
        );
        if (byProp.files != null && byProp.files!.isNotEmpty) {
          targetFileId = byProp.files!.first.id;
        }
      }

      if (targetFileId != null) {
        final updateMetadata = drive.File(
          name: fileName,
          mimeType: _mimeType,
          appProperties: {'bubbleNotesId': doc.id},
        );
        final updated = await api.files.update(
          updateMetadata,
          targetFileId,
          uploadMedia: drive.Media(
            Stream<List<int>>.value(payload),
            payload.length,
          ),
          $fields: 'id',
        );
        doc.driveFileId = updated.id ?? targetFileId;
      } else {
        final createMetadata = drive.File(
          name: fileName,
          mimeType: _mimeType,
          parents: folderId == null ? ['root'] : [folderId],
          appProperties: {'bubbleNotesId': doc.id},
        );
        final created = await api.files.create(
          createMetadata,
          uploadMedia: drive.Media(
            Stream<List<int>>.value(payload),
            payload.length,
          ),
          $fields: 'id',
        );
        doc.driveFileId = created.id;
      }

      return const DriveSyncResult(
        success: true,
        message: 'File .bnote salvato su Drive',
      );
    } on drive.DetailedApiRequestError catch (e) {
      if (e.status == 404 && doc.driveFileId != null) {
        // il file su Drive e' stato rimosso
        doc.driveFileId = null;
        return uploadDocument(doc);
      }
      final quota = e.status == 403 || e.status == 429;
      return DriveSyncResult(
        success: false,
        message: quota
            ? 'Google Drive pieno o quota superata'
            : 'Errore Drive: ${e.message}',
        quotaExceeded: quota,
      );
    } catch (e) {
      return DriveSyncResult(success: false, message: 'Errore Drive: $e');
    }
  }

  Future<DriveSyncResult> uploadDocuments(List<NoteDocument> documents) async {
    final api = await _api();
    if (api == null) {
      return const DriveSyncResult(
        success: false,
        message: 'Accesso Google non disponibile',
      );
    }
    for (final doc in documents) {
      final res = await uploadDocument(doc);
      if (!res.success) return res;
    }
    return const DriveSyncResult(
      success: true,
      message: 'Sincronizzazione .bnote completata',
    );
  }

  Future<List<NoteDocument>> downloadDocuments() async {
    final entries = await listBnoteFiles();
    final docs = <NoteDocument>[];
    for (final entry in entries) {
      try {
        final doc = await downloadBnoteFile(entry);
        if (doc != null) docs.add(doc);
      } on FormatException {
        continue;
      } on TypeError {
        continue;
      }
    }
    return docs;
  }
}
