import 'dart:convert';
import 'dart:isolate';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import '../domain/data_models.dart';
import 'csv_tsv_parser.dart';

/// Delegado de autenticación y acceso directo a Google Sheets mediante OAuth y Sheets API v4.
///
/// QUÉ HACE:
/// - Obtiene encabezados Bearer para hojas de cálculo de Google.
/// - Permite descargar y parsear hojas de cálculo privadas a las que el usuario tiene acceso.
/// - Permite actualizar celdas directamente mediante Google Sheets API v4 sin depender de Apps Script.
class GoogleSheetsAuthDelegate {
  static const List<String> sheetsScopes = [
    'https://www.googleapis.com/auth/spreadsheets.readonly',
    'https://www.googleapis.com/auth/spreadsheets',
    'https://www.googleapis.com/auth/drive.readonly',
  ];

  final http.Client? _client;

  const GoogleSheetsAuthDelegate({http.Client? client})
      : _client = client;

  http.Client get _effectiveClient => _client ?? http.Client();

  /// Obtiene los encabezados de autorización Bearer de Google para Sheets.
  Future<Map<String, String>?> getAuthHeaders({
    bool promptIfNecessary = true,
  }) async {
    try {
      final authClient = GoogleSignIn.instance.authorizationClient;
      return await authClient.authorizationHeaders(
        sheetsScopes,
        promptIfNecessary: promptIfNecessary,
      );
    } catch (_) {
      return null;
    }
  }

  /// Descarga una hoja privada usando exportación autenticada o Google Sheets API v4.
  Future<DataTable?> fetchPrivateSheet({
    required String url,
    required String sheetId,
    String? gid,
    required String tableName,
    bool promptIfNecessary = true,
  }) async {
    final headers = await getAuthHeaders(promptIfNecessary: promptIfNecessary);
    if (headers == null || headers.isEmpty) return null;

    // 1. Intento por export CSV con Authorization Bearer
    try {
      final exportUri = Uri.https(
        'docs.google.com',
        '/spreadsheets/d/$sheetId/export',
        {'format': 'csv', if (gid != null) 'gid': gid},
      );
      final response = await _effectiveClient
          .get(exportUri, headers: headers)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final content = utf8.decode(response.bodyBytes);
        if (!content.trimLeft().startsWith('<')) {
          final table = await Isolate.run(
            () => CsvTsvParser.parse(
              name: tableName,
              rawContent: content,
              explicitDelimiter: ',',
            ),
          );
          return table.copyWith(sourceUrl: url);
        }
      }
    } catch (_) {}

    // 2. Intento por Sheets API v4 (valores de rango A1:ZZ5000)
    try {
      final apiUri = Uri.parse(
        'https://sheets.googleapis.com/v4/spreadsheets/$sheetId/values/A1:ZZ5000',
      );
      final response = await _effectiveClient
          .get(apiUri, headers: headers)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final rawRows = data['values'];
        if (rawRows is List && rawRows.isNotEmpty && rawRows.first is List) {
          final header = rawRows.first as List;
          final columns = header.map((v) => v?.toString() ?? '').toList();
          final rows = <List<dynamic>>[];
          for (final candidate in rawRows.skip(1)) {
            if (candidate is! List) continue;
            rows.add(
              List<dynamic>.generate(
                columns.length,
                (i) => i < candidate.length ? candidate[i] : null,
                growable: false,
              ),
            );
          }
          return DataTable(
            name: tableName,
            columns: columns,
            rows: rows,
            sourceUrl: url,
          );
        }
      }
    } catch (_) {}

    return null;
  }

  /// Actualiza una celda en Google Sheets API v4 directamente.
  Future<bool> pushCellUpdate({
    required String sheetId,
    required int row,
    required int col,
    required dynamic value,
  }) async {
    final headers = await getAuthHeaders(promptIfNecessary: false);
    if (headers == null || headers.isEmpty) return false;

    try {
      final a1Col = _toA1Column(col);
      final a1Range = '$a1Col${row + 1}';
      final uri = Uri.parse(
        'https://sheets.googleapis.com/v4/spreadsheets/$sheetId/values/$a1Range?valueInputOption=USER_ENTERED',
      );
      final response = await _effectiveClient.put(
        uri,
        headers: {
          ...headers,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'range': a1Range,
          'majorDimension': 'ROWS',
          'values': [
            [value],
          ],
        }),
      );
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  String _toA1Column(int index) {
    var temp = index;
    var colName = '';
    while (temp >= 0) {
      colName = String.fromCharCode((temp % 26) + 65) + colName;
      temp = (temp ~/ 26) - 1;
    }
    return colName;
  }
}
