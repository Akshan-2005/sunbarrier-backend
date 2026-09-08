const dotenv = require("dotenv");

dotenv.config();

const env = {
    PORT: process.env.PORT || 5000,
    OMNISEND_API_KEY: process.env.OMNISEND_API_KEY,
};

if (!env.OMNISEND_API_KEY) {
    console.warn("Warning: OMNISEND_API_KEY is not configured.");
}

module.exports = { env };