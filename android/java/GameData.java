package org.atsb.burgerdoom;

import java.io.*;

final class GameData {
    static void validate(File root) throws IOException {
        File rez = new File(root, "REZFILE");
        long length = rez.length();
        if (length < 12 || length > 0xffffffffL) throw new IOException("Missing or invalid REZFILE");
        try (DataInputStream in = new DataInputStream(new BufferedInputStream(new FileInputStream(rez)))) {
            if (in.readInt() != 0x42524752) throw new IOException("Invalid REZFILE signature");
            long groups = Integer.toUnsignedLong(in.readInt());
            long remaining = Integer.toUnsignedLong(in.readInt());
            if (groups == 0 || remaining > length - 12 || groups > remaining / 12)
                throw new IOException("Invalid resource directory");
            long entries = 0;
            for (long g = 0; g < groups; g++) {
                if (remaining < 12) throw new IOException("Truncated group");
                remaining -= 12;
                in.readInt();
                long first = Integer.toUnsignedLong(in.readInt());
                long count = Integer.toUnsignedLong(in.readInt());
                if (count > remaining / 12 || first + count > 0xffffffffL)
                    throw new IOException("Invalid resource count");
                remaining -= count * 12;
                entries += count;
                for (long i = 0; i < count; i++) {
                    long offset = in.readInt() & 0x3fffffffL;
                    long size = Integer.toUnsignedLong(in.readInt());
                    in.readInt();
                    if (offset + size > length) throw new IOException("Incomplete REZFILE");
                }
            }
            if (entries == 0) throw new IOException("Empty REZFILE");
        }
    }
}
