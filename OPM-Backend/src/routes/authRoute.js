const express = require("express");
const router = express.Router();
const authController = require("../controllers/authController");
const fileUpload = require("../middlewares/fileMiddleware");
const {
  validateRegister,
  validateLogin,
} = require("../middlewares/authValidation");
const rateLimit = require("express-rate-limit");
const User = require("../models/userModel");
const { validateProfileUpdate } = require("../middlewares/authValidation");
//const authMiddleware = require("../middlewares/authMiddleware");
// 🚀 Configuration de rate limiting pour la sécurité
const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000, // 15 minutes
  max: 20, // Limite de 20 requêtes par windowMs
  message: "Trop de tentatives, veuillez réessayer plus tard",
});

// Ajoutez ceci avant les routes
router.use((req, res, next) => {
  console.log(`[${new Date().toISOString()}] ${req.method} ${req.path}`);
  next();
});

// [NEW] Route pour users en attente
router.get(
  "/pending-users",
  authController.verifyToken,
  authController.checkAdminRole,
  authController.getPendingUsers
);

// 🚀 Route d'inscription optimisée pour Flutter
router.post(
  "/register",
  fileUpload.fields([
    { name: "profilePicture", maxCount: 1 },
    { name: "signature", maxCount: 1 },
  ]),
  validateRegister, // ✅ Validation des données
  authController.register
);

// 🔐 Route de login sécurisée pour Flutter
router.post(
  "/login",
  authLimiter, // 🛡️ Protection contre les attaques brute-force
  validateLogin, // ✅ Validation email/mot de passe
  authController.login
);

// 🚪 Route de logout avec gestion de token
router.delete(
  "/logout",
  authController.verifyToken, // 🔎 Vérification du token
  authController.logout
);

// 🔄 Route de mise à jour d'état
router.patch(
  "/users/:id/status",
  authController.verifyToken,
  authController.checkAdminRole,
  authController.updateUserStatus
);
router.get(
  "/users",
  authController.verify, // Vérification du token
  authController.checkAdminRole, // Vérification du rôle admin
  authController.getAllUsers // Handler pour récupérer les users
);
router.get("/me", authController.verifyToken, async (req, res) => {
  try {
    const user = await User.findById(req.user.id)
      .select("-password") // Exclure le mot de passe
      .lean();

    res.json({
      success: true,
      data: { user },
    });
  } catch (error) {
    console.error("Profile error:", error);
    res.status(500).json({
      success: false,
      error: "Erreur serveur",
    });
  }
});
// Ajoutez ces routes
router.patch(
  "/profile",
  authController.verifyToken,
  authController.updateProfile,
  validateProfileUpdate
);

router.post(
  "/upload-profile-image",
  authController.verifyToken,
  fileUpload.single("image"), // Middleware d'upload
  authController.uploadProfileImage
);

router.post(
  "/change-password",
  authController.verifyToken,
  authController.changePassword
);

router.post("/forgot-password", authController.forgotPassword);

module.exports = router;
