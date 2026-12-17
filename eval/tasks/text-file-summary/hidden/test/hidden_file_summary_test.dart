import 'package:dart_text/dart_text.dart';
import 'package:test/test.dart';

void main() {
  test('name and human-readable size', () {
    expect(fileSummary('report.pdf', 1536), 'report.pdf (1.5 KB)');
    expect(fileSummary('a.txt', 12), 'a.txt (12 B)');
    expect(fileSummary('movie.mp4', 3 * 1024 * 1024), 'movie.mp4 (3.0 MB)');
  });

  test('long names are truncated to 20 characters', () {
    expect(
      fileSummary('quarterly-financial-report-final.pdf', 2048),
      '${truncate('quarterly-financial-report-final.pdf', 20)} (2.0 KB)',
    );
  });
}
