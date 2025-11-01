//================================= badelet hajeeet

const express = require("express");
const router = express.Router();
const axios = require("axios");
const upload = require("../middlewares/fileMiddleware");
const chatController = require("../controllers/chatController");

router.post("/sendMessageToChat/:id", upload.array("files"), (req, res) =>
  chatController.sendMessageToChat(req, res)
);
router.get("/getChatForTicket/:id", chatController.getChatForTicket);
//
router.post("/ask", async (req, res) => {
  try {
    const { message, ticketId, userId } = req.body;

    // Add validation
    if (!message || !ticketId || !userId) {
      return res.status(400).json({ error: "Missing required fields" });
    }

    // Call Python service
    const response = await axios.post(
      "http://localhost:8000/chat",
      {
        message: message,
        user_id: userId,
        ticket_id: ticketId,
      },
      {
        timeout: 10000, // Add timeout
      }
    );

    // Successful response
    res.json({
      response: response.data.response,
      sources: response.data.sources || [],
    });
  } catch (error) {
    console.error("Chat error:", error);

    // Improved error handling
    const status = error.response?.status || 500;
    const message = error.response?.data?.detail || "Chat service unavailable";

    res.status(status).json({
      error: message,
      code: error.code || "CHAT_SERVICE_ERROR",
    });
  }
});

module.exports = router;
