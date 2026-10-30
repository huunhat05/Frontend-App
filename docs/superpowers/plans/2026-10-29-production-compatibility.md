# Production compatibility implementation plan

Goal: fix the reviewed FE/BE defects while existing released apps and sessions continue working.

Approved constraints: edit the existing checkouts directly; no branch/worktree, deployment, push, forced upgrade, data reset, application ID/signing identity change, or token key migration. Keep existing API requests/responses compatible. Existing clients may omit the new optional Idempotency-Key header.

## Tasks and ownership

- [ ] BE auth worker: make Redis token rotation/revocation atomic, accept current Redis keys/tokens, revoke families using rotated tokens, maintain account indexes without lost updates. Add regression tests for token replay, logout after rotation, and concurrency. Own auth token service, Redis helpers and their tests.
- [ ] BE nutrition worker: optional Idempotency-Key for POST /meals, scoped to account, payload mismatch rejected, simultaneous duplicates serialized, successful response replayed, failed writes safely retryable. Use an additive database migration. Own meal idempotency controller/service/entity/repository/migration and tests; do not touch Redis/auth files. Header omitted preserves existing behavior.
- [ ] FE session worker: bounded retry, shared refresh, session generation and serialized storage mutations preventing stale refresh write/logout/retry. Preserve current storage keys and sessions. Own api_client.dart, token_storage.dart, auth_repository.dart, auth_provider.dart and refresh/session tests. Coordinate checkout clearing API with root.
- [ ] Root FE: checkout account isolation and server validation of legacy restores, propagate/reconcile cancellation response, meal save orchestration with stable per-operation idempotency keys, cache invalidation/day rollover, resource cleanup, analyze/test fixes, release signing guard and compatible version bump. Own remaining FE files.
- [ ] Verify targeted regression tests, full Flutter analyze/test and backend tests/package; inspect diffs with independent reviewers and address important findings.
- [ ] Document backend-first rollout, additive migration, legacy session preservation, mixed-version backend caveat and rollback boundaries.

## Interface agreement

POST /api/v1/meals accepts optional Idempotency-Key (1..128 ASCII safe characters). Reusing account+key+same request returns the original MealResponse; changed payload is rejected with HTTP 409. FE generates a random operation key once and retains it for retry of unchanged inputs. Existing request bodies and response envelopes stay unchanged.

PendingCheckoutStore will accept an optional account identifier on save/load; unowned legacy checkout must be verified with GET /billing/checkout/{id} before display. Logout clears saved checkout.

## Verification focus

1. Old refresh token keys and omitted headers remain accepted.
2. Refresh response after logout/account switch cannot write or clear the new session.
3. Successful POST followed by failed GET cannot expose Save for another POST.
4. Checkout ownership/cancellation terminal status follows server truth.
5. No production deployment is performed by this task.

## Progress

- Baseline: FE analyzer previously reports two fake SubscriptionRepository classes missing getPlans; included in scope. Both repositories initially clean, FE main and BE master. User explicitly chose direct edits.
- User steering: skip test execution now. Do not run further Flutter/Maven tests, analyzer or builds; perform static review and report runtime verification outstanding. Baseline Flutter test process completed before this steering (49 passed, two compilation failures in the known fake repositories); not a verification of the edits.
- BE auth source implemented with unchanged Redis formats and atomic transitions; rotated-token logout revokes the family. Existing fake and regression sources updated without execution.
- BE meal source implemented with optional header, account-scoped transaction lock/replay, additive V21 and transaction-aware R2 cleanup.
- FE source implemented: bounded/shared refresh, serialized storage and session guards, checkout owner validation/cancellation reconciliation, stable meal operation keys, commit/read separation, cache/day rollover, signing/backup configuration and version 1.0.1+2.
- Independent final static review found no confirmed high-severity blocker. git diff --check passed in both repositories. Runtime verification deliberately deferred. No branch, commit, push, production migration or deployment performed.
