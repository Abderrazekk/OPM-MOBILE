const EquipmentSoft = require("../models/equipmentsoftModel");
const Site = require("../models/siteModel");
const TypeSupport = require("../models/typeSupportModel");
const Contract = require("../models/contractModel");
const mongoose = require("mongoose");

//create contract
exports.createEquipmentSoft = async (req, res) => {
  try {
    const { siteId, contractId, data } = req.body; // Ajouter contractId
    const contract = await Contract.findById(contractId);

    if (!contract) {
      return res.status(404).json({ err: true, message: "Contract not found" });
    }

    // Valider le TypeSupport par rapport au contrat
    const typeSupports = contract.typeSupport || [];
    const support = typeSupports.find(
      (ts) => ts.type.toString() === data.TypeSupport
    );

    if (!support) {
      return res
        .status(400)
        .json({ err: true, message: "Invalid TypeSupport for this contract" });
    }

    const equipmentSoft = new EquipmentSoft({
      ...data,
      TypeSupport: [
        {
          type: new mongoose.Types.ObjectId(data.TypeSupport),
          startDateSupport: new Date(data.startDateSupport),
          endDateSupport: new Date(data.endDateSupport),
          supportId: support.supportId,
        },
      ],
      startDateContract: contract.startDate, // Synchroniser avec le contrat
      endDateContract: new Date(data.endDateContract),
    });

    await equipmentSoft.save();

    const updateSite = await Site.findByIdAndUpdate(
      siteId,
      { $push: { listEquipmentSoft: equipmentSoft._id } },
      { new: true }
    ).populate({
      path: "listEquipmentSoft",
      populate: {
        path: "TypeSupport.type", // 👈 Doit peupler le type
        model: "TypeSupport",
      },
    });

    res.status(200).json({
      err: false,
      message: "Création réussie !",
      rows: equipmentSoft,
    });
  } catch (error) {
    res.status(500).json({
      err: true,
      message: error.message,
    });
  }
};

exports.updateEquipmentSoft = async (req, res) => {
  try {
    const {
      _id,
      equipmentName,
      version,
      constructure,
      TypeSupport,
      startDateSupport,
      endDateSupport,
    } = req.body;
    const updateEquipmentSoft = await EquipmentSoft.findByIdAndUpdate(
      { _id },
      {
        equipmentName,
        version,
        constructure,
        TypeSupport,
        startDateSupport,
        endDateSupport,
      },
      { new: true }
    ).populate("TypeSupport");
    if (!updateEquipmentSoft) {
      return res
        .status(404)
        .json({ err: true, message: "No (data,operation) (found,done) ! " });
    }
    res
      .status(200)
      .json({
        err: false,
        message: "Successful operation !",
        rows: updateEquipmentSoft,
      });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};

exports.deleteEquipmentSoft = async (req, res) => {
  try {
    const equipmentSoft = await EquipmentSoft.findOneAndDelete({
      _id: req.body._id,
    });
    if (!equipmentSoft) {
      return res
        .status(404)
        .json({ err: true, message: "No (data,operation) (found,done) ! " });
    }
    const siteId = req.body.siteId;

    await Site.findByIdAndUpdate(
      { _id: siteId },
      { $pull: { listEquipmentSoft: req.body._id } },
      { new: true }
    );
    res
      .status(200)
      .json({
        err: false,
        message: "Successful operation !",
        rows: equipmentSoft,
      });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};
exports.createImportinEquipmentSoft = async (req, res) => {
  try {
    console.log("caled");
    const _id = req.body._id;
    const listEquipe = req.body.equipmentsList;
    let ListAddetEquipment = [];
    for (let index = 0; index < listEquipe.length; index++) {
      let typeSupport = await TypeSupport.findOne({
        supportName: listEquipe[index].TypeSupport,
      });
      let val = true;
      if (listEquipe[index].valid == "Active") {
        val = true;
      } else {
        val = false;
      }
      let equipmentData = EquipmentSoft({
        equipmentName: listEquipe[index].equipmentName,
        version: listEquipe[index].version,
        constructure: listEquipe[index].constructure,
        TypeSupport: typeSupport._id.toString(),
        startDateSupport: listEquipe[index].startDateSupport,
        endDateSupport: listEquipe[index].endDateSupport,
        valid: val,
      });
      await equipmentData.save();
      ListAddetEquipment.push(equipmentData);
    }
    const updateSite = await Site.findByIdAndUpdate(
      { _id },
      { $push: { listEquipmentSoft: ListAddetEquipment } },
      { new: true }
    ).populate({
      path: "listEquipmentSoft",
      populate: {
        path: "TypeSupport",
        model: "TypeSupport",
      },
    });
    res
      .status(200)
      .json({
        err: false,
        message: "Successful operation !",
        rows: updateSite,
      });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};
