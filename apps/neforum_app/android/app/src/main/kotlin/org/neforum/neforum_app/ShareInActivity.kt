package org.neforum.neforum_app

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * Takes what another app shares to NEFORUM and shows the one running NEFORUM
 * (or starts it). Invisible. It stays until the files are copied, because
 * Android takes back the right to read them when this activity ends.
 */
class ShareInActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Brought back by the system: the share was taken the first time.
        if (savedInstanceState != null) {
            finish()
            return
        }
        IncomingShareChannel.receive(applicationContext, intent) { finish() }
        startActivity(
            Intent(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        )
    }
}
