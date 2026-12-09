package com.example.multivault

import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.service.autofill.AutofillService
import android.service.autofill.Dataset
import android.service.autofill.FillCallback
import android.service.autofill.FillRequest
import android.service.autofill.FillResponse
import android.service.autofill.InlinePresentation
import android.service.autofill.SaveCallback
import android.service.autofill.SaveInfo
import android.service.autofill.SaveRequest
import android.view.autofill.AutofillId
import android.widget.RemoteViews
import androidx.annotation.RequiresApi
import androidx.autofill.inline.UiVersions
import androidx.autofill.inline.v1.InlineSuggestionUi

@RequiresApi(Build.VERSION_CODES.O)
class MultivaultAutofillService : AutofillService() {

    override fun onFillRequest(
        request: FillRequest,
        cancellationSignal: CancellationSignal,
        callback: FillCallback,
    ) {
        val structure = request.fillContexts.lastOrNull()?.structure
        val target = structure?.let { AutofillForm(this, it).target() }
        if (target == null || cancellationSignal.isCanceled) {
            callback.onSuccess(null)
            return
        }

        val generate = target.password.role == AutofillForm.Role.NEW_PASSWORD
        val maxLength = listOfNotNull(target.password, target.confirmation)
            .map { it.maxLength }.filter { it > 0 }.minOrNull() ?: 0
        if (generate && maxLength in 1..11) {
            callback.onSuccess(null)
            return
        }
        val mode = if (generate) AutofillSession.GENERATE else AutofillSession.FILL
        val session = AutofillSession(
            mode = mode,
            origin = target.origin,
            username = target.username?.value?.take(255),
            password = target.password.id,
            usernameField = target.username?.id,
            confirmation = target.confirmation?.id,
            maxPasswordLength = maxLength,
        )
        val intent = AutofillSession.launch(this, session)
        val label = getString(if (generate) R.string.autofill_generate else R.string.autofill_fill)
        val builder = Dataset.Builder(autofillPresentation(this, label))
            .setAuthentication(intent.intentSender)
        for (field in listOfNotNull(session.password, session.usernameField, session.confirmation).distinct()) {
            builder.setValue(field, null)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            setInlineSuggestion(builder, request, label)
        }

        val response = FillResponse.Builder().addDataset(builder.build())
        if (!generate && Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val types = SaveInfo.SAVE_DATA_TYPE_PASSWORD or
                (if (session.usernameField != null) SaveInfo.SAVE_DATA_TYPE_USERNAME else 0)
            val save = SaveInfo.Builder(types, arrayOf(target.password.id))
            session.usernameField?.let { save.setOptionalIds(arrayOf(it)) }
            response.setSaveInfo(save.build()).setClientState(Bundle().apply {
                putString("origin", target.origin.key)
                putParcelable("password", target.password.id)
                putParcelable("username", session.usernameField)
            })
        }
        callback.onSuccess(response.build())
    }

    @Suppress("DEPRECATION")
    override fun onSaveRequest(request: SaveRequest, callback: SaveCallback) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) {
            callback.onFailure(getString(R.string.autofill_save_failed))
            return
        }
        val state = request.clientState
        val origin = state?.getString("origin")
        val passwordId = state?.getParcelable<AutofillId>("password")
        val usernameId = state?.getParcelable<AutofillId>("username")
        val structure = request.fillContexts.lastOrNull()?.structure
        if (origin == null || passwordId == null || structure == null) {
            callback.onFailure(getString(R.string.autofill_save_failed))
            return
        }

        val fields = AutofillForm(this, structure).fields.filter { it.origin.key == origin }
        val password = fields.singleOrNull { it.id == passwordId && it.role == AutofillForm.Role.PASSWORD }
        val value = password?.value
        if (password == null || value.isNullOrEmpty() || value.length > 4096) {
            callback.onFailure(getString(R.string.autofill_save_failed))
            return
        }
        val username = fields.singleOrNull { it.id == usernameId && it.role == AutofillForm.Role.USERNAME }
        val intent = AutofillSession.launch(this, AutofillSession(
            mode = AutofillSession.SAVE,
            origin = password.origin,
            username = username?.value?.take(255),
            passwordToSave = value,
        ))
        callback.onSuccess(intent.intentSender)
    }

    @RequiresApi(Build.VERSION_CODES.R)
    private fun setInlineSuggestion(builder: Dataset.Builder, request: FillRequest, label: String) {
        val spec = request.inlineSuggestionsRequest?.inlinePresentationSpecs?.firstOrNull {
            UiVersions.INLINE_UI_VERSION_1 in UiVersions.getVersions(it.style)
        } ?: return
        val attribution = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE,
        )
        val slice = InlineSuggestionUi.newContentBuilder(attribution).setTitle(label).build().slice
        builder.setInlinePresentation(InlinePresentation(slice, spec, false))
    }
}
