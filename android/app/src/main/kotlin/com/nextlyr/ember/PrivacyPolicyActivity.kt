package com.nextlyr.ember

import io.flutter.embedding.android.FlutterActivity

/** Shows only public policy text when Health Connect requests the rationale. */
class PrivacyPolicyActivity : FlutterActivity() {
    override fun getDartEntrypointFunctionName(): String = "showEmberPrivacyPolicy"
}
