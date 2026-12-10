package dev.nn80nn.turtlevault

import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.service.autofill.Dataset
import android.view.View
import android.view.WindowManager
import android.view.autofill.AutofillManager
import android.view.autofill.AutofillValue
import android.widget.RemoteViews
import androidx.annotation.RequiresApi
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

@RequiresApi(Build.VERSION_CODES.O)
class AutofillActivity : FlutterFragmentActivity() {
    private var session: AutofillSession? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        window.decorView.importantForAutofill = View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS
        session = AutofillSession.take(intent.data)
        super.onCreate(savedInstanceState)
        if (session == null) finish()
    }

    override fun onStop() {
        super.onStop()
        if (!isChangingConfigurations && !isFinishing) {
            session = null
            finish()
        }
    }

    override fun getDartEntrypointFunctionName() = "autofillMain"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.multivault/autofill_session")
            .setMethodCallHandler { call, result ->
                val request = session
                if (request == null) {
                    result.error("EXPIRED", "Autofill request ended", null)
                    return@setMethodCallHandler
                }
                when (call.method) {
                    "request" -> result.success(mapOf(
                        "mode" to request.mode,
                        "origin" to request.origin.key,
                        "label" to request.origin.label,
                        "username" to request.username,
                        "maxPasswordLength" to request.maxPasswordLength,
                    ))
                    "passwordToSave" -> result.success(request.passwordToSave)
                    "saved" -> {
                        if (request.mode != AutofillSession.SAVE) {
                            result.error("INVALID_MODE", "Unexpected Autofill action", null)
                        } else {
                            result.success(null)
                            session = null
                            finish()
                        }
                    }
                    "fill" -> {
                        val password = call.argument<String>("password")
                        val username = call.argument<String>("username").orEmpty()
                        val id = request.password
                        if (id == null || password.isNullOrEmpty() || password.length > 4096 ||
                            (request.maxPasswordLength > 0 && password.length > request.maxPasswordLength) ||
                            username.length > 255 || request.mode == AutofillSession.SAVE
                        ) {
                            result.error("INVALID_FIELDS", "Cannot fill this form", null)
                            return@setMethodCallHandler
                        }
                        val dataset = Dataset.Builder(autofillPresentation(
                            this, getString(R.string.autofill_provider_name),
                        )).apply {
                            setValue(id, AutofillValue.forText(password))
                            request.confirmation?.let { setValue(it, AutofillValue.forText(password)) }
                            if (username.isNotEmpty()) {
                                request.usernameField?.let { setValue(it, AutofillValue.forText(username)) }
                            }
                        }.build()
                        setResult(RESULT_OK, Intent().putExtra(
                            AutofillManager.EXTRA_AUTHENTICATION_RESULT, dataset,
                        ))
                        result.success(null)
                        session = null
                        finish()
                    }
                    "cancel" -> {
                        result.success(null)
                        session = null
                        finish()
                    }
                    else -> result.notImplemented()
                }
            }
    }
}

internal fun autofillPresentation(context: Context, label: String): RemoteViews =
    RemoteViews(context.packageName, android.R.layout.simple_list_item_1).apply {
        setTextViewText(android.R.id.text1, label)
    }
