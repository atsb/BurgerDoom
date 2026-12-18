package org.atsb.burgerdoom;

import android.app.Application;
import android.database.Cursor;
import android.net.Uri;
import android.provider.DocumentsContract;
import android.provider.DocumentsContract.Document;
import java.io.*;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.util.HashSet;

final class GameImport {
    private final Application app;
    private final File game, stage, backup;

    GameImport(Application app) {
        this.app = app;
        game = new File(app.getFilesDir(), "game");
        stage = new File(app.getFilesDir(), "incoming");
        backup = new File(app.getFilesDir(), "previous");
    }

    boolean ready() throws IOException {
        if (!game.exists() && backup.exists()) move(backup, game);
        if (stage.exists()) remove(stage);
        if (!game.exists()) return false;
        GameData.validate(game);
        if (backup.exists()) remove(backup);
        return true;
    }

    void discard() throws IOException {
        if (stage.exists()) remove(stage);
    }

    private static void move(File from, File to) throws IOException {
        Files.move(from.toPath(), to.toPath(), StandardCopyOption.ATOMIC_MOVE);
    }
    void install(Uri tree) throws IOException {
        if (stage.exists()) remove(stage);
        copy(tree, DocumentsContract.getTreeDocumentId(tree), stage, new HashSet<>());
        GameData.validate(stage);
        File prefs = new File(game, "DoomPrefs");
        if (prefs.isFile()) Files.copy(prefs.toPath(), new File(stage,"DoomPrefs").toPath());
        installShaders();
        if (backup.exists()) remove(backup);
        if (game.exists()) move(game, backup);
        try {
            move(stage, game);
        } catch (IOException failure) {
            if (backup.exists()) move(backup, game);
            throw failure;
        }
    }
    private void installShaders() throws IOException {
        File shaders = new File(stage, "shaders");
        if (!shaders.mkdirs()) throw new IOException("Cannot create shaders");
        for (String name : new String[]{"doom3do.vert","doom3do.frag"}) {
            try (BufferedReader in = new BufferedReader(new InputStreamReader(app.getAssets().open(name)));
                 PrintWriter out = new PrintWriter(new File(shaders, name), "UTF-8")) {
                in.readLine();
                out.println("#version 300 es");
                out.println("precision highp float;");
                for (String line; (line = in.readLine()) != null;) out.println(line);
                if (out.checkError()) throw new IOException("Cannot save shaders");
            }
        }
    }
    private void remove(File file) throws IOException {
        File[] children = file.listFiles();
        if (children != null) for (File child : children) remove(child);
        Files.delete(file.toPath());
    }

    private void copy(Uri tree, String id, File dir, HashSet<String> seen) throws IOException {
        if (!seen.add(id) || !dir.mkdir()) throw new IOException("Invalid directory");
        Uri children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, id);
        String[] columns = {Document.COLUMN_DOCUMENT_ID, Document.COLUMN_DISPLAY_NAME, Document.COLUMN_MIME_TYPE, Document.COLUMN_SIZE};
        try (Cursor rows = app.getContentResolver().query(children, columns, null, null, null)) {
            if (rows == null || rows.getExtras().getBoolean(DocumentsContract.EXTRA_LOADING) || rows.getExtras().containsKey(DocumentsContract.EXTRA_ERROR)) throw new IOException("Folder unavailable");
            while (rows.moveToNext()) {
                String child = rows.getString(0), name = rows.getString(1);
                if (name.isEmpty() || name.contains("/") || name.equals(".") || name.equals(".."))
                    throw new IOException("Invalid filename");
                boolean folder = Document.MIME_TYPE_DIR.equals(rows.getString(2));
                if (dir.equals(stage)) {
                    if (folder && !name.matches("(?i)music|sounds|startup")) continue;
                    if (!folder && !name.matches("(?i)p?rezfile")) continue;
                    for (String key : new String[]{"REZFILE","PREZFILE","Music","Sounds","startup"})
                        if (key.equalsIgnoreCase(name)) name = key;
                }
                if (!dir.equals(stage) && folder) continue;
                if (dir.getName().equals("Sounds") && !name.matches("(?i)Sound[0-9]+[.]AIFF")) continue;
                if (dir.getName().equals("Music") && !name.matches("(?i)Song[0-9]+([.](mid|midi|aif|aiff))?")) continue;
                if (dir.getName().equals("startup") && !name.matches("(?i).*[.](cel|cine)")) continue;
                if (dir.getName().equals("Sounds"))
                    name = name.replaceFirst("(?i)^sound", "Sound").replaceFirst("(?i)[.]aiff$", ".AIFF");
                if (dir.getName().equals("Music")) {
                    name = name.toLowerCase(java.util.Locale.ROOT).replaceFirst("^song", "Song");
                }
                File target = new File(dir, name);
                if (folder) copy(tree, child, target, seen);
                else try (InputStream in = app.getContentResolver().openInputStream(
                        DocumentsContract.buildDocumentUriUsingTree(tree, child))) {
                    if (in == null) throw new IOException("Cannot open " + name);
                    long copied = Files.copy(in, target.toPath());
                    if (!rows.isNull(3) && rows.getLong(3) >= 0 && copied != rows.getLong(3))
                        throw new IOException("Incomplete copy of " + name);
                }
            }
        }
    }
}
