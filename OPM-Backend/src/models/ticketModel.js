const mongoose = require("mongoose");

const ticketSchema = new mongoose.Schema({
  creationDate: {
    type: Date,
    default: Date.now,
  },
  finishDate: {
    type: Date,
  },
  number: {
    type: String,
    required: true,
    unique: true,
  },
  title: {
    type: String,
    required: true,
  },
  description: {
    type: String,
    required: true,
  },
  status: {
    type: String,
    enum: [
      "Not Assigned",
      "Assigned",
      "Resolved",
      "In Progress",
      "Deleted",
      "Closed",
    ],
    default: "Not Assigned",
  },
  type: {
    type: String,
    enum: ["Externe", "Interne"],
    default: "Interne",
  },
  isExpired: {
    type: Boolean,
    default: "false",
  },
  hasReview: {
    type: Boolean,
    default: false,
  },
  resolvedDate: {
    type: Date,
  },
  assignedDate: {
    type: Date,
  },
  closedDate: {
    type: Date,
  },
  chat: { type: mongoose.Schema.Types.ObjectId, ref: "Chat" },
  solution: { type: mongoose.Schema.Types.ObjectId, ref: "Solution" },
  clientId: { type: mongoose.Schema.Types.ObjectId, ref: "Client" },
  contractId: { type: mongoose.Schema.Types.ObjectId, ref: "Contract" },
  siteId: { type: mongoose.Schema.Types.ObjectId, ref: "Site" },
  equipmentSoftId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: "EquipmentSoft",
  },
  equipmentHardId: { type: mongoose.Schema.Types.ObjectId, ref: "Equipment" },
  technicienId: [{ type: mongoose.Schema.Types.ObjectId, ref: "Technicien" }],
  rapportId: [
    {
      path: String, // Store the PDF URL
      title: String, // Store the PDF title
      _id: mongoose.Schema.Types.ObjectId, // Keep the rapport reference
    },
  ],
  followUpList: [
    { type: mongoose.Schema.Types.ObjectId, ref: "FollowUp", default: null },
  ],
  listOfFiles: [{ type: mongoose.Schema.Types.ObjectId, ref: "File" }],
});

const Ticket = mongoose.model("Ticket", ticketSchema);
module.exports = Ticket;
