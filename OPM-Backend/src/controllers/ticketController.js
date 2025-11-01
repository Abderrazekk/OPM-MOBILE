const Ticket = require("../models/ticketModel");
const File = require("../models/fileModel");
const checkSLA = require("../middlewares/SLAcheck");
const cron = require("node-cron");
const Client = require("../models/clientModel");
const Contract = require("../models/contractModel");
const Rapport = require("../models/rapportModel");
const Technicien = require("../models/technicienModel");
const moment = require("moment");
const { Chat } = require("../models/chatModel");
const Solution = require("../models/solutionModel");
const { SERVER_URL } = require("../config/config");
const PDFDocument = require("pdfkit");
const fs = require("fs");
const path = require("path");
const User = require("../models/userModel");
const { sendEmailWithTemplate } = require("./emailController");
require("moment-timezone");
const soap = require("soap");
const { notifyUser } = require("../../socket");
const Notification = require("../models/notificationModel");
const Admin = require("../models/adminModel");
const EquipmentSoft = require("../models/equipmentsoftModel");
const Equipment = require("../models/equipmentModel");
const Site = require("../models/siteModel");
const Folder = require("../models/folderModel");
const { ObjectId } = require("mongodb");
const { default: mongoose } = require("mongoose");
const Review = require("../models/reviewModel");

exports.createTicket = async (req, res) => {
  try {
    const { equipment, contractId } = req.body;

    // Vérifier le contrat
    const contract = await Contract.findById(contractId);
    if (!contract) {
      return res.status(400).json({ err: true, message: "Contrat invalide" });
    }

    // Vérifier l'équipement
    const hardEquipment = await Equipment.findById(equipment);
    const softEquipment = await EquipmentSoft.findById(equipment);

    if (!hardEquipment && !softEquipment) {
      return res
        .status(400)
        .json({ err: true, message: "Équipement invalide" });
    }

    // Trouver le site lié à l'équipement
    const site = await Site.findOne({
      $or: [{ listEquipment: equipment }, { listEquipmentSoft: equipment }],
    });

    if (!site) {
      return res
        .status(400)
        .json({ err: true, message: "Aucun site trouvé pour cet équipement" });
    }

    // Créer le ticket avec les relations
    const ticket = new Ticket({
      ...req.body,
      equipmentHardId: hardEquipment?._id || null,
      equipmentSoftId: softEquipment?._id || null,
      contractId: contractId,
      siteId: site._id,
    });

    // Gestion des fichiers joints
    if (req.files && req.files.length > 0) {
      const uploadedFiles = await Promise.all(
        req.files.map(async (file) => {
          const newFile = new File({
            fileName: file.filename,
            path: `${SERVER_URL}${file.destination}/${file.filename}`,
            title: file.originalname,
          });
          await newFile.save();
          return newFile;
        })
      );
      ticket.listOfFiles = uploadedFiles;
    }

    // Génération du numéro de ticket (format YY-XXXX)
    const currentYear = new Date().getFullYear();
    const yearShort = String(currentYear).slice(-2);

    // Trouver le dernier ticket de l'année courante
    const lastTicket = await Ticket.findOne({
      number: new RegExp(`^${yearShort}-`),
    }).sort({ number: -1 });

    const lastNum = lastTicket ? parseInt(lastTicket.number.split("-")[1]) : 0;

    ticket.number = `${yearShort}-${String(lastNum + 1).padStart(4, "0")}`;

    // Gestion SLA
    const sla = contract.sla;
    if (sla) {
      const futureTime = moment().add(sla, "hours");
      const cronPattern = moment(futureTime).format("m H D M d");
      cron.schedule(cronPattern, () => checkSLA(ticket._id), {
        scheduled: true,
      });
    }

    // Création des entités liées
    const chat = await Chat.create({ messages: [] });
    const solution = await Solution.create({ solution: "" });

    ticket.chat = chat._id;
    ticket.solution = solution._id;

    // Sauvegarde finale du ticket
    await ticket.save();

    // Notifications
    const admins = await Admin.find({ authority: "admin" });
    const client = await Client.findById(ticket.clientId);

    if (!client) {
      return res.status(400).json({ err: true, message: "Client introuvable" });
    }

    const usersToNotify = [
      ticket.clientId.toString(),
      ...admins.map((admin) => admin._id.toString()),
    ];

    const notifications = usersToNotify.map((userId) => ({
      recipient: userId,
      message: `Ticket ${ticket.number} créé par ${client.firstName} ${client.lastName}`,
      ticketId: ticket._id,
      type: "new-ticket",
    }));

    const savedNotifications = await Notification.insertMany(notifications);

    // Envoi des notifications en temps réel
    await Promise.all(
      savedNotifications.map(async (notification) => {
        try {
          await notifyUser(
            notification.recipient,
            {
              _id: notification._id,
              ticketId: ticket._id,
              read: false,
              type: notification.type,
              message: notification.message,
            },
            "new-ticket"
          );
        } catch (err) {
          console.error(`Notification failed: ${err.message}`);
        }
      })
    );

    res.status(200).json({
      err: false,
      message: "Ticket créé avec succès!",
      rows: ticket,
    });
  } catch (error) {
    console.error("Ticket creation error:", error);
    res.status(500).json({
      err: true,
      message: error.message || "Erreur serveur",
    });
  }
};

