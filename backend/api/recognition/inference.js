const path = require('node:path');
const fs = require('node:fs');
const root = path.join(__dirname, '../../models');
// Catalogue vocabulary for migrations/species lookup. Prediction indices come
// exclusively from pet_recognition_model.json, in the user's training order.
const BREEDS = [
  'Abyssinian','Bengal','Birman','Bombay','British_Shorthair','Egyptian_Mau',
  'Maine_Coon','Persian','Ragdoll','Russian_Blue','Siamese','Sphynx',
  'american_bulldog','american_pit_bull_terrier','basset_hound','beagle','boxer',
  'chihuahua','english_cocker_spaniel','english_setter','german_shorthaired',
  'great_pyrenees','havanese','japanese_chin','keeshond','leonberger',
  'miniature_pinscher','newfoundland','pomeranian','pug','saint_bernard',
  'samoyed','scottish_terrier','shiba_inu','staffordshire_bull_terrier',
  'wheaten_terrier','yorkshire_terrier',
];
let loading;
async function models() {
  if (!loading) loading = (async () => {
    const ort = require('onnxruntime-node');
    const options = { executionProviders: ['cpu'], intraOpNumThreads: 2, interOpNumThreads: 1 };
    const customBreed = await require('./custom-breed').load(root,ort,options);
    const general = await ort.InferenceSession.create(path.join(root, 'mobilenetv2-12.onnx'), options);
    const labels = JSON.parse(fs.readFileSync(path.join(root, 'imagenet-classes.json'), 'utf8'));
    if (!Array.isArray(labels) || labels.length !== 1000) throw Error('Invalid ImageNet labels');
    return { ort, customBreed, general, labels };
  })().catch(error => { loading = null; throw error; });
  return loading;
}
function softmax(values) {
  const maximum = Math.max(...values);
  const exp = Array.from(values, v => Math.exp(v - maximum));
  const sum = exp.reduce((a,b) => a+b, 0);
  return exp.map(v => v / sum);
}
async function tensor(buffer, ort, general = false) {
  const sharp = require('sharp');
  let image = sharp(buffer, { limitInputPixels: 25000000 }).rotate().flatten({ background: '#ffffff' }).toColourspace('srgb').removeAlpha();
  if (general) {
    const resized = await image.resize(256, 256, { fit: 'outside', kernel: 'cubic' }).toBuffer();
    const meta = await sharp(resized).metadata();
    image = sharp(resized).extract({ left: Math.floor((meta.width-224)/2), top: Math.floor((meta.height-224)/2), width: 224, height: 224 });
  }
  else image = image.resize(224, 224, { fit: 'fill', kernel: 'cubic' });
  const { data, info } = await image.raw().toBuffer({ resolveWithObject: true });
  if (info.channels !== 3) throw Error('Expected RGB image');
  const values = new Float32Array(3 * 224 * 224);
  const mean = [0.485,0.456,0.406], std = [0.229,0.224,0.225];
  for (let i=0; i<224*224; i++) for (let c=0; c<3; c++) values[c*224*224+i] = (data[i*3+c]/255-mean[c])/std[c];
  return new ort.Tensor('float32', values, [1,3,224,224]);
}
function speciesForIndex(index) {
  // ImageNet-1K's published category ordering. No renormalisation over pet classes.
  if (index >= 151 && index <= 268) return 'dog';
  if (index >= 281 && index <= 285) return 'cat';
  if ((index >= 7 && index <= 24) || (index >= 80 && index <= 100) || (index >= 127 && index <= 146)) return 'bird';
  return null;
}
function title(value) { return value.replaceAll('_',' ').replace(/\b\w/g, c => c.toUpperCase()); }
async function recognize(buffer) {
  const { ort, customBreed, general, labels } = await models();
  const generalOutput = await general.run({ [general.inputNames[0]]: await tensor(buffer, ort, true) });
  const generalScores = softmax(generalOutput[general.outputNames[0]].data);
  const indices = generalScores.map((_,i) => i).sort((a,b) => generalScores[b]-generalScores[a]);
  const index = indices[0];
  let species = speciesForIndex(index);
  const dogGeneralMass = generalScores.reduce((sum, score, i) => (speciesForIndex(i) === 'dog' ? sum + score : sum), 0);
  const catGeneralMass = generalScores.reduce((sum, score, i) => (speciesForIndex(i) === 'cat' ? sum + score : sum), 0);
  if (!species) {
    if (dogGeneralMass >= 0.4 && dogGeneralMass >= catGeneralMass) species = 'dog';
    else if (catGeneralMass >= 0.4) species = 'cat';
  }
  const base = { model_version: customBreed.metadata.version, species, species_confident: false, status: 'uncertain', candidates: [], note: 'AI suggestions can be wrong, especially for mixed or unsupported breeds. Confirm the animal and breed manually.' };
  const speciesScore = species ? generalScores.reduce((sum, score, i) => (speciesForIndex(i) === species ? sum + score : sum), 0) : 0;
  if (!species || (generalScores[index] < 0.25 && speciesScore < 0.4)) return base;
  const speciesConfident = speciesScore >= 0.5;
  if (species === 'bird') {
    const candidates = indices.filter(i => speciesForIndex(i) === 'bird').slice(0,3).map(i => ({ label: title(labels[i].split(',')[0]), species: 'bird', score: Number(generalScores[i].toFixed(4)) }));
    return { ...base, model_version:'imagenet-mobilenetv2-birds-v1', species_confident: speciesConfident, status: generalScores[index] >= 0.5 ? 'suggested' : 'uncertain', candidates, note: 'Limited bird species coverage from ImageNet; varieties and ancestry are not identified. Scores are model outputs, not verified probabilities.' };
  }
  const result = await require('./custom-breed').predict(buffer,ort,customBreed);
  const dogConfidence = result.scores.reduce((sum, score, i) => (result.labels[i].species === 'dog' ? sum + score : sum), 0);
  const catConfidence = result.scores.reduce((sum, score, i) => (result.labels[i].species === 'cat' ? sum + score : sum), 0);
  const effectiveSpecies = (dogConfidence >= 0.7 && dogConfidence >= catConfidence)
    ? 'dog'
    : (catConfidence >= 0.7 ? 'cat' : species);
  const order = result.scores.map((_,i)=>i).sort((a,b)=>result.scores[b]-result.scores[a]);
  const candidates = order.filter(i=>result.labels[i].species===effectiveSpecies).slice(0,3).map(i=>({
    label:title(result.labels[i].breed),species:effectiveSpecies,score:Number(result.scores[i].toFixed(4)),
  }));
  const probabilities = result.scores.map(v => Number(v.toFixed(6)));
  const confident = result.scores[order[0]]>=0.6 && result.labels[order[0]].species===effectiveSpecies;
  return {
    ...base,
    species: effectiveSpecies,
    species_confident: speciesConfident || dogConfidence >= 0.7 || catConfidence >= 0.7,
    status: confident ? 'suggested' : 'uncertain',
    candidates,
    probabilities,
    dog_confidence: Number(dogConfidence.toFixed(4)),
    cat_confidence: Number(catConfidence.toFixed(4)),
  };
}
module.exports = { recognize, softmax, speciesForIndex, BREEDS };
