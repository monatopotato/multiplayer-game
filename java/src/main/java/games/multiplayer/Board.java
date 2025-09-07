package games.multiplayer;

import java.util.Arrays;

public class Board {
  private final char[] cells = new char[9]; // indices 0..8
  private char turn = 'X';

  public Board() { Arrays.fill(cells, ' '); }

  public synchronized boolean move(int idx) {
    if (idx < 0 || idx > 8) return false;
    if (cells[idx] != ' ') return false;
    cells[idx] = turn;
    turn = (turn == 'X') ? 'O' : 'X';
    return true;
  }

  public synchronized char getTurn() { return turn; }

  public synchronized char winner() {
    int[][] w = {
        {0,1,2},{3,4,5},{6,7,8},
        {0,3,6},{1,4,7},{2,5,8},
        {0,4,8},{2,4,6}
    };
    for (int[] a : w) {
      if (cells[a[0]]!=' ' && cells[a[0]]==cells[a[1]] && cells[a[1]]==cells[a[2]]) {
        return cells[a[0]]; // 'X' or 'O'
      }
    }
    for (char c : cells) if (c==' ') return ' '; // game continues
    return '-'; // draw
  }

  public synchronized String stateString() { return new String(cells); }
}
