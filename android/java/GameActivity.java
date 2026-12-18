package org.atsb.burgerdoom;

import android.os.Build;
import android.view.InputDevice;
import android.view.MotionEvent;
import android.view.View;
import android.view.WindowInsets;
import android.view.WindowInsetsController;
import android.view.WindowManager;
import org.libsdl.app.SDLActivity;

public final class GameActivity extends SDLActivity {
    private static final long BAR_TIMEOUT_MS = 3000;
    private final Runnable hideBars = () -> {
        if (hasWindowFocus() && !isFinishing()) setBarsVisible(false);
    };

    @Override protected boolean sendCommand(int command, Object data) {
        boolean sent = super.sendCommand(command, data);
        if (sent && command == COMMAND_CHANGE_WINDOW_STYLE) {
            // Queue behind SDL's own style update, including native window creation.
            getWindow().getDecorView().post(hideBars);
        }
        return sent;
    }

    @Override public void onWindowFocusChanged(boolean focused) {
        super.onWindowFocusChanged(focused);
        View decor = getWindow().getDecorView();
        decor.removeCallbacks(hideBars);
        if (focused) decor.post(hideBars);
    }

    @Override public boolean dispatchTouchEvent(MotionEvent event) {
        if (!event.isFromSource(InputDevice.SOURCE_TOUCHSCREEN))
            return super.dispatchTouchEvent(event);

        // Only the system bars respond to finger input. Leave SDL mouse input alone.
        View decor = getWindow().getDecorView();
        decor.removeCallbacks(hideBars);
        if (event.getActionMasked() == MotionEvent.ACTION_DOWN) setBarsVisible(true);
        decor.postDelayed(hideBars, BAR_TIMEOUT_MS);
        return true;
    }

    @SuppressWarnings("deprecation")
    private void setBarsVisible(boolean visible) {
        // SDL starts in windowed mode and sets legacy flags even on newer devices.
        getWindow().clearFlags(WindowManager.LayoutParams.FLAG_FORCE_NOT_FULLSCREEN |
                               WindowManager.LayoutParams.FLAG_FULLSCREEN);
        if (Build.VERSION.SDK_INT >= 30) {
            if (Build.VERSION.SDK_INT < 35) getWindow().setDecorFitsSystemWindows(false);
            WindowInsetsController controller = getWindow().getInsetsController();
            if (controller == null) return;
            controller.setSystemBarsBehavior(WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
            if (visible) controller.show(WindowInsets.Type.systemBars());
            else controller.hide(WindowInsets.Type.systemBars());
        } else {
            int flags = View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN |
                        View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION;
            if (!visible) flags |= View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY |
                                   View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION;
            getWindow().getDecorView().setSystemUiVisibility(flags);
        }
    }

    @Override protected void onDestroy() {
        getWindow().getDecorView().removeCallbacks(hideBars);
        super.onDestroy();
    }
}
