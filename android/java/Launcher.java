package org.atsb.burgerdoom;

import android.app.Activity;
import android.content.Intent;
import android.database.Cursor;
import android.net.Uri;
import android.os.Bundle;
import android.provider.DocumentsContract;
import android.provider.DocumentsContract.Document;
import android.view.Gravity;
import android.widget.*;
import java.io.*;

import java.nio.file.Files;
import java.util.HashSet;

public final class Launcher extends Activity {
    private File game;
    private Button load;
    private TextView status;

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        game = new File(getFilesDir(), "game");
        if (game.isDirectory()) { play(); return; }
        LinearLayout panel = new LinearLayout(this);
        panel.setOrientation(LinearLayout.VERTICAL);
        panel.setGravity(Gravity.CENTER);
        TextView title = new TextView(this);
        title.setText("Doom 3DO Launcher");
        title.setTextSize(28);
        panel.addView(title);
        status = new TextView(this);
        status.setText("Select the folder containing REZFILE, Music and Sounds. Use a gamepad or keyboard and mouse.");
        status.setGravity(Gravity.CENTER);
        panel.addView(status);
        load = new Button(this);
        load.setText("Load Data");
        load.setAllCaps(false);
        load.setOnClickListener(v -> startActivityForResult(new Intent(Intent.ACTION_OPEN_DOCUMENT_TREE), 1));
        panel.addView(load);
        setContentView(panel);
        load.requestFocus();
    }

    private void play() {
        startActivity(new Intent(this, org.libsdl.app.SDLActivity.class));
        finish();
    }

    @Override protected void onActivityResult(int request, int result, Intent data) {
        super.onActivityResult(request, result, data);
        if (request != 1 || result != RESULT_OK || data == null || data.getData() == null) return;
        Uri tree = data.getData();
        load.setEnabled(false);
        status.setText("Copying game data...");
        new Thread(() -> {
            try {
                File stage = new File(getFilesDir(), "incoming");
                if (stage.exists()) remove(stage);
                copy(tree, DocumentsContract.getTreeDocumentId(tree), stage, new HashSet<>());
                try (DataInputStream in = new DataInputStream(new FileInputStream(new File(stage, "REZFILE")))) {
                    if (in.readInt() != 0x42524752 || in.readInt() <= 0 ||
                        Integer.toUnsignedLong(in.readInt()) + 12 > new File(stage,"REZFILE").length())
                        throw new IOException("Invalid REZFILE");
                }
                File shaders = new File(stage, "shaders");
                if (!shaders.mkdirs()) throw new IOException("Cannot create shaders");
                for (String name : new String[]{"doom3do.vert","doom3do.frag"}) {
                    try (BufferedReader in = new BufferedReader(new InputStreamReader(getAssets().open(name)));
                         PrintWriter out = new PrintWriter(new File(shaders, name), "UTF-8")) {
                        in.readLine();
                        out.println("#version 300 es");
                        out.println("precision highp float;");
                        for (String line; (line = in.readLine()) != null;) out.println(line);
                        if (out.checkError()) throw new IOException("Cannot save shaders");
                    }
                }
                if (!stage.renameTo(game)) throw new IOException("Cannot install data");
                runOnUiThread(this::play);
            } catch (Exception e) {
                runOnUiThread(() -> {
                    status.setText("Import failed. Choose the extracted game folder. " + e.getMessage());
                    load.setEnabled(true);
                    load.requestFocus();
                });
            }
        }).start();
    }

    private void remove(File file) throws IOException {
        File[] children = file.listFiles();
        if (children != null) for (File child : children) remove(child);
        Files.delete(file.toPath());
    }

    private void copy(Uri tree, String id, File dir, HashSet<String> seen) throws IOException {
        if (!seen.add(id) || !dir.mkdir()) throw new IOException("Invalid directory");
        Uri children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, id);
        String[] columns = {Document.COLUMN_DOCUMENT_ID, Document.COLUMN_DISPLAY_NAME, Document.COLUMN_MIME_TYPE};
        try (Cursor rows = getContentResolver().query(children, columns, null, null, null)) {
            if (rows == null || rows.getExtras().getBoolean("loading")) throw new IOException("Folder unavailable");
            while (rows.moveToNext()) {
                String child = rows.getString(0), name = rows.getString(1);
                if (name.isEmpty() || name.contains("/") || name.equals(".") || name.equals(".."))
                    throw new IOException("Invalid filename");
                boolean folder = Document.MIME_TYPE_DIR.equals(rows.getString(2));
                if (dir.getParentFile().equals(getFilesDir())) {
                    if (folder && !name.matches("(?i)music|sounds|startup")) continue;
                    if (!folder && !name.matches("(?i)p?rezfile")) continue;
                    for (String key : new String[]{"REZFILE","PREZFILE","Music","Sounds","startup"})
                        if (key.equalsIgnoreCase(name)) name = key;
                }
                File target = new File(dir, name);
                if (folder) copy(tree, child, target, seen);
                else try (InputStream in = getContentResolver().openInputStream(
                        DocumentsContract.buildDocumentUriUsingTree(tree, child))) {
                    if (in == null) throw new IOException("Cannot open " + name);
                    Files.copy(in, target.toPath());
                }
            }
        }
    }
}

