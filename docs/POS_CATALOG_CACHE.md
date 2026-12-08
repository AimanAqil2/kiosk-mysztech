# POS catalogue repository and SQLite cache

This is an **unconnected integration foundation**, not a live POS integration. The existing app still uses its saved/demo catalogue and demo checkout. No request or SQLite database is created automatically. An authenticated caller must explicitly open the cache and call the repository.

## Components

- `PosCatalogRepository` requests the documented read-only `/v2/.../list` catalogue resources using an injected HTTP client and injected authentication-header provider. The configured base URI is HTTPS and should include the API prefix, such as `https://example.invalid/api`.
- `SqlitePosCatalogCache.open()` opens app-private `kiosk_pos_catalog.db` when called. A successful complete refresh stores a filtered JSON snapshot in the SQLite `catalog_snapshots` table in one transaction. The snapshot retains a fetch time and an opaque, non-secret caller-provided scope.
- `readCached()` explicitly reads the last snapshot for that scope. Failures are not silently hidden and do not replace a previous snapshot. The caller must decide if cached data is acceptable, disclose its age, and prevent unsafe checkout.
- Only scalar fields needed for potential catalogue mapping are retained. Tokens, item costs, staff and customer details, nested unknown structures, and signed image URLs with query strings are not persisted. Authentication headers are provided at runtime, not saved in SQLite.

## Important limitations to resolve with the POS developer

1. Authentication, token storage/refresh, permissions, outlet selection and how scope is derived are not yet confirmed. The cache scope is only a namespace: it is **not** access control or server-side outlet filtering. Do not use real data until the backend enforces appropriate tenant/outlet access and scope is bound to the authenticated identity.
2. The supplied OpenAPI does not specify the request parameter for pagination. If the response says there is more than one page, refresh deliberately fails and preserves the old cache. Confirm pagination before enabling multi-page sync. Missing or malformed pagination also fails.
3. The repository currently refreshes all declared resources as one unit. An unsupported, unauthorized, malformed or unavailable resource fails the refresh. Confirm which resources the kiosk is permitted to fetch and how partial/empty results should work.
4. Mapping of item/variant relationships, modifiers, prices, taxes, images and outlet availability to the customer UI is **not implemented**. Some relationships are nested or encoded in fields whose format is unconfirmed, and are intentionally not cached. No assumption is made about monetary units or tax calculation.
5. Do not use cached prices or stock to claim that a real order is valid. Real checkout requires backend validation, order submission, safe retries and a verified payment flow, none of which are implemented here.
6. No credentials are bundled and no real API call has been tested. Avoid putting tokens in source code, logs, scope strings, SQLite or chat. The current local staff PIN is separate from POS authentication.
7. Android and iOS use the `sqflite` platform plugin. Desktop or web require their own supported SQLite factory and setup. The test suite uses an in-memory SQLite FFI database.

Tests: `flutter test test/data/pos_catalog_repository_test.dart`.
