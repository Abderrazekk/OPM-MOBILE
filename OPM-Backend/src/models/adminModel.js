const mongoose = require('mongoose');
const bcrypt = require('bcrypt');

const adminSchema = new mongoose.Schema({
  email: { type: String, required: true, unique: true },
  password: { type: String, required: true },
  firstName: { type: String, required: true },
  lastName: { type: String, required: true },
  phoneNumber: String,
  authority: { type: String, default: "admin" },
  image: { type: mongoose.Schema.Types.ObjectId, ref: 'File' }
}, { timestamps: true });

// Hash password avant de sauvegarder
adminSchema.pre('save', async function(next) {
  const admin = this;
  if (!admin.isModified('password')) return next();
  
  const salt = await bcrypt.genSalt();
  const hash = await bcrypt.hash(admin.password, salt);
  admin.password = hash;
  next();
});

const Admin = mongoose.model('Admin', adminSchema);

// Créer l'admin automatiquement s'il n'existe pas
const createDefaultAdmin = async () => {
  try {
    const existingAdmin = await Admin.findOne({ email: 'admin@gmail.com' });
    if (!existingAdmin) {
      const admin = new Admin({
        email: 'admin@gmail.com',
        password: 'admin12345',
        firstName: 'Admin',
        lastName: 'System',
        phoneNumber: '21120000', // Add phone number
        authority: 'admin' // Explicitly set authority
      });
      await admin.save();
      console.log('Admin par défaut créé avec succès');
    }
  } catch (error) {
    console.error('Erreur création admin:', error);
  }
};

createDefaultAdmin();

module.exports = Admin;