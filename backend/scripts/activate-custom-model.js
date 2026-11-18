const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const {validateMetadata} = require('../api/recognition/custom-breed');
const root = path.join(__dirname,'../models');
const sha = file => crypto.createHash('sha256').update(fs.readFileSync(path.join(root,file))).digest('hex');
function main() {
  const labelArg = process.argv.indexOf('--labels');
  if (labelArg < 0 || !process.argv[labelArg+1] || !process.argv.includes('--resize=bilinear_half_pixel')) {
    throw Error('Usage: node scripts/activate-custom-model.js --labels CLASS_NAMES.json --resize=bilinear_half_pixel (only when this matches training preprocessing)');
  }
  const labelFile = process.argv[labelArg+1];
  let labels = JSON.parse(fs.readFileSync(labelFile,'utf8'));
  if (labels.class_names) labels=labels.class_names;
  else if (labels.class_indices) labels=labels.class_indices;
  if (!Array.isArray(labels)) {
    const entries = Object.entries(labels);
    if (entries.some(([,index])=>!Number.isInteger(index)) || new Set(entries.map(([,index])=>index)).size!==entries.length) throw Error('Invalid class_indices mapping');
    entries.sort((a,b)=>a[1]-b[1]);
    if (entries.some(([,index],i)=>index!==i)) throw Error('Class indices must start at zero without gaps');
    labels=entries.map(([name])=>name);
  }
  const known = require('../api/recognition/inference').BREEDS;
  labels=labels.map(label=>{
    if (typeof label!=='string') return label;
    const index=known.findIndex(name=>name.toLowerCase().replaceAll('_',' ')===label.toLowerCase().replaceAll('_',' '));
    if (index<0) throw Error(`Supply an explicit breed/species object for unfamiliar label: ${label}`);
    return {breed:label,species:index<12?'cat':'dog'};
  });
  const exported=JSON.parse(fs.readFileSync(path.join(root,'pet_recognition_model.export.json'),'utf8'));
  const parity=JSON.parse(fs.readFileSync(path.join(root,'pet_recognition_model.parity-report.json'),'utf8'));
  const sourceHash=sha('pet_recognition_model.keras'), onnxHash=sha('pet_recognition_model.onnx');
  if (sourceHash!==exported.source_sha256 || onnxHash!==exported.export_sha256 || parity.onnx_sha256!==onnxHash || !parity.passed) throw Error('Source/export checksums or numerical parity do not match');
  const metadata=validateMetadata({
    version:`custom-pet-recognition-${sourceHash.slice(0,12)}`,
    source:'user-trained Keras model',source_sha256:sourceHash,onnx_sha256:onnxHash,
    label_source:path.basename(labelFile),
    input:{width:exported.input_shape[2],height:exported.input_shape[1],layout:'NHWC',dtype:'float32',range:[0,255],normalization:'embedded',resize:'bilinear_half_pixel'},
    output:'probabilities',labels,
    reported_test_accuracy:exported.reported_test_accuracy,
    accuracy_note:'Training test accuracy supplied by the user; not an app-wide accuracy measurement.',
  });
  const target=path.join(root,'pet_recognition_model.json');
  fs.writeFileSync(target+'.tmp',JSON.stringify(metadata,null,2)+'\n');
  fs.renameSync(target+'.tmp',target);
  const manifestFile=path.join(root,'manifest.json');
  let manifest=fs.existsSync(manifestFile)?JSON.parse(fs.readFileSync(manifestFile,'utf8')):[];
  const customFiles=['pet_recognition_model.keras','pet_recognition_model.onnx','pet_recognition_model.json'];
  manifest=manifest.filter(entry=>!customFiles.includes(entry.file));
  for(const file of customFiles) manifest.push({file,source:'user-trained model',sha256:sha(file),bytes:fs.statSync(path.join(root,file)).size});
  fs.writeFileSync(manifestFile,JSON.stringify(manifest,null,2)+'\n');
  console.log(`Custom model configured with ${labels.length} supplied labels. Restart the backend to load it.`);
}
try { main(); } catch(error) { console.error(error.message);process.exitCode=1; }
