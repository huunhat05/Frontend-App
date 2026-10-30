# Compatible production update

This change is source-only. Nothing has been deployed. Test/build execution was
explicitly deferred by the owner; static review is not release verification.

## Contract

- Existing API URLs, JSON bodies and response envelopes remain supported.
- POST /api/v1/meals accepts an optional Idempotency-Key header. Old apps may omit
  it. The new app retains a random key when retrying unchanged input after a lost
  response. Changing input starts a new operation. Keys are scoped by account.
- Existing secure storage keys, Android application ID and signing key are kept.
- Pending checkout records keep their existing local key. Records from older apps
  without an owner are checked against the authenticated backend before showing QR.
- Normal app updates retain local data; Android cloud/device backup is disabled
  because device-bound token encryption keys cannot be restored on another device.
- App version is 1.0.2+3. Before publishing, ensure build 3 is greater than the
  highest versionCode already distributed; increase it if a higher build exists.

## Release order

1. Back up the database and retain the current backend artifact/configuration.
2. Deploy the backend with its additive meal-idempotency migration. Do not delete
   Redis keys, rotate JWT secrets, change token prefixes or force logout.
3. Token transitions are atomic only when every backend instance uses the new
   implementation. Do not leave old and new instances serving auth in parallel;
   drain old requests before switching auth traffic to the new deployment.
4. Verify the currently published app can refresh an existing session, save food,
   and complete/cancel checkout. Verify the new app's retry/session edge cases.
5. Build/sign the new Android app using the same production key and application ID.
   The release build intentionally fails instead of falling back to a debug key.
6. Publish the app as an optional update. Keep old API behavior available; do not
   enable force-update for this release.

## Rollback

Do not drop the additive idempotency table on application rollback. Rolling the
backend back removes deduplication for new-app retries, so prefer a forward fix.
Already issued tokens retain their existing format. Older apps remain usable but
still have their original client-side retry/UI defects until updated.

## Outstanding verification

Flutter analyze/test, backend tests, real PostgreSQL/Redis concurrency checks,
release signing/install-over-existing-app, camera and payment device flows have
not been run for the final changes, per the owner's request.
