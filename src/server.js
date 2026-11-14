const express = require("express");
const cors = require("cors");
const path = require("path");

const { env } = require("./config/env");
const contactRoutes = require("./routes/contact.routes");
const precutRoutes = require("./routes/precut.routes");

const app = express();

// Middleware
app.use(
    cors({
        origin: true,
    })
);

app.use(express.json());
app.use("/assets", express.static(path.join(__dirname, "../public/assets")));

// Routes
app.use("/api/contact", contactRoutes);
app.use("/api/precut", precutRoutes);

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
