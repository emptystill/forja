package com.emptystill.forja

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.widget.Toast
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "forja/update").setMethodCallHandler { call, result ->
            when (call.method) {
                "canInstall" -> result.success(ApkInstaller.canInstall(this))
                "openInstallSettings" -> {
                    ApkInstaller.openPermissionSettings(this)
                    result.success(true)
                }
                "install" -> {
                    val path = call.argument<String>("path") ?: ""
                    Thread {
                        val error = try {
                            ApkInstaller.install(this, path)
                            null
                        } catch (e: Exception) {
                            e.message ?: e.toString()
                        }
                        runOnUiThread {
                            if (error == null) result.success(true) else result.error("install", error, null)
                        }
                    }.start()
                }
                else -> result.notImplemented()
            }
        }
    }
}

/**
 * Actualiza Forja con el APK descargado de GitHub, usando el instalador del sistema.
 * Android siempre pide confirmación y solo lo acepta si está firmado con la misma llave.
 */
object ApkInstaller {
    fun canInstall(context: Context): Boolean =
        Build.VERSION.SDK_INT < 26 || context.packageManager.canRequestPackageInstalls()

    fun openPermissionSettings(context: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        context.startActivity(
            Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${context.packageName}"))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
    }

    fun install(context: Context, path: String) {
        val file = File(path)
        require(file.isFile) { "No se encontró el archivo descargado" }
        val installer = context.packageManager.packageInstaller
        val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL).apply {
            setAppPackageName(context.packageName)
            setSize(file.length())
        }
        val id = installer.createSession(params)
        installer.openSession(id).use { session ->
            file.inputStream().use { input ->
                session.openWrite("forja.apk", 0, file.length()).use { out ->
                    input.copyTo(out)
                    session.fsync(out)
                }
            }
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0)
            val status = PendingIntent.getBroadcast(context, 8000, Intent(context, InstallResultReceiver::class.java), flags)
            session.commit(status.intentSender)
        }
    }
}

/** Resultado del instalador: pide la confirmación o avisa del error. */
class InstallResultReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                @Suppress("DEPRECATION")
                val confirm = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT) ?: return
                context.startActivity(confirm.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            }
            PackageInstaller.STATUS_SUCCESS -> Unit
            PackageInstaller.STATUS_FAILURE_ABORTED ->
                Toast.makeText(context, "Actualización cancelada.", Toast.LENGTH_SHORT).show()
            PackageInstaller.STATUS_FAILURE_CONFLICT, PackageInstaller.STATUS_FAILURE_INCOMPATIBLE ->
                Toast.makeText(
                    context,
                    "No se pudo actualizar: la versión instalada tiene otra firma. Instala la nueva desde GitHub.",
                    Toast.LENGTH_LONG,
                ).show()
            else -> Toast.makeText(
                context,
                "No se pudo instalar la actualización: " +
                    (intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE) ?: "error desconocido"),
                Toast.LENGTH_LONG,
            ).show()
        }
    }
}
