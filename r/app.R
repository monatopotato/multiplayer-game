# app.R — clean Shiny leaderboard / recent matches

library(shiny)
library(DBI)
library(RSQLite)
library(dplyr)

# ---- DB --------------------------------------------------------------------
db_path <- Sys.getenv("DB_PATH", unset = file.path("db", "game.db"))
dir.create(dirname(db_path), showWarnings = FALSE, recursive = TRUE)
con <- dbConnect(SQLite(), db_path)

# Ensure tables exist (safe if already created by Java/R API)
dbExecute(con, "
CREATE TABLE IF NOT EXISTS users (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL UNIQUE,
  elo  REAL NOT NULL DEFAULT 1000,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);")
dbExecute(con, "
CREATE TABLE IF NOT EXISTS matches (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  p1 TEXT NOT NULL,
  p2 TEXT NOT NULL,
  winner TEXT,
  result TEXT NOT NULL CHECK (result IN ('win','draw')),
  moves TEXT,
  ts DATETIME DEFAULT CURRENT_TIMESTAMP
);")

# ---- UI --------------------------------------------------------------------
ui <- fluidPage(
  tags$head(tags$style(HTML("
    body { font-family: system-ui, -apple-system, Segoe UI, Roboto, Arial; }
    .title { margin-top: 16px; margin-bottom: 8px; }
    table { font-size: 14px; }
  "))),
  h2(class = "title", "TicTacToe Leaderboard & Matches"),
  fluidRow(
    column(6,
      h4("Leaderboard"),
      sliderInput("limit_lb", "Top N", min = 5, max = 50, value = 20, step = 5, width = "60%"),
      tableOutput("tbl_leader")
    ),
    column(6,
      h4("Recent Matches"),
      sliderInput("limit_mx", "Rows", min = 10, max = 100, value = 30, step = 10, width = "60%"),
      tableOutput("tbl_matches")
    )
  ),
  hr(),
  div(style = "color:#666; font-size:12px;",
      paste0("DB: ", basename(db_path), " · Auto-refresh every 2s"))
)

# ---- Server ----------------------------------------------------------------
server <- function(input, output, session) {
  poll_ms <- 2000

  dat <- reactivePoll(poll_ms, session,
    checkFunc = function() {
      # return a cheap checksum; if it changes, valueFunc runs
      u <- dbGetQuery(con, "SELECT COUNT(*) AS u FROM users")
      m <- dbGetQuery(con, "SELECT COUNT(*) AS m, IFNULL(MAX(ts), '') AS mx FROM matches")
      paste(u$u[1], m$m[1], m$mx[1], sep = ":")
    },
    valueFunc = function() {
      list(
        lb = dbGetQuery(con, sprintf(
          "SELECT name, ROUND(elo,1) AS elo
           FROM users ORDER BY elo DESC LIMIT %d",
          as.integer(input$limit_lb)
        )),
        mx = dbGetQuery(con, sprintf(
          "SELECT ts, p1, p2, COALESCE(winner,'draw') AS outcome, result
           FROM matches ORDER BY ts DESC LIMIT %d",
          as.integer(input$limit_mx)
        ))
      )
    }
  )

  output$tbl_leader  <- renderTable({ dat()$lb  }, striped = TRUE, bordered = TRUE, rownames = FALSE)
  output$tbl_matches <- renderTable({ dat()$mx  }, striped = TRUE, bordered = TRUE, rownames = FALSE)

  session$onSessionEnded(function() {
    try(dbDisconnect(con), silent = TRUE)
  })
}

shinyApp(ui, server)
