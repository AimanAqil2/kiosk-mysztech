# Retail clothing sample assets

Two AI-generated demo product photos, created with the built-in image-generation tool on 1 December 2026. They do not represent manufacturer products, registered GTINs, stock availability or real payments.

- `assets/images/retail-demo-hoodie.png`: stone hoodie, demo SKU `10001001`, size M, RM 79.00.
- `assets/images/retail-demo-jeans.png`: mid-blue straight-leg jeans, demo SKU `10002001`, size 32, RM 99.00.

The samples are session-only. Operator catalog records and their image/barcode assignments are not overwritten. Photos appear in sample labels, scan basket and review.

## Final prompts

Hoodie:

> Use case: product-mockup. Asset type: square product photo for a self-service clothing checkout kiosk. Photorealistic premium studio ecommerce photograph of one stone-beige heavyweight cotton pullover hoodie, front view, hood and drawstrings visible, relaxed fit, kangaroo pocket, sleeves arranged naturally, full garment entirely visible with generous margins. Clean warm ivory seamless backdrop, soft directional studio lighting and subtle natural shadow, crisp woven cotton texture. No person, mannequin, hanger, props, text, logos, watermarks or barcode. Square 1024x1024 composition, polished and realistic.

Jeans:

> Use case: product-mockup. Asset type: square product photo for a self-service clothing checkout kiosk. Photorealistic premium studio ecommerce photograph of one pair of mid-blue straight-leg denim jeans, front view laid flat, full waistband through both hems entirely visible with generous margins, natural slight folds, five-pocket construction, realistic indigo denim weave and stitching. Clean warm ivory seamless backdrop, soft directional studio lighting and subtle natural shadow. No person, mannequin, hanger, props, text, logos, watermarks or barcode. Square 1024x1024 composition, polished and realistic.

## Barcode assets are deterministic, not AI-generated

Code 128 labels use [barcode](https://pub.dev/packages/barcode) and the app displays them with [barcode_widget](https://pub.dev/packages/barcode_widget). Print-ready files live in `demo-labels/index.html`, `demo-labels/hoodie.svg`, and `demo-labels/jeans.svg`. Run `dart run tool/generate_retail_labels.dart` from `kiosk/` to regenerate them after changing sample data.

The labels include white quiet zones. Tests independently decode the actual SVG bar paths at three raster scales using the test-only [ZXing Dart decoder](https://pub.dev/packages/zxing_lib). This validates the encoded payload/checksum; it does not certify a particular physical scanner or printer. Print at 100% scale and configure the scanner's suffix as Enter or Tab. Some scanners cannot scan displays.

A print-ready browser export is also provided at `demo-labels/retail-sample-barcodes.pdf`. Regenerate that PDF from the HTML sheet after changing the sample data; the Dart tool regenerates HTML and SVG only.
