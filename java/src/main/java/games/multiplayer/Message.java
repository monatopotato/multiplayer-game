package games.multiplayer;

public class Message {
  public String type;    // "join","queue","move","chat","match_start","state","match_end","info","error","ai_request"
  public String user;    // username
  public String payload; // JSON string or simple value depending on type
}
