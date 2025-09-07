package games.multiplayer;

import java.sql.*;
import java.nio.file.*;

public class Db {
  private static Connection conn;

  public static void init() {
    try {
      // 1) Make sure the driver is registered (helps when classpath wildcard is finicky on Windows)
      try {
        Class.forName("org.sqlite.JDBC");
      } catch (ClassNotFoundException e) {
        throw new RuntimeException("SQLite JDBC driver not on classpath. Expected sqlite-jdbc JAR in java/lib.", e);
      }

      // 2) Build DB path and normalize to forward slashes (jdbc:sqlite likes these on Windows)
      String dbPathEnv = System.getenv().getOrDefault("DB_PATH", "db/game.db");
      Path p = Paths.get(dbPathEnv).toAbsolutePath();
      Files.createDirectories(p.getParent());
      String norm = p.toString().replace('\\', '/');

      // 3) Connect (this creates the file if it doesn't exist)
      conn = DriverManager.getConnection("jdbc:sqlite:" + norm);

      try (Statement st = conn.createStatement()) {
        st.execute("PRAGMA foreign_keys = ON;");
        st.execute("PRAGMA journal_mode = WAL;");
        st.execute("PRAGMA synchronous = NORMAL;");
        st.execute("""
          CREATE TABLE IF NOT EXISTS users(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT UNIQUE NOT NULL,
            elo  REAL NOT NULL DEFAULT 1000,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP
          );
        """);
        st.execute("""
          CREATE TABLE IF NOT EXISTS matches(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            p1 TEXT NOT NULL,
            p2 TEXT NOT NULL,
            winner TEXT,
            result TEXT NOT NULL CHECK (result IN ('win','draw')),
            moves TEXT,
            ts DATETIME DEFAULT CURRENT_TIMESTAMP
          );
        """);
      }
    } catch (Exception e) {
      throw new RuntimeException("DB init failed", e);
    }
  }

  public static void ensureUser(String name) {
    try (PreparedStatement ps = conn.prepareStatement("INSERT OR IGNORE INTO users(name) VALUES (?)")) {
      ps.setString(1, name);
      ps.executeUpdate();
    } catch (Exception e) {
      throw new RuntimeException(e);
    }
  }

  public static void recordMatch(String p1, String p2, String winner, String result, String movesCsv) {
    try (PreparedStatement ps = conn.prepareStatement(
        "INSERT INTO matches(p1,p2,winner,result,moves) VALUES(?,?,?,?,?)")) {
      ps.setString(1, p1);
      ps.setString(2, p2);
      ps.setString(3, winner == null ? null : winner);
      ps.setString(4, result);
      ps.setString(5, movesCsv);
      ps.executeUpdate();
    } catch (Exception e) {
      throw new RuntimeException(e);
    }
  }
}
