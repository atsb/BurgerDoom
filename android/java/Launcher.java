package org.atsb.burgerdoom;

import android.app.Application;
import androidx.activity.ComponentActivity;
import androidx.activity.result.ActivityResultLauncher;
import androidx.activity.result.contract.ActivityResultContracts.OpenDocumentTree;
import androidx.lifecycle.AndroidViewModel;
import androidx.lifecycle.MutableLiveData;
import androidx.lifecycle.ViewModelProvider;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.view.Gravity;
import android.widget.*;
import java.io.IOException;


public final class Launcher extends ComponentActivity {
    private ImportModel model;
    private final ActivityResultLauncher<Uri> picker = registerForActivityResult(
        new OpenDocumentTree(), uri -> { if (uri != null) model.install(uri); });
    private Button load;
    private TextView status;

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        model = new ViewModelProvider(this).get(ImportModel.class);
        int dp = Math.round(16 * getResources().getDisplayMetrics().density);
        ScrollView scroll = new ScrollView(this);
        scroll.setFillViewport(true);
        LinearLayout panel = new LinearLayout(this);
        panel.setPadding(2 * dp, dp, 2 * dp, dp);
        panel.setOrientation(LinearLayout.VERTICAL);
        panel.setGravity(Gravity.CENTER);
        TextView title = new TextView(this);
        title.setText(getTitle());
        title.setGravity(Gravity.CENTER);
        title.setTextSize(28);
        panel.addView(title, LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        status = new TextView(this);

        status.setGravity(Gravity.CENTER);
        status.setSingleLine(false);
        status.setMaxWidth(28 * dp);
        status.setPadding(0, dp, 0, dp);
        status.setTextSize(16);
        panel.addView(status, LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        load = new Button(this);
        load.setText("Load Data");
        load.setAllCaps(false);
        load.setOnClickListener(v -> picker.launch(null));
        panel.addView(load, LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        scroll.addView(panel);
        setContentView(scroll);
        load.setEnabled(false);
        model.state.observe(this, message -> {
            if (message == null) { play(); return; }
            boolean busy = message.isEmpty();
            status.setText(busy ? "Preparing game data..." : message);
            load.setEnabled(!busy);
            if (!busy) load.requestFocus();
        });
    }

    private void play() {
        startActivity(new Intent(this, GameActivity.class));
        finish();
    }

    public static final class ImportModel extends AndroidViewModel {
        private static final ExecutorService IO = Executors.newSingleThreadExecutor();
        private final MutableLiveData<String> state = new MutableLiveData<>("");
        private final GameImport importer;

        public ImportModel(Application app) {
            super(app);
            importer = new GameImport(app);
            IO.execute(() -> {
                try {
                    if (!importer.ready()) {
                        state.postValue("Select the folder containing REZFILE, Music and Sounds.\nUse a gamepad or keyboard and mouse.");
                        return;
                    }
                    state.postValue(null);
                } catch (IOException e) {
                    state.postValue("Select the game folder again. " + e.getMessage());
                }
            });
        }

        void install(Uri tree) {
            state.setValue("");
            IO.execute(() -> {
                try {
                    importer.install(tree);
                    state.postValue(null);
                } catch (Exception e) {
                    try { importer.discard(); }
                    catch (IOException cleanup) { e.addSuppressed(cleanup); }
                    state.postValue("Import failed. " + e.getMessage());
                }
            });
        }

    }
}