exports.assignTicket = async (req, res) => {

  try {
    // Vérification de l'authentification
    if (!req.user || !req.user.id) {
      return res.status(401).json({
        err: true,
        message: "Utilisateur non authentifié",
      });
    }

    const { _id, technicienIds } = req.body;
    const userId = req.user.id;  // Utiliser _id au lieu de id

    // Validation des données
    if (!_id || !technicienIds || !Array.isArray(technicienIds)) {
      return res.status(400).json({
        err: true,
        message: "Données de requête invalides",
      });
    }
if (!req.body._id || !req.body.technicienIds) {
      return res.status(400).json({
        err: true,
        message: "Données de requête invalides",
      });
    }
    // Vérification de l'ID du ticket
    if (!mongoose.Types.ObjectId.isValid(_id)) {
      return res.status(400).json({
        err: true,
        message: "ID de ticket invalide",
      });
    }

    // Récupération du ticket
    const ticket = await Ticket.findById(_id).populate('contractId');
    if (!ticket) {
      return res.status(404).json({ 
        err: true, 
        message: "Ticket non trouvé" 
      });
    }

    // Vérification du contrat
    if (!ticket.contractId) {
      return res.status(400).json({
        err: true,
        message: "Aucun contrat associé à ce ticket",
      });
    }

    // Vérification du statut team leader
    const contract = await Contract.findById(ticket.contractId._id);
    if (!contract) {
      return res.status(404).json({
        err: true,
        message: "Contrat non trouvé",
      });
    }

   const isTeamLeader = await exports.isUserTeamLeader(userId, contract._id.toString());

if (!isTeamLeader) {
  return res.status(403).json({
    err: true,
    message: "Seul le chef d'équipe peut assigner des tickets",
  });
}

    // Vérification des techniciens
    const contractTechIds = contract.technicians.map(t => t.technician.toString());
    const validTechnicians = technicienIds.every(techId => 
      contractTechIds.includes(techId)
    );

    if (!validTechnicians) {
      return res.status(400).json({
        err: true,
        message: "Un ou plusieurs techniciens ne font pas partie du contrat",
      });
    }

    // Mise à jour du ticket
    const updatedTicket = await Ticket.findByIdAndUpdate(
      _id,
      { 
        technicienId: technicienIds,
        status: "Assigned",
        assignedDate: new Date() 
      },
      { new: true }
    )
    .populate({
      path: "technicienId",
      model: "Technicien",
      populate: { path: "image", model: "File" }
    })
    .populate("clientId");

    if (!updatedTicket) {
      return res.status(500).json({ 
        err: true, 
        message: "Échec de la mise à jour du ticket" 
      });
    }

    // Envoi des notifications
    const admins = await Admin.find({ authority: "admin" });
    const usersToNotify = [
      ...updatedTicket.technicienId.map(tech => tech._id.toString()),
      ...admins.map(admin => admin._id.toString()),
    ];

    const technicianNames = updatedTicket.technicienId
      .map(tech => `${tech.firstName.toUpperCase()} ${tech.lastName.toUpperCase()}`)
      .join(", ");

    const notifications = usersToNotify.map(userId => ({
      recipient: userId,
      message: `Ticket ${updatedTicket.number} a été assigné à ${technicianNames}.`,
      ticketId: updatedTicket._id,
      type: "assign-ticket",
    }));

    const savedNotifications = await Notification.insertMany(notifications);

    // Envoi des notifications en temps réel
    await Promise.all(
      savedNotifications.map(async notification => {
        try {
          await notifyUser(
            notification.recipient,
            {
              _id: notification._id,
              ticketId: updatedTicket._id,
              read: false,
              type: notification.type,
              message: notification.message,
            },
            "taken-ticket"
          );
        } catch (err) {
          console.error(`Échec de la notification pour ${notification.recipient}:`, err);
        }
      })
    );

   res.status(200).json({
      err: false,
      message: "Ticket assigné avec succès",
      rows: updatedTicket,
    });
  } catch (error) {
    console.error("Erreur dans assignTicket:", error);
    res.status(500).json({ 
      err: true, 
      message: error.message || "Erreur serveur" 
    });
  }
};

