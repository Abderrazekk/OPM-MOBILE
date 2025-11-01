const { body } = require('express-validator');

exports.validateRegister = [
  body('email')
    .isEmail().withMessage('Email invalide')
    .normalizeEmail(),
    
  body('password')
    .isLength({ min: 8 }).withMessage('8 caractères minimum')
    .matches(/\d/).withMessage('Doit contenir un chiffre')
    .matches(/[A-Z]/).withMessage('Doit contenir une majuscule'),
    
  body('phoneNumber')
    .optional()
    .isMobilePhone().withMessage('Numéro de téléphone invalide'),
  
  body('authority') // Correction ici : remplacer check par body
    .isIn(['client', 'technician', 'commercial', 'assistant', 'pmo'])
    .withMessage('Rôle utilisateur invalide'),
];

exports.validateLogin = [
  body('email')
    .isEmail().withMessage('Email requis'),
    
  body('password')
    .notEmpty().withMessage('Mot de passe requis')
];

// Ajoutez cette validation
exports.validateProfileUpdate = [
  body('firstName')
    .trim()
    .notEmpty().withMessage('Le prénom est requis')
    .isLength({ max: 30 }).withMessage('Maximum 30 caractères'),
  
  body('lastName')
    .trim()
    .notEmpty().withMessage('Le nom est requis')
    .isLength({ max: 30 }).withMessage('Maximum 30 caractères'),

  body('email')
    .trim()
    .isEmail().withMessage('Email invalide')
    .normalizeEmail(),

  (req, res, next) => {
    const errors = validationResult(req);
    if (!errors.isEmpty()) {
      return res.status(400).json(apiResponse(
        false,
        'Validation échouée',
        null,
        formatValidationErrors(errors)
      ));
    }
    next();
  }
];