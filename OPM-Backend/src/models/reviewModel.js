const mongoose = require("mongoose");

const reviewSchema = new mongoose.Schema({
  ticketId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: "Ticket",
    required: true,
  },
  rating: {
    type: String,
    enum: ["Très satisfait", "Satisfait", "Insatisfait"],
    required: true,
  },
  comment: { type: String }, // Optionnel
  createdAt: { type: Date, default: Date.now },
});

module.exports = mongoose.model("Review", reviewSchema);
