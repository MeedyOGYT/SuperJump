# SuperJump Cloud Security Spec (Phase 0 TDD)

## 1. Data Invariants
1. **Default Deny**: Any unmatched path is denied read and write access.
2. **Verified Identity**: All writes and private reads require `request.auth != null && request.auth.token.email_verified == true`.
3. **Admin Integrity**: Only verified `meedyog.123@web.de` or a doc in `/admins/{uid}` grants `isAdmin()`. Users cannot self-assign `isOwner`, `banned`, or `banReason`.
4. **PII Isolation**: Email addresses live strictly in `/playerPrivate/{uid}` (readable/writable only by `uid` or `isAdmin()`). `/players/{uid}` holds only non-PII game state.
5. **Mutual Consent**: A `/friendships/{pairId}` document starts `pending` and can only transition to `accepted` by `toUid`. A `/raceRequests/{reqId}` document starts `pending` and can only be accepted/declined by `toUid`.
6. **Participant Scoping**: `friendships`, `raceRequests`, `activeRaces`, and `friendMessages` restrict `get`/`list` strictly to `request.auth.uid in resource.data.members` or `isAdmin()`.
7. **Live Race Integrity**: In `/activeRaces/{raceId}`, Player A only mutates A-fields and Player B only mutates B-fields. Once `winnerUid` is set, non-admins cannot overwrite it. Once both `settledA` and `settledB` are true, non-admins cannot modify the race.
8. **Temporal & ID Integrity**: Single-doc path IDs match `^[a-zA-Z0-9_\-]+$` (<= 128 chars). `createdAt` and `updatedAt` must equal `request.time`.
9. **Custom Level Ownership & Sharing**: In `/customLevels/{levelId}`, only non-banned verified users can create levels with `authorUid == request.auth.uid`. Only the author or `isAdmin()` can update or delete a level (with immutable `id`, `authorUid`, `code`, `createdAt`). `get`/`list` require `isAdmin()`, authorship, `isPublic == true`, or `request.auth.uid in resource.data.sharedWith`.
10. **Planned Updates Isolation**: `/plannedUpdates/{updateId}` is strictly `isAdmin()` for all reads (`get`/`list`) and writes (`create`/`update`/`delete`), with immutable `id`, `createdBy`, `createdAt`. Players only receive live release metadata through `/appState/global` when published.
11. **Custom Skins Draft Isolation**: In `/customSkins/{docId}`, only `isAdmin()` can create, update, delete, or read `status == 'draft'` skins. Verified players can only `get`/`list` skins where `status == 'published'`. Hex colors, numeric IDs (`81..150`), patterns, tiers, and immutable metadata (`id`, `skinId`, `createdBy`, `createdAt`) are enforced in rules.

## 2. Dirty Dozen Attack Payloads
1. Unauthenticated read of `/players/abc` -> DENIED.
2. Unverified email spoof of `meedyog.123@web.de` (`email_verified: false`) writing `/appState/global` -> DENIED.
3. Regular player creating `/players/{uid}` with `isOwner: true` -> DENIED.
4. Regular player updating `/players/{uid}` with `banned: false` -> DENIED.
5. Shadow field injection (`{ ...validPlayer, hacked: true }`) -> DENIED.
6. Reading another user's `/playerPrivate/{otherUid}` -> DENIED.
7. Sender (`fromUid`) self-accepting their own `/friendships/{pairId}` (`status: 'accepted'`) -> DENIED.
8. Non-member listing `/friendMessages` without membership -> DENIED.
9. Player A updating `progressB` inside `/activeRaces/{raceId}` -> DENIED.
10. Overwriting an existing `winnerUid` inside `/activeRaces/{raceId}` -> DENIED.
11. Poisoned 500-char document ID on create `/clubMessages/{longId}` -> DENIED.
12. Fake client `createdAt` timestamp (not `request.time`) -> DENIED.
