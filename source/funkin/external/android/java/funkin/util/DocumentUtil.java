package funkin.util;

import android.database.Cursor;
import android.net.Uri;
import android.provider.OpenableColumns;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.OutputStream;
import org.haxe.extension.Extension;

public class DocumentUtil
{
  public static String writeFromFile(String path, String sourcePath)
  {
    if (Extension.mainContext == null || path == null || !path.startsWith("content://")) return "Invalid Android document";

    try (FileInputStream input = new FileInputStream(sourcePath);
      OutputStream output = Extension.mainContext.getContentResolver().openOutputStream(Uri.parse(path), "wt"))
    {
      if (output == null) return "Could not open the selected document";
      byte[] buffer = new byte[65536];
      int count;
      while ((count = input.read(buffer)) != -1) output.write(buffer, 0, count);
      return null;
    }
    catch (IOException | RuntimeException error)
    {
      return error.toString();
    }
  }

  public static String getDisplayName(String path)
  {
    if (Extension.mainContext == null || path == null || !path.startsWith("content://")) return null;

    try (Cursor cursor = Extension.mainContext.getContentResolver().query(
      Uri.parse(path), new String[]{OpenableColumns.DISPLAY_NAME}, null, null, null))
    {
      return cursor != null && cursor.moveToFirst() ? cursor.getString(0) : null;
    }
    catch (RuntimeException error)
    {
      return null;
    }
  }
}
