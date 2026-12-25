package com.example.clockout_timer

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.ActivityCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
  private var pendingPermissionCallback: ((Boolean) -> Unit)? = null

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    TimerNotifications.ensureChannels(applicationContext)
    val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, TimerBridge.CHANNEL)
    TimerBridge.attach(channel)
    TimerBridge.host = object : TimerBridge.Host {
      override fun requestNotificationPermission(callback: (Boolean) -> Unit) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
          callback(true)
          return
        }
        if (ActivityCompat.checkSelfPermission(
            this@MainActivity,
            Manifest.permission.POST_NOTIFICATIONS,
          ) == PackageManager.PERMISSION_GRANTED
        ) {
          callback(true)
          return
        }
        pendingPermissionCallback = callback
        ActivityCompat.requestPermissions(
          this@MainActivity,
          arrayOf(Manifest.permission.POST_NOTIFICATIONS),
          REQUEST_POST_NOTIFICATIONS,
        )
      }
    }
    channel.setMethodCallHandler { call, result ->
      TimerBridge.handle(applicationContext, call, result)
    }
  }

  override fun onRequestPermissionsResult(
    requestCode: Int,
    permissions: Array<out String>,
    grantResults: IntArray,
  ) {
    super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    if (requestCode == REQUEST_POST_NOTIFICATIONS) {
      val granted = grantResults.isNotEmpty() &&
        grantResults[0] == PackageManager.PERMISSION_GRANTED
      pendingPermissionCallback?.invoke(granted)
      pendingPermissionCallback = null
    }
  }

  override fun onResume() {
    super.onResume()
    // Refresh the displayed balance and notification every time the app opens.
    TimerCoordinator.apply(applicationContext, TimerStore.refresh(applicationContext))
  }

  override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
    TimerBridge.detach()
    TimerBridge.host = null
    super.cleanUpFlutterEngine(flutterEngine)
  }

  companion object {
    private const val REQUEST_POST_NOTIFICATIONS = 4321
  }
}
