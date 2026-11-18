const fs = require('node:fs');
const path = require('node:path');

function validateMetadata(metadata) {
  if (metadata.input?.layout !== 'NHWC' || metadata.input?.dtype !== 'float32' ||
      ![224,300].includes(metadata.input?.width) || metadata.input?.height !== metadata.input?.width ||
      metadata.input?.range?.join(',') !== '0,255' ||
      metadata.input?.normalization !== 'embedded' ||
      metadata.input?.resize !== 'bilinear_half_pixel' ||
      metadata.output !== 'probabilities' || !Array.isArray(metadata.labels) ||
      metadata.labels.length !== 37) throw Error('Invalid custom breed model metadata');
  const names = new Set();
  for (const label of metadata.labels) {
    if (typeof label.breed !== 'string' || !label.breed.trim() ||
        !['cat','dog'].includes(label.species) || names.has(label.breed.toLowerCase())) {
      throw Error('Breed labels must be unique and include cat/dog species in output order');
    }
    names.add(label.breed.toLowerCase());
  }
  return metadata;
}

async function load(root, ort, options) {
  const metadata = validateMetadata(JSON.parse(fs.readFileSync(path.join(root, 'pet_recognition_model.json'), 'utf8')));
  const filename = path.join(root, 'pet_recognition_model.onnx');
  if (!/^[a-f0-9]{64}$/.test(metadata.onnx_sha256 || '') ||
      require('node:crypto').createHash('sha256').update(fs.readFileSync(filename)).digest('hex') !== metadata.onnx_sha256) {
    throw Error('Custom breed model checksum does not match its metadata');
  }
  const session = await ort.InferenceSession.create(filename, options);
  return { metadata, session };
}

// TensorFlow bilinear resize uses half-pixel centres and, by default, no
// antialiasing. Keep floats after interpolation; do not round back to uint8.
function resizeRgb(data, width, height, targetWidth = 224, targetHeight = 224) {
  const result = new Float32Array(targetWidth * targetHeight * 3);
  for (let y=0; y<targetHeight; y++) {
    const sy = Math.max(0, Math.min(height-1, (y+0.5)*height/targetHeight-0.5));
    const y0 = Math.floor(sy), y1 = Math.min(y0+1,height-1), dy = sy-y0;
    for (let x=0; x<targetWidth; x++) {
      const sx = Math.max(0, Math.min(width-1, (x+0.5)*width/targetWidth-0.5));
      const x0 = Math.floor(sx), x1 = Math.min(x0+1,width-1), dx = sx-x0;
      for (let c=0; c<3; c++) {
        const top = data[(y0*width+x0)*3+c]*(1-dx)+data[(y0*width+x1)*3+c]*dx;
        const bottom = data[(y1*width+x0)*3+c]*(1-dx)+data[(y1*width+x1)*3+c]*dx;
        result[(y*targetWidth+x)*3+c] = top*(1-dy)+bottom*dy;
      }
    }
  }
  return result;
}

async function predict(buffer, ort, model) {
  const sharp = require('sharp');
  const { data, info } = await sharp(buffer, { limitInputPixels: 25000000 })
    .toColourspace('srgb').removeAlpha()
    .raw().toBuffer({ resolveWithObject:true });
  if (info.channels !== 3) throw Error('Expected RGB image');
  const {width,height} = model.metadata.input;
  const input = resizeRgb(data,info.width,info.height,width,height);
  const outputs = await model.session.run({ [model.session.inputNames[0]]:new ort.Tensor('float32',input,[1,height,width,3]) });
  const scores = Array.from(outputs[model.session.outputNames[0]].data);
  if (scores.length !== model.metadata.labels.length || scores.some(v=>!Number.isFinite(v)||v<0||v>1) ||
      Math.abs(scores.reduce((a,b)=>a+b,0)-1)>0.001) throw Error('Invalid custom breed probabilities');
  // The Keras Dense output already includes softmax. Never apply it again.
  return { scores, labels:model.metadata.labels };
}
module.exports = { load, predict, resizeRgb, validateMetadata };
