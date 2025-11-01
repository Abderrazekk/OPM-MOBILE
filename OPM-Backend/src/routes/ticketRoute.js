const express = require("express");
const router = express.Router();
const ticketController = require('../controllers/ticketController');
const upload = require('../middlewares/fileMiddlewareAny');
const authController = require('../controllers/authController'); 

//====================== ticket routes =============================
router.post('/createTicket', upload.array('files'), ticketController.createTicket);
router.get('/getAllTickets', ticketController.getAllTickets);
router.post('/getAllTicketsDashboard', ticketController.getAllTicketsDashboard);
router.get('/getAverageTicketTime', ticketController.getAverageTicketTime);
router.get('/getAllTicketByClient/:clientId', ticketController.getAllTicketByClient);
router.get('/getAllTicketByTech/:techId', ticketController.getAllTicketByTech);
router.get('/getAllTicketByClientManager/:clientId', ticketController.getAllTicketByClientManager);
router.get('/getAllTicketByContract/:contractId', ticketController.getAllTicketByContract);
router.get('/getAllTicketByUser/:_id', ticketController.getAllTicketByUser);
router.put('/updateTicket', upload.array('files'), ticketController.updateTicket);
router.put('/manageTicket', upload.array('files'), ticketController.manageTicket);
router.put(
  '/assignTicket', 
  authController.verifyToken, // Middleware ajouté ici
  ticketController.assignTicket
);
router.put('/deleteTicket', ticketController.deleteTicket);
//====================== ticket files =============================
router.post('/uploadFilesToticket', upload.array('files'), ticketController.uploadFilesToticket);
router.post('/saveSolution',upload.array('files'), ticketController.saveSolution);
router.post('/createRapport', ticketController.createRapportPdf);
router.post('/deleteRapport', ticketController.deleteRapport);
router.post('/validateSolution', ticketController.validateSolution);
router.get('/getSolutionForTicket/:ticketId', ticketController.getSolutionForTicket);
router.post('/addRapportTicket', ticketController.addRapportTicket);
router.patch('/AffecteTechnicienToTicket', ticketController.affecteTechnicienToTicket);
router.get('/getTicketByStatusAndClient/:_id/:status', ticketController.getTicketByStatus);
router.get('/getTicketById/:id', ticketController.getTicketById);
router.get('/getAllTicketByClientId/:_id', ticketController.getAllTicketByClientId);

//====================== statistics =============================
router.get('/topTechnicians', ticketController.getTopTechniciansByTickets);
router.get('/recentStatusUpdated', ticketController.getRecentStatusUpdatedTickets);
router.post('/byDate', ticketController.getTicketsByDate); 

//====================== knowledge base =============================
router.get("/resolvedTickets", ticketController.getAllResolvedTickets);


// Route to check if a user is a team leader for a specific contract
router.get('/isTeamLeader/:contractId/:userId', async (req, res) => {
  try {
    const { contractId, userId } = req.params;
    const isLeader = await ticketController.isUserTeamLeader(userId, contractId);
    
    res.status(200).json({ 
      err: false, 
      isTeamLeader: isLeader 
    });
  } catch (error) {
    res.status(500).json({ 
      err: true, 
      message: error.message 
    });
  }
});

module.exports = router;    




