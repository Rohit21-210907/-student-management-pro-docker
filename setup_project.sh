#!/bin/bash
set -e

# Create project structure
mkdir -p src/{routes,models,middleware} public data private_uploads

# ---------------- Docker & Config ----------------
cat > Dockerfile <<'EOF'
FROM node:18-alpine
WORKDIR /app
COPY package*.json ./
RUN npm install --production
COPY . .
EXPOSE 3000
CMD ["npm", "start"]
EOF

cat > docker-compose.yml <<'EOF'
version: "3.9"
services:
  sms-app:
    build: .
    container_name: student_management
    ports:
      - "3000:3000"
    volumes:
      - ./data:/app/data
      - ./private_uploads:/app/private_uploads
    env_file:
      - .env
    restart: always
EOF

cat > .env <<'EOF'
PORT=3000
JWT_SECRET=replace_with_strong_random_secret
ADMIN_KEY=changeme_admin_pass
COOKIE_SECURE=false
# SMTP (optional, for OTP emails)
# SMTP_HOST=smtp.example.com
# SMTP_PORT=587
# SMTP_USER=you@example.com
# SMTP_PASS=yourpassword
# SMTP_FROM="SMS <no-reply@example.com>"
EOF

# ---------------- package.json ----------------
cat > package.json <<'EOF'
{
  "name": "student-management-system",
  "version": "1.0.0",
  "description": "Student Management System - Docker Ready",
  "main": "server.js",
  "scripts": {
    "start": "node server.js"
  },
  "dependencies": {
    "bcrypt": "^5.1.0",
    "body-parser": "^1.20.2",
    "cookie-parser": "^1.4.6",
    "csurf": "^1.11.0",
    "dotenv": "^16.3.1",
    "express": "^4.18.2",
    "express-rate-limit": "^6.7.0",
    "jsonwebtoken": "^9.0.0",
    "multer": "^1.4.5",
    "nodemailer": "^6.9.4",
    "sqlite3": "^5.1.6"
  }
}
EOF

# ---------------- server.js ----------------
cat > server.js <<'EOF'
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
EOF

# ---------------- DB init ----------------
cat > src/models/db.js <<'EOF'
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
EOF

# ---------------- Middleware ----------------
cat > src/middleware/auth.js <<'EOF'
const jwt = require("jsonwebtoken");

function auth(requiredRole = null) {
  return (req, res, next) => {
    try {
      const authHeader = req.headers["authorization"] || '';
      const token = authHeader.startsWith("Bearer ") ? authHeader.slice(7) : null;
      if (!token) return res.status(401).json({ error: "No token provided" });
      jwt.verify(token, process.env.JWT_SECRET, (err, decoded) => {
        if (err) return res.status(403).json({ error: "Invalid token" });
        if (requiredRole && decoded.role !== requiredRole) return res.status(403).json({ error: "Forbidden" });
        req.user = decoded;
        next();
      });
    } catch (e) {
      return res.status(401).json({ error: "Auth error" });
    }
  };
}

module.exports = auth;
EOF

# ---------------- Routes: Auth ----------------
cat > src/routes/auth.js <<'EOF'
const express = require("express");
const bcrypt = require("bcrypt");
const jwt = require("jsonwebtoken");
const db = require("../models/db");

const router = express.Router();

// Register
router.post("/register", async (req, res) => {
  const { name, email, password, role } = req.body;
  if (!name || !email || !password || !role) return res.status(400).json({ error: "Missing fields" });
  const hashed = await bcrypt.hash(password, 10);
  db.run("INSERT INTO users (name,email,password,role) VALUES (?,?,?,?)", [name, email, hashed, role], function (err) {
    if (err) return res.status(500).json({ error: err.message });
    res.json({ message: "User registered", id: this.lastID });
  });
});

// Login
router.post("/login", (req, res) => {
  const { email, password } = req.body;
  db.get("SELECT * FROM users WHERE email=?", [email], async (err, user) => {
    if (err || !user) return res.status(400).json({ error: "User not found" });
    const match = await bcrypt.compare(password, user.password);
    if (!match) return res.status(401).json({ error: "Invalid password" });
    const token = jwt.sign({ id: user.id, role: user.role, name: user.name }, process.env.JWT_SECRET, { expiresIn: "7d" });
    res.json({ token, user: { id: user.id, role: user.role, name: user.name, email: user.email } });
  });
});

module.exports = router;
EOF

# ---------------- Routes: Students ----------------
cat > src/routes/students.js <<'EOF'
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
EOF

# ---------------- Routes: Teachers ----------------
cat > src/routes/teachers.js <<'EOF'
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
EOF

# ---------------- Routes: Doubts ----------------
cat > src/routes/doubts.js <<'EOF'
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
EOF

# ---------------- Routes: Info ----------------
cat > src/routes/info.js <<'EOF'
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
EOF

# ---------------- Public Frontend ----------------
cat > public/index.html <<'EOF'
<!DOCTYPE html>
<html>
<head>
  <title>Student Management System</title>
  <link rel="stylesheet" href="style.css">
</head>
<body>
  <h1>Student Management System</h1>
  <nav>
    <a href="student.html">Student</a> |
    <a href="teacher.html">Teacher</a> |
    <a href="admin.html">Admin</a>
  </nav>
  <p>Use API endpoints or the simple UI to interact with the app.</p>
</body>
</html>
EOF

cat > public/student.html <<'EOF'
<!DOCTYPE html>
<html>
<head><title>Student Portal</title></head>
<body>
  <h2>Student Upload</h2>
  <form id="f" method="post" enctype="multipart/form-data" action="/students/upload">
    <input name="class" placeholder="Class" required /><br/>
    <input name="roll_no" placeholder="Roll No" required /><br/>
    <input name="reg_no" placeholder="Registration No" required /><br/>
    <input name="year" placeholder="Year" required /><br/>
    <input type="file" name="document" /><br/>
    <button type="submit">Upload</button>
  </form>
  <p>NOTE: This HTML posts directly to the backend and requires a valid Authorization header (Bearer token) for /students/upload in real usage.</p>
</body>
</html>
EOF

cat > public/teacher.html <<'EOF'
<!DOCTYPE html>
<html>
<head><title>Teacher Portal</title></head>
<body>
  <h2>Teacher Dashboard</h2>
  <p>Use API endpoints to view and answer doubts.</p>
</body>
</html>
EOF

cat > public/admin.html <<'EOF'
<!DOCTYPE html>
<html>
<head><title>Admin Portal</title></head>
<body>
  <h2>Admin Dashboard</h2>
  <p>Use API endpoints to add teachers and post info.</p>
</body>
</html>
EOF

cat > public/style.css <<'EOF'
body { font-family: Arial, sans-serif; margin: 20px; }
h1, h2 { color: #333; }
nav a { margin-right: 8px; }
EOF

# Ensure data/private directories exist
touch data/.gitkeep
touch private_uploads/.gitkeep

echo "Setup complete. Run 'npm install' then 'npm start' (or use Docker)."
