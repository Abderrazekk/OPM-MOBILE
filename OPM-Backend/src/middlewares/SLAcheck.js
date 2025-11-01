const { sendMail } = require('../controllers/emailController');
const Ticket = require('../models/ticketModel');

const checkSLA = async (id) => {
  try {
    const ticket = await Ticket.findById(id).populate('technicienId'); // Populate to get full technician info
    if (ticket.status === "Assigned") {
      ticket.isExpired = true;
      await ticket.save();

      if (ticket.technicienId && Array.isArray(ticket.technicienId)) {
        for (const technician of ticket.technicienId) {
          if (technician.email) {
            await sendMail(
              technician.email,
              'SLA Warning: Assigned Ticket Passed SLA',
              `Dear ${technician.firstName + technician.lastName},

              This is a reminder that you have an assigned ticket that has passed the SLA timeframe. Please check your tickets in the OPM system as soon as possible and take any necessary action.

              Ticket Number: ${ticket.number}

              Thank you for your prompt attention to this matter.

              Best regards,
              Support Team`
            );
          }
        }
      }
    }
  } catch (error) {
    console.error('Error occurred while checking SLA:', error);
  }
};

module.exports = checkSLA;
