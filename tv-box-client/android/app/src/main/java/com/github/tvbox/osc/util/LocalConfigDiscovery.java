package com.github.tvbox.osc.util;

import android.content.Context;
import android.net.nsd.NsdManager;
import android.net.nsd.NsdServiceInfo;
import android.net.wifi.WifiManager;
import android.os.Handler;
import android.os.Looper;
import android.text.TextUtils;

import java.net.InetAddress;
import java.util.concurrent.atomic.AtomicBoolean;

/** Discovers a TVBoxServer on the local network without blocking app startup. */
public final class LocalConfigDiscovery {
    private static final String SERVICE_TYPE = "_tvboxserver._tcp.";
    private static final long DISCOVERY_TIMEOUT_MS = 2200;

    public interface Callback {
        void onComplete(String configUrl);
    }

    private LocalConfigDiscovery() { }

    public static void discover(Context context, Callback callback) {
        Context appContext = context.getApplicationContext();
        NsdManager manager = (NsdManager) appContext.getSystemService(Context.NSD_SERVICE);
        Handler mainHandler = new Handler(Looper.getMainLooper());
        AtomicBoolean completed = new AtomicBoolean(false);
        WifiManager.MulticastLock multicastLock = null;
        try {
            WifiManager wifi = (WifiManager) appContext.getSystemService(Context.WIFI_SERVICE);
            if (wifi != null) {
                multicastLock = wifi.createMulticastLock("TVBoxServerDiscovery");
                multicastLock.setReferenceCounted(false);
                multicastLock.acquire();
            }
        } catch (Exception ignored) { }

        final WifiManager.MulticastLock lock = multicastLock;
        final NsdManager.DiscoveryListener[] listenerRef = new NsdManager.DiscoveryListener[1];
        Runnable finish = () -> {
            if (!completed.compareAndSet(false, true)) return;
            if (manager != null && listenerRef[0] != null) {
                try { manager.stopServiceDiscovery(listenerRef[0]); } catch (IllegalArgumentException ignored) { }
            }
            if (lock != null && lock.isHeld()) lock.release();
            mainHandler.post(() -> callback.onComplete(null));
        };
        mainHandler.postDelayed(finish, DISCOVERY_TIMEOUT_MS);

        if (manager == null) return;
        NsdManager.ResolveListener resolveListener = new NsdManager.ResolveListener() {
            @Override public void onResolveFailed(NsdServiceInfo serviceInfo, int errorCode) { }

            @Override public void onServiceResolved(NsdServiceInfo serviceInfo) {
                if (completed.get()) return;
                String path = serviceInfo.getAttributes().containsKey("path")
                        ? new String(serviceInfo.getAttributes().get("path")) : "config.json";
                if (!"config.json".equals(path)) return;
                InetAddress host = serviceInfo.getHost();
                if (host == null || serviceInfo.getPort() <= 0) return;
                String url = "http://" + host.getHostAddress() + ":" + serviceInfo.getPort() + "/" + path;
                mainHandler.removeCallbacks(finish);
                if (completed.compareAndSet(false, true)) {
                    try { manager.stopServiceDiscovery(listenerRef[0]); } catch (Exception ignored) { }
                    if (lock != null && lock.isHeld()) lock.release();
                    mainHandler.post(() -> callback.onComplete(url));
                }
            }
        };

        listenerRef[0] = new NsdManager.DiscoveryListener() {
            @Override public void onDiscoveryStarted(String serviceType) { }
            @Override public void onStartDiscoveryFailed(String serviceType, int errorCode) { finish.run(); }
            @Override public void onStopDiscoveryFailed(String serviceType, int errorCode) { }
            @Override public void onDiscoveryStopped(String serviceType) { }
            @Override public void onServiceLost(NsdServiceInfo serviceInfo) { }
            @Override public void onServiceFound(NsdServiceInfo serviceInfo) {
                if (!completed.get() && !TextUtils.isEmpty(serviceInfo.getServiceName())) {
                    try { manager.resolveService(serviceInfo, resolveListener); } catch (IllegalArgumentException ignored) { }
                }
            }
        };
        try {
            manager.discoverServices(SERVICE_TYPE, NsdManager.PROTOCOL_DNS_SD, listenerRef[0]);
        } catch (Exception ignored) {
            finish.run();
        }
    }
}
