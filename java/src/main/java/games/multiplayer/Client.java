package games.multiplayer;

import java.net.*;
import java.io.*;
import com.google.gson.Gson;

public class Client {
  private static final Gson gson = new Gson();

  public static void main(String[] args) throws Exception {
    String host = System.getenv().getOrDefault("SERVER_HOST", "127.0.0.1");
    int port = Integer.parseInt(System.getenv().getOrDefault("SERVER_PORT", "5000"));
    String username = (args.length > 0) ? args[0] : ("player" + (int)(Math.random()*1000));

    Socket s = new Socket(host, port);
    BufferedReader in = new BufferedReader(new InputStreamReader(s.getInputStream()));
    PrintWriter out = new PrintWriter(new OutputStreamWriter(s.getOutputStream()), true);
    BufferedReader kb = new BufferedReader(new InputStreamReader(System.in));

    // join + queue
    Message join = new Message(); join.type = "join"; join.user = username; out.println(gson.toJson(join));
    Message q = new Message(); q.type = "queue"; q.user = username; out.println(gson.toJson(q));

    // background reader: pretty-print messages
    Thread t = new Thread(() -> {
      try {
        String line;
        while ((line = in.readLine()) != null) {
          try {
            Message m = gson.fromJson(line, Message.class);
            if (m == null || m.type == null) { System.out.println(line); continue; }
            switch (m.type) {
              case "info" -> System.out.println("[info] " + m.payload);
              case "error" -> System.out.println("[error] " + m.payload);
              case "match_start" -> { System.out.println("\n=== " + m.payload + " ==="); }
              case "state" -> { renderBoard(m.payload); }
              case "chat" -> System.out.println(m.payload);
              case "match_end" -> { System.out.println("\n>>> " + m.payload + " <<<\n"); }
              default -> System.out.println(line);
            }
          } catch (Exception e) {
            System.out.println(line);
          }
        }
      } catch (Exception ignored) {}
    });
    t.setDaemon(true);
    t.start();

    System.out.println("Commands: move <0..8> | chat <msg> | quit");
    while (true) {
      String cmd = kb.readLine();
      if (cmd == null || cmd.equals("quit")) break;

      Message m = new Message(); m.user = username;
      if (cmd.startsWith("move ")) { m.type="move"; m.payload=cmd.substring(5).trim(); }
      else if (cmd.startsWith("chat ")) { m.type="chat"; m.payload=cmd.substring(5); }
      else { System.out.println("unknown command"); continue; }
      out.println(gson.toJson(m));
    }
    s.close();
  }

  private static void renderBoard(String state) {
    // state is 9 chars: 'X','O',' ' (space). Show index on empty cells.
    char[] s = state == null ? new char[0] : state.toCharArray();
    char[] d = new char[9];
    int cx=0, co=0;
    for (int i=0;i<9;i++) {
      char c = (i < s.length) ? s[i] : ' ';
      if (c=='X') cx++; else if (c=='O') co++;
      d[i] = (c==' ') ? Character.forDigit(i,10) : c;
    }
    char next = (cx==co) ? 'X' : 'O';

    System.out.printf("\n %c | %c | %c\n---+---+---\n %c | %c | %c\n---+---+---\n %c | %c | %c\n",
      d[0],d[1],d[2], d[3],d[4],d[5], d[6],d[7],d[8]);
    System.out.println("Next to move: " + next + "    (type: move <index>  or  ai)");
  }
}
