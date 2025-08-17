const express = require("express");
const multer = require("multer");
const db = require("../models/db");
const auth = require("../middleware/auth");
const path = require("path");

const upload = multer({ dest: path.join(__dirname, "../../private_uploads/") });
const router = express.Router();

router.post("/upload", auth("student"), upload.single("document"), (req, res) => {
  const { class: studentClass, roll_no, reg_no, year } = req.body;
  const docPath = req.file ? req.file.filename : null;
  db.run("INSERT INTO students (user_id,class,roll_no,reg_no,year,doc_path) VALUES (?,?,?,?,?,?)",
    [req.user.id, studentClass, roll_no, reg_no, year, docPath], function (err) {
      if (err) return res.status(500).json({ error: err.message });
      res.json({ message: "Student info saved", id: this.lastID });
    });
});

module.exports = router;
