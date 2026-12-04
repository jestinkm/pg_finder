package com.example.pg_finderr

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Bundle
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class DailyQuoteWidgetProvider : HomeWidgetProvider() {

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)

        when (intent.action) {
            ACTION_REFRESH_QUOTE,
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED -> {
                val appWidgetManager = AppWidgetManager.getInstance(context)
                val requestedIds = intent.getIntArrayExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS)
                val appWidgetIds = if (requestedIds != null && requestedIds.isNotEmpty()) {
                    requestedIds
                } else {
                    appWidgetManager.getAppWidgetIds(
                        ComponentName(context, DailyQuoteWidgetProvider::class.java)
                    )
                }

                if (appWidgetIds.isNotEmpty()) {
                    onUpdate(
                        context,
                        appWidgetManager,
                        appWidgetIds,
                        HomeWidgetPlugin.getData(context)
                    )
                }
            }
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        for (appWidgetId in appWidgetIds) {
            val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
            updateAppWidget(context, appWidgetManager, appWidgetId, widgetData, options)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        val widgetData = HomeWidgetPlugin.getData(context)
        updateAppWidget(context, appWidgetManager, appWidgetId, widgetData, newOptions)
    }

    private fun updateAppWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        widgetData: SharedPreferences,
        options: Bundle
    ) {
        val views = RemoteViews(context.packageName, R.layout.daily_quote_widget)

        val storedQuote = widgetData.getString(KEY_QUOTE_TEXT, null)?.trim().orEmpty()
        val quoteText = if (storedQuote.isNotEmpty()) {
            storedQuote.trim('"', '“', '”', ' ')
        } else {
            context.getString(R.string.widget_default_quote)
        }

        val author = widgetData.getString(KEY_QUOTE_AUTHOR, null)?.trim().orEmpty()
        val category = widgetData.getString(KEY_QUOTE_CATEGORY, null)?.trim().orEmpty()
        val storedDate = widgetData.getString(KEY_QUOTE_DATE, null)?.trim().orEmpty()

        val displayDate = formatDisplayDate(storedDate)
        val footerDateText = if (category.isNotEmpty()) {
            "$displayDate • $category"
        } else {
            displayDate
        }

        views.setTextViewText(R.id.widget_quote_text, "“$quoteText”")
        views.setTextViewText(R.id.widget_quote_date, footerDateText)

        if (author.isNotEmpty()) {
            views.setTextViewText(R.id.widget_quote_author, "— $author")
            views.setViewVisibility(R.id.widget_quote_author, View.VISIBLE)
        } else {
            views.setViewVisibility(R.id.widget_quote_author, View.GONE)
        }

        applyResponsiveLayout(views, options)

        val launchIntent = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse(WIDGET_LAUNCH_URI)
        )
        views.setOnClickPendingIntent(R.id.widget_root, launchIntent)
        views.setOnClickPendingIntent(R.id.widget_open_cta, launchIntent)

        val refreshIntent = Intent(context, DailyQuoteWidgetProvider::class.java).apply {
            action = ACTION_REFRESH_QUOTE
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, intArrayOf(appWidgetId))
        }
        val refreshPendingIntent = PendingIntent.getBroadcast(
            context,
            appWidgetId,
            refreshIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        views.setOnClickPendingIntent(R.id.widget_refresh_button, refreshPendingIntent)

        appWidgetManager.updateAppWidget(appWidgetId, views)
    }

    private fun applyResponsiveLayout(views: RemoteViews, options: Bundle) {
        val minWidth = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 250)
        val minHeight = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 110)

        val (maxLines, textSizeSp) = when {
            minHeight < 115 -> Pair(3, 13f)
            minHeight < 175 -> Pair(4, 14f)
            else -> Pair(7, 15f)
        }
        views.setInt(R.id.widget_quote_text, "setMaxLines", maxLines)
        views.setTextViewTextSize(
            R.id.widget_quote_text,
            TypedValue.COMPLEX_UNIT_SP,
            textSizeSp
        )

        views.setViewVisibility(
            R.id.widget_open_cta,
            if (minWidth < 210) View.GONE else View.VISIBLE
        )
        views.setViewVisibility(
            R.id.widget_heading_text,
            if (minWidth < 190) View.GONE else View.VISIBLE
        )
    }

    private fun formatDisplayDate(rawDate: String): String {
        val outputFormat = SimpleDateFormat("dd MMM yyyy", Locale.getDefault())
        if (rawDate.isNotEmpty()) {
            val isoFormat = SimpleDateFormat("yyyy-MM-dd", Locale.US)
            try {
                val parsed = isoFormat.parse(rawDate)
                if (parsed != null) {
                    return outputFormat.format(parsed)
                }
            } catch (_: Exception) {
                return rawDate
            }
            return rawDate
        }
        return outputFormat.format(Date())
    }

    companion object {
        const val ACTION_REFRESH_QUOTE = "com.example.pg_finderr.ACTION_REFRESH_QUOTE"
        private const val WIDGET_LAUNCH_URI = "pgfinder://notifications"
        private const val KEY_QUOTE_TEXT = "quote_text"
        private const val KEY_QUOTE_AUTHOR = "quote_author"
        private const val KEY_QUOTE_CATEGORY = "quote_category"
        private const val KEY_QUOTE_DATE = "quote_date"
    }
}
