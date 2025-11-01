const Vistepreventive = require("../models/vistepreventiveModel");
const Folder = require("../models/folderModel");
const Rapport = require("../models/rapportModel");
const path = require("path");
const fs = require("fs");
const moment = require("moment");
const PDFDocument = require("pdfkit");

exports.getAllVisite = async (req, res) => {
  try {
    const listVisteprev = await Vistepreventive.find()
      .populate("technicians")
      .populate("siteID") // This can return null
      .populate("rapportId")
      .populate("contractID")
      .populate("tickets");

    let listEvent = listVisteprev.map((element) => {
      // FIX: Handle null siteID safely
      const siteName = element.siteID?.nomSite || "Unknown Site";
      const address = element.siteID?.adress || "Unknown Address";

      const techs = element.technicians
        .map((technician) => `${technician.firstName} ${technician.lastName}`)
        .join(", ");

      return {
        id: element._id.toString(),
        title: `${element.title} ${siteName} ${address}`,
        start: element.startDate, // Keep original field names
        end: element.endDate, // Keep original field names
        status: element.status,
        technician: techs,
        siteName: siteName,
        address: address,
        rapportId: element.rapportId || "",
        contractNature: element.contractID?.nature || "N/A",
        contractType: element.contractID?.type || "N/A",
        contractStartDate: element.contractID?.startDate || "",
        contractEndDate: element.contractID?.endDate || "",
        contractSLA: element.contractID?.sla || "N/A",
        contractID: element.contractID?._id || "",
        technicians: element.technicians.map((tech) => ({
          _id: tech._id,
          firstName: tech.firstName,
          lastName: tech.lastName,
          signature: tech.signature, // if available
        })),
      };
    });

    res.status(200).json({
      err: false,
      message: "Successful operation!",
      rows: listEvent,
    });
  } catch (error) {
    console.error("GetAllVisite Error:", error);
    res.status(500).json({
      err: true,
      message: error.message,
    });
  }
};
exports.getAllVisiteClient = async (req, res) => {
  try {
    const { id } = req.params; // Assuming 'id' is the client ID

    const listVisteprev = await Vistepreventive.find({ clientId: id }) // Filter visits by clientId
      .populate("technicians")
      .populate("siteID")
      .populate("rapportId")
      .populate("contractID")
      .populate("tickets");

    let listEvent = listVisteprev.map((element) => {
      const techs = element.technicians
        .map((technician) => `${technician.firstName} ${technician.lastName}`)
        .join(", ");
      return {
        id: element._id.toString(),
        title: `${element.title} ${element.siteID.nomSite} ${element.siteID.adress}`,
        start: element.startDate,
        end: element.endDate,
        status: element.status,
        technician: techs,
        siteName: element.siteID.nomSite,
        address: element.siteID.adress,
        rapportId: element.rapportId || "",
        contractNature: element.contractID.nature,
        contractType: element.contractID.type,
        contractStartDate: element.contractID.startDate,
        contractEndDate: element.contractID.endDate,
        contractSLA: element.contractID.sla,
        contractID: element.contractID._id,
        technicians: element.technicians.map((tech) => ({
          _id: tech._id,
          firstName: tech.firstName,
          lastName: tech.lastName,
          signature: tech.signature, // if available
        })),
      };
    });
    res
      .status(200)
      .json({ err: false, message: "Successful operation!", rows: listEvent });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};
exports.getAllVisiteTech = async (req, res) => {
  try {
    const { id } = req.params; // Assuming 'id' is the client ID

    const listVisteprev = await Vistepreventive.find({ technicians: id }) // Filter visits by clientId
      .populate("technicians")
      .populate("siteID")
      .populate("rapportId")
      .populate("contractID")
      .populate("tickets");

    let listEvent = listVisteprev.map((element) => {
      const techs = element.technicians
        .map((technician) => `${technician.firstName} ${technician.lastName}`)
        .join(", ");
      return {
        id: element._id.toString(),
        title: `${element.title} ${element.siteID.nomSite} ${element.siteID.adress}`,
        start: element.startDate,
        end: element.endDate,
        status: element.status,
        technician: techs,
        siteName: element.siteID.nomSite,
        address: element.siteID.adress,
        rapportId: element.rapportId || "",
        contractNature: element.contractID.nature,
        contractType: element.contractID.type,
        contractStartDate: element.contractID.startDate,
        contractEndDate: element.contractID.endDate,
        contractSLA: element.contractID.sla,
        contractID: element.contractID._id,
      };
    });
    res
      .status(200)
      .json({ err: false, message: "Successful operation!", rows: listEvent });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};

exports.getOneVis = async (req, res) => {
  try {
    const Visteprev = await Vistepreventive.findById(req.params._id)
      .populate("technicians")
      .populate("siteID")
      .populate("rapportId")
      .populate("tickets")
      .populate({
        path: "contractID",
        populate: [
          {
            path: "technicians",
            model: "Technicien",
          },
          {
            path: "clients",
          },
        ],
      });
    const folder = await Folder.findOne({
      contractId: Visteprev.contractID._id,
    });
    const client = folder.name;
    res.status(200).json({
      err: false,
      message: "Successful operation!",
      rows: Visteprev,
      client: client,
    });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};
//************ */
exports.deleteVisitePrev = async (req, res) => {
  try {
    const { _id } = req.params;
    const deletedVisit = await Vistepreventive.findByIdAndDelete(_id);

    if (!deletedVisit) {
      return res.status(404).json({
        err: true,
        message: "Preventive visit not found",
      });
    }

    // Gracefully handle ticket deletion errors
    try {
      await Ticket.deleteMany({ _id: { $in: deletedVisit.tickets } });
    } catch (ticketError) {
      console.error("Could not delete tickets (non-critical):", ticketError);
    }

    res.status(200).json({
      err: false,
      message: "Visit deleted successfully",
    });
  } catch (error) {
    res.status(500).json({
      err: true,
      message: error.message,
    });
  }
};

exports.createRapportPdf = async (req, res) => {
  try {
    const { visitId, tasks, followUp, startTime, endTime, typeIntervention } =
      req.body;

    // Get preventive visit data
    const visit = await Vistepreventive.findById(visitId)
      .populate("technicians")
      .populate("siteID")
      .populate("contractID")
      .populate("clientId")
      .populate("rapportId");

    if (!visit) {
      return res.status(404).json({
        err: true,
        message: "Preventive visit not found",
      });
    }

    // Create rapport entry
    const rapport = await Rapport.create({
      tasks,
      startDate: visit.startDate,
      endDate: visit.endDate,
    });

    // Get related entities
    const client = visit.clientId;
    const contract = visit.contractID;
    const site = visit.siteID;
    const folder = await Folder.findOne({ contractId: contract._id });

    // Generate filename
    const date = new Date();
    const formattedDate = moment(date).format("DD-MM-YYYY_HHmmss");
    const fileName = `${formattedDate}-rapport_visite_${site.nomSite.replace(
      /\s+/g,
      "_"
    )}.pdf`;
    const filePath = path.join(__dirname, "../../pdfs", fileName);
    const docurl = `${req.protocol}://${req.get("host")}/pdfs/${fileName}`;

    const doc = new PDFDocument();
    doc.pipe(fs.createWriteStream(filePath));

    // Generate PDF content with original styling
    doc
      .fontSize(8)
      .font("Helvetica")
      .text("Siege Social: 2 Rue Apollo 11-1082 Tunis", 40, 20)
      .text("Email: prologic@prologic.com.tn", 40, 30)
      .text("Tél: 71 155 500 | Fax: 71 789 006", 40, 40)
      .text("www.prologic.com.tn", 40, 50);

    const logoPath = path.join(__dirname, "../../pdfs/logoPrologic.png");
    doc.image(logoPath, doc.page.width - 150, 20, { width: 120 });

    // Generate rapport number
    const lastRapport = await Rapport.findOne().sort({ number: -1 }).exec();
    const lastNumber = lastRapport?.number
      ? +lastRapport.number.split("-")[1]
      : 0;
    const newNumber = String(lastNumber + 1).padStart(5, "0");
    const yearShort = String(new Date().getFullYear()).slice(-2);
    const rapportNumber = `${yearShort}-${newNumber}`;

    doc
      .font("Helvetica-Bold")
      .fontSize(25)
      .fillColor("#003799")
      .text("Rapport de Visite Préventive", { align: "center" })
      .moveDown();

    doc
      .font("Helvetica")
      .fontSize(12)
      .fillColor("black")
      .text(`N°: ${rapportNumber}`, doc.page.width - 190, 100, {
        align: "right",
      })
      .moveDown();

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

    // Client/Site Information Section
    drawSectionWithHeader("Coordonnées du client:", 120, (doc, x, y) => {
      doc
        .fontSize(12)
        .fillColor("black")
        .text(`Nom du client: ${folder.name}`, x, y)
        .text(`Nom du site: ${site.nomSite}`, x, y + 20)
        .text(`Adresse: ${site.adress}`, x, y + 40);

      const verticalLineX = x + 250;
      doc
        .text(`Email: ${client.email}`, verticalLineX + 50, y)
        .text(`Tél: ${client.phoneNumber}`, verticalLineX + 50, y + 20)
        .text(
          `Contact: ${client.contactName || ""}`,
          verticalLineX + 50,
          y + 40
        );
    });

    // Visit Details Section
    drawSectionWithHeader(
      "Détails de la Visite Préventive:",
      220,
      (doc, x, y) => {
        doc
          .fontSize(12)
          .fillColor("black")
          .text(`Date de début: ${visit.startDate}`, x, y, { continued: true })
          .text(`Heure: ${startTime || "--:--"}`, { align: "right" })
          .text(`Date de fin: ${visit.endDate}`, x, y + 20, { continued: true })
          .text(`Heure: ${endTime || "--:--"}`, { align: "right" });

        const underlineY = y + 40;
        doc
          .moveTo(x, underlineY)
          .lineTo(doc.page.width - 40, underlineY)
          .stroke();

        doc
          .text(
            `Type d'intervention: ${
              typeIntervention || "Maintenance préventive"
            }`,
            x,
            underlineY + 10
          )
          .text(
            "Statut du contrat:  Actif [ X ]    Inactif [   ]",
            x,
            underlineY + 30
          );

        const travauxY = underlineY + 50;
        doc
          .text("Tâches effectuées:", x, travauxY)
          .text(tasks, x, travauxY + 20);
      },
      150
    );

    // Equipment/Technical Section
    drawSectionWithHeader(
      "Informations Techniques:",
      380,
      (doc, x, y) => {
        doc
          .fontSize(12)
          .fillColor("black")
          .text(`Contrat: ${contract.type}`, x, y)
          .text(`Nature: ${contract.nature}`, x, y + 20)
          .text(`SLA: ${contract.sla} heures`, x, y + 40)
          .text("Techniciens intervenants:", x, y + 60);

        visit.technicians.forEach((tech, index) => {
          doc.text(
            `${index + 1}. ${tech.firstName} ${tech.lastName}`,
            x + 20,
            y + 80 + index * 20
          );
        });
      },
      120
    );

    // Signature Section
    drawSectionWithHeader(
      "Validation:",
      520,
      (doc, x, y) => {
        const midX = doc.page.width / 2 - 20;
        const verticalLineEndY = y + 100;

        doc.moveTo(midX, y).lineTo(midX, verticalLineEndY).stroke();

        // Technician Signature
        doc
          .fontSize(12)
          .text("Prestataire:", x, y + 10)
          .text(
            visit.technicians[0]?.firstName +
              " " +
              visit.technicians[0]?.lastName,
            x,
            y + 30
          );

        if (visit.technicians[0]?.signature) {
          const signaturePath = path.join(
            __dirname,
            `../../uploads/${visit.technicians[0].signature.fileName}`
          );
          doc.image(signaturePath, x + 20, y + 50, { width: 120, height: 50 });
        }

        // Client Signature
        doc
          .fontSize(12)
          .text("Client:", midX + 10, y + 10)
          .text(client.name, midX + 10, y + 30)
          .text("Signature et cachet:", midX + 10, y + 60);
      },
      120
    );

    doc.end();

    // Update documents
    rapport.path = docurl;
    rapport.title = fileName;
    visit.rapportId = rapport._id;
    await rapport.save();
    await visit.save();

    res.status(200).json({
      err: false,
      message: "PDF generated successfully",
      docurl: docurl,
      rapportId: rapport._id,
    });
  } catch (error) {
    console.error("PDF Generation Error:", error);
    res.status(500).json({
      err: true,
      message: "Error generating PDF",
      error: error.message,
    });
  }
};
