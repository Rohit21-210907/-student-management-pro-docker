const express = require("express");
const db = require("../models/db");
const auth = require("../middleware/auth");
const router = express.Router();

router.post("/add", auth("admin"), (req, res) => {
  const { user_id, subject } = req.body;
  db.run("INSERT INTO teachers (user_id,subject) VALUES (?,?)", [user_id, subject], function (err) {
    if (err) return res.status(500).json({ error: err.message });
    res.json({ message: "Teacher added" });
  });
});

router.get("/", (req, res) => {
  db.all("SELECT t.id,u.name,u.email,t.subject FROM teachers t JOIN users u ON t.user_id=u.id", [], (err, rows) => {
    if (err) return res.status(500).json({ error: err.message });
    res.json(rows);
  });
});

module.exports = router;
