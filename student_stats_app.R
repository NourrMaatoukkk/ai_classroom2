library(shiny)
library(ggplot2)
library(dplyr)
library(httr)
library(jsonlite)

LOG_FILE <- "classroom_data_log.csv"

ui <- fluidPage(
  titlePanel("BA304 Project: Student Emotion AI Dashboard"),
  sidebarLayout(
    sidebarPanel(
      h4("AI Live Status (Obj 6)"),
      wellPanel(style = "background: #f0f7ff",
        h3(textOutput("live_emo"), style="color: blue; text-align: center;"),
        p("Student: ", strong(textOutput("live_name")))
      ),
      actionButton("update", "Update Analysis", class="btn-primary"),
      hr(),
      h4("Summary Stats (Ch 3)"),
      tableOutput("stats_table")
    ),
    mainPanel(
      tabsetPanel(
        tabPanel("Trend & Dist.", plotOutput("trend"), plotOutput("dist")),
        tabPanel("Clustering (Advanced)", plotOutput("cluster1"), plotOutput("cluster2"))
      )
    )
  )
)

server <- function(input, output, session) {
  # Poll the Python API every 3 seconds
  api_data <- reactive({
    invalidateLater(3000)
    tryCatch({
      res <- GET("http://127.0.0.1:8000/capture")
      fromJSON(content(res, "text", encoding = "UTF-8"))
    }, error = function(e) list(Emotion="Offline", Student_ID="None"))
  })

  output$live_emo <- renderText({ api_data()$Emotion })
  output$live_name <- renderText({ api_data()$Student_ID })

  # Load and Score Data (Ch 2 & Ch 5 Notes)
  get_data <- reactive({
    input$update
    req(file.exists(LOG_FILE))
    df <- read.csv(LOG_FILE)
    df$Score <- ifelse(df$Emotion == "Happy", 1.0, 
                ifelse(df$Emotion == "Neutral", 0.7, 
                ifelse(df$Emotion == "Confused", 0.3, 0.1)))
    return(df)
  })

  output$trend <- renderPlot({
    ggplot(get_data(), aes(x=1:nrow(get_data()), y=Score)) + geom_line() + labs(title="Engagement Trend")
  })
  
  output$dist <- renderPlot({
    barplot(table(get_data()$Emotion), col="green", main="Emotion Frequency")
  })

  output$stats_table <- renderTable({
    d <- get_data()
    m <- mean(d$Score); s <- sd(d$Score)
    data.frame(Mean=round(m,2), CV_Percent=round((s/m)*100, 1))
  })

  # Clustering Analysis (Required)
  output$cluster1 <- renderPlot({
    d <- get_data(); km <- kmeans(d[, c("Score", "Confidence")], centers=2)
    d$Cluster <- as.factor(km$cluster)
    ggplot(d, aes(x=Score, y=Confidence, color=Cluster)) + geom_point(size=4) + labs(title="Lecturer Clustering")
  })
  
  output$cluster2 <- renderPlot({
    d <- get_data(); km <- kmeans(d[, c("Score", "Confidence")], centers=3)
    d$Cluster <- as.factor(km$cluster)
    ggplot(d, aes(x=Score, y=Confidence, color=Cluster)) + geom_point(size=4, shape=17) + labs(title="Student Behavior Clustering")
  })
}

shinyApp(ui, server)