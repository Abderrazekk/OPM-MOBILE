const express = require("express");
const router = express.Router();
const vistepreventiveController = require('../controllers/vistepreventiveController');

router.get('/getlistvisiteprevForAdmin', vistepreventiveController.getAllVisite);
router.get('/getlistvisiteprevForClient/:id', vistepreventiveController.getAllVisiteClient);
router.get('/getlistvisiteprevForTech/:id', vistepreventiveController.getAllVisiteTech);
router.get('/getOneVisitePrevBayId/:_id', vistepreventiveController.getOneVis);

//***************************** */
router.delete('/deleteVisitePrev/:_id', vistepreventiveController.deleteVisitePrev);
// Ensure the route is properly defined
router.post('/createRapport', vistepreventiveController.createRapportPdf);

module.exports = router;