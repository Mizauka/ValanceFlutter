package uk.mahiro.valence.valence_app

import android.os.Build
import android.os.Bundle
import android.util.TypedValue
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setDecorFitsSystemWindows(false)
        }
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "valence/system_theme",
        ).setMethodCallHandler { call, result ->
            if (call.method == "getSystemAccentColor") {
                result.success(readSystemAccentHex())
            } else {
                result.notImplemented()
            }
        }
    }

    private fun readSystemAccentHex(): String? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val color = ContextCompat.getColor(this, android.R.color.system_accent1_500)
            return String.format("#%06X", color and 0xFFFFFF)
        }
        val typedValue = TypedValue()
        val resolved =
            theme.resolveAttribute(android.R.attr.colorAccent, typedValue, true) ||
                theme.resolveAttribute(android.R.attr.colorPrimary, typedValue, true)
        if (resolved && typedValue.type in TypedValue.TYPE_FIRST_COLOR_INT..TypedValue.TYPE_LAST_COLOR_INT) {
            return String.format("#%06X", typedValue.data and 0xFFFFFF)
        }
        return null
    }
}
