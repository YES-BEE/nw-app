# NW Pad API contracts

The checked-in NW Track backend controllers are the contract source. Repositories
serialize the documented request keys; domain factories validate the fields the app
consumes. Unknown additional response fields are ignored. Backend-nullable fields
remain nullable. Missing required fields, wrong JSON types, invalid dates, legacy
wrappers and alternate field names are rejected, without synthesizing model values.

| Endpoint | Request | Response used by NW Pad |
| --- | --- | --- |
| POST `auth/login` | `username`, `password`, `clientType: PAD` | `accessToken`, `tokenType: Bearer`, integer `expiresIn`, `username` |
| GET `auth/me` | — | Account fields, `role`, `modules` records; `processAssignments` for manager ownership |
| POST `auth/refresh-tokens` | No body | `refreshToken`, ISO `expiresAt` |
| POST `auth/refresh` | `refreshToken` | Access-token response |
| POST `auth/change-password` | `currentPassword`, `newPassword` | Boolean `changed` |
| POST `auth/logout` | `refreshToken` | Empty success response |
| GET `styles` | `page`, `size`, optional `search` | Page of styles; `style_number`, `status`, integer `total_quantity`, nullable description/release metadata |
| GET `styles/{id}/lots`, GET `lots/{id}` | Paging/search on listing | Lot fields in snake_case; nullable quantity, route sequence and location fields |
| POST `nfc/resolve` | `uid` | `uid`, `asset_type`, canonical snake_case asset IDs |
| PUT `lots/{id}/trolley` | `trolleyId` | Updated lot |
| POST `lots/{id}/trolley-link` | `trolleyId` | `trolley_id` confirmation; GET lot supplies the updated lot model |
| POST `lots/{id}/dispatch` | No body | `lotId`, `visitId`, `destinationStationId`, `destinationStation` |
| POST `station-visits/{id}/receive-and-place` | `destinationType: PROCESS_AREA` with `processExecutionId`, or `destinationType: STORAGE` with `storageLocationId` | Matching `lotId`/`destinationType`, ISO `placedAt` |
| GET `station-visits/{id}/processes` | `page`, `size` | Page of executions for explicit retry and placement lookup; not called per notification or automatically after process actions |
| POST `process-executions/{id}/{action}` | Only ActionRequest fields: `reason`, `processNfcUid`, `machineNfcUids`, `passedQuantity`, `rejectedQuantity`, `remarks` | Matching `id` and action-specific `status` |
| POST `storage-locations/{id}/retrieve` | `lotId`, `trolleyId` | `retrieved: true`, matching `lotId` and `trolleyId` |
| GET `notifications` | `page`, `size` | Page of rows with JSON-object `payload` and required `processExecutions` array; no encoded string or JDBC JSONB wrapper |
| GET `nfc-tags` | `page`, `size`, `search`, `status` | Page of managed tags |
| GET/POST/PUT/DELETE `nfc-tags[/{id}]` | Create/edit: `name`, `uid` | Managed tag, matching resource ID on edits/deletes |
| PATCH `nfc-tags/{id}/status` | `status: ACTIVE` | Restored managed tag |
| GET `trolleys/{id}`, `stations/{id}`, `storage-locations/{id}`, `storage-areas/{id}` | — | Exact asset display field: trolley `code`, other assets `name`; errors propagate |

Every backend page contains `items`, integer `page`, positive integer `size`, and
nonnegative integer `totalElements`. Client-side filtering counts consumed source
records independently; this is not a response-format fallback.

Notification timestamps have distinct backend representations: stored payload
`createdAt` is integer epoch milliseconds, row `created_at` is an ISO string, and
the SQL live overlay supplies nullable `completedAt` as an ISO string. They are
validated per field, without trying alternate formats.

Notification `currentProcessNfcMode`, `currentProcessQuality`, `currentProcessReason`
and their `nextProcess` equivalents are nullable, typed summary fields. The required
`processExecutions` array uses the canonical execution item keys: `id`, `process_id`,
`name`, `code`, `status`, `nfc_mode`, `quality`, `reason`, `sequence_no`, `started_at`,
`completed_at`, and `version`. These are live executions for the payload's `visitId`.
The app filters them against `/auth/me` on-shift assignments and shares the result
with the lot cards. A missing/malformed array is rejected without fetching visit
executions as a fallback; an empty array is valid and creates no actionable card.
Deploy the backend notification contract before running this frontend version.

NFC process/machine resolution returns `process_id`, not a process execution ID.
The app selects the matching execution's `id` from the current visit's executions
(or its already fetched executions). This lookup is part of the backend workflow.
Nullable command IDs remain subject to backend business-rule validation.

The checked-in PlacementService accepts only PROCESS_AREA and STORAGE. Resolving
a STORAGE_AREA tag is supported, but placing directly in that area is not. The
app does not send STORAGE_AREA, the misspelling STROAGE_AREA, or a guessed unit ID.
Backend support is needed before storage-area placement can be enabled.

Backend errors use ProblemDetail `detail`, optional `code` and `fieldErrors`.
Alternate `message`, `title`, `error`, and plain-text bodies are not message
fallbacks. Malformed error bodies are classified as invalid responses.

For machine scans, the NFC resolve response's `machine_name` is displayed as
Current location after a successful placement or device start. It is retained
in memory for that visit/execution during the current screen session, including
notification refresh and pause/resume. Trolley/storage movement or completing
the execution stops displaying that machine. A separate device scan for Start
resolves its tag before starting; a reused placement scan reuses its resolved
name without another resolve call. After Start, nullable `currentMachineId` and
`currentMachineName` in notifications identify the active machine from backend
usage. This name takes precedence over the scanned name while in PROCESS_AREA,
including after reopening. Completed usage and trolley/storage movement clear
the backend machine fields. Before Start, the resolved placement name remains
session-only because no machine usage has been created yet.
