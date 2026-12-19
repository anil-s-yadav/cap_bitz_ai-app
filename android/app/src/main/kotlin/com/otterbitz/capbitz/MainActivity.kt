package com.otterbitz.capbitz

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.IntentSender
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.StatFs
import androidx.core.content.pm.PackageInfoCompat
import com.google.android.play.core.appupdate.AppUpdateInfo
import com.google.android.play.core.appupdate.AppUpdateManager
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.appupdate.AppUpdateOptions
import com.google.android.play.core.install.InstallStateUpdatedListener
import com.google.android.play.core.install.model.ActivityResult
import com.google.android.play.core.install.model.AppUpdateType
import com.google.android.play.core.install.model.InstallErrorCode
import com.google.android.play.core.install.model.InstallStatus
import com.google.android.play.core.install.model.UpdateAvailability
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val DEVICE_INFO_CHANNEL = "com.otterbitz.capbitz/device_info"
        private const val APP_SERVICES_CHANNEL = "com.otterbitz.capbitz/app_services"
        private const val UPDATE_REQUEST_CODE = 4209
    }

    private var appServicesChannel: MethodChannel? = null
    private var appUpdateManager: AppUpdateManager? = null
    private var latestAppUpdateInfo: AppUpdateInfo? = null
    private var pendingUpdateResult: MethodChannel.Result? = null
    private var activeUpdateType: Int? = null
    private var listenerRegistered = false

    private val installStateListener = InstallStateUpdatedListener { state ->
        val status = state.installStatus()
        appServicesChannel?.invokeMethod(
            "onUpdateInstallState",
            mapOf(
                "installStatus" to status,
                "bytesDownloaded" to state.bytesDownloaded(),
                "totalBytesToDownload" to state.totalBytesToDownload(),
                "installErrorCode" to state.installErrorCode(),
            ),
        )
        if (activeUpdateType == AppUpdateType.FLEXIBLE && status == InstallStatus.DOWNLOADED) {
            pendingUpdateResult?.success("downloaded")
            pendingUpdateResult = null
        } else if (state.installErrorCode() != InstallErrorCode.NO_ERROR) {
            pendingUpdateResult?.error(
                "IN_APP_UPDATE_ERROR",
                "Install error code ${state.installErrorCode()}",
                null,
            )
            pendingUpdateResult = null
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DEVICE_INFO_CHANNEL,
        ).setMethodCallHandler { call, result ->
            if (call.method == "getAvailableStorageBytes") {
                val path = call.argument<String>("path") ?: filesDir.absolutePath
                try {
                    val stat = StatFs(path)
                    result.success(stat.availableBytes)
                } catch (e: Exception) {
                    result.error("STORAGE_ERROR", e.message, null)
                }
            } else {
                result.notImplemented()
            }
        }

        val servicesChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            APP_SERVICES_CHANNEL,
        )
        appServicesChannel = servicesChannel
        servicesChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getAppInfo" -> handleGetAppInfo(result)
                "openExternalUrl" -> {
                    val url = call.argument<String>("url")
                    if (url.isNullOrBlank()) {
                        result.success(false)
                    } else {
                        result.success(launchUri(Uri.parse(url)))
                    }
                }
                "openPlayStoreListing" -> handleOpenPlayStore(result)
                "checkForAppUpdate" -> handleCheckForAppUpdate(result)
                "startImmediateUpdate" -> handleStartUpdate(AppUpdateType.IMMEDIATE, result)
                "startFlexibleUpdate" -> handleStartUpdate(AppUpdateType.FLEXIBLE, result)
                "completeFlexibleUpdate" -> handleCompleteFlexibleUpdate(result)
                else -> result.notImplemented()
            }
        }
    }

    private fun ensureUpdateManager(): AppUpdateManager {
        val manager = appUpdateManager ?: AppUpdateManagerFactory.create(applicationContext).also {
            appUpdateManager = it
        }
        if (!listenerRegistered) {
            manager.registerListener(installStateListener)
            listenerRegistered = true
        }
        return manager
    }

    private fun handleGetAppInfo(result: MethodChannel.Result) {
        try {
            val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.getPackageInfo(
                    packageName,
                    PackageManager.PackageInfoFlags.of(0),
                )
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(packageName, 0)
            }
            result.success(
                mapOf(
                    "packageName" to packageName,
                    "versionName" to (info.versionName ?: "1.0.0"),
                    "versionCode" to PackageInfoCompat.getLongVersionCode(info),
                ),
            )
        } catch (e: Exception) {
            result.error("APP_INFO_ERROR", e.message, null)
        }
    }

    private fun launchUri(uri: Uri): Boolean {
        val scheme = uri.scheme?.lowercase()
        if (scheme != "https" && scheme != "http" && scheme != "market" && scheme != "mailto") {
            return false
        }
        return try {
            val intent = Intent(Intent.ACTION_VIEW, uri).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }

    private fun handleOpenPlayStore(result: MethodChannel.Result) {
        val marketOpened = launchUri(Uri.parse("market://details?id=$packageName"))
        if (marketOpened) {
            result.success(true)
            return
        }
        result.success(
            launchUri(Uri.parse("https://play.google.com/store/apps/details?id=$packageName")),
        )
    }

    private fun handleCheckForAppUpdate(result: MethodChannel.Result) {
        val manager = ensureUpdateManager()
        manager.appUpdateInfo
            .addOnSuccessListener { info ->
                latestAppUpdateInfo = info
                result.success(
                    mapOf(
                        "status" to "ok",
                        "updateAvailability" to info.updateAvailability(),
                        "immediateAllowed" to info.isUpdateTypeAllowed(AppUpdateType.IMMEDIATE),
                        "flexibleAllowed" to info.isUpdateTypeAllowed(AppUpdateType.FLEXIBLE),
                        "availableVersionCode" to info.availableVersionCode(),
                        "installStatus" to info.installStatus(),
                        "clientVersionStalenessDays" to info.clientVersionStalenessDays(),
                        "updatePriority" to info.updatePriority(),
                    ),
                )
            }
            .addOnFailureListener { error ->
                result.success(
                    mapOf(
                        "status" to "unavailable",
                        "error" to (error.message ?: "Google Play In-App Updates unavailable"),
                    ),
                )
            }
    }

    private fun handleStartUpdate(updateType: Int, result: MethodChannel.Result) {
        val manager = ensureUpdateManager()
        val info = latestAppUpdateInfo
        if (info == null) {
            result.error("REQUIRE_CHECK", "Call checkForAppUpdate first.", null)
            return
        }
        if (info.installStatus() == InstallStatus.DOWNLOADED) {
            manager.completeUpdate()
                .addOnSuccessListener { result.success("completed") }
                .addOnFailureListener { e -> result.error("COMPLETE_FAILED", e.message, null) }
            return
        }
        if (!info.isUpdateTypeAllowed(updateType)) {
            result.error("UPDATE_NOT_ALLOWED", "Update type $updateType not allowed", null)
            return
        }
        if (pendingUpdateResult != null) {
            result.error("UPDATE_IN_PROGRESS", "An update prompt is already active", null)
            return
        }

        activeUpdateType = updateType
        pendingUpdateResult = result
        try {
            @Suppress("DEPRECATION")
            val started = manager.startUpdateFlowForResult(
                info,
                this,
                AppUpdateOptions.defaultOptions(updateType),
                UPDATE_REQUEST_CODE,
            )
            if (!started) {
                pendingUpdateResult?.error("UPDATE_NOT_STARTED", "Unable to start Play update flow", null)
                pendingUpdateResult = null
            }
        } catch (e: IntentSender.SendIntentException) {
            pendingUpdateResult?.error("SEND_INTENT_ERROR", e.message, null)
            pendingUpdateResult = null
        }
    }

    private fun handleCompleteFlexibleUpdate(result: MethodChannel.Result) {
        val manager = ensureUpdateManager()
        manager.completeUpdate()
            .addOnSuccessListener { result.success(true) }
            .addOnFailureListener { e -> result.error("COMPLETE_FAILED", e.message, null) }
    }

    @Deprecated("Required for Activity-based Play AppUpdateManager flow")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != UPDATE_REQUEST_CODE) return

        val pending = pendingUpdateResult ?: return
        when (resultCode) {
            Activity.RESULT_OK -> {
                if (activeUpdateType == AppUpdateType.IMMEDIATE) {
                    pending.success("completed")
                    pendingUpdateResult = null
                } else {
                    pending.success("downloading")
                    pendingUpdateResult = null
                }
            }
            Activity.RESULT_CANCELED -> {
                pending.success("cancelled")
                pendingUpdateResult = null
            }
            ActivityResult.RESULT_IN_APP_UPDATE_FAILED -> {
                pending.error("IN_APP_UPDATE_FAILED", "Google Play update flow failed", null)
                pendingUpdateResult = null
            }
            else -> {
                pending.error("IN_APP_UPDATE_FAILED", "Unexpected update result: $resultCode", null)
                pendingUpdateResult = null
            }
        }
    }

    override fun onResume() {
        super.onResume()
        val manager = appUpdateManager ?: return
        manager.appUpdateInfo.addOnSuccessListener { info ->
            latestAppUpdateInfo = info
            if (info.installStatus() == InstallStatus.DOWNLOADED) {
                appServicesChannel?.invokeMethod(
                    "onUpdateInstallState",
                    mapOf("installStatus" to InstallStatus.DOWNLOADED),
                )
            } else if (
                info.updateAvailability() == UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS &&
                activeUpdateType == AppUpdateType.IMMEDIATE
            ) {
                try {
                    @Suppress("DEPRECATION")
                    manager.startUpdateFlowForResult(
                        info,
                        this,
                        AppUpdateOptions.defaultOptions(AppUpdateType.IMMEDIATE),
                        UPDATE_REQUEST_CODE,
                    )
                } catch (_: IntentSender.SendIntentException) {
                    // Ignore transient resume failure.
                }
            }
        }
    }

    override fun onDestroy() {
        if (listenerRegistered) {
            appUpdateManager?.unregisterListener(installStateListener)
            listenerRegistered = false
        }
        appServicesChannel?.setMethodCallHandler(null)
        appServicesChannel = null
        super.onDestroy()
    }
}
