//================================= badelet hajeeet

const { Chat, ChatMessage } = require("../models/chatModel");
const Ticket = require("../models/ticketModel");
const File = require("../models/fileModel");
const { SERVER_URL } = require("../config/config");
const Notification = require("../models/notificationModel");
const { notifyUser } = require("../../socket");

exports.getChatForTicket = async (req, res) => {
  try {
    const { id: ticketId } = req.params;
    const ticket = await Ticket.findById(ticketId).populate({
      path: "chat",
      populate: [
        {
          path: "messages",
          model: "ChatMessage",
          populate: [
            {
              path: "sender",
              model: "User",
              populate: {
                path: "image",
                model: "File",
              },
            },
            {
              path: "listOfFiles",
              model: "File",
            },
          ],
        },
      ],
    });

    if (!ticket) {
      return res.status(404).json({ message: "Ticket not found" });
    }

    res.status(200).json(ticket.chat);
  } catch (error) {
    res.status(500).json({ message: "Error fetching chat", error });
  }
};

exports.sendMessageToChat = async (req, res) => {
  try {
    // Get io instance from request
    const io = req.io;
    if (!io) {
      throw new Error("Socket.io instance not available");
    }

    const { id: ticketId } = req.params;
    const { senderId, message } = req.body;

    // Validate inputs
    const hasMessage = message && message.trim() !== "";
    const hasFiles = req.files && req.files.length > 0;

    if (!ticketId || !senderId) {
      return res.status(400).json({
        message: "Missing required parameters: ticketId or senderId",
      });
    }

    if (!hasMessage && !hasFiles) {
      return res.status(400).json({
        message: "Message or file attachment required",
      });
    }

    // Fetch the ticket
    const ticket = await Ticket.findById(ticketId)
      .populate("clientId")
      .populate("technicienId");

    if (!ticket) {
      return res.status(404).json({ message: "Ticket not found" });
    }

    const chat = await Chat.findById(ticket.chat);
    if (!chat) {
      return res
        .status(404)
        .json({ message: "Chat not found for this ticket" });
    }

    // Create new message
    const newMessage = new ChatMessage({
      sender: senderId,
      message: message,
    });

    // Handle file attachments
    if (req.files && req.files.length > 0) {
      const uploadedFiles = [];

      for (const file of req.files) {
        const newFile = new File({
          fileName: file.filename,
          // Fix: Use '/api/uploads' instead of file.destination
          path: `${SERVER_URL}/api/uploads/${file.filename}`,
          title: file.originalname,
        });
        await newFile.save();
        uploadedFiles.push(newFile);
      }

      newMessage.listOfFiles = uploadedFiles;
    }

    // Save message
    const savedMessage = await newMessage.save();

    // Add to chat
    chat.messages.push(savedMessage);
    await chat.save();

    // Populate message for response and emitting
    const populatedMessage = await ChatMessage.findById(savedMessage._id)
      .populate("sender", "_id firstName")
      .populate("listOfFiles");

    // Emit to socket room
    io.to(`ticket-${ticketId}`).emit(
      `chat-${ticketId}`,
      populatedMessage.toObject()
    );

    // Send success response immediately
    res.status(201).json({
      message: "Message sent successfully",
      data: populatedMessage,
    });

    // Background notification processing
    setTimeout(async () => {
      try {
        const usersToNotify = [
          ticket.clientId._id.toString(),
          ...ticket.technicienId.map((tech) => tech._id.toString()),
        ].filter((userId) => userId !== senderId.toString());

        const notifications = usersToNotify.map((userId) => {
          return new Notification({
            recipient: userId,
            message: `New message from ${populatedMessage.sender.firstName} in ticket #${ticket.number}: "${message}"`,
            ticketId: ticket._id,
            type: "chat-message",
          });
        });

        const savedNotifications = await Notification.insertMany(notifications);

        savedNotifications.forEach((notification) => {
          const notificationPayload = {
            ticketId: ticket._id,
            senderId: senderId,
            _id: notification._id,
            read: false,
            type: "chat-message",
            message: notification.message,
          };
          notifyUser(
            notification.recipient,
            notificationPayload,
            "chat-message"
          );
        });
      } catch (notifyError) {
        console.error("Background notification error:", notifyError);
      }
    }, 0);
  } catch (error) {
    console.error("Message sending error:", error);
    res.status(500).json({
      message: "Error sending message",
      error: error.message,
    });
  }
};
