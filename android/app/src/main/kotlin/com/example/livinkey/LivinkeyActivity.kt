package com.livinkey.app

import android.content.ComponentName
import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The real Flutter activity.
 *
 * The launcher entries are <activity-alias> elements in AndroidManifest.xml, one per app icon:
 *   default   -> .MainActivity   (keeps the old component name, so existing home-screen shortcuts survive the update)
 *   christmas -> .IconChristmas  ... and so on
 * Exactly one alias is enabled at a time. Dart switches them through the "com.livinkey.app/app_icon" channel
 * (see lib/services/app_icon_service.dart).
 */
class LivinkeyActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.livinkey.app/app_icon"
        // icon name -> alias class name. Keep in sync with AndroidManifest.xml and lib/services/app_icon_service.dart
        private val ALIASES = linkedMapOf(
            "default" to "MainActivity",
            "christmas" to "IconChristmas",
            "winter" to "IconWinter",
            "ramadan" to "IconRamadan",
            "eid" to "IconEid",
            "newyear" to "IconNewyear",
            "lohri" to "IconLohri",
            "sankranti" to "IconSankranti",
            "republic" to "IconRepublic",
            "independence" to "IconIndependence",
            "valentine" to "IconValentine",
            "shivratri" to "IconShivratri",
            "holi" to "IconHoli",
            "easter" to "IconEaster",
            "baisakhi" to "IconBaisakhi",
            "rakhi" to "IconRakhi",
            "onam" to "IconOnam",
            "janmashtami" to "IconJanmashtami",
            "ganesh" to "IconGanesh",
            "navratri" to "IconNavratri",
            "dussehra" to "IconDussehra",
            "halloween" to "IconHalloween",
            "diwali" to "IconDiwali",
            "gurpurab" to "IconGurpurab"
        )
        private const val DEFAULT_ICON = "default"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "isSupported" -> result.success(true)
                    "getIcon" -> result.success(currentIcon())
                    "setIcon" -> result.success(applyIcon(call.argument<String>("name") ?: DEFAULT_ICON))
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("APP_ICON", e.message, null)
            }
        }
    }

    private fun component(alias: String) = ComponentName(packageName, "com.livinkey.app.$alias")

    private fun isEnabled(name: String): Boolean {
        val state = packageManager.getComponentEnabledSetting(component(ALIASES.getValue(name)))
        return when (state) {
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
            PackageManager.COMPONENT_ENABLED_STATE_DEFAULT -> name == DEFAULT_ICON // manifest default: only the default alias is enabled
            else -> false
        }
    }

    private fun currentIcon(): String = ALIASES.keys.firstOrNull { isEnabled(it) } ?: DEFAULT_ICON

    private fun applyIcon(requested: String): String {
        val target = if (ALIASES.containsKey(requested)) requested else DEFAULT_ICON
        if (currentIcon() == target) return target // already showing: do nothing
        val pm = packageManager
        // enable the new launcher entry first, then disable the others, so the app never has zero launcher icons
        pm.setComponentEnabledSetting(component(ALIASES.getValue(target)), PackageManager.COMPONENT_ENABLED_STATE_ENABLED, PackageManager.DONT_KILL_APP)
        for ((name, alias) in ALIASES) {
            if (name != target) pm.setComponentEnabledSetting(component(alias), PackageManager.COMPONENT_ENABLED_STATE_DISABLED, PackageManager.DONT_KILL_APP)
        }
        return target
    }
}
