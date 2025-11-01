const TypeSupport = require("../models/typeSupportModel");
const File = require("../models/fileModel");
const { SERVER_URL } = require("../config/config");
const Contract = require("../models/contractModel");

// const Site = require('../models/siteModel');

//create contract
exports.createTypeSupport = async (req, res) => {
  try {
    console.log("Received files:", req.files);
    console.log("Received body:", req.body);

    if (!req.files || req.files.length === 0) {
      return res.status(400).json({ err: true, message: "No logo uploaded" });
    }

    const files = req.files[0];
    const newFile = File({
      fileName: files.filename,
      path: `${SERVER_URL}/api/uploads/${files.filename}`,
      title: files.originalname.toString(),
    });

    const savedFile = await newFile.save();
    const typesupport = await TypeSupport.create({
      supportName: req.body.supportName,
      supportEmail: req.body.supportEmail,
      logo: savedFile._id,
    });

    res.status(200).json({
      err: false,
      message: "Created successfully!",
      rows: await TypeSupport.findById(typesupport._id).populate("logo"),
    });
  } catch (error) {
    console.error("Create error:", error);
    res.status(500).json({
      err: true,
      message: error.message,
      stack: process.env.NODE_ENV === "development" ? error.stack : undefined,
    });
  }
};

exports.updateTypeSupport = async (req, res) => {
  try {
    const { _id, supportName, supportEmail } = req.body;
    const updateData = { 
      supportName, 
      supportEmail 
    };

    // Handle file upload if present
    if (req.files && req.files.length > 0) {
      const file = req.files[0];

      const existingSupport = await TypeSupport.findById(_id);
      if (existingSupport.logo) {
        await File.findByIdAndDelete(existingSupport.logo);
      }
      
      // Create new File document
      const newFile = new File({
        fileName: file.filename,
        path: `${SERVER_URL}/api/uploads/${files.filename}`,
        title: file.originalname
      });
      const savedFile = await newFile.save();
      
      updateData.logo = savedFile._id;
    }

    // Update TypeSupport with potential new logo
    const updatedSupport = await TypeSupport.findByIdAndUpdate(
      _id,
      updateData,
      { new: true }
    ).populate({
      path: 'logo',
      model: 'File'
    });

    if (!updatedSupport) {
      return res.status(404).json({
        err: true,
        message: "TypeSupport not found"
      });
    }

    res.status(200).json({
      err: false,
      message: "TypeSupport updated successfully",
      rows: updatedSupport
    });

  } catch (error) {
    console.error("Update error:", error);
    res.status(500).json({
      err: true,
      message: error.message,
      stack: process.env.NODE_ENV === 'development' ? error.stack : undefined
    });
  }
};

// Ensure other methods like delete and getAll also work as needed.

// equipmentName version constructure
exports.deleteTypeSupport = async (req, res) => {
  try {
    const typesupport = await TypeSupport.findOneAndDelete({
      _id: req.body._id,
    });
    if (!typesupport) {
      return res
        .status(404)
        .json({ err: true, message: "No (data,operation) (found,done) ! " });
    }
    res
      .status(200)
      .json({
        err: false,
        message: "Successful operation !",
        rows: typesupport,
      });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};
exports.getAllTypeSupportforContract = async (req, res) => {
  try {
    const { contractId } = req.params;
    const contract = await Contract.findById(contractId).populate(
      "typeSupport.type"
    );
    if (!contract) {
      return res.status(404).json({ err: true, message: "Contract not found" });
    }
    const typeSupportIds = contract.typeSupport.map((support) => support.type);
    const typesupport = await TypeSupport.find({
      _id: { $in: typeSupportIds },
    }).populate({
      path: "logo",
      model: "File",
    });

    res
      .status(200)
      .json({
        err: false,
        message: "Successful operation!",
        rows: typesupport,
      });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};

exports.getAllTypeSupport = async (req, res) => {
  try {
    const typesupport = await TypeSupport.find().populate({
      path: "logo",
      model: "File",
      select: "path",
    });
    res
      .status(200)
      .json({
        err: false,
        message: "Successful operation !",
        rows: typesupport,
      });
  } catch (error) {
    res.status(500).json({ err: true, message: error.message });
  }
};
