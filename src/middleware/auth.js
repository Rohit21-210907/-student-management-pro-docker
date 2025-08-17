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
