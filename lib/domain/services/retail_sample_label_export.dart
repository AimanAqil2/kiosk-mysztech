import 'dart:convert';

import 'package:barcode/barcode.dart';

import '../models/retail_demo_items.dart';
import '../models/universal_kiosk_models.dart';

abstract final class RetailSampleLabelExport {
  static String svg(UniversalProduct item) {
    final barcode = Barcode.code128();
    barcode.verify(item.barcode!);
    final bars = barcode.toSvg(
      item.barcode!,
      width: 400,
      height: 100,
      fontFamily: 'Arial',
      fontHeight: 20,
      fullSvg: false,
    );
    // The generous white margins are quiet zones, not decorative padding.
    // Keep them on every exported label so scanners can locate the bars.
    return '<svg xmlns="http://www.w3.org/2000/svg" width="540" height="140" viewBox="0 0 540 140">'
        '<rect width="540" height="140" fill="white"/>'
        '<g transform="translate(70 20)">$bars</g></svg>';
  }

  static String get html {
    const escape = HtmlEscape();
    final cards = retailDemoItems
        .map(
          (item) =>
              '''
<article>
  <img class="product" src="../${item.imageAsset}" alt="${escape.convert(item.name)}">
  <div class="details"><span class="tag">MYSZTECH · SAMPLE SKU</span>
    <h2>${escape.convert(item.name)}</h2>
    <p>${escape.convert(item.description)}</p>
    <strong>RM ${(item.priceMinor / 100).toStringAsFixed(2)}</strong>
  </div>
  <div class="barcode">${svg(item)}</div>
  <p class="caption">Code 128 · ${item.barcode} · Scan once per item</p>
</article>''',
        )
        .join('\n');
    return '''<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>MYSZTECH clothing sample barcode labels</title>
<style>
*{box-sizing:border-box}body{margin:0;background:#faf8f5;color:#24201e;font:16px/1.5 Arial,sans-serif}
main{max-width:900px;margin:40px auto;padding:24px}h1{font-size:32px;line-height:1.15;letter-spacing:-1px}
.tag{font-size:11px;font-weight:700;letter-spacing:1.4px;color:#9f2f0f}header p{color:#625c56;max-width:720px}
article{display:grid;grid-template-columns:140px 1fr;gap:12px 24px;align-items:center;background:white;border:1px solid #e7e1da;border-radius:20px;padding:24px;margin:24px 0;break-inside:avoid}
.product{width:140px;height:155px;object-fit:contain;background:#f3eee6;border-radius:12px}h2{font-size:23px;margin:8px 0}p{margin:8px 0}strong{color:#9f2f0f;font-size:20px}
.barcode{grid-column:1/-1;max-width:540px;width:100%;justify-self:center;background:white}.barcode svg{width:100%;height:auto;display:block}
.caption{grid-column:1/-1;text-align:center;font-size:13px;color:#625c56}.note{font-size:13px;color:#625c56}
@media(max-width:480px){main{padding:16px;margin:0}article{grid-template-columns:90px 1fr;padding:16px;gap:12px}.product{width:90px;height:110px}h2{font-size:19px}}
@page{size:A4;margin:15mm}@media print{body{background:white}main{padding:0;margin:0;max-width:none}h1{font-size:24px}article{box-shadow:none;padding:16px;margin:16px 0;border-radius:0}.barcode{width:135mm;max-width:100%}.note{font-size:11px}}
</style></head><body><main>
<header><span class="tag">MYSZTECH SELF-CHECKOUT</span><h1>Your first scan starts here.</h1>
<p>In Retail, open <b>Sample barcodes → Start sample checkout</b>, then scan these labels with your USB/Bluetooth keyboard-style scanner. Set the scanner suffix to <b>Enter</b> or <b>Tab</b>.</p>
<p>Print this page at <b>100% scale</b> using your browser, or display it on another device. Leave the white borders around each barcode. Some scanners cannot read screens; use the printed sheet if needed.</p></header>
$cards
<p class="note">Internal demo SKUs, not registered manufacturer GTINs. Each code identifies the size and colour shown. Prices and checkout are simulated. Optional paper bag: RM 0.50. No payment or stock update occurs. Saved store products and staff credentials are unchanged.</p>
</main></body></html>''';
  }
}
