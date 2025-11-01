//================================= zedet hajeeet

const socketIo = require("socket.io");
let io;
let sockets = [];

function initSocket(server) {
  io = require("socket.io")(server, {
    // Initialize and assign
    cors: {
      origin: "*",
      methods: "*",
      credentials: true,
    },
  });
  io.on("connection", (socket) => {
    socket.on("register-user", (userId) => {
      sockets.push({ user: userId, socket: socket.id });
      // console.log(sockets)
    });

    // Handle ticket room subscriptions
    socket.on("join-ticket", (ticketId) => {
      socket.join(`ticket-${ticketId}`);
    });

    socket.on("disconnect", () => {
      // console.log("A user disconnected: ", socket.id);
      sockets = sockets.filter((s) => s.socket !== socket.id);
      // console.log(sockets)
    });
  });
  return io; // Return the io instance
}

function getIO() {
  if (!io) throw new Error("Socket.io not initialized!");
  return io;
}

function notifyUser(users, object, eventTitle) {
  try {
    const filtredSockets = sockets.filter((socket) =>
      users.includes(socket.user)
    );
    if (filtredSockets.length !== 0) {
      // Emit an event to all filtered sockets
      for (let i = 0; i < filtredSockets.length; i++) {
        io.to(filtredSockets[i].socket).emit(eventTitle, object);
        // console.log('Event emitted to:', filtredSockets[i].socket);
      }
    }
  } catch (error) {
    console.error("Error in notifyUser:", error);
  }
}

module.exports = { initSocket, getIO, notifyUser };
