const express = require("express");
const db = require("../models/db");
const auth = require("../middleware/auth");
const router = express.Router();

router.post("/ask", auth("student"), (req, res) => {
  const { teacher_id, question } = req.body;
  db.run("INSERT INTO doubts (student_id,teacher_id,question) VALUES (?,?,?)", [req.user.id, teacher_id, question], function (err) {
    if (err) return res.status(500).json({ error: err.message });
    res.json({ message: "Doubt submitted" });
  });
});

router.post("/answer/:id", auth("teacher"), (req, res) => {
  const { answer } = req.body;
  db.run("UPDATE doubts SET answer=? WHERE id=?", [answer, req.params.id], function (err) {
    if (err) return res.status(500).json({ error: err.message });
    res.json({ message: "Answered" });
  });
});

module.exports = router;
