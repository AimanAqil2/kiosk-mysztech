import 'dart:io';

import 'package:kiosk/domain/models/retail_demo_items.dart';
import 'package:kiosk/domain/services/retail_sample_label_export.dart';

Future<void> main(List<String> arguments) async {
  if (arguments.isNotEmpty) {
    final help = arguments.length == 1 && arguments.single == '--help';
    (help ? stdout : stderr).writeln(
      'Run from kiosk/: dart run tool/generate_retail_labels.dart\n'
      'Regenerates demo-labels/index.html, hoodie.svg and jeans.svg.',
    );
    if (!help) exitCode = 64;
    return;
  }
  if (!File('pubspec.yaml').existsSync()) {
    stderr.writeln('Run this tool from the kiosk/ Flutter project.');
    exitCode = 64;
    return;
  }
  await Directory('demo-labels').create(recursive: true);
  await File(
    'demo-labels/hoodie.svg',
  ).writeAsString(RetailSampleLabelExport.svg(retailDemoItems[0]));
  await File(
    'demo-labels/jeans.svg',
  ).writeAsString(RetailSampleLabelExport.svg(retailDemoItems[1]));
  await File(
    'demo-labels/index.html',
  ).writeAsString(RetailSampleLabelExport.html);
  stdout.writeln('Ready: demo-labels/index.html (print at 100% scale).');
}
