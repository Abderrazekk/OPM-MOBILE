const multer = require("multer");
const path = require("path");

// Configuration de multer pour le stockage des fichiers
const storage = multer.diskStorage({
  destination: function (req, file, cb) {
    cb(null, "uploads");
  },
  filename: function (req, file, cb) {
    const uniqueSuffix = Date.now() + "-" + Math.round(Math.random() * 1e9);
    cb(null, uniqueSuffix + path.extname(file.originalname));
  },
});

// Filtre pour accepter uniquement les images, les fichiers PDF et Word
const fileFilter = (req, file, cb) => {
  // Accept images
  if (file.mimetype.startsWith("image/")) {
    cb(null, true);
    return;
  }

  const allowedExtensions =
    /pdf|doc|docx|xls|xlsx|ppt|pptx|odt|jpg|jpeg|png|gif|txt/i;
  const ext = path.extname(file.originalname).toLowerCase().replace(".", "");

  // Manual MIME type override based on extension
  const mimeTypeMap = {
    pdf: "application/pdf",
    doc: "application/msword",
    docx: "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
    xls: "application/vnd.ms-excel",
    xlsx: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
    ppt: "application/vnd.ms-powerpoint",
    pptx: "application/vnd.openxmlformats-officedocument.presentationml.presentation",
    odt: "application/vnd.oasis.opendocument.text",
    jpg: "image/jpeg",
    jpeg: "image/jpeg",
    png: "image/png",
    gif: "image/gif",
    webp: "image/webp",
  };

  // Override MIME type if we recognize the extension
  if (mimeTypeMap[ext]) {
    file.mimetype = mimeTypeMap[ext];
  }

  const isValidExtension = allowedExtensions.test(ext);
  const isValidMimeType = allowedExtensions.test(
    file.mimetype.split("/").pop()
  );

  console.log("File validation:", {
    originalname: file.originalname,
    ext: ext,
    mimetype: file.mimetype,
    isValidExtension: isValidExtension,
    isValidMimeType: isValidMimeType,
  });

  if (isValidExtension || isValidMimeType) {
    cb(null, true);
  } else {
    cb(new Error(`Unsupported file type: ${file.mimetype} (${ext})`));
  }
};

const upload = multer({
  storage,
  fileFilter,
  limits: { fileSize: 5 * 1024 * 1024 }, // 5MB limit
});

module.exports = upload;