exports.isUserTeamLeader = async (userId, contractId) => {
  if (!mongoose.Types.ObjectId.isValid(contractId)) {
    return false;
  }

  try {
    const contract = await Contract.findById(contractId);
    if (!contract) return false;

    return contract.technicians.some(tech => 
      tech.technician.toString() === userId.toString() && 
      tech.teamLeader === true
    );
  } catch (error) {
    console.error("Team leader check error:", error);
    return false;
  }
};
exports.manageTicket = async (req, res) => {
  try {
    const { _id, technicienId } = req.body;

    if (!_id || !technicienId) {
      return res.status(400).json({
        err: true,
        message: "Missing required fields: _id or technicienId",
      });
    }

    const updatedTicket = await Ticket.findByIdAndUpdate(
      _id,
      { status: "In Progress" },
      { new: true }
    )
      .populate({
        path: "technicienId",
        model: "Technicien",
        populate: { path: "image", model: "File" },
      })
      .populate({
        path: "clientId",
        model: "User",
        populate: { path: "image", model: "File" },
      });

    if (!updatedTicket) {
      return res.status(404).json({ err: true, message: "Ticket not found!" });
    }
    const technician = await Technicien.findById(technicienId);
    const admins = await Admin.find({ authority: "admin" });

    const usersToNotify = [
      updatedTicket.clientId._id.toString(),
      ...admins.map((admin) => admin._id.toString()),
    ];

    const notifications = usersToNotify.map((userId) => {
      const notificationMessage = `Technician ${technician.firstName.toUpperCase()} ${technician.lastName.toUpperCase()} is now working on ticket number ${
        updatedTicket.number
      }. Please check for updates or further actions.`;

      return new Notification({
        recipient: userId,
        message: notificationMessage,
        ticketId: updatedTicket._id,
        type: "taken-ticket",
      });
    });

    const savedNotifications = await Notification.insertMany(notifications);
    savedNotifications.forEach((notification) => {
      const notificationPayload = {
        ticketId: updatedTicket,
        technicienId: technician._id,
        _id: notification._id,
        read: false,
        type: notification.type,
        message: notification.message,
      };
      notifyUser(notification.recipient, notificationPayload, "taken-ticket");
    });

    res.status(200).json({
      err: false,
      message: "Successful operation!",
      rows: updatedTicket,
    });
  } catch (error) {
    console.error("Error in manageTicket:", error);
    res.status(500).json({ err: true, message: error.message });
  }
};
exports.updateTicket = async (req, res) => {
  try {
    const { _id, title, description, equipment, clientId } = req.body;

    const hardEquipment = await Equipment.findById(equipment);
    const softEquipment = await EquipmentSoft.findById(equipment);
    const site = await Site.findOne({
      $or: [{ listEquipment: equipment }, { listEquipmentSoft: equipment }],
    });
    if (!site) {
      return res
        .status(400)
        .json({ err: true, message: "Invalid equipment ID or site not found" });
    }
    const siteId = site._id;
    const updateFields = { title, description, siteId, clientId };

    if (hardEquipment) {
      updateFields.equipmentHardId = equipment;
      delete updateFields.equipmentSoftId;
    } else if (softEquipment) {
      updateFields.equipmentSoftId = equipment;
      delete updateFields.equipmentHardId;
    } else {
      return res
        .status(400)
        .json({ err: true, message: "Invalid equipment ID" });
    }

    const updatedTicket = await Ticket.findByIdAndUpdate(
      { _id },
      { $set: updateFields }, // Only set fields explicitly defined in `updateFields`
      { new: true, runValidators: true } // Ensures validation runs on update
    ).populate("listOfFiles");

    if (!updatedTicket) {
      return res
        .status(404)
        .json({ err: true, message: "No ticket found or update failed" });
    }

    if (req.files) {
      const files = req.files;
      const uploadedFiles = [];
      for (const file of files) {
        const newFile = new File({
          fileName: file.filename,
          path: `${SERVER_URL}${file.destination}/${file.filename}`,
          title: file.originalname,
        });
        await newFile.save();
        uploadedFiles.push(newFile);
      }

      updatedTicket.listOfFiles.push(...uploadedFiles);
      await updatedTicket.save();
    }

    res.status(200).json({
      err: false,
      message: "Successful operation!",
      rows: updatedTicket,
    });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};
exports.getAllTicketByClientManager = async (req, res) => {
  const clientId = req.params.clientId;
  const contract = await Contract.findOne({ clients: clientId });
  try {
    const tickets = await Ticket.find({ contractId: contract._id })
      .sort({ creationDate: -1 })
      .populate("siteId")
      .populate("rapportId")
      .populate("contractId")
      .populate([
        {
          path: "clientId",
          model: "User",
          populate: { path: "image", model: "File" },
        },
      ])
      .populate("listOfFiles")
      .populate({
        path: "equipmentHardId",
        model: "Equipment",
        populate: { path: "TypeSupport.type", model: "TypeSupport" },
      })
      .populate({
        path: "equipmentSoftId",
        model: "Equipment",
        populate: { path: "TypeSupport.type", model: "TypeSupport" },
      })
      .populate([
        {
          path: "technicienId",
          model: "Technicien",
          populate: { path: "image", model: "File" },
        },
      ]);

    res
      .status(200)
      .json({ err: false, message: "Successful operation!", rows: tickets });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};
exports.getAllTicketByClient = async (req, res) => {
  const clientId = req.params.clientId;
  try {
    const tickets = await Ticket.find({ clientId })
      .sort({ creationDate: -1 })
      .populate("siteId")
      .populate("rapportId")
      .populate("contractId")
      .populate([
        {
          path: "clientId",
          model: "User",
          populate: { path: "image", model: "File" },
        },
      ])
      .populate("listOfFiles")
      .populate({
        path: "equipmentHardId",
        model: "Equipment",
        populate: { path: "TypeSupport.type", model: "TypeSupport" },
      })
      .populate({
        path: "equipmentSoftId",
        model: "Equipment",
        populate: { path: "TypeSupport.type", model: "TypeSupport" },
      })
      .populate([
        {
          path: "technicienId",
          model: "Technicien",
          populate: { path: "image", model: "File" },
        },
      ]);

    res
      .status(200)
      .json({ err: false, message: "Successful operation!", rows: tickets });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};
//*******badelet feha chway bsh khedmet*********************************/
exports.getAllTicketByTech = async (req, res) => {
  const techId = req.params.techId;
  try {
    // Find contracts where the technician is included
    const contracts = await Contract.find({
      "technicians.technician": techId,
    });

    if (!contracts || contracts.length === 0) {
      return res.status(200).json({
        // Return empty array instead of error
        err: false,
        message: "No contracts found for this technician.",
        rows: [],
      });
    }

    // Collect all contract IDs
    const contractIds = contracts.map((contract) => contract._id);

    // Find tickets in these contracts
    const tickets = await Ticket.find({
      contractId: { $in: contractIds },
    })
      .sort({ creationDate: -1 })
      .populate("siteId")
      .populate("rapportId")
      .populate("contractId")
      .populate({
        path: "clientId",
        model: "User",
        populate: { path: "image", model: "File" },
      })
      .populate("listOfFiles")
      .populate({
        path: "equipmentHardId",
        model: "Equipment",
        populate: { path: "TypeSupport.type", model: "TypeSupport" },
      })
      .populate({
        path: "equipmentSoftId",
        model: "Equipment",
        populate: { path: "TypeSupport.type", model: "TypeSupport" },
      })
      .populate({
        path: "technicienId",
        model: "Technicien",
        populate: { path: "image", model: "File" },
      });

    res.status(200).json({
      err: false,
      message: "Successful operation!",
      rows: tickets,
    });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};

exports.getAllTicketByContract = async (req, res) => {
  const contractId = req.params.contractId;
  try {
    const tickets = await Ticket.find({ contractId })
      .sort({ creationDate: -1 })
      .populate("siteId")
      .populate("contractId")
      .populate("listOfFiles")
      .populate("rapportId")
      .populate([
        {
          path: "clientId",
          model: "Client",
          populate: { path: "image", model: "File" },
        },
      ])
      .populate({
        path: "equipmentHardId",
        model: "Equipment",
        populate: { path: "TypeSupport.type", model: "TypeSupport" },
      })
      .populate({
        path: "equipmentSoftId",
        model: "EquipmentSoft",
        populate: { path: "TypeSupport.type", model: "TypeSupport" },
      })
      .populate([
        {
          path: "technicienId",
          model: "Technicien",
          populate: { path: "image", model: "File" },
        },
      ]);

    res
      .status(200)
      .json({ err: false, message: "Successful operation !", rows: tickets });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};

exports.getAllTicketByUser = async (req, res) => {
  const technicienId = req.params._id;
  try {
    const tickets = await Ticket.find({ technicienId: { $in: [technicienId] } })
      .sort({ creationDate: -1 })
      .populate("siteId")
      .populate("equipmentHardId")
      .populate("listOfFiles")
      .populate("rapportId")
      .populate("equipmentSoftId")
      .populate({
        path: "technicienId",
        model: "Technicien",
        populate: { path: "image", model: "File" },
      });

    res
      .status(200)
      .json({ err: false, message: "Successful operation!", rows: tickets });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};

exports.getTicketByStatus = async (req, res) => {
  const clientId = req.params._id;
  const status = req.params.status;

  try {
    if (!status) {
      return res
        .status(404)
        .json({ err: true, message: "No (data,operation) (found,done) ! " });
    }
    const ticket = await Ticket.find({ clientId, status });
    if (!ticket) {
      return res
        .status(404)
        .json({ err: true, message: "No (data,operation) (found,done) ! " });
    }
    res
      .status(200)
      .json({ err: false, message: "Successful operation !", rows: ticket });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};
exports.getAllTicketByClientId = async (req, res) => {
  const clientId = req.params._id;
  try {
    if (!clientId) {
      return res
        .status(404)
        .json({ err: true, message: "No (data,operation) (found,done) ! " });
    }
    const ticket = await Ticket.find(
      { clientId }.filter((file) => file.tag !== "solution")
    );
    if (!ticket) {
      return res
        .status(404)
        .json({ err: true, message: "No (data,operation) (found,done) ! " });
    }
    res
      .status(200)
      .json({ err: false, message: "Successful operation !", rows: ticket });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};

exports.affecteTechnicienToTicket = async (req, res) => {
  try {
    const { _id, technicienId, status } = req.body;
    const updatedTicket = await Ticket.findByIdAndUpdate(
      { _id },
      { technicienId, status },
      { new: true }
    );
    if (!updatedTicket) {
      return res
        .status(404)
        .json({ err: true, message: "No (data,operation) (found,done) ! " });
    }
    res.status(200).json({
      err: false,
      message: "Successful operation !",
      rows: updatedTicket,
    });
  } catch (err) {
    console.error(error);
    res.status(500).json({ err: true, message: error.message });
  }
};

exports.getWorkOrderById = async (req, res) => {
  const id = req.params.id;
  try {
    if (req.params.authority && req.params.authority == "client") {
      const workOrder = await WorkOrder.findById(id)
        .populate([
          {
            path: "listOfFiles",
            model: "File",
          },
          {
            path: "clientId",
            model: "Client",
            select: "company",
          },
          {
            path: "employeeId",
            model: "Employee",
            select: "firstName lastName",
          },
          {
            path: "followUpList",
            model: "FollowUp",
          },
        ])
        .select("-listOfTickets");
      if (!workOrder) {
        return res
          .status(404)
          .json({ err: true, message: "No (data,operation) (found,done) ! " });
      }
      res.status(200).json({
        err: false,
        message: "Successful operation !",
        rows: workOrder,
      });
    } else {
      const workOrder = await WorkOrder.findById(id).populate([
        {
          path: "listOfFiles",
          model: "File",
        },
        {
          path: "clientId",
          model: "Client",
          select: "company",
        },
        {
          path: "employeeId",
          model: "Employee",
          select: "firstName lastName",
        },
        {
          path: "ticketId",
          model: "Ticket",
          select: "title status creationDate description",
          populate: {
            path: "listOfFiles",
            model: "File",
          },
        },
        {
          path: "followUpList",
          model: "FollowUp",
        },
      ]);
      if (!workOrder) {
        return res
          .status(404)
          .json({ err: true, message: "No (data,operation) (found,done) ! " });
      }
      res.status(200).json({
        err: false,
        message: "Successful operation !",
        rows: workOrder,
      });
    }
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};

exports.uploadFilesToticket = async (req, res) => {
  try {
    const files = req.files;
    const uploadedFiles = [];

    for (const file of files) {
      const newFile = File({
        fileName: file.filename,
        path: SERVER_URL + file.destination + "/" + file.filename,
        title: file.originalname.toString(),
      });
      await newFile.save();
      uploadedFiles.push(newFile);
    }
    const ticket = await Ticket.findByIdAndUpdate(
      req.body.ticket_id,
      { $push: { listOfFiles: uploadedFiles } },
      { new: true }
    );
    res
      .status(200)
      .json({ err: false, message: "Successful operation !", rows: ticket });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};

exports.addRapportTicket = async (req, res) => {
  try {
    const { _id, startDate, endDate, technicienId } = req.body;
    const rapport = Rapport({
      startDate: Date(startDate),
      endDate: Date(endDate),
      technicienId: technicienId,
    });
    await rapport.save();
    const rapportId = rapport._id;
    const ticketUpdate = await Ticket.findByIdAndUpdate(
      { _id },
      { rapportId },
      { new: true }
    );
    res.status(200).json({
      err: false,
      message: "Successful operation !",
      rows: ticketUpdate,
    });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};

exports.uploadSolutionToTicket = async (req, res) => {
  try {
    const solutionFile = req.file;
    if (!solutionFile) {
      return res.status(400).json({ err: true, message: "No file uploaded!" });
    }
    const newSolutionFile = new File({
      fileName: solutionFile.filename,
      path: solutionFile.destination + "/" + solutionFile.filename,
      title: solutionFile.originalname,
      tag: "solution",
    });

    await newSolutionFile.save();
    const ticket = await Ticket.findByIdAndUpdate(
      req.body.ticket_id,
      { $push: { listOfFiles: newSolutionFile._id } },
      { new: true }
    ).populate("listOfFiles");

    res.status(200).json({
      err: false,
      message: "Solution uploaded successfully!",
      solutionFile: newSolutionFile,
    });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};

exports.getSolutionForTicket = async (req, res) => {
  try {
    const ticketId = req.params.ticketId;
    const ticket = await Ticket.findById(ticketId).populate("listOfFiles");
    const solutionFiles = ticket.listOfFiles.filter(
      (file) => file.tag === "solution"
    );
    res.status(200).json({ solutionFile: solutionFiles });
  } catch (err) {
    res.status(500).json({ err: true, message: "Server error" });
  }
};

exports.ticketAddFile = async (req, res) => {
  try {
    const files = req.files; // Get the array of uploaded files
    const uploadedFiles = [];

    for (const file of files) {
      const newFile = File({
        fileName: file.filename,
        path: SERVER_URL + file.destination + "/" + file.filename,
        title: file.originalname,
      });
      await newFile.save();
      uploadedFiles.push(newFile);
    }
    const ticket = await Ticket.findByIdAndUpdate(
      req.body.ticketId,
      { $push: { listOfFiles: uploadedFiles } },
      { new: true }
    );
    res.status(200).json({
      err: false,
      message: "Successful operation !",
      rows: [ticket, files.map((file) => file.originalname)],
    });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};

exports.ticketRemoveFile = async (req, res) => {
  try {
    const file = await File.findByIdAndDelete(req.params.fileId);
    if (!file) {
      return res
        .status(404)
        .json({ err: true, message: "No (data,operation) (found,done) ! " });
    }
    const ticket = await Ticket.findByIdAndUpdate(
      req.params.ticketId,
      { $pull: { listOfFiles: req.params.fileId } },
      { new: true }
    );
    res
      .status(200)
      .json({ err: false, message: "Successful operation !", rows: ticket });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};

exports.getAllTickets = async (req, res) => {
  try {
    const tickets = await Ticket.find()
      .sort({ creationDate: -1 })
      .populate("siteId")
      .populate("equipmentHardId")
      .populate("contractId")
      .populate("listOfFiles")
      .populate("rapportId")
      .populate("clientId")
      .populate("equipmentSoftId")
      .populate({
        path: "technicienId",
        model: "User",
        populate: { path: "image", model: "File" }, // Assuming 'image' is stored in File model
      })
      .populate({
        path: "solution",
        populate: [
          {
            path: "proposedPar", // This is the field inside 'solution' that references 'Technicien'
            model: "Technicien",
            populate: {
              path: "image", // Assuming 'image' is a field inside 'Technicien' and stored in 'File' model
              model: "File",
            },
          },
          {
            path: "attachments", // Populate attachments inside solution
            model: "File", // Assuming attachments are stored in the 'File' model
          },
        ],
      });

    res
      .status(200)
      .json({ err: false, message: "Successful operation!", rows: tickets });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};

exports.getAllTicketsDashboard = async (req, res) => {
  try {
    const { userId, userAuthority, role } = req.body; // Extract user info from the request body
    let tickets = [];

    // Fetch all contracts with needed fields
    let contracts = await Contract.find().select("_id technicians clients");

    if (userAuthority === "technician") {
      // Get contracts where the technician is listed
      const techContracts = contracts.filter((contract) =>
        contract.technicians.some(
          (tech) => tech.technician.toString() === userId
        )
      );

      // Separate contracts where the technician is a team leader
      const teamLeaderContracts = techContracts.filter((contract) =>
        contract.technicians.some(
          (tech) => tech.technician.toString() === userId && tech.teamLeader
        )
      );

      const teamLeaderContractIds = teamLeaderContracts.map(
        (contract) => contract._id
      );

      // Fetch tickets where the technician is assigned
      const assignedTickets = await Ticket.find({
        technicienId: userId,
      }).populate({
        path: "technicienId",
        populate: { path: "image", model: "File" },
      });

      let teamLeaderTickets = [];
      if (teamLeaderContractIds.length > 0) {
        // Fetch all tickets for contracts where they are a team leader
        teamLeaderTickets = await Ticket.find({
          contractId: { $in: teamLeaderContractIds },
        }).populate({
          path: "technicienId",
          populate: { path: "image", model: "File" },
        });
      }

      // Merge both ticket sets (avoiding duplicates)
      const ticketMap = new Map();
      [...assignedTickets, ...teamLeaderTickets].forEach((ticket) => {
        ticketMap.set(ticket._id.toString(), ticket);
      });

      tickets = Array.from(ticketMap.values());
    } else if (userAuthority === "client") {
      if (role === "clientManager") {
        // Fetch contracts where the client is listed in the clients array
        const clientContracts = await Contract.find({ clients: userId }).select(
          "_id"
        );

        const clientContractIds = clientContracts.map(
          (contract) => contract._id
        );

        // Fetch tickets that belong to these contracts
        tickets = await Ticket.find({
          contractId: { $in: clientContractIds },
        }).populate({
          path: "technicienId",
          populate: { path: "image", model: "File" },
        });
      } else if (role === "clientUser") {
        // Fetch only the tickets where clientId matches the userId
        tickets = await Ticket.find({ clientId: userId }).populate({
          path: "technicienId",
          populate: { path: "image", model: "File" },
        });
      }
    } else if (userAuthority === "admin" || userAuthority === "pmo") {
      // Fetch all tickets
      tickets = await Ticket.find().populate({
        path: "technicienId",
        model: "User",
        populate: { path: "image", model: "File" },
      });
    }

    console.log(tickets);
    const validTickets = tickets.filter(
      (ticket) => ticket.status === "Resolved"
    );
    const closedTickets = tickets.filter(
      (ticket) => ticket.status === "Closed"
    );
    const ticketsInProgress = tickets.filter(
      (ticket) =>
        ticket.status === "Assigned" || ticket.status === "In Progress"
    );

    console.log("Dashboard stats:", {
      allTicketsCount: tickets.length,
      validTicketCount: validTickets.length,
      closedTicketCount: closedTickets.length,
      ticketsInProgressCount: ticketsInProgress.length,
    });

    res.status(200).json({
      err: false,
      allTicketsCount: tickets.length,
      validTicketCount: validTickets.length,
      closedTicketCount: closedTickets.length,
      ticketsInProgressCount: ticketsInProgress.length,
    });
  } catch (error) {
    console.error("Dashboard error:", error);
    res.status(500).json({
      err: true,
      message: error.message,
    });
  }
};

exports.getTicketById = async (req, res) => {
  const ticketId = req.params.id;
  try {
    const ticket = await Ticket.findById(ticketId)
      .populate({
        path: "siteId",
        model: "Site",
        select: "name",
      })
      .populate({
        path: "clientId",
        model: "User",
        select: "firstName lastName",
      })
      .populate({
        path: "equipmentHardId",
        model: "Equipment",
      })
      .populate({
        path: "equipmentSoftId",
        model: "EquipmentSoft",
      })
      .populate({
        path: "listOfFiles",
        model: "File",
      })
      .populate({
        path: "solution",
        populate: { path: "attachments" },
      });

    if (!ticket) {
      return res
        .status(404)
        .json({ err: true, message: "No (data,operation) (found,done) ! " });
    }
    res
      .status(200)
      .json({ err: false, message: "Successful operation !", rows: ticket });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};

exports.countTicketsByClientId = async (req, res) => {
  const clientId = req.params.id;
  try {
    const count = await Ticket.countDocuments({ clientId });
    res.status(200).json({
      err: false,
      message: "Successful operation !",
      rows: { count, clientId },
    });
  } catch (error) {
    console.error(error);
    res.status(500).json({ err: true, message: error.message });
  }
};

exports.deleteTicket = async (req, res) => {
  try {
    const { description, id } = req.body;
    const ticket = await Ticket.findByIdAndUpdate(
      id,
      { status: "Deleted", description },
      { new: true }
    );
    if (!ticket) {
      return res
        .status(404)
        .json({ err: true, message: "No (data,operation) (found,done) ! " });
    }
    res
      .status(200)
      .json({ err: false, message: "Successful operation !", rows: ticket });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};

exports.saveSolution = async (req, res) => {
  try {
    const { ticketId, solution, technician } = req.body; // Directly get from req.body
    const ticket = await Ticket.findById(ticketId).populate({
      path: "technicienId",
      model: "User",
      populate: { path: "image", model: "File" },
    });
    if (!ticket) {
      return res.status(404).json({ message: "Ticket not found" });
    }
    let existingSolution = await Solution.findOneAndUpdate(
      { _id: ticket.solution },
      { solution, proposedPar: technician },
      { new: true, upsert: true, setDefaultsOnInsert: true }
    ).populate({
      path: "attachments",
      model: "File",
    });

    ticket.solution = existingSolution._id;
    ticket.status = "Resolved";
    ticket.resolvedDate = new Date();

    const files = req.files || [];
    const uploadedFiles = [];

    for (const file of files) {
      const newFile = new File({
        fileName: file.filename,
        path: `${SERVER_URL}${file.destination}/${file.filename}`,
        title: file.originalname,
      });

      await newFile.save();
      uploadedFiles.push(newFile);
    }

    if (uploadedFiles.length > 0) {
      existingSolution.attachments = uploadedFiles.map((file) => file._id);
    }
    await existingSolution.save();
    const newSolution = await Solution.findById(existingSolution._id).populate({
      path: "attachments",
      model: "File",
    });
    await ticket.save();

    const admins = await Admin.find({ authority: "admin" });
    const tech = await Technicien.findById(technician);
    const usersToNotify = [
      ticket.clientId.toString(),
      ...admins.map((admin) => admin._id.toString()),
    ];
    console.log(ticket);
    const notificationMessage = `The technician ${tech.firstName.toUpperCase()} ${tech.lastName.toUpperCase()} has resolved your ticket ${
      ticket.number
    }.`;

    const notifications = usersToNotify.map(
      (userId) =>
        new Notification({
          recipient: userId,
          message: notificationMessage,
          ticketId: ticket._id,
          type: "resolved-ticket",
        })
    );

    const savedNotifications = await Notification.insertMany(notifications);

    savedNotifications.forEach((notification) => {
      const notificationPayload = {
        ticketId: ticket._id,
        technicienId: tech._id,
        _id: notification._id,
        read: false,
        message: notificationMessage,
        type: "resolved-ticket",
      };
      notifyUser(
        notification.recipient,
        notificationPayload,
        "resolved-ticket"
      );
    });

    res.status(200).json({
      message: "Solution updated successfully",
      solution: newSolution,
      ticket,
    });
  } catch (error) {
    console.error("Error in updating solution:", error);
    res.status(500).json({ message: "Error in updating solution", error });
  }
};

exports.validateSolution = async (req, res) => {
  try {
    const { ticketId } = req.body;
    const ticket = await Ticket.findById(ticketId)
      .populate("solution")
      .populate("clientId")
      .populate({
        path: "technicienId",
        model: "User",
        populate: { path: "image", model: "File" },
      });
    ticket.status = "Closed";
    ticket.closedDate = new Date();
    await ticket.save();

    const solutionUpdated = await Solution.findByIdAndUpdate(
      ticket.solution._id,
      { valid: true },
      { new: true } // to return the updated document instead of the old one
    ).populate({
      path: "attachments",
      model: "File", // Ensure attachments reference the correct model
    });

    const admins = await Admin.find({ authority: "admin" });
    const usersToNotify = [
      ...ticket.technicienId.map((tech) => tech._id.toString()),
      ...admins.map((admin) => admin._id.toString()),
    ];

    const notificationMessage = `The Client ${ticket.clientId.firstName.toUpperCase()} ${ticket.clientId.lastName.toUpperCase()} has validated your solution for ticket ${
      ticket.number
    }.`;

    const notifications = usersToNotify.map((userId) => {
      return new Notification({
        recipient: userId,
        message: notificationMessage,
        ticketId: ticket._id,
        type: "closed-ticket",
      });
    });
    const savedNotifications = await Notification.insertMany(notifications);

    savedNotifications.forEach((notification) => {
      const notificationPayload = {
        ticketId: ticket,
        technicienId: ticket.technicienId.map((tech) => tech._id),
        _id: notification._id,
        read: false,
        message: notificationMessage,
        type: "closed-ticket",
      };
      notifyUser(notification.recipient, notificationPayload, "closed-ticket");
    });
    res.status(200).json({
      err: false,
      message: "Successful operation!",
      rows: solutionUpdated,
    });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};

exports.getAverageTicketTime = async (req, res) => {
  try {
    const tickets = await Ticket.find();
    const calculateTimeDifferenceInMinutes = (start, end) => {
      if (!start || !end) return 0;
      return (new Date(end) - new Date(start)) / (1000 * 60); // Difference in minutes
    };

    let resolvedTimeSum = 0,
      resolvedCount = 0;
    let closedTimeSum = 0,
      closedCount = 0;
    let assignedTimeSum = 0,
      assignedCount = 0;

    tickets.forEach((ticket) => {
      const { status, creationDate, resolvedDate, closedDate, assignedDate } =
        ticket;
      if (resolvedDate) {
        resolvedTimeSum += calculateTimeDifferenceInMinutes(
          creationDate,
          resolvedDate
        );
        resolvedCount++;
      }
      if (closedDate) {
        closedTimeSum += calculateTimeDifferenceInMinutes(
          creationDate,
          closedDate
        );
        closedCount++;
      }
      if (assignedDate) {
        assignedTimeSum += calculateTimeDifferenceInMinutes(
          creationDate,
          assignedDate
        );
        assignedCount++;
      }
    });
    const formatTime = (timeInMinutes) => {
      if (timeInMinutes >= 1440) {
        // Convert to days, hours, and minutes if the time is greater than or equal to 1440 minutes (1 day)
        const days = Math.floor(timeInMinutes / 1440); // Get the whole number of days
        const hours = Math.floor((timeInMinutes % 1440) / 60); // Get the remaining hours after full days
        const minutes = Math.floor(timeInMinutes % 60); // Get the remaining minutes after full hours
        return `${days} d ${hours} h ${minutes} m`;
      } else if (timeInMinutes >= 60) {
        const hours = Math.floor(timeInMinutes / 60); // Get the whole number of hours
        const minutes = Math.floor(timeInMinutes % 60); // Get the remaining minutes after full hours
        return `${hours} hrs ${minutes} min`;
      } else {
        return `${timeInMinutes.toFixed(2)} min`;
      }
    };
    const resolvedAverage = resolvedCount ? resolvedTimeSum / resolvedCount : 0;
    const closedAverage = closedCount ? closedTimeSum / closedCount : 0;
    const assignedAverage = assignedCount ? assignedTimeSum / assignedCount : 0;
    const resolvedAverageFormatted = formatTime(resolvedAverage);
    const closedAverageFormatted = formatTime(closedAverage);
    const assignedAverageFormatted = formatTime(assignedAverage);

    res.status(200).json({
      err: false,
      message: "Successfully calculated averages!",
      averages: {
        resolvedAverageFormatted,
        closedAverageFormatted,
        assignedAverageFormatted,
      },
    });
  } catch (error) {
    console.error(error); // Log the full error
    res.status(500).json({ err: true, message: error.message });
    console.log(averages.resolvedAverageTime);
  }
};

exports.createRapportPdf = async (req, res) => {
  try {
    const {
      userId,
      ticketId,
      motif,
      tasks,
      startDate,
      endDate,
      startTime,
      endTime,
      followUp,
      typeIntervention,
    } = req.body;

    // Create rapport in DB
    const rapport = await Rapport.create({ motif, startDate, endDate, tasks });

    // Fetch ticket and related data
    const ticket = await Ticket.findById(ticketId)
      .populate("equipmentSoftId")
      .populate("equipmentHardId");
    if (!ticket) {
      return res.status(404).json({
        success: false,
        message: "Ticket not found",
      });
    }
    const client = await Client.findById(ticket.clientId);
    const contract = await Contract.findOne({ _id: ticket.contractId });
    const folder = await Folder.findOne({ contractId: contract._id });
    const user = await User.findById(userId);
    if (!client) {
      return res.status(404).json({
        success: false,
        message: "Client not found",
      });
    }
    const clientContactName = client.firstName + " " + client.lastName;
    const tech = await Technicien.findById(userId).populate("signature");

    // Date formatting
    const date = new Date();
    const day = date.getDate().toString().padStart(2, "0");
    const month = (date.getMonth() + 1).toString().padStart(2, "0");
    const year = date.getFullYear();
    const hours = date.getHours().toString().padStart(2, "0");
    const minutes = date.getMinutes().toString().padStart(2, "0");
    const seconds = date.getSeconds().toString().padStart(2, "0");
    const formattedDate = `${day}-${month}-${year}_${hours}${minutes}${seconds}`;

    // Create the PDF document FIRST
    const doc = new PDFDocument();
    const fileName =
      `${formattedDate}-rapport_d_intervention_${ticket.title}.pdf`
        .replace(/\s+/g, "_") // Replace spaces with underscores
        .replace(/'/g, "") // Remove single quotes
        .replace(/[^a-zA-Z0-9-_.]/g, ""); // Remove special chars

    const filePath = path.join(__dirname, "../../pdfs", fileName);
    const docurl = `${SERVER_URL}/pdfs/${encodeURIComponent(fileName)}`;
    const outputStream = fs.createWriteStream(filePath);
    doc.pipe(outputStream);

    // Rapport number
    const lastRapport = await Rapport.findOne().sort({ number: -1 }).exec();
    const lastNumber =
      lastRapport && lastRapport.number ? +lastRapport.number.split("-")[1] : 0;
    const newNumber = String(lastNumber + 1).padStart(5, "0");
    const yearShort = String(year).slice(-2);
    const rapportNumber = `${yearShort}-${newNumber}`;

    // Header
    doc
      .fontSize(8)
      .font("Helvetica")
      .text("Siege Social: 2 Rue Apollo 11-1082 Tunis", 40, 20)
      .text("Email: prologic@prologic.com.tn", 40, 30)
      .text("Tél: 71 155 500 | Fax: 71 789 006", 40, 40)
      .text("www.prologic.com.tn", 40, 50);

    const logoPath = path.join(__dirname, "../../pdfs/logoPrologic.png");
    doc.image(logoPath, doc.page.width - 150, 20, { width: 120 });

    doc.moveDown();
    doc
      .font("Helvetica-Bold")
      .fontSize(25)
      .fillColor("#003799")
      .text("Rapport d'intervention", { align: "center" });

    doc.moveDown();
    doc
      .font("Helvetica")
      .fontSize(12)
      .fillColor("black")
      .text(`N°: ${rapportNumber}`, doc.page.width - 190, 100, {
        align: "right",
      });
    doc.moveDown();

    doc.font("Helvetica").fontSize(12).fillColor("black");

    // Draw section helper (must be after doc is initialized)
    const drawSectionWithHeader = (
      headerText,
      yPosition,
      contentCallback,
      contentHeight = 100
    ) => {
      const marginX = 40;
      const sectionWidth = doc.page.width - marginX * 2;
      const headerHeight = 20;

      doc
        .rect(marginX, yPosition, sectionWidth, headerHeight)
        .fillAndStroke("#003799", "#000");
      doc
        .rect(marginX, yPosition + headerHeight, sectionWidth, contentHeight)
        .stroke();
      doc
        .fontSize(14)
        .fillColor("white")
        .text(headerText, marginX + 5, yPosition + 5);

      contentCallback(doc, marginX + 5, yPosition + headerHeight + 10);
    };

    // Now call the drawing functions
    drawSectionWithHeader("Coordonnées du client:", 120, (doc, x, y) => {
      const clientDetailsY = y;
      doc
        .fontSize(12)
        .fillColor("black")
        .text(
          `Nom du client: ${folder ? folder.name : "--"}`,
          x,
          clientDetailsY
        );
      doc.text(`Nom du contact: ${clientContactName}`, x, clientDetailsY + 20);
      doc.text("Service/Département: ..............", x, clientDetailsY + 40);

      const verticalLineX = x + 250;

      doc
        .fontSize(12)
        .text(`Email: ${client.email}`, verticalLineX + 50, clientDetailsY);
      doc.text(
        `Tel: ${client.phoneNumber}`,
        verticalLineX + 50,
        clientDetailsY + 30
      );
      doc.text(`Fax: ..............`, verticalLineX + 50, clientDetailsY + 50);
    });

    drawSectionWithHeader(
      "N° Appel/Projet:",
      220,
      (doc, x, y) => {
        doc
          .fontSize(12)
          .fillColor("black")
          .text(`Motif (cadre du projet): ${motif}`, x, y);
      },
      50
    );

    drawSectionWithHeader(
      "Détail d'intervention:",
      280,
      (doc, x, y) => {
        doc
          .fontSize(12)
          .fillColor("black")
          .text(`Date de début d'intervention: ${startDate} `, x, y, {
            continued: true,
          })
          .text(`Heure:    ${startTime}`, { align: "right" });

        const underlineY = y + 15;
        doc
          .moveTo(x, underlineY)
          .lineTo(doc.page.width - 40, underlineY)
          .stroke();
        const integrationChecked =
          typeIntervention === "Integration" ? " X " : " ";
        const assistanceChecked =
          typeIntervention === "Assistance" ? " X " : " ";

        doc
          .fontSize(12)
          .text(
            `Intégration: [  ${integrationChecked}  ]       Assistance: [  ${assistanceChecked}  ]`,
            x,
            underlineY + 10,
            { continued: true }
          )
          .text("Statut du contrat:  Oui [ X ]    Non [   ]", {
            align: "right",
          });

        const travauxY = underlineY + 30;
        doc.text("Travaux effectués:", x, travauxY);
        doc.text(`${tasks}`, x, travauxY + 20);

        const equipementY = travauxY + 100;
        const hardEquipments = ticket.equipmentHardId
          ? `${ticket.equipmentHardId.nomPice || "--"}: ${
              ticket.equipmentHardId.SN || "--"
            }`
          : "--";
        const softEquipments = ticket.equipmentSoftId
          ? `${ticket.equipmentSoftId.equipmentName || "--"}: ${
              ticket.equipmentSoftId.version || "--"
            }`
          : "--";
        const equipementText = `Equipement materiel & soft: ${hardEquipments} | ${softEquipments}`;
        doc.text(equipementText, x, equipementY);

        const equipementUnderlineY = equipementY + 40;
        doc
          .moveTo(x, equipementUnderlineY)
          .lineTo(doc.page.width - 40, equipementUnderlineY)
          .stroke();

        const dateFinY = equipementUnderlineY + 15;
        doc
          .text(`Date de fin d'intervention:  ${endDate}`, x, dateFinY, {
            continued: true,
          })
          .text(`Heure:    ${endTime}`, { align: "right" });

        const dateFinUnderlineY = dateFinY + 20;
        doc
          .moveTo(x, dateFinUnderlineY)
          .lineTo(doc.page.width - 40, dateFinUnderlineY)
          .stroke();

        const suiviY = dateFinUnderlineY + 15;
        doc.text("Suivi à faire:", x, suiviY);

        const clientY = suiviY + 20;
        doc.text("Par le client: ................", x, clientY);

        const prestataireY = clientY + 20;
        doc.text("Par le prestataire: ..................", x, prestataireY);

        const finalUnderlineY = prestataireY + 20;
        doc
          .moveTo(x, finalUnderlineY)
          .lineTo(doc.page.width - 40, finalUnderlineY)
          .stroke();

        const midX = doc.page.width / 2 - 20;
        const verticalLineEndY = finalUnderlineY + 160;

        doc
          .moveTo(midX, finalUnderlineY)
          .lineTo(midX, verticalLineEndY)
          .stroke();

        const leftTextY = finalUnderlineY + 10;
        doc.text(`Nom et signature du prestataire:`, x, leftTextY);
        doc.text(`${user.firstName + " " + user.lastName}`, x, leftTextY + 20);
        if (tech && tech.signature && tech.signature.fileName) {
          const signaturePath = path.join(
            __dirname,
            `../../uploads/${tech.signature.fileName}`
          );
          doc.image(signaturePath, x + 20, leftTextY + 40, {
            width: 120,
            height: 70,
            fit: [120, 70],
            align: "center",
          });
        }

        const rightTextX = midX + 10;
        const rightTextY = leftTextY;

        doc.text(
          "Intervention:     à suivre [   ]    terminée [   ]",
          rightTextX,
          rightTextY
        );

        const observationY = rightTextY + 20;
        doc.text(`Observation: ${followUp}`, rightTextX, observationY);

        const nomSignatureY = observationY + 50;
        doc.text(
          `Nom, signature et cachet du client:`,
          rightTextX,
          nomSignatureY
        );
        doc.text(
          `${client.firstName + " " + client.lastName}`,
          rightTextX,
          nomSignatureY + 20
        );
      },
      470
    );

    // Close the document and wait for writing to finish
    doc.end();

    await new Promise((resolve, reject) => {
      outputStream.on("finish", resolve);
      outputStream.on("error", reject);
    });

    rapport.path = docurl;
    rapport.title = `${formattedDate}-rapport d'intervention_${ticket.title}.pdf`;
    ticket.rapportId.push({
      _id: rapport._id,
      path: docurl,
      title: `${formattedDate}-rapport d'intervention_${ticket.title}.pdf`,
    });
    await rapport.save();
    await ticket.save();

    res.status(200).json({
      success: true,
      message: "PDF generated successfully",
      rapport: {
        _id: rapport._id,
        title: rapport.title,
        path: docurl,
        createdAt: new Date().toISOString(),
      },
    });
  } catch (error) {
    console.log("PDF generation error:", error);
    res.status(500).json({
      success: false,
      message: "Error generating PDF",
      error: error.message,
    });
  }
};

exports.deleteRapport = async (req, res) => {
  try {
    const { rapportId, ticketId } = req.body;

    // Remove rapport from the ticket's rapportId array
    await Ticket.findByIdAndUpdate(ticketId, {
      $pull: { rapportId: { _id: rapportId } },
    });

    // Delete the rapport document
    const rapport = await Rapport.findByIdAndDelete(rapportId);

    if (!rapport) {
      return res.status(404).json({
        err: true,
        message: "Rapport not found",
      });
    }

    // Delete the PDF file from the server
    if (rapport.path) {
      const filePath = path.join(
        __dirname,
        "../../pdfs",
        path.basename(rapport.path)
      );
      if (fs.existsSync(filePath)) {
        fs.unlinkSync(filePath);
      }
    }

    res.status(200).json({
      err: false,
      message: "Rapport deleted successfully",
      rows: rapport,
    });
  } catch (error) {
    console.error("Rapport deletion error:", error);
    res.status(500).json({
      err: true,
      message: error.message,
    });
  }
};
//================ jdid ye rebah ===================

exports.getTopTechniciansByTickets = async (req, res) => {
  try {
    const topTechnicians = await Ticket.aggregate([
      { $match: { status: { $ne: "Deleted" } } },
      { $unwind: "$technicienId" },
      {
        $group: {
          _id: "$technicienId",
          ticketCount: { $sum: 1 },
        },
      },
      { $sort: { ticketCount: -1 } },
      { $limit: 4 },
      {
        $lookup: {
          from: "users", // Changed to users collection
          localField: "_id",
          foreignField: "_id",
          as: "technician",
        },
      },
      { $unwind: "$technician" },
      {
        $project: {
          _id: 1,
          firstName: "$technician.firstName",
          lastName: "$technician.lastName",
          ticketCount: 1,
        },
      },
    ]);

    res.status(200).json({
      err: false,
      message: "Top technicians retrieved successfully",
      rows: topTechnicians,
    });
  } catch (error) {
    res.status(500).json({
      err: true,
      message: error.message || "Failed to get top technicians",
    });
  }
};
// =================================================
exports.getRecentStatusUpdatedTickets = async (req, res) => {
  try {
    const recentTickets = await Ticket.aggregate([
      {
        $match: {
          status: {
            $in: ["Assigned", "In Progress", "Resolved", "Closed"],
          },
        },
      },
      {
        $addFields: {
          // Determine last status update date based on status
          lastStatusUpdate: {
            $cond: {
              if: { $eq: ["$status", "Closed"] },
              then: "$closedDate",
              else: {
                $cond: {
                  if: { $eq: ["$status", "Resolved"] },
                  then: "$resolvedDate",
                  else: {
                    $cond: {
                      if: { $eq: ["$status", "In Progress"] },
                      then: "$assignedDate", // Assuming assignedDate tracks when work started
                      else: "$assignedDate", // For 'Assigned' status
                    },
                  },
                },
              },
            },
          },
        },
      },
      { $sort: { lastStatusUpdate: -1 } }, // Sort by most recent first
      { $limit: 4 }, // Get top 4
      {
        $project: {
          _id: 0, // Exclude ID
          ticketNumber: "$number",
          lastStatusUpdate: 1,
          status: 1,
        },
      },
    ]);

    res.status(200).json({
      err: false,
      message: "Recent status-updated tickets retrieved",
      rows: recentTickets,
    });
  } catch (error) {
    res.status(500).json({
      err: true,
      message: error.message || "Failed to get recent tickets",
    });
  }
};
// Add to ticketController.js
exports.getTicketsByDate = async (req, res) => {
  try {
    const { date } = req.body;

    console.log("Searching tickets for date:", date);

    // Validation
    if (!date || !/^\d{4}-\d{2}-\d{2}$/.test(date)) {
      return res.status(400).json({
        err: true,
        message: "Invalid date format. Use YYYY-MM-DD",
      });
    }

    // Create date range (start to end of day)
    const startDate = new Date(date);
    const endDate = new Date(date);
    endDate.setDate(endDate.getDate() + 1);

    console.log(
      "Date range:",
      startDate.toISOString(),
      "to",
      endDate.toISOString()
    );

    const tickets = await Ticket.find({
      creationDate: {
        $gte: startDate,
        $lt: endDate,
      },
    })
      .select("number creationDate status")
      .sort({ creationDate: -1 })
      .lean(); // Return plain JS objects

    console.log(`Found ${tickets.length} tickets for ${date}`);

    res.status(200).json({
      err: false,
      message: `Found ${tickets.length} tickets`,
      rows: tickets.map((ticket) => ({
        ticketNumber: ticket.number,
        creationDate: ticket.creationDate.toISOString(), // Ensure ISO format
        status: ticket.status,
      })),
    });
  } catch (error) {
    console.error("Date search error:", error);
    res.status(500).json({
      err: true,
      message: error.message || "Failed to get tickets by date",
    });
  }
};

//====================== knowledge base =============================
exports.getAllResolvedTickets = async (req, res) => {
  try {
    // On cherche tous les tickets résolus
    const tickets = await Ticket.find({
      status: { $in: ["Resolved", "Closed"] },
    })
      .populate("solution")
      .populate({
        path: "technicienId",
        model: "Technicien",
      });

    // Si aucun ticket résolu
    if (!tickets || tickets.length === 0) {
      return res.status(200).json({
        err: true,
        message: "Aucun ticket résolu trouvé.",
        rows: [],
      });
    }

    // On construit la liste à renvoyer
    const result = tickets.map((ticket) => {
      const technicianNames = (ticket.technicienId || [])
        .map((tech) => `${tech.firstName} ${tech.lastName}`)
        .join(", ");

      return {
        ticketNumber: ticket.number,
        title: ticket.title,
        description: ticket.description,
        solution: ticket.solution?.solution || "",
        technician: technicianNames,
      };
    });

    return res.status(200).json({
      err: false,
      rows: result,
    });
  } catch (error) {
    console.error("Erreur dans getAllResolvedTickets :", error);
    return res.status(500).json({
      err: true,
      message: error.message || "Erreur serveur",
    });
  }
};

//======================== review ===============
// Ajouter un avis
exports.addReview = async (req, res) => {
  try {
    const { ticketId, rating, comment } = req.body;

    const ticket = await Ticket.findById(ticketId);
    if (!ticket || ticket.status !== "Closed") {
      return res
        .status(400)
        .json({ err: true, message: "Ticket invalide ou non fermé." });
    }

    if (ticket.hasReview) {
      return res
        .status(400)
        .json({
          err: true,
          message: "Un avis a déjà été laissé pour ce ticket.",
        });
    }

    const review = new Review({ ticketId, rating, comment });
    await review.save();

    ticket.hasReview = true;
    await ticket.save();

    res
      .status(200)
      .json({ err: false, message: "Avis enregistré avec succès !" });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};

// Récupérer tous les avis (pour dashboard)
exports.getAppReviews = async (req, res) => {
  try {
    const reviews = await Review.find().sort({ createdAt: -1 });
    res.status(200).json({ err: false, rows: reviews });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};
