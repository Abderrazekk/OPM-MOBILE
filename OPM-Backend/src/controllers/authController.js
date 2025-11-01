const bcrypt = require("bcrypt");
const Admin = require("../models/adminModel");
const User = require("../models/userModel");
const Technicien = require("../models/technicienModel");
const Contract = require("../models/contractModel");
const Folder = require("../models/folderModel");
const tokenGen = require("../middlewares/tokenMiddleware");
const File = require("../models/fileModel");
const {
  sendMail,
  sendEmailWithTemplate,
} = require("../controllers/emailController");
const jwt = require("jsonwebtoken");
const { validationResult } = require("express-validator");
const crypto = require("crypto");

const {
  SERVER_URL,
  JWT_SECRET,
  TOKEN_EXPIRATION,
} = require("../config/config");

// Helper: Formatage des erreurs de validation
const formatValidationErrors = (errors) => {
  return errors.array().map((e) => ({
    field: e.param,
    message: e.msg,
  }));
};

// Helper: Structure de réponse standard
const apiResponse = (success, message, data = null, errors = null) => ({
  success,
  message,
  data,
  errors,
});

// [NEW] GET PENDING USERS
exports.getPendingUsers = async (req, res) => {
  try {
    const users = await User.find({ valid: false })
      .select("-password")
      .populate("image signature")
      .lean();

    res.status(200).json(apiResponse(true, "Users en attente", { users }));
  } catch (error) {
    console.error("[PENDING USERS ERROR]", error);
    res.status(500).json(apiResponse(false, "Erreur serveur"));
  }
};

// [MODIFIED] USER STATUS UPDATE
exports.updateUserStatus = async (req, res) => {
  try {
    const { id } = req.params;
    const { status } = req.body;

    const updatedUser = await User.findByIdAndUpdate(
      id,
      { valid: status },
      { new: true, select: "-password" }
    ).populate("image signature");

    if (!updatedUser) {
      return res.status(404).json(apiResponse(false, "User non trouvé"));
    }

    // Envoi email
    const templateName = status ? "accountActivate" : "accountDisabled";

    await sendEmailWithTemplate(
      updatedUser.email,
      status ? "Compte activé" : "Compte désactivé",
      templateName,
      {
        firstName: updatedUser.firstName,
        SERVER_URL: SERVER_URL,
      }
    );

    res.status(200).json(
      apiResponse(true, "Statut utilisateur mis à jour", {
        user: updatedUser,
      })
    );
  } catch (error) {
    console.error("[STATUS UPDATE ERROR]", error);
    res.status(500).json(apiResponse(false, error.message));
  }
};

// [1] REGISTRATION CONTROLLER
exports.register = async (req, res) => {
  try {
    // Validation des données
    const errors = validationResult(req);
    if (!errors.isEmpty()) {
      return res
        .status(400)
        .json(
          apiResponse(
            false,
            "Validation failed",
            null,
            formatValidationErrors(errors)
          )
        );
    }

    const { email, password, authority, phoneNumber, firstName, lastName } =
      req.body;

    // Vérification du rôle
    if (
      !["client", "technician", "commercial", "assistant", "pmo"].includes(
        authority
      )
    ) {
      return res
        .status(400)
        .json(apiResponse(false, "Rôle utilisateur invalide"));
    }

    // Vérification existence utilisateur
    const Model = authority === "technician" ? Technicien : User;
    const exists = await Model.findOne({ email });
    if (exists) {
      return res.status(409).json(apiResponse(false, "Email déjà utilisé"));
    }

    // Gestion fichiers
    const handleFileUpload = (fileType) => {
      if (!req.files?.[fileType]?.[0]) return null;
      const file = req.files[fileType][0];
      return new File({
        fileName: file.filename,
        path: `${SERVER_URL}/uploads/${file.filename}`,
        title: file.originalname,
      });
    };

    const profilePicture = handleFileUpload("profilePicture");
    const signature = handleFileUpload("signature");

    // Sauvegarde fichiers
    if (profilePicture) await profilePicture.save();
    if (signature) await signature.save();

    // Hash password
    const hashedPassword = await bcrypt.hash(password, 10);

    // Création utilisateur
    const newUser = new Model({
      email,
      firstName,
      lastName,
      authority,
      password: hashedPassword,
      image: profilePicture?._id,
      signature: signature?._id,
      valid: false, // Technicien nécessite validation
    });

    await newUser.save();

    // Envoi emails
    await sendMail(
      "admin@example.com",
      "Nouvelle inscription",
      `Un nouveau ${authority} (${email}) nécessite validation`
    );

    await sendMail(
      email,
      "Inscription en cours",
      "Votre compte est en attente de validation administrative"
    );

    // Réponse
    res.status(201).json(
      apiResponse(true, "Inscription réussie", {
        id: newUser._id,
        email: newUser.email,
        role: newUser.authority,
        status: "pending",
      })
    );
  } catch (error) {
    console.error("[REGISTER ERROR]", error);
    res
      .status(500)
      .json(
        apiResponse(
          false,
          process.env.NODE_ENV === "development"
            ? error.message
            : "Erreur serveur"
        )
      );
  }
};

