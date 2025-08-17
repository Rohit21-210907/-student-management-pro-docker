const sqlite3 = require("sqlite3").verbose();
const path = require("path");

const dbPath = path.join(__dirname, "../../data/sms.db");
const db = new sqlite3.Database(dbPath);

db.serialize(() => {
  db.run(\`CREATE TABLE IF NOT EXISTS users (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT,
    email TEXT UNIQUE,
    password TEXT,
    role TEXT CHECK(role IN ('student','teacher','admin'))
  )\`);

  db.run(\`CREATE TABLE IF NOT EXISTS students (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id INTEGER,
    class TEXT,
    roll_no TEXT,
    reg_no TEXT,
    year TEXT,
    doc_path TEXT,
    FOREIGN KEY(user_id) REFERENCES users(id)
  )\`);

  db.run(\`CREATE TABLE IF NOT EXISTS teachers (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id INTEGER,
    subject TEXT,
    FOREIGN KEY(user_id) REFERENCES users(id)
  )\`);

  db.run(\`CREATE TABLE IF NOT EXISTS doubts (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    student_id INTEGER,
    teacher_id INTEGER,
    question TEXT,
    answer TEXT,
    FOREIGN KEY(student_id) REFERENCES users(id),
    FOREIGN KEY(teacher_id) REFERENCES users(id)
  )\`);

  db.run(\`CREATE TABLE IF NOT EXISTS info (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    title TEXT,
    content TEXT,
    posted_by INTEGER,
    FOREIGN KEY(posted_by) REFERENCES users(id)
  )\`);
});

module.exports = db;
