import mongoose from "mongoose";
await mongoose.connect("mongodb://localhost:27017/librairie");

const livreSchema = new mongoose.Schema({
  _id:        String,
  titre:      { type: String, required: true },
  auteurs:    [String],
  année:      { type: Number, min: 1450 },
  prix:       { valeur: { type: Number, min: 0 }, devise: String },
  catégories: [String],
  stock:      { type: Number, default: 0 },
});
const Livre = mongoose.model("Livre", livreSchema, "livres");

const pasChers = await Livre.find({ "prix.valeur": { $lt: 30 } })
                            .sort({ "prix.valeur": 1 })
                            .select("titre prix");
console.log(pasChers);
await mongoose.disconnect();