// [2] LOGIN CONTROLLER
exports.login = async (req, res) => {
  try {
    const { email, password } = req.body;

    // Recherche utilisateur
    const user =
      (await Admin.findOne({ email }).populate("image")) ||
      (await User.findOne({ email }).populate("image signature")) ||
      (await Technicien.findOne({ email }).populate("image"));

    if (!user) {
      return res.status(401).json(apiResponse(false, "Identifiants invalides"));
    }

    // Vérification password
    const validPassword = await bcrypt.compare(password, user.password);
    if (!validPassword) {
      return res.status(401).json(apiResponse(false, "Identifiants invalides"));
    }

    // Vérification compte activé
    if (user.valid === false) {
      return res
        .status(403)
        .json(apiResponse(false, "Compte en attente de validation"));
    }

    // 3. Générer JWT
    // Dans la fonction login
    if (!JWT_SECRET) {
      throw new Error("Configuration JWT manquante");
    }

    const accessToken = jwt.sign(
      // Renommez 'token' en 'accessToken'
      {
        userId: user._id,
        role: user.authority,
      },
      JWT_SECRET,
      { expiresIn: TOKEN_EXPIRATION } // Utilisez la constante importée au lieu de process.env
    );
    if (!JWT_SECRET || JWT_SECRET.length < 32) {
      throw new Error("JWT_SECRET invalide dans la configuration");
    }
    // Formatage réponse
    const userData = {
      id: user._id,
      email: user.email,
      role: user.authority,
      profileImage: user.image?.path,
      isVerified: user.valid,
      phoneNumber: user.phoneNumber,
    };

    res.status(200).json(
      apiResponse(true, "Connexion réussie", {
        user: userData,
        accessToken,
        refreshToken: "", // À implémenter si nécessaire
      })
    );
  } catch (error) {
    console.error("[LOGIN ERROR]", error);
    res.status(500).json(apiResponse(false, "Erreur de connexion"));
  }
};

// [3] AUTH MIDDLEWARE
exports.verify = async (req, res, next) => {
  try {
    const authHeader = req.headers.authorization;

    // Vérification présence token
    if (!authHeader?.startsWith("Bearer ")) {
      return res
        .status(401)
        .json(apiResponse(false, "Authentification requise"));
    }

    // Extraction token
    const token = authHeader.split(" ")[1];
    const decoded = jwt.verify(token, JWT_SECRET);

    // Recherche utilisateur
    const user =
      (await Admin.findById(decoded.userId).select("-password")) ||
      (await User.findById(decoded.userId).select("-password")) ||
      (await Technicien.findById(decoded.userId).select("-password"));

    if (!user) {
      return res.status(401).json(apiResponse(false, "Utilisateur non trouvé"));
    }

    // Injection données utilisateur
    req.user = {
      id: user._id,
      role: user.authority,
      email: user.email,
    };

    next();
  } catch (error) {
    console.error("[AUTH ERROR]", error);

    const message =
      error.name === "TokenExpiredError" ? "Session expirée" : "Token invalide";

    res.status(401).json(apiResponse(false, message));
  }
};

