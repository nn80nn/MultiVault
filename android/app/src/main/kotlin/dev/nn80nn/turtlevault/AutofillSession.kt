package dev.nn80nn.turtlevault

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.autofill.AutofillId
import androidx.annotation.RequiresApi
import java.util.UUID

@RequiresApi(Build.VERSION_CODES.O)
internal data class AutofillSession(
    val mode: String,
    val origin: AutofillForm.Origin,
    val username: String? = null,
    val password: AutofillId? = null,
    val usernameField: AutofillId? = null,
    val confirmation: AutofillId? = null,
    val maxPasswordLength: Int = 0,
    val passwordToSave: String? = null,
) {
    companion object {
        const val FILL = "fill"
        const val GENERATE = "generate"
        const val SAVE = "save"
        private const val LIFETIME_MS = 120_000L
        private const val MAX_PENDING = 24
        private val main = Handler(Looper.getMainLooper())
        private val pending = LinkedHashMap<String, Pair<Long, AutofillSession>>()

        @Synchronized
        fun launch(context: Context, session: AutofillSession): PendingIntent {
            val now = SystemClock.elapsedRealtime()
            pending.entries.removeAll { it.value.first <= now }
            if (pending.size >= MAX_PENDING) pending.remove(pending.keys.first())
            val token = UUID.randomUUID().toString()
            pending[token] = (now + LIFETIME_MS) to session
            main.postDelayed({ expire(token) }, LIFETIME_MS)
            val intent = Intent(context, AutofillActivity::class.java).apply {
                data = Uri.Builder().scheme("multivault-autofill").authority("session")
                    .appendPath(token).build()
            }
            // Field IDs come from the original framework request. This activity
            // does not need fill-in extras or a mutable PendingIntent.
            return PendingIntent.getActivity(
                context, 0, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_ONE_SHOT,
            )
        }

        @Synchronized
        private fun expire(token: String) {
            pending.remove(token)
        }

        @Synchronized
        fun take(uri: Uri?): AutofillSession? {
            if (uri?.scheme != "multivault-autofill" || uri.authority != "session") return null
            val token = uri.lastPathSegment ?: return null
            val (expires, session) = pending.remove(token) ?: return null
            return session.takeIf { expires > SystemClock.elapsedRealtime() }
        }
    }
}
