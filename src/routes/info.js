const express = require("express");
const db = require("../models/db");
const auth = require("../middleware/auth");
const router = express.Router();

router.post("/post", auth("admin"), (req, res) => {
  const { title, content } = req.body;
  db.run("INSERT INTO info (title,content,posted_by) VALUES (?,?,?)", [title, content, req.user.id], function (err) {
    if (err) return res.status(500).json({ error: err.message });
    res.json({ message: "Info posted" });
  });
});

router.get("/", (req, res) => {
  db.all("SELECT * FROM info ORDER BY id DESC", [], (err, rows) => {
    if (err) return res.status(500).json({ error: err.message });
    res.json(rows);
  });
});

module.exports = router;