exports.verifyToken = async (req, res, next) => {
  try {
    console.log('[AUTH] Verifying token...');
    console.log('[AUTH] Headers:', req.headers);
    
    const authHeader = req.headers.authorization;
    
    // Vérification présence du header
    if (!authHeader?.startsWith("Bearer ")) {
      console.error('[AUTH] No Bearer token found in headers');
      return res.status(401).json(apiResponse(false, "Authentification requise"));
    }
    
    // Extraction du token
    const token = authHeader.split(" ")[1];
    console.log('[AUTH] Received token:', token);
    
    // Vérification du token JWT
    const decoded = jwt.verify(token, JWT_SECRET);
    console.log('[AUTH] Decoded token:', decoded);
    
    // Recherche de l'utilisateur
    console.log('[AUTH] Searching user in databases...');
    const adminUser = await Admin.findById(decoded.userId).select("-password");
    const regularUser = await User.findById(decoded.userId).select("-password");
    const techUser = await Technicien.findById(decoded.userId).select("-password");
    
    const user = adminUser || regularUser || techUser;
    console.log('[AUTH] Found user:', user);
    
    if (!user) {
      console.error('[AUTH] User not found in any collection');
      return res.status(401).json(apiResponse(false, "Utilisateur non trouvé"));
    }
    
    // Peuplement de req.user
    req.user = { 
      id: user._id, 
      role: user.authority,
      email: user.email 
    };
    
    console.log('[AUTH] Authentication successful. User:', {
      id: req.user.id,
      role: req.user.role,
      email: req.user.email
    });
    console.log('[AUTH] User authenticated:', req.user); // <= Ajouter ce log
    next();
  } catch (error) {
    console.error('[AUTH ERROR] Full error:', error);
    
    const message = error.name === "TokenExpiredError" 
      ? "Session expirée" 
      : "Token invalide";
    
    console.error(`[AUTH] Authentication failed: ${message}`);
    res.status(401).json(apiResponse(false, message));
  }
};

exports.checkAdminRole = (req, res, next) => {
  if (req.user.role !== "admin") {
    return res.status(403).json(apiResponse(false, "Action non autorisée"));
  }
  next();
};

// [NEW] GET USER PROFILE
exports.getUserProfile = async (req, res) => {
  try {
    const user = await User.findById(req.user.id)
      .select("-password")
      .populate("image signature");

    if (!user) {
      return res.status(404).json(apiResponse(false, "Utilisateur non trouvé"));
    }

    res.status(200).json(
      apiResponse(true, "Profil utilisateur", {
        user: {
          id: user._id,
          firstName: user.firstName,
          lastName: user.lastName,
          email: user.email,
          phoneNumber: user.phoneNumber,
          authority: user.authority,
          image: user.image,
        },
      })
    );
  } catch (error) {
    console.error("[PROFILE ERROR]", error);
    res.status(500).json(apiResponse(false, "Erreur serveur"));
  }
};

// [NEW] UPDATE PROFILE
exports.updateProfile = async (req, res) => {
  try {
    const updates = req.body;
    const user = await User.findByIdAndUpdate(req.user.id, updates, {
      new: true,
      select: "-password",
    }).populate("image signature");

    res.status(200).json(apiResponse(true, "Profil mis à jour", { user }));
  } catch (error) {
    console.error("[UPDATE PROFILE ERROR]", error);
    res.status(500).json(apiResponse(false, error.message));
  }
};

// [NEW] CHANGE PASSWORD
exports.changePassword = async (req, res) => {
  try {
    const { oldPassword, newPassword } = req.body;
    const user = await User.findById(req.user.id);

    const valid = await bcrypt.compare(oldPassword, user.password);
    if (!valid)
      return res
        .status(401)
        .json(apiResponse(false, "Ancien mot de passe incorrect"));

    user.password = await bcrypt.hash(newPassword, 10);
    await user.save();

    res.status(200).json(apiResponse(true, "Mot de passe mis à jour"));
  } catch (error) {
    console.error("[PASSWORD ERROR]", error);
    res.status(500).json(apiResponse(false, "Erreur serveur"));
  }
};

// [4] LOGOUT CONTROLLER
exports.logout = async (req, res) => {
  try {
    // Logique d'invalidation côté client
    res.status(200).json(apiResponse(true, "Déconnexion réussie"));
  } catch (error) {
    console.error("[LOGOUT ERROR]", error);
    res.status(500).json(apiResponse(false, "Erreur de déconnexion"));
  }
};

