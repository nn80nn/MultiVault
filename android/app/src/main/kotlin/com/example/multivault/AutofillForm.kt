package com.example.multivault

import android.app.assist.AssistStructure
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.text.InputType
import android.view.View
import android.view.autofill.AutofillId
import androidx.annotation.RequiresApi
import java.net.IDN
import java.security.MessageDigest
import java.util.ArrayDeque
import java.util.Locale

@RequiresApi(Build.VERSION_CODES.O)
internal class AutofillForm(private val context: Context, structure: AssistStructure) {
    internal enum class Role { USERNAME, PASSWORD, NEW_PASSWORD, CONFIRM_PASSWORD }

    internal data class Origin(val key: String, val label: String)

    internal data class Field(
        val id: AutofillId,
        val role: Role,
        val origin: Origin,
        val path: List<Int>,
        val form: List<Int>?,
        val focused: Boolean,
        val value: String?,
        val maxLength: Int,
    )

    internal data class Target(val password: Field, val username: Field?, val confirmation: Field?) {
        val origin get() = password.origin
    }

    private data class Web(val domain: String?, val scheme: String?)
    private data class Node(
        val view: AssistStructure.ViewNode,
        val path: List<Int>,
        val form: List<Int>? = null,
        val web: Web? = null,
    )

    val fields: List<Field>

    init {
        val packageName = structure.activityComponent?.packageName
        val signer = if (packageName != null && packageName != context.packageName) {
            signingFingerprint(packageName)
        } else null
        fields = if (packageName == null || signer == null) {
            emptyList()
        } else {
            collect(structure, packageName, signer)
        }
    }

    fun target(): Target? {
        val focused = fields.singleOrNull { it.focused } ?: return null
        val peers = fields.filter {
            it.origin == focused.origin &&
                it.path.first() == focused.path.first() &&
                it.form == focused.form
        }
        val password = when (focused.role) {
            Role.USERNAME -> closest(focused, peers.filter {
                it.role == Role.PASSWORD || it.role == Role.NEW_PASSWORD
            })
            Role.CONFIRM_PASSWORD -> closest(focused, peers.filter { it.role == Role.NEW_PASSWORD })
            else -> focused
        } ?: return null

        val username = if (focused.role == Role.USERNAME) focused else {
            closest(password, peers.filter { it.role == Role.USERNAME })
        }
        val confirmation = if (password.role != Role.NEW_PASSWORD) null else {
            closest(password, peers.filter { it.role == Role.CONFIRM_PASSWORD })
                ?: peers.singleOrNull { field ->
                    field.id != password.id && field.role == Role.NEW_PASSWORD &&
                        (password.form != null || field.path.dropLast(1) == password.path.dropLast(1))
                }
        }
        return Target(password, username, confirmation)
    }

    private fun closest(anchor: Field, fields: List<Field>): Field? {
        val byDepth = fields.groupBy { field ->
            anchor.path.zip(field.path).takeWhile { (a, b) -> a == b }.size
        }
        return byDepth.maxByOrNull { it.key }?.value?.singleOrNull()
    }

    private fun collect(structure: AssistStructure, packageName: String, signer: String): List<Field> {
        val trustedBrowser = browserSigners[packageName] == signer
        val app = Origin("androidapp://$packageName/$signer", packageName)
        val pending = ArrayDeque<Node>()
        for (window in 0 until structure.windowNodeCount) {
            pending.add(Node(structure.getWindowNodeAt(window).rootViewNode, listOf(window)))
        }

        val fields = mutableListOf<Field>()
        var visited = 0
        while (pending.isNotEmpty()) {
            val node = pending.removeLast()
            if (++visited > 10000 || node.path.size > 80) return emptyList()
            val view = node.view
            if (view.isAssistBlocked) continue
            val form = if (view.htmlInfo?.tag.equals("form", ignoreCase = true)) node.path else node.form
            val web = when {
                view.webDomain != null -> Web(
                    view.webDomain,
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                        view.webScheme ?: node.web?.takeIf { it.domain == view.webDomain }?.scheme
                    } else null,
                )
                node.web != null -> node.web
                view.htmlInfo != null || view.className?.endsWith("WebView") == true -> Web(null, null)
                else -> null
            }
            val origin = when {
                web == null && packageName !in browserSigners -> app
                web != null && trustedBrowser && web.scheme.equals("https", ignoreCase = true) ->
                    web.domain?.let(::httpsOrigin)
                else -> null
            }

            val id = view.autofillId
            if (origin != null && id != null && view.isEnabled &&
                view.visibility == View.VISIBLE && view.autofillType == View.AUTOFILL_TYPE_TEXT
            ) {
                val kind = role(view)
                if (kind != null) {
                    fields.add(Field(
                        id, kind, origin, node.path, form, view.isFocused,
                        view.autofillValue?.takeIf { it.isText }?.textValue?.toString(),
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) view.maxTextLength else -1,
                    ))
                }
            }

