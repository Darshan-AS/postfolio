package dev.darshanas.postfolio.contacts

import android.Manifest
import android.accounts.Account
import android.accounts.AccountManager
import android.content.ContentProviderOperation
import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.ContactsContract
import android.provider.ContactsContract.CommonDataKinds
import android.provider.ContactsContract.Data
import android.provider.ContactsContract.RawContacts
import androidx.core.content.ContextCompat

/**
 * Manages Postfolio's isolated `ContactsContract` account and incremental
 * customer sync.
 *
 * - Flavor-safe: `accountType` and custom MIME types derive from `packageName`,
 *   so `prod` and `staging` install side-by-side without collisions.
 * - Privacy-safe: only standard contact fields (name, phone, email, address,
 *   birthday) and non-sensitive action subtitles are written.
 * - Read-only: every `RawContact` sets `RAW_CONTACT_IS_READ_ONLY = 1` to match
 *   our Connected-app (non-`<EditSchema>`) account semantics.
 */
class ContactsSyncManager(private val context: Context) {

    val accountType: String = "${context.packageName}.contacts"
    val mimeViewProfile: String = "vnd.android.cursor.item/vnd.${context.packageName}.view_profile"

    data class SyncStats(
        val synced: Int,
        val inserted: Int,
        val updated: Int,
        val deleted: Int,
        val unchanged: Int,
    ) {
        fun toMap(): Map<String, Int> = mapOf(
            "synced" to synced,
            "inserted" to inserted,
            "updated" to updated,
            "deleted" to deleted,
            "unchanged" to unchanged,
        )
    }

    data class ContactPayload(
        val customerId: String,
        val displayName: String,
        val phoneE164: String,
        val email: String?,
        val address: String?,
        val birthdayIso: String?,
        val profileActionTitle: String,
        val profileActionSubtitle: String,
        val contentHash: String,
    )

