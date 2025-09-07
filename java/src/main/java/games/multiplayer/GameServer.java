package games.multiplayer;

import java.net.*;
import java.io.*;
import java.util.*;
import java.util.concurrent.*;
import com.google.gson.Gson;

public class GameServer {
  private final ServerSocket server;
  private final ExecutorService pool = Executors.newCachedThreadPool();
  private final Queue<ClientHandler> queue = new ArrayDeque<>();
  private final Gson gson = new Gson();

  public GameServer(int port) throws IOException {
    this.server = new ServerSocket(port);
    Db.init();
  }

  public void start() throws IOException {
    System.out.println("Server listening on port " + server.getLocalPort());
    while (true) {
      Socket s = server.accept();
      var ch = new ClientHandler(s, this);
      pool.submit(ch);
    }
  }

  public static void main(String[] args) throws Exception {
    int port = Integer.parseInt(System.getenv().getOrDefault("SERVER_PORT", "5000"));
    new GameServer(port).start();
  }

  // ---------- matchmaking ----------
  synchronized void enqueue(ClientHandler ch) {
    if (!queue.isEmpty()) {
      ClientHandler other = queue.poll();
      startMatch(other, ch);
    } else {
      queue.add(ch);
      ch.send("info", "queued");
    }
  }

  void startMatch(ClientHandler a, ClientHandler b) {
    var room = new MatchRoom(a, b);
    a.room = room; b.room = room;
    room.broadcast("match_start", a.user + " vs " + b.user);
    room.sendState();
  }

  // ---------- inner classes ----------
  static class MatchRoom {
    final ClientHandler pX, pO;
    final Board board = new Board();
    final List<Integer> moves = new ArrayList<>();

    MatchRoom(ClientHandler a, ClientHandler b) {
      pX = a; pO = b;
      pX.symbol = 'X'; pO.symbol = 'O';
    }

    void broadcast(String type, String payload) { pX.send(type, payload); pO.send(type, payload); }

    void sendState() { broadcast("state", board.stateString()); }

    synchronized void handleMove(ClientHandler who, int idx) {
      if (board.getTurn() != who.symbol) { who.send("error", "not your turn"); return; }
      if (!board.move(idx)) { who.send("error", "illegal"); return; }
      moves.add(idx);
      sendState();
      char w = board.winner();
      if (w == ' ') return;

      String res;
      if (w == '-') {
        res = "draw";
        Db.recordMatch(pX.user, pO.user, null, "draw", toCsv(moves));
        RClient.updateElo(pX.user, pO.user, "draw");
      } else {
        String winner = (w == 'X') ? pX.user : pO.user;
        res = "winner:" + winner;
        Db.recordMatch(pX.user, pO.user, winner, "win", toCsv(moves));
        RClient.updateElo(pX.user, pO.user, (w == 'X') ? "p1" : "p2");
      }
      broadcast("match_end", res);
      pX.room = null; pO.room = null;
    }

    private String toCsv(List<Integer> ms) {
      StringBuilder sb = new StringBuilder();
      for (int i = 0; i < ms.size(); i++) {
        if (i>0) sb.append(',');
        sb.append(ms.get(i));
      }
      return sb.toString();
    }
  }

  static class ClientHandler implements Runnable {
    final Socket s;
    final GameServer srv;
    final BufferedReader in;
    final PrintWriter out;
    final Gson gson = new Gson();
    String user = "anon";
    char symbol = '?';
    MatchRoom room = null;

    ClientHandler(Socket s, GameServer srv) throws IOException {
      this.s = s;
      this.srv = srv;
      this.in = new BufferedReader(new InputStreamReader(s.getInputStream()));
      this.out = new PrintWriter(new OutputStreamWriter(s.getOutputStream()), true);
    }

    void send(String type, String payload) {
      Message m = new Message();
      m.type = type; m.user = user; m.payload = payload;
      out.println(gson.toJson(m));
    }

    @Override public void run() {
      try {
        String line;
        while ((line = in.readLine()) != null) {
          Message m = gson.fromJson(line, Message.class);
          if (m == null || m.type == null) continue;
          switch (m.type) {
            case "join" -> { user = (m.user == null || m.user.isBlank()) ? "anon" : m.user; Db.ensureUser(user); send("info","welcome"); }
            case "queue" -> srv.enqueue(this);
            case "move" -> { if (room != null) room.handleMove(this, Integer.parseInt(m.payload)); }
            case "chat" -> { if (room != null) room.broadcast("chat", user + ": " + m.payload); }
            default -> send("error", "unknown_type");
          }
        }
      } catch (Exception ignored) {
      } finally {
        try { s.close(); } catch (Exception e) {}
      }
    }
  }
}
