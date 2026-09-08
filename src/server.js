const express = require("express");
const cors = require("cors");

const { env } = require("./config/env");
const contactRoutes = require("./routes/contact.routes");

const app = express();

// Middleware
app.use(
    cors({
        origin: true,
    })
);

app.use(express.json());

// Routes
app.use("/api/contact", contactRoutes);

// Health check
app.get("/", (req, res) => {
    res.json({
        success: true,
        message: "Sun Barrier backend running",
    });
});

// Start server
app.listen(env.PORT, () => {
    console.log(
        `Sun Barrier backend running on port ${env.PORT}`
    );
});