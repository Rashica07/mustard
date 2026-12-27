package com.kiqa.mustard

import android.content.Context
import android.content.Intent
import androidx.compose.runtime.Composable

/** The design preview does not exist in release builds. */
object DebugTools {
    @Suppress("UNUSED_PARAMETER") fun read(context: Context, intent: Intent, app: AppModel) = Unit
    @Suppress("UNUSED_PARAMETER") @Composable fun PreviewBar(app: AppModel) = Unit
    @Suppress("UNUSED_PARAMETER") @Composable fun MoreRow(app: AppModel) = Unit
}