    fun hasContactsPermission(): Boolean {
        val read = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.READ_CONTACTS,
        ) == PackageManager.PERMISSION_GRANTED
        val write = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.WRITE_CONTACTS,
        ) == PackageManager.PERMISSION_GRANTED
        return read && write
    }

    fun ensureAccount(accountName: String): Account {
        val accountManager = AccountManager.get(context)
        val existing = accountManager.getAccountsByType(accountType)
        // Remove any stale accounts under a different name (e.g. switched agent).
        for (acc in existing) {
            if (acc.name != accountName) {
                deleteAllRawContactsForAccount(acc)
                accountManager.removeAccountExplicitly(acc)
            }
        }
        val current = existing.firstOrNull { it.name == accountName }
            ?: Account(accountName, accountType).also { account ->
                val added = accountManager.addAccountExplicitly(account, null, null)
                check(added) { "Failed to create Postfolio contacts account" }
            }
        ContentResolver.setIsSyncable(current, ContactsContract.AUTHORITY, 1)
        ContentResolver.setSyncAutomatically(current, ContactsContract.AUTHORITY, false)
        return current
    }

    fun syncCustomers(accountName: String, payloads: List<ContactPayload>): SyncStats {
        check(hasContactsPermission()) { "Contacts permission not granted" }
        val account = ensureAccount(accountName)
        val resolver = context.contentResolver

        // Map existing SOURCE_ID (customerId) -> (rawContactId, contentHash in SYNC1),
        // collecting any duplicate RawContacts for the same SOURCE_ID for cleanup.
        val (existing, duplicateRawIds) = queryExistingRawContacts(account)
        val incomingById = LinkedHashMap<String, ContactPayload>(payloads.size)
        for (item in payloads) {
            incomingById[item.customerId] = item
        }

        val toInsert = mutableListOf<ContactPayload>()
        val toUpdate = mutableListOf<Pair<Long, ContactPayload>>()
        var unchanged = 0

        for ((id, payload) in incomingById) {
            val prev = existing[id]
            when {
                prev == null -> toInsert.add(payload)
                prev.second == payload.contentHash -> unchanged++
                else -> toUpdate.add(prev.first to payload)
            }
        }

        val toDeleteIds = existing
            .filterKeys { !incomingById.containsKey(it) }
            .values
            .map { it.first } + duplicateRawIds

        // 1. Delete removed customers in chunks.
        for (chunk in toDeleteIds.chunked(BATCH_DELETE_CHUNK_SIZE)) {
            val ops = ArrayList<ContentProviderOperation>(chunk.size)
            val rawUri = asSyncAdapterUri(RawContacts.CONTENT_URI, account)
            for (rawId in chunk) {
                ops.add(
                    ContentProviderOperation.newDelete(rawUri)
                        .withSelection("${RawContacts._ID} = ?", arrayOf(rawId.toString()))
                        .build(),
                )
            }
            if (ops.isNotEmpty()) {
                resolver.applyBatch(ContactsContract.AUTHORITY, ops)
            }
        }

        // 2. Update changed customers in chunks.
        for (chunk in toUpdate.chunked(BATCH_WRITE_CHUNK_SIZE)) {
            val ops = ArrayList<ContentProviderOperation>()
            val rawUri = asSyncAdapterUri(RawContacts.CONTENT_URI, account)
            val dataUri = asSyncAdapterUri(Data.CONTENT_URI, account)

            for ((rawId, payload) in chunk) {
                val rawIdStr = rawId.toString()
                ops.add(
                    ContentProviderOperation.newUpdate(rawUri)
                        .withSelection("${RawContacts._ID} = ?", arrayOf(rawIdStr))
                        .withValue(RawContacts.SYNC1, payload.contentHash)
                        .withValue(RawContacts.RAW_CONTACT_IS_READ_ONLY, 1)
                        .build(),
                )
                ops.add(
                    ContentProviderOperation.newDelete(dataUri)
                        .withSelection("${Data.RAW_CONTACT_ID} = ?", arrayOf(rawIdStr))
                        .build(),
                )
                appendDataInsertOps(
                    ops = ops,
                    dataUri = dataUri,
                    rawContactId = rawId,
                    rawContactBackRef = null,
                    payload = payload,
                )
            }
            if (ops.isNotEmpty()) {
                resolver.applyBatch(ContactsContract.AUTHORITY, ops)
            }
        }

        // 3. Insert new customers in chunks.
        for (chunk in toInsert.chunked(BATCH_WRITE_CHUNK_SIZE)) {
            val ops = ArrayList<ContentProviderOperation>()
            val rawUri = asSyncAdapterUri(RawContacts.CONTENT_URI, account)
            val dataUri = asSyncAdapterUri(Data.CONTENT_URI, account)

            for (payload in chunk) {
                val rawIndex = ops.size
                ops.add(
                    ContentProviderOperation.newInsert(rawUri)
                        .withValue(RawContacts.ACCOUNT_TYPE, account.type)
                        .withValue(RawContacts.ACCOUNT_NAME, account.name)
                        .withValue(RawContacts.SOURCE_ID, payload.customerId)
                        .withValue(RawContacts.SYNC1, payload.contentHash)
                        .withValue(RawContacts.RAW_CONTACT_IS_READ_ONLY, 1)
                        .build(),
                )
                appendDataInsertOps(
                    ops = ops,
                    dataUri = dataUri,
                    rawContactId = null,
                    rawContactBackRef = rawIndex,
                    payload = payload,
                )
            }
            if (ops.isNotEmpty()) {
                resolver.applyBatch(ContactsContract.AUTHORITY, ops)
            }
        }

        return SyncStats(
            synced = incomingById.size,
            inserted = toInsert.size,
            updated = toUpdate.size,
            deleted = toDeleteIds.size,
            unchanged = unchanged,
        )
    }

    fun clearAllContacts(): Int {
        val accountManager = AccountManager.get(context)
        val accounts = accountManager.getAccountsByType(accountType)
        var deletedCount = 0
        for (account in accounts) {
            if (hasContactsPermission()) {
                deletedCount += deleteAllRawContactsForAccount(account)
            }
            accountManager.removeAccountExplicitly(account)
        }
        return deletedCount
    }

    /**
     * Returns `true` when [intent] is an `ACTION_VIEW` intent targeting one of
     * Postfolio's custom `<ContactsDataKind>` rows (even before querying the
     * `Data` table), so [MainActivity] can intercept it before Flutter's
     * deep-link router tries to parse `content://com.android.contacts/data/...`.
     */
    fun isContactActionIntent(intent: Intent?): Boolean {
        if (intent == null || intent.action != Intent.ACTION_VIEW) return false
        val uri = intent.data ?: return false
        if (uri.scheme != ContentResolver.SCHEME_CONTENT ||
            uri.authority != ContactsContract.AUTHORITY
        ) {
            return false
        }
        val mimeType = intent.type ?: try {
            context.contentResolver.getType(uri)
        } catch (_: Exception) {
            null
        }
        return mimeType == mimeViewProfile
    }

    /**
     * Resolves a custom `<ContactsDataKind>` `ACTION_VIEW` intent fired from
     * the Android Contacts app into `(actionType, customerId)`.
     *
     * Validates URI scheme, authority, path, MIME type, and owning account type
     * so an untrusted third-party intent cannot crash the activity or inject an
     * arbitrary `customerId`.
     */
    fun resolveContactActionIntent(intent: Intent?): Pair<String, String>? {
        if (intent == null || intent.action != Intent.ACTION_VIEW) return null
        val uri = intent.data ?: return null
        if (uri.scheme != ContentResolver.SCHEME_CONTENT ||
            uri.authority != ContactsContract.AUTHORITY
        ) {
            return null
        }
        val segments = uri.pathSegments
        if (segments.size != 2 || segments[0] != "data" || segments[1].toLongOrNull() == null) {
            return null
        }
        val mimeType = intent.type ?: try {
            context.contentResolver.getType(uri)
        } catch (_: Exception) {
            null
        } ?: return null
        if (mimeType != mimeViewProfile) return null
        val actionType = "view_profile"
        if (!hasContactsPermission()) return null

        val customerId = try {
            context.contentResolver.query(
                uri,
                arrayOf(Data.DATA1, Data.MIMETYPE, RawContacts.ACCOUNT_TYPE),
                null,
                null,
                null,
            )?.use { cursor ->
                if (!cursor.moveToFirst()) return@use null
                val rowMime = cursor.getString(1)
                val rowAccountType = cursor.getString(2)
                if (rowMime != mimeType || rowAccountType != accountType) {
                    return@use null
                }
                cursor.getString(0)?.trim()
            }
        } catch (_: Exception) {
            null
        }

        if (customerId.isNullOrEmpty()) return null
        return actionType to customerId
    }

    private fun queryExistingRawContacts(
        account: Account,
    ): Pair<Map<String, Pair<Long, String>>, List<Long>> {
        val result = HashMap<String, Pair<Long, String>>()
        val duplicates = mutableListOf<Long>()
        val uri = RawContacts.CONTENT_URI
        val projection = arrayOf(RawContacts._ID, RawContacts.SOURCE_ID, RawContacts.SYNC1)
        val selection =
            "${RawContacts.ACCOUNT_TYPE} = ? AND ${RawContacts.ACCOUNT_NAME} = ? AND ${RawContacts.DELETED} = 0"
        val args = arrayOf(account.type, account.name)

        context.contentResolver.query(uri, projection, selection, args, null)?.use { cursor ->
            val idIdx = cursor.getColumnIndexOrThrow(RawContacts._ID)
            val sourceIdx = cursor.getColumnIndexOrThrow(RawContacts.SOURCE_ID)
            val hashIdx = cursor.getColumnIndexOrThrow(RawContacts.SYNC1)
            while (cursor.moveToNext()) {
                val rawId = cursor.getLong(idIdx)
                val sourceId = cursor.getString(sourceIdx) ?: continue
                val hash = cursor.getString(hashIdx) ?: ""
                if (result.containsKey(sourceId)) {
                    duplicates.add(rawId)
                } else {
                    result[sourceId] = rawId to hash
                }
            }
        }
        return result to duplicates
    }

    private fun deleteAllRawContactsForAccount(account: Account): Int {
        val rawUri = asSyncAdapterUri(RawContacts.CONTENT_URI, account)
        return context.contentResolver.delete(
            rawUri,
            "${RawContacts.ACCOUNT_TYPE} = ? AND ${RawContacts.ACCOUNT_NAME} = ?",
            arrayOf(account.type, account.name),
        )
    }

    private fun appendDataInsertOps(
        ops: MutableList<ContentProviderOperation>,
        dataUri: Uri,
        rawContactId: Long?,
        rawContactBackRef: Int?,
        payload: ContactPayload,
    ) {
        fun newDataOp(mimeType: String): ContentProviderOperation.Builder {
            val builder = ContentProviderOperation.newInsert(dataUri)
                .withValue(Data.MIMETYPE, mimeType)
            if (rawContactBackRef != null) {
                builder.withValueBackReference(Data.RAW_CONTACT_ID, rawContactBackRef)
            } else if (rawContactId != null) {
                builder.withValue(Data.RAW_CONTACT_ID, rawContactId)
            }
            return builder
        }

        // 1. Display name
        ops.add(
            newDataOp(CommonDataKinds.StructuredName.CONTENT_ITEM_TYPE)
                .withValue(CommonDataKinds.StructuredName.DISPLAY_NAME, payload.displayName)
                .build(),
        )

        // 2. Normalized E.164 phone number
        ops.add(
            newDataOp(CommonDataKinds.Phone.CONTENT_ITEM_TYPE)
                .withValue(CommonDataKinds.Phone.NUMBER, payload.phoneE164)
                .withValue(CommonDataKinds.Phone.TYPE, CommonDataKinds.Phone.TYPE_MOBILE)
                .build(),
        )

        // 3. Optional email
        if (!payload.email.isNullOrBlank()) {
            ops.add(
                newDataOp(CommonDataKinds.Email.CONTENT_ITEM_TYPE)
                    .withValue(CommonDataKinds.Email.ADDRESS, payload.email)
                    .withValue(CommonDataKinds.Email.TYPE, CommonDataKinds.Email.TYPE_OTHER)
                    .build(),
            )
        }

        // 4. Optional postal address (tappable into Google Maps)
        if (!payload.address.isNullOrBlank()) {
            ops.add(
                newDataOp(CommonDataKinds.StructuredPostal.CONTENT_ITEM_TYPE)
                    .withValue(
                        CommonDataKinds.StructuredPostal.FORMATTED_ADDRESS,
                        payload.address,
                    )
                    .withValue(
                        CommonDataKinds.StructuredPostal.TYPE,
                        CommonDataKinds.StructuredPostal.TYPE_HOME,
                    )
                    .build(),
            )
        }

        // 5. Optional birthday (YYYY-MM-DD)
        if (!payload.birthdayIso.isNullOrBlank()) {
            ops.add(
                newDataOp(CommonDataKinds.Event.CONTENT_ITEM_TYPE)
                    .withValue(CommonDataKinds.Event.START_DATE, payload.birthdayIso)
                    .withValue(CommonDataKinds.Event.TYPE, CommonDataKinds.Event.TYPE_BIRTHDAY)
                    .build(),
            )
        }

        // 6. Custom action: View customer portfolio in Postfolio
        ops.add(
            newDataOp(mimeViewProfile)
                .withValue(Data.DATA1, payload.customerId)
                .withValue(Data.DATA2, payload.profileActionTitle)
                .withValue(Data.DATA3, payload.profileActionSubtitle)
                .build(),
        )
    }

    private fun asSyncAdapterUri(uri: Uri, account: Account): Uri = uri.buildUpon()
        .appendQueryParameter(ContactsContract.CALLER_IS_SYNCADAPTER, "true")
        .appendQueryParameter(RawContacts.ACCOUNT_NAME, account.name)
        .appendQueryParameter(RawContacts.ACCOUNT_TYPE, account.type)
        .build()

    companion object {
        private const val BATCH_WRITE_CHUNK_SIZE = 40
        private const val BATCH_DELETE_CHUNK_SIZE = 100

        @Suppress("UNCHECKED_CAST")
        fun parsePayloads(rawList: List<*>): List<ContactPayload> {
            val result = ArrayList<ContactPayload>(rawList.size)
            for (item in rawList) {
                val map = item as? Map<String, Any?> ?: continue
                val customerId = (map["customerId"] as? String)?.trim().orEmpty()
                val displayName = (map["displayName"] as? String)?.trim().orEmpty()
                val phoneE164 = (map["phoneE164"] as? String)?.trim().orEmpty()
                val profileTitle = (map["profileActionTitle"] as? String)?.trim().orEmpty()
                val profileSubtitle = (map["profileActionSubtitle"] as? String)?.trim().orEmpty()
                val contentHash = (map["contentHash"] as? String)?.trim().orEmpty()
                if (customerId.isEmpty() || displayName.isEmpty() || phoneE164.isEmpty()) {
                    continue
                }
                result.add(
                    ContactPayload(
                        customerId = customerId,
                        displayName = displayName,
                        phoneE164 = phoneE164,
                        email = (map["email"] as? String)?.trim()?.takeIf { it.isNotEmpty() },
                        address = (map["address"] as? String)?.trim()?.takeIf { it.isNotEmpty() },
                        birthdayIso = (map["birthdayIso"] as? String)?.trim()?.takeIf { it.isNotEmpty() },
                        profileActionTitle = profileTitle,
                        profileActionSubtitle = profileSubtitle,
                        contentHash = contentHash,
                    ),
                )
            }
            return result
        }
    }
}
