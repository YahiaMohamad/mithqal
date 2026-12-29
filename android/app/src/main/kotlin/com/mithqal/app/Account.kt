package com.mithqal.app

import android.app.Activity
import android.os.CancellationSignal
import androidx.core.content.ContextCompat
import androidx.credentials.ClearCredentialStateRequest
import androidx.credentials.CredentialManager
import androidx.credentials.CredentialManagerCallback
import androidx.credentials.CredentialOption
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import androidx.credentials.GetCredentialResponse
import androidx.credentials.exceptions.ClearCredentialException
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.GetCredentialException
import androidx.credentials.exceptions.NoCredentialException
import com.google.android.libraries.identity.googleid.GetGoogleIdOption
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import com.google.firebase.FirebaseApp
import com.google.firebase.FirebaseOptions
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.auth.GoogleAuthProvider

/** Optional Google sign-in, same flow as the other apps. */
class Account(private val activity: Activity) {
    private val auth: FirebaseAuth? by lazy {
        if (BuildConfig.FIREBASE_PROJECT_ID.isBlank() || BuildConfig.FIREBASE_WEB_CLIENT_ID.isBlank()) {
            null
        } else {
            runCatching {
                val app = FirebaseApp.getApps(activity).firstOrNull() ?: FirebaseApp.initializeApp(
                    activity,
                    FirebaseOptions.Builder()
                        .setApiKey(BuildConfig.FIREBASE_API_KEY)
                        .setApplicationId(BuildConfig.FIREBASE_APP_ID)
                        .setProjectId(BuildConfig.FIREBASE_PROJECT_ID)
                        .build(),
                )
                FirebaseAuth.getInstance(app)
            }.getOrNull()
        }
    }

    private val manager by lazy { CredentialManager.create(activity) }

    fun state(): Map<String, Any> =
        mapOf("ready" to (auth != null), "email" to (auth?.currentUser?.email ?: ""))

    /** Calls back with null on success, else "cancelled", "noAccount" or "failed". */
    fun signIn(done: (String?) -> Unit) {
        if (auth == null) return done("failed")
        // The quick sheet first; some phones find no account there, so fall
        // back to the full account chooser.
        request(
            GetGoogleIdOption.Builder()
                .setFilterByAuthorizedAccounts(false)
                .setServerClientId(BuildConfig.FIREBASE_WEB_CLIENT_ID)
                .build(),
            done,
        ) {
            request(
                GetSignInWithGoogleOption.Builder(BuildConfig.FIREBASE_WEB_CLIENT_ID).build(),
                done,
            ) { done("noAccount") }
        }
    }

    private fun request(option: CredentialOption, done: (String?) -> Unit, noCredential: () -> Unit) {
        manager.getCredentialAsync(
            activity,
            GetCredentialRequest.Builder().addCredentialOption(option).build(),
            CancellationSignal(),
            ContextCompat.getMainExecutor(activity),
            object : CredentialManagerCallback<GetCredentialResponse, GetCredentialException> {
                override fun onResult(result: GetCredentialResponse) = finish(result, done)

                override fun onError(e: GetCredentialException) = when (e) {
                    is GetCredentialCancellationException -> done("cancelled")
                    is NoCredentialException -> noCredential()
                    else -> done("failed")
                }
            },
        )
    }

    private fun finish(response: GetCredentialResponse, done: (String?) -> Unit) {
        val credential = response.credential
        if (credential !is CustomCredential ||
            credential.type != GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL
        ) {
            return done("failed")
        }
        try {
            val token = GoogleIdTokenCredential.createFrom(credential.data).idToken
            auth!!.signInWithCredential(GoogleAuthProvider.getCredential(token, null))
                .addOnCompleteListener { done(if (it.isSuccessful) null else "failed") }
        } catch (_: Exception) {
            done("failed")
        }
    }

    fun signOut() {
        auth?.signOut() ?: return
        manager.clearCredentialStateAsync(
            ClearCredentialStateRequest(),
            CancellationSignal(),
            ContextCompat.getMainExecutor(activity),
            object : CredentialManagerCallback<Void?, ClearCredentialException> {
                override fun onResult(result: Void?) {}
                override fun onError(e: ClearCredentialException) {}
            },
        )
    }
}
