package vn.antam.app.push;

import android.util.Log;

import androidx.annotation.NonNull;

import com.google.firebase.messaging.RemoteMessage;

import io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingService;
import vn.antam.app.sync.BackgroundSync;

/**
 * Replaces the Firebase plugin's service (see AndroidManifest.xml) and keeps everything it does.
 * <p>
 * The backend tells an elder phone "the schedule changed" or "a child marked the dose" with a data-only push.
 * With the app closed, Flutter never sees it, so this runs the same headless sync as the periodic background job:
 * download the schedule, re-arm the alarms, stop a dose that was answered. Caregiver phones have background sync
 * turned off, so for them this does nothing extra.
 */
public class AnTamMessagingService extends FlutterFirebaseMessagingService {

    @Override
    public void onMessageReceived(@NonNull RemoteMessage message) {
        super.onMessageReceived(message);
        String kind = message.getData().get("kind");
        if (("SCHEDULE_CHANGED".equals(kind) || "DOSE_MARKED".equals(kind)) && BackgroundSync.isEnabled(this)) {
            Log.i("AnTamSync", "push " + kind + ": syncing now");
            // onMessageReceived runs on a worker thread and the system keeps the process alive while it runs:
            // wait for the sync (up to 20 s) so a strict battery saver does not freeze it halfway.
            java.util.concurrent.CountDownLatch finished = new java.util.concurrent.CountDownLatch(1);
            BackgroundSync.runFromAlarm(getApplicationContext(), finished::countDown);
            try {
                if (!finished.await(20, java.util.concurrent.TimeUnit.SECONDS)) {
                    Log.w("AnTamSync", "push sync still running after 20 s");
                }
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
            }
        }
    }
}