            for (index in 0 until view.childCount) {
                if (pending.size + visited >= 10000) return emptyList()
                pending.add(Node(view.getChildAt(index), node.path + index, form, web))
            }
        }
        return fields
    }

    private fun role(view: AssistStructure.ViewNode): Role? {
        val html = view.htmlInfo?.attributes?.associate {
            it.first.lowercase(Locale.ROOT) to it.second.lowercase(Locale.ROOT)
        }.orEmpty()
        val hints = view.autofillHints.orEmpty().map { it.lowercase(Locale.ROOT) }.toSet() +
            html["autocomplete"].orEmpty().split(Regex("\\s+"))
        val label = listOf(view.idEntry, view.hint, html["id"], html["name"])
            .filterNotNull().joinToString(" ").lowercase(Locale.ROOT)
        val inputType = view.inputType
        val variation = inputType and InputType.TYPE_MASK_VARIATION
        val textPassword = inputType and InputType.TYPE_MASK_CLASS == InputType.TYPE_CLASS_TEXT &&
            variation in setOf(
                InputType.TYPE_TEXT_VARIATION_PASSWORD, InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD,
                InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD,
            )
        val password = textPassword || html["type"] == "password" ||
            hints.any { it in setOf("password", "current-password", "newpassword", "new-password") }
        if (password) {
            return when {
                listOf("confirm", "repeat", "retype", "повтор", "подтверд").any(label::contains) ->
                    Role.CONFIRM_PASSWORD
                "current-password" in hints || currentPassword.containsMatchIn(label) ->
                    Role.PASSWORD
                "newpassword" in hints || "new-password" in hints || newPassword.containsMatchIn(label) ->
                    Role.NEW_PASSWORD
                else -> Role.PASSWORD
            }
        }
        if (hints.any { it in setOf("username", "newusername", "email", "emailaddress") } ||
            (inputType and InputType.TYPE_MASK_CLASS == InputType.TYPE_CLASS_TEXT &&
                variation in setOf(InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS, InputType.TYPE_TEXT_VARIATION_WEB_EMAIL_ADDRESS)) ||
            html["type"] == "email" || usernameLabel.containsMatchIn(label)
        ) return Role.USERNAME
        return null
    }

    @Suppress("DEPRECATION")
    private fun signingFingerprint(packageName: String): String? {
        return try {
            val manager = context.packageManager
            val signature = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                manager.getPackageInfo(packageName, PackageManager.GET_SIGNING_CERTIFICATES)
                    .signingInfo?.apkContentsSigners?.singleOrNull()
            } else {
                manager.getPackageInfo(packageName, PackageManager.GET_SIGNATURES).signatures?.singleOrNull()
            } ?: return null
            MessageDigest.getInstance("SHA-256").digest(signature.toByteArray()).joinToString("") {
                "%02x".format(Locale.ROOT, it.toInt() and 0xff)
            }
        } catch (_: PackageManager.NameNotFoundException) {
            null
        }
    }

    private fun httpsOrigin(domain: String): Origin? {
        val host = try {
            IDN.toASCII(domain.trimEnd('.'), IDN.USE_STD3_ASCII_RULES).lowercase(Locale.ROOT)
        } catch (_: IllegalArgumentException) {
            return null
        }
        if (host.length > 253 || '.' !in host || !hostname.matches(host)) return null
        return Origin("https://$host", host)
    }

    private companion object {
        val hostname = Regex("[a-z0-9-]+(?:\\.[a-z0-9-]+)+")
        val currentPassword = Regex("(?:current|old)[\\s_-]*pass|текущ.{0,6}парол|старый пароль")
        val newPassword = Regex("new[\\s_-]*pass|pass(?:word)?[\\s_-]*new|новый пароль")
        val usernameLabel = Regex("user[\\s_-]*name|e[\\s_-]*mail|логин")

        // Release certificates from Google's published list of trusted browser origins.
        // https://www.gstatic.com/gpm-passkeys-privileged-apps/apps.json
        val browserSigners = mapOf(
            "com.android.chrome" to "f0fd6c5b410f25cb25c3b53346c8972fae30f8ee7411df910480ad6b2d60db83",
            "org.mozilla.firefox" to "a78b62a5165b4494b2fead9e76a280d22d937fee6251aece599446b2ea319b04",
            "com.microsoft.emmx" to "01e1999710a82c2749b4d50c445dc85d670b6136089d0a766a73827c82a1eac9",
            "com.brave.browser" to "9c2db705135fdbfbbc585b3edf3d7123d4dc67c94ffd306361c1d79bbf18ac",
            "com.sec.android.app.sbrowser" to "34df0e7a9f1cf1892e45c056b4973cd81ccf148a4050d11aea4ac5a65f900a42",
        )
    }
}
