//================================= zedt hajeeet

// ============imports=============
const express = require("express");
const bodyParser = require("body-parser");
const mongoose = require("mongoose");
const path = require("path");
const { strict } = require("assert");
require("dotenv").config();
const auth = require("./src/controllers/authController");
const cors = require("cors");
const app = express();
exports.app = app;
const moment = require("moment");
require("moment-timezone");
const { CONNECTION_STRING } = require("./src/config/config");
const http = require("http");
const { initSocket, getIO } = require("./socket");
const server = http.createServer(app);
const io = initSocket(server);

// ============ imporing routes ================

const authRoute = require("./src/routes/authRoute");
const chatRoute = require("./src/routes/chatRoute");
const notifRoute = require("./src/routes/notificationRoute");
const userRoute = require("./src/routes/userRoute");
const adminRoute = require("./src/routes/adminRoute");
const ticketRoute = require("./src/routes/ticketRoute");
const contractRoute = require("./src/routes/contractRoute");
const clientRoute = require("./src/routes/clientRoute");
const fileRoute = require("./src/routes/fileRoute");
const folderRoute = require("./src/routes/folderRoute");
const technicianRoute = require("./src/routes/technicienRoot");
const eqRoute = require("./src/routes/equipmentRoute");
const eqSoftRoute = require("./src/routes/equipmentsoftRoute");
const typesupport = require("./src/routes/typesupportRoute");
const site = require("./src/routes/siteRoute");
const fileRoutes = require("./src/routes/fileRoute");
const vistepreventiveRoute = require("./src/routes/vistepreventiveRoute");
const visteinfogeranceRoute = require("./src/routes/visiteInfogeranceRoute");
const healthCheckRoute = require("./src/routes/healthCheckRoute");

// ============ Configuration CORS Critique ============
const corsOptions = {
  origin: [
    "http://localhost", // Toutes variantes locales
    "http://localhost:3000",
    "http://localhost:5555", // Flutter Web
    "http://10.0.2.2:3000", // Android Emulator
    "http://127.0.0.1:3000", // iOS Simulator
    "http://localhost:8000", // Python Service
    "http://172.19.14.40:3000", // Adresse IP locale
  ],
  methods: ["GET", "POST", "PUT", "DELETE", "PATCH", "OPTIONS"],
  allowedHeaders: [
    "Content-Type",
    "Authorization",
    "Accept",
    "x-requested-with",
  ],
  credentials: true,
  optionsSuccessStatus: 200,
};
app.use(cors(corsOptions)); // Remplace toutes les configurations CORS précédentes

// ============ Gestion Statique Critique ============
app.use("/api/uploads", express.static(path.join(__dirname, "uploads"))); // Chemin absolu

// 🚀 Modification Flutter 2/4 - Middleware de requêtes
app.use((req, res, next) => {
  console.log(
    `[${moment().format("HH:mm:ss")}] ${req.method} ${req.originalUrl}`
  );
  next();
});

// ================== socket.io configuration ==================
app.use((req, res, next) => {
  req.io = io; // Attach to request object
  next();
});

//========== configuration ============//
moment.tz.setDefault("Africa/Tunis");
app.use("/pdfs", express.static(path.join(__dirname, "pdfs")));
app.use(bodyParser.json());
app.use(bodyParser.urlencoded({ extended: true }));
//app.use("/uploads", express.static("uploads"));

//=========== connecting to database ==============
mongoose.set("strictQuery", true);
mongoose
  .connect(CONNECTION_STRING, {
    useNewUrlParser: true,
    useUnifiedTopology: true,
  })
  .then(() => {
    console.log("Connected to database");
  })
  .catch((err) => console.log("error has been occured: ", err));
app.use((req, res, next) => {
  console.log(`[${new Date().toISOString()}] ${req.method} ${req.path}`);
  next();
});

// Avant les routes
process.on("uncaughtException", (err) => {
  console.error("🔥 ERREUR NON GÉRÉE:", err);
  process.exit(1);
});

process.on("unhandledRejection", (reason, promise) => {
  console.error("🚨 REJECTION NON GÉRÉE:", reason);
});
// ========= configurring routes ==========

app.use("/api/auth", authRoute);
app.use("/api/user", userRoute);
app.use("/api/chat", chatRoute);
app.use("/api/admin", adminRoute);
app.use("/api/ticket", ticketRoute);
app.use("/api/contract", contractRoute);
app.use("/api/files", fileRoutes);
app.use("/api/client", clientRoute);
app.use("/api/equipment", eqRoute);
app.use("/api/equipmentSoft", eqSoftRoute);
app.use("/api/typeSupport", typesupport);
app.use("/api/site", site);
app.use("/api/file", auth.verify, fileRoute);
app.use("/api/folder", folderRoute);
app.use("/api/tech", technicianRoute);
app.use("/api/vistepreventive", vistepreventiveRoute);
app.use("/api/visteInfogerance", visteinfogeranceRoute);
app.use("/api/healthCheck", healthCheckRoute);
app.use("/api/notification", notifRoute);

// 🚀 Modification Flutter 3/4 - Endpoint de test Flutter
app.get("/api/flutter-test", (req, res) => {
  res.json({
    status: "success",
    message: "Connexion Flutter réussie !",
    timestamp: moment().format(),
  });
});

// ============ Middleware d'Erreur Global ============
app.use((err, req, res, next) => {
  console.error(`💥 Erreur ${err.status || 500}: ${err.message}`);
  res.status(err.status || 500).json({
    error: {
      code: err.code || "SERVER_ERROR",
      message:
        process.env.NODE_ENV === "production" ? "Erreur serveur" : err.message,
    },
  });
});

// ======== exporting app ========
module.exports = app;

/*String get baseUrl {
  if (Platform.isAndroid) {
    return 'http://10.0.2.2:3000';
  } else {
    return 'http://127.0.0.1:3000';
  }
}*/
