const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const root = path.join(__dirname,'../models');
async function main() {
  const ort = require('onnxruntime-node');
  const filename = process.argv[2] ? path.resolve(process.argv[2]) : path.join(root,'pet_recognition_model.onnx');
  const stem = filename.replace(/\.onnx$/i,'');
  const session = await ort.InferenceSession.create(filename,{executionProviders:['cpu'],intraOpNumThreads:2});
  const binary = fs.readFileSync(stem+'.parity-inputs.bin');
  const input = new Float32Array(binary.buffer,binary.byteOffset,binary.byteLength/4);
  const references = JSON.parse(fs.readFileSync(stem+'.parity-outputs.json','utf8'));
  const exported = JSON.parse(fs.readFileSync(stem+'.export.json','utf8'));
  const shape = exported.input_shape;
  const width = shape.slice(1).reduce((a,b)=>a*b,1), results = [];
  for (let i=0;i<references.length;i++) {
    const actual = (await session.run({[session.inputNames[0]]:new ort.Tensor('float32',input.slice(i*width,(i+1)*width),shape)}))[session.outputNames[0]].data;
    if (actual.length !== references[i].length) throw Error('Output size changed during conversion');
    const maxError = Math.max(...Array.from(actual,(v,j)=>Math.abs(v-references[i][j])));
    const argmax = values => Array.from(values).reduce((best,v,j)=>v>values[best]?j:best,0);
    results.push({max_absolute_error:maxError,same_top_class:argmax(actual)===argmax(references[i])});
  }
  const report = {
    onnx_sha256:crypto.createHash('sha256').update(fs.readFileSync(filename)).digest('hex'),
    cases:results, passed:results.every(r=>r.max_absolute_error<=0.0001&&r.same_top_class),
  };
  fs.writeFileSync(stem+'.parity-report.json',JSON.stringify(report,null,2)+'\n');
  console.log(JSON.stringify(report,null,2));
  await session.release();
  if (!report.passed) throw Error('Keras-to-ONNX prediction parity failed');
}
main().catch(error=>{console.error(error.message);process.exitCode=1});
