const express = require("express");
const bodyParser = require("body-parser");
const cookieParser = require("cookie-parser");
const dotenv = require("dotenv");
const csrf = require("csurf");
const path = require("path");

dotenv.config();

const app = express();
app.use(bodyParser.json());
app.use(cookieParser());

// Serve static frontend
app.use(express.static(path.join(__dirname, "public")));

// mount routes
app.use("/auth", require("./src/routes/auth"));
app.use("/students", require("./src/routes/students"));
app.use("/teachers", require("./src/routes/teachers"));
app.use("/doubts", require("./src/routes/doubts"));
app.use("/info", require("./src/routes/info"));

// health
app.get("/api", (req, res) => {
  res.json({ message: "Student Management System API running" });
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => console.log(`🚀 Server running on port ${PORT}`));
