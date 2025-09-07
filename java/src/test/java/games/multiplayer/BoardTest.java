package games.multiplayer;

import static org.junit.jupiter.api.Assertions.*;
import org.junit.jupiter.api.Test;

public class BoardTest {
  @Test void xWinsRow() {
    Board b = new Board();
    assertTrue(b.move(0)); // X
    assertTrue(b.move(3)); // O
    assertTrue(b.move(1)); // X
    assertTrue(b.move(4)); // O
    assertTrue(b.move(2)); // X wins
    assertEquals('X', b.winner());
  }

  @Test void drawGame() {
    Board b = new Board();
    int[] moves = {0,1,2,4,3,5,7,6,8};
    for (int m : moves) assertTrue(b.move(m));
    assertEquals('-', b.winner());
  }

  @Test void illegalMoveRejected() {
    Board b = new Board();
    assertTrue(b.move(0));
    assertFalse(b.move(0)); // already occupied
    assertEquals('O', b.getTurn()); // turn flips only on valid moves
  }
}
