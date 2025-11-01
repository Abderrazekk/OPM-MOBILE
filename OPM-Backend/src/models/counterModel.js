const mongoose = require("mongoose");

const CounterSchema = new mongoose.Schema({
  name: { 
    type: String, 
    required: true,
    unique: true // Add uniqueness constraint
  },
  sequence_value: { 
    type: Number, 
    required: true,
    default: 0 // Add default value
  },
});

const Counter = mongoose.model("Counter", CounterSchema);
module.exports = Counter;