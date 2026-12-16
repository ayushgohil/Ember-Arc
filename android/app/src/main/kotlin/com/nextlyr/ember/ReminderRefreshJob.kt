package com.nextlyr.ember

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.TimeUnit

/** Extends the dated alarms even when Ember has not been opened in days. */
class ReminderRefreshJob : JobService() {
    companion object {
        const val CHANNEL = "com.nextlyr.ember/reminder_refresh"
        private const val JOB_ID = 2101

        fun setEnabled(context: Context, enabled: Boolean) {
            val scheduler = context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler
            if (!enabled) {
                scheduler.cancel(JOB_ID)
            } else if (scheduler.getPendingJob(JOB_ID) == null) {
                val job = JobInfo.Builder(JOB_ID, ComponentName(context, ReminderRefreshJob::class.java))
                    .setPeriodic(TimeUnit.DAYS.toMillis(1))
                    .setPersisted(true)
                    .build()
                check(scheduler.schedule(job) == JobScheduler.RESULT_SUCCESS)
            }
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var engine: FlutterEngine? = null
    private var active: JobParameters? = null
    private val timeout = Runnable { active?.let { finish(it, true) } }

    override fun onStartJob(params: JobParameters): Boolean {
        active = params
        handler.postDelayed(timeout, 90_000L)
        try {
            val loader = FlutterInjector.instance().flutterLoader()
            loader.startInitialization(applicationContext)
            loader.ensureInitializationCompleteAsync(applicationContext, null, handler, Runnable {
                if (active !== params) return@Runnable
                try {
                    val worker = FlutterEngine(applicationContext)
                    engine = worker
                    MethodChannel(worker.dartExecutor.binaryMessenger, CHANNEL)
                        .setMethodCallHandler { call, result ->
                            if (call.method == "finished") {
                                result.success(null)
                                handler.post { finish(params, call.arguments != true) }
                            } else {
                                result.notImplemented()
                            }
                        }
                    worker.dartExecutor.executeDartEntrypoint(
                        DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "refreshEmberReminders")
                    )
                } catch (error: Exception) {
                    Log.w("Ember", "Could not start the reminder worker", error)
                    finish(params, true)
                }
            })
        } catch (error: Exception) {
            Log.w("Ember", "Could not initialise the reminder worker", error)
            handler.post { finish(params, true) }
        }
        return true
    }

    private fun finish(params: JobParameters, retry: Boolean) {
        if (active !== params) return
        cleanUp()
        jobFinished(params, retry)
    }

    override fun onStopJob(params: JobParameters): Boolean {
        cleanUp()
        return true
    }

    private fun cleanUp() {
        active = null
        handler.removeCallbacks(timeout)
        engine?.destroy()
        engine = null
    }
}
