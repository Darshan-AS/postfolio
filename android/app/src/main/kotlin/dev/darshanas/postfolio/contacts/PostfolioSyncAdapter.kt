package dev.darshanas.postfolio.contacts

import android.accounts.Account
import android.app.Service
import android.content.AbstractThreadedSyncAdapter
import android.content.ContentProviderClient
import android.content.Context
import android.content.Intent
import android.content.SyncResult
import android.os.Bundle
import android.os.IBinder

/**
 * Minimal [AbstractThreadedSyncAdapter] bound to `com.android.contacts`.
 *
 * Syncing is driven explicitly from Flutter via [ContactsSyncManager] so we
 * never burn background battery; registering this adapter is required by
 * Android's ContactsProvider so the Contacts app renders our custom
 * `<ContactsDataKind>` action rows.
 */
class PostfolioSyncAdapter(context: Context, autoInitialize: Boolean) :
    AbstractThreadedSyncAdapter(context, autoInitialize) {

    override fun onPerformSync(
        account: Account?,
        extras: Bundle?,
        authority: String?,
        provider: ContentProviderClient?,
        syncResult: SyncResult?,
    ) {
        // Driven explicitly from Postfolio's Flutter layer via ContactsSyncManager.
    }
}

class PostfolioSyncService : Service() {
    override fun onCreate() {
        super.onCreate()
        synchronized(syncAdapterLock) {
            if (syncAdapter == null) {
                syncAdapter = PostfolioSyncAdapter(applicationContext, true)
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = syncAdapter?.syncAdapterBinder

    companion object {
        private val syncAdapterLock = Any()
        private var syncAdapter: PostfolioSyncAdapter? = null
    }
}
