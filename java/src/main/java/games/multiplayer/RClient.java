package games.multiplayer;

import java.net.http.*;
import java.net.URI;
import com.google.gson.Gson;

public class RClient {
  private static final HttpClient http = HttpClient.newHttpClient();
  private static final Gson gson = new Gson();
  private static final String BASE = System.getenv().getOrDefault("R_BASE_URL", "http://127.0.0.1:8000");

  public static void updateElo(String p1, String p2, String result) {
    String url = String.format("%s/elo/update?p1=%s&p2=%s&result=%s", BASE, enc(p1), enc(p2), enc(result));
    try {
      http.send(HttpRequest.newBuilder(URI.create(url)).GET().build(),
                HttpResponse.BodyHandlers.ofString());
    } catch (Exception ignored) {}
  }

  public static int aiMove(String state, char aiSymbol) {
    String url = String.format("%s/ai/move?state=%s&ai=%s", BASE, enc(state), aiSymbol);
    try {
      var resp = http.send(HttpRequest.newBuilder(URI.create(url)).GET().build(),
                           HttpResponse.BodyHandlers.ofString());
      var mr = gson.fromJson(resp.body(), MoveResp.class);
      return mr == null ? -1 : mr.move;
    } catch (Exception e) { return -1; }
  }

  private static String enc(String s) {
    return java.net.URLEncoder.encode(s, java.nio.charset.StandardCharsets.UTF_8);
  }

  static class MoveResp { int move; }
}
