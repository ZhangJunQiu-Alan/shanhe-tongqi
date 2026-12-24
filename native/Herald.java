package com.shanhe.tongqi;

import android.app.ActivityManager;
import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.job.JobInfo;
import android.app.job.JobParameters;
import android.app.job.JobScheduler;
import android.app.job.JobService;
import android.content.BroadcastReceiver;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;

/** 军情传报：离线时定期向服务器询问战事，另为营建、归营等已知时刻定闹铃。不经第三方推送。 */
public class Herald extends JobService {
	private static final int JOB = 7301, SLOTS = 8;
	private static final long EVERY = 15 * 60 * 1000L;

	private static SharedPreferences prefs(Context c) {
		return c.getSharedPreferences("herald", Context.MODE_PRIVATE);
	}

	/** base 如 https://host；since 为服务器时刻；notices 为 [{"at":本机毫秒,"text":…}]。 */
	public static void arm(Context c, String base, String token, String lang, String title, String since, String notices) {
		prefs(c).edit().putString("base", base).putString("token", token).putString("lang", lang)
			.putString("title", title).putLong("since", Long.parseLong(since)).apply();
		JobScheduler jobs = (JobScheduler) c.getSystemService(Context.JOB_SCHEDULER_SERVICE);
		if (jobs.getPendingJob(JOB) == null)
			jobs.schedule(new JobInfo.Builder(JOB, new ComponentName(c, Herald.class))
				.setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY).setPeriodic(EVERY).setPersisted(true).build());
		try {
			JSONArray list = new JSONArray(notices);
			AlarmManager alarms = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
			for (int i = 0; i < SLOTS; i++) {
				PendingIntent p = bell(c, i, i < list.length() ? list.getJSONObject(i).getString("text") : "");
				if (i < list.length()) alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, list.getJSONObject(i).getLong("at"), p);
				else alarms.cancel(p);
			}
		} catch (Exception e) {
			android.util.Log.w("Herald", e);
		}
	}

	public static void disarm(Context c) {
		prefs(c).edit().clear().apply();
		((JobScheduler) c.getSystemService(Context.JOB_SCHEDULER_SERVICE)).cancel(JOB);
		AlarmManager alarms = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
		for (int i = 0; i < SLOTS; i++) alarms.cancel(bell(c, i, ""));
	}

	public static void clear(Context c) {
		((NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE)).cancelAll();
	}

	private static PendingIntent bell(Context c, int slot, String text) {
		return PendingIntent.getBroadcast(c, slot, new Intent(c, Bell.class).putExtra("slot", slot).putExtra("text", text),
			PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
	}

	private static boolean watching() {
		ActivityManager.RunningAppProcessInfo i = new ActivityManager.RunningAppProcessInfo();
		ActivityManager.getMyMemoryState(i);
		return i.importance == ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND;
	}

	private static void post(Context c, int id, String text, boolean urgent) {
		NotificationManager m = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
		String channel = urgent ? "war" : "city";
		boolean en = "en".equals(prefs(c).getString("lang", "zh"));
		if (Build.VERSION.SDK_INT >= 26)
			m.createNotificationChannel(new NotificationChannel(channel, urgent ? (en ? "War alerts" : "战事") : (en ? "City and teams" : "城务与队伍"),
				urgent ? NotificationManager.IMPORTANCE_HIGH : NotificationManager.IMPORTANCE_DEFAULT));
		Notification.Builder b = Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(c, channel) : new Notification.Builder(c);
		Intent open = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
		m.notify(id, b.setSmallIcon(c.getResources().getIdentifier("herald", "drawable", c.getPackageName()))
			.setContentTitle(prefs(c).getString("title", "")).setContentText(text).setStyle(new Notification.BigTextStyle().bigText(text))
			.setColor(0xff8a3a26).setAutoCancel(true)
			.setContentIntent(PendingIntent.getActivity(c, 0, open, PendingIntent.FLAG_IMMUTABLE)).build());
	}

	public static class Bell extends BroadcastReceiver {
		@Override
		public void onReceive(Context c, Intent i) {
			String text = i.getStringExtra("text");
			if (text != null && !text.isEmpty() && !watching()) post(c, i.getIntExtra("slot", 0), text, false);
		}
	}

	@Override
	public boolean onStartJob(JobParameters job) {
		new Thread(() -> {
			try {
				ask();
			} catch (Exception e) {
				android.util.Log.w("Herald", e);
			}
			jobFinished(job, false);
		}).start();
		return true;
	}

	@Override
	public boolean onStopJob(JobParameters job) {
		return false;
	}

	private void ask() throws Exception {
		SharedPreferences p = prefs(this);
		String base = p.getString("base", ""), token = p.getString("token", "");
		if (watching() || base.isEmpty() || token.isEmpty()) return;
		HttpURLConnection h = (HttpURLConnection) new URL(base + "/alerts?since=" + p.getLong("since", 0)).openConnection();
		h.setRequestProperty("Authorization", "Bearer " + token);
		h.setInstanceFollowRedirects(false);
		h.setConnectTimeout(10000);
		h.setReadTimeout(10000);
		try {
			if (h.getResponseCode() != 200) return;
			ByteArrayOutputStream out = new ByteArrayOutputStream();
			byte[] buf = new byte[4096];
			try (InputStream in = h.getInputStream()) {
				for (int n; (n = in.read(buf)) > 0 && out.size() < 65536; ) out.write(buf, 0, n);
			}
			JSONObject d = new JSONObject(out.toString("UTF-8"));
			JSONArray list = d.getJSONArray("alerts");
			String lang = "en".equals(p.getString("lang", "zh")) ? "en" : "zh";
			for (int i = Math.max(0, list.length() - 4); i < list.length(); i++) {
				JSONObject a = list.getJSONObject(i);
				post(this, 100 + (int) (a.getLong("at") / 1000 % 100000), a.getString(lang), true);
			}
			// 询问途中若已回到游戏或注销，不覆盖新值
			if (token.equals(prefs(this).getString("token", ""))) p.edit().putLong("since", d.getLong("now")).apply();
		} finally {
			h.disconnect();
		}
	}
}
