package dev.darshanas.postfolio

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.ActivityCompat
import dev.darshanas.postfolio.contacts.ContactsSyncManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {

    private lateinit var contactsSyncManager: ContactsSyncManager
    private var contactsChannel: MethodChannel? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private val syncExecutor: ExecutorService = Executors.newSingleThreadExecutor()

    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingContactAction: Map<String, String>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Intercept Postfolio Contacts ACTION_VIEW intents BEFORE super.onCreate so
        // FlutterActivity's deep-link handler never forwards content://com.android.contacts/data/...
        // to GoRouter (which would otherwise render "Page not found").
        contactsSyncManager = ContactsSyncManager(applicationContext)
        if (contactsSyncManager.isContactActionIntent(intent)) {
            val launchedFromHistory =
                (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0
            if (!launchedFromHistory) {
                captureContactAction(intent, notifyFlutter = false)
            }
            setIntent(Intent(Intent.ACTION_MAIN))
        }
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (!::contactsSyncManager.isInitialized) {
            contactsSyncManager = ContactsSyncManager(applicationContext)
        }
        contactsChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CONTACTS_SYNC_CHANNEL,
        ).also { channel ->
            channel.setMethodCallHandler(::handleContactsMethodCall)
        }
    }

    override fun onNewIntent(intent: Intent) {
        if (!::contactsSyncManager.isInitialized) {
            contactsSyncManager = ContactsSyncManager(applicationContext)
        }
        if (contactsSyncManager.isContactActionIntent(intent)) {
            captureContactAction(intent, notifyFlutter = true)
            val sanitized = Intent(Intent.ACTION_MAIN)
            setIntent(sanitized)
            super.onNewIntent(sanitized)
            return
        }
        super.onNewIntent(intent)
        setIntent(intent)
    }

    override fun onDestroy() {
        syncExecutor.shutdown()
        super.onDestroy()
    }

    private fun captureContactAction(intent: Intent?, notifyFlutter: Boolean) {
        val resolved = contactsSyncManager.resolveContactActionIntent(intent) ?: return
        val payload = mapOf(
            "type" to resolved.first,
            "customerId" to resolved.second,
        )
        if (notifyFlutter && contactsChannel != null) {
            mainHandler.post {
                contactsChannel?.invokeMethod("onContactAction", payload)
            }
        } else {
            pendingContactAction = payload
        }
    }

    private fun handleContactsMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasPermission" -> {
                result.success(contactsSyncManager.hasContactsPermission())
            }

            "requestPermission" -> {
                if (contactsSyncManager.hasContactsPermission()) {
                    result.success("granted")
                    return
                }
                if (pendingPermissionResult != null) {
                    result.success("denied")
                    return
                }
                pendingPermissionResult = result
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(
                        Manifest.permission.READ_CONTACTS,
                        Manifest.permission.WRITE_CONTACTS,
                    ),
                    REQUEST_CODE_CONTACTS,
                )
            }

            "openAppSettings" -> {
                val settingsIntent = Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.fromParts("package", packageName, null),
                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(settingsIntent)
                result.success(true)
            }

            "syncContacts" -> {
                val accountName = (call.argument<String>("accountName") ?: "").trim()
                val rawContacts = call.argument<List<*>>("contacts") ?: emptyList<Any>()
                if (accountName.isEmpty()) {
                    result.error("INVALID_ARGS", "accountName is required", null)
                    return
                }
                if (!contactsSyncManager.hasContactsPermission()) {
                    result.error("PERMISSION_DENIED", "Contacts permission not granted", null)
                    return
                }
                val payloads = ContactsSyncManager.parsePayloads(rawContacts)
                syncExecutor.execute {
                    try {
                        val stats = contactsSyncManager.syncCustomers(accountName, payloads)
                        mainHandler.post { result.success(stats.toMap()) }
                    } catch (e: Exception) {
                        mainHandler.post {
                            result.error("SYNC_FAILED", e.message ?: "Contacts sync failed", null)
                        }
                    }
                }
            }

            "clearContacts" -> {
                syncExecutor.execute {
                    try {
                        val deleted = contactsSyncManager.clearAllContacts()
                        mainHandler.post { result.success(deleted) }
                    } catch (e: Exception) {
                        mainHandler.post {
                            result.error("CLEAR_FAILED", e.message ?: "Failed to clear contacts", null)
                        }
                    }
                }
            }

            "getInitialContactAction" -> {
                val action = pendingContactAction
                pendingContactAction = null
                result.success(action)
            }

            else -> result.notImplemented()
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode == REQUEST_CODE_CONTACTS) {
            val pending = pendingPermissionResult
            pendingPermissionResult = null
            if (pending != null) {
                if (grantResults.isEmpty()) {
                    pending.success("denied")
                    return
                }
                val allGranted = grantResults.all { it == PackageManager.PERMISSION_GRANTED } &&
                    contactsSyncManager.hasContactsPermission()
                if (allGranted) {
                    pending.success("granted")
                } else {
                    val canAskAgain = ActivityCompat.shouldShowRequestPermissionRationale(
                        this,
                        Manifest.permission.READ_CONTACTS,
                    ) || ActivityCompat.shouldShowRequestPermissionRationale(
                        this,
                        Manifest.permission.WRITE_CONTACTS,
                    )
                    pending.success(if (canAskAgain) "denied" else "permanentlyDenied")
                }
            }
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    companion object {
        private const val CONTACTS_SYNC_CHANNEL = "dev.darshanas.postfolio/contacts_sync"
        private const val REQUEST_CODE_CONTACTS = 4107
    }
}