// [5] USER STATUS UPDATE (ADMIN)
exports.updateEtatUsers = async (req, res) => {
  try {
    // Vérification rôle admin
    if (req.user.role !== "admin") {
      return res.status(403).json(apiResponse(false, "Action non autorisée"));
    }

    const { userId, status } = req.body;

    // Validation données
    if (!userId || typeof status !== "boolean") {
      return res.status(400).json(apiResponse(false, "Données invalides"));
    }

    // Mise à jour
    const updatedUser = await User.findByIdAndUpdate(
      userId,
      { valid: status },
      { new: true, select: "-password" }
    ).populate("image signature");

    if (!updatedUser) {
      return res.status(404).json(apiResponse(false, "Utilisateur non trouvé"));
    }

    // Notification
    const emailSubject = status ? "Compte activé" : "Compte désactivé";

    const emailContent = status
      ? "Votre compte a été activé avec succès"
      : "Votre compte a été désactivé par un administrateur";

    await sendMail(updatedUser.email, emailSubject, emailContent);

    res.status(200).json(
      apiResponse(true, "Statut utilisateur mis à jour", {
        userId: updatedUser._id,
        newStatus: updatedUser.valid,
      })
    );
  } catch (error) {
    console.error("[STATUS UPDATE ERROR]", error);
    res.status(500).json(apiResponse(false, "Erreur de mise à jour"));
  }
};
// [NEW] GET ALL USERS
exports.getAllUsers = async (req, res) => {
  try {
    const users = await User.find()
      .select("-password")
      .populate("image signature")
      .lean();

    res
      .status(200)
      .json(apiResponse(true, "Liste des utilisateurs", { users }));
  } catch (error) {
    console.error("[GET ALL USERS ERROR]", error);
    res.status(500).json(apiResponse(false, "Erreur serveur"));
  }
};

// Ajoutez ces méthodes
// authController.js - Correction de la méthode updateProfile
exports.updateProfile = async (req, res) => {
  try {
    const updates = req.body;
    const user = await User.findByIdAndUpdate(
      req.user.id,
      { $set: updates }, // Utilisez $set pour les mises à jour partielles
      { new: true, runValidators: true } // Activez les validateurs du schéma
    ).select("-password");

    if (!user) {
      return res.status(404).json(apiResponse(false, "Utilisateur non trouvé"));
    }

    res.status(200).json(
      apiResponse(
        true,
        "Profil mis à jour",
        { user } // Structure de réponse standardisée
      )
    );
  } catch (error) {
    console.error("[UPDATE PROFILE ERROR]", error);
    res
      .status(500)
      .json(
        apiResponse(
          false,
          error.message.includes("validation")
            ? "Données invalides"
            : "Erreur serveur"
        )
      );
  }
};

exports.uploadProfileImage = async (req, res) => {
  try {
    const file = req.file;
    const user = await User.findByIdAndUpdate(
      req.user.id,
      { image: `${SERVER_URL}/uploads/${file.filename}` },
      { new: true }
    );
    res.status(200).json(apiResponse(true, "Image mise à jour", { user }));
  } catch (error) {
    res.status(500).json(apiResponse(false, "Échec upload image"));
  }
};

exports.forgotPassword = async (req, res) => {
  try {
    const { email } = req.body;
    const user = await User.findOne({ email });

    if (!user) {
      return res
        .status(404)
        .json(apiResponse(false, "Aucun utilisateur avec cet email"));
    }

    const resetToken = crypto.randomBytes(32).toString("hex");

    user.resetPasswordToken = crypto
      .createHash("sha256")
      .update(resetToken)
      .digest("hex");

    user.resetPasswordExpires = Date.now() + 3600000;
    await user.save();

    // Envoi email avec sendMail existant
    await sendMail(
      user.email,
      "Réinitialisation de mot de passe",
      `Cliquez sur ce lien pour réinitialiser : ${SERVER_URL}/reset-password?token=${resetToken}`
    );

    res.status(200).json(apiResponse(true, "Email de réinitialisation envoyé"));
  } catch (error) {
    console.error("[FORGOT PASSWORD ERROR]", error);
    res.status(500).json(apiResponse(false, "Erreur serveur"));
  }
};
