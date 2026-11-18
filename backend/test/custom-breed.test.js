const { test } = require('node:test');
const assert = require('node:assert/strict');
const { resizeRgb, validateMetadata, predict } = require('../api/recognition/custom-breed');
const labels = Array.from({length:37},(_,i)=>({breed:`Breed ${i}`,species:i<12?'cat':'dog'}));
const metadata = { input:{layout:'NHWC',dtype:'float32',width:224,height:224,range:[0,255],normalization:'embedded',resize:'bilinear_half_pixel'},output:'probabilities',labels };

test('custom model requires explicit ordered labels and embedded preprocessing metadata', () => {
  assert.equal(validateMetadata(metadata),metadata);
  for (const invalid of [
    {...metadata,labels:[]},
    {...metadata,input:{...metadata.input,normalization:'imagenet'}},
    {...metadata,labels:labels.map((v,i)=>i===1?labels[0]:v)},
    {...metadata,labels:labels.map((v,i)=>i===0?{...v,species:'bird'}:v)},
  ]) assert.throws(()=>validateMetadata(invalid));
});
test('bilinear preprocessing preserves raw RGB scale and half-pixel centres', () => {
  const resized = resizeRgb(Buffer.from([0,10,20,100,110,120]),2,1,3,1);
  assert.deepEqual(Array.from(resized),[0,10,20,50,60,70,100,110,120]);
  assert.deepEqual(Array.from(resizeRgb(Buffer.from([255,128,64]),1,1,1,1)),[255,128,64]);
});
test('custom prediction passes NHWC raw pixels and preserves existing softmax scores', async () => {
  const sharp = require('sharp');
  const image = await sharp({create:{width:1,height:1,channels:3,background:{r:255,g:128,b:64}}}).png().toBuffer();
  let observed;
  const probabilities = new Float32Array(37); probabilities[0]=0.9; probabilities[1]=0.1;
  const model = {metadata,session:{inputNames:['images'],outputNames:['probabilities'],run:async inputs=>{
    observed=inputs.images; return {probabilities:{data:probabilities}};
  }}};
  const ort = require('onnxruntime-node');
  const result = await predict(image,ort,model);
  assert.deepEqual(observed.dims,[1,224,224,3]);
  assert.deepEqual(Array.from(observed.data.slice(0,3)),[255,128,64]);
  assert.ok(Math.abs(result.scores[0]-0.9)<1e-6);
});
test('EfficientNetB3 metadata uses 300px input rather than the previous 224px size', async () => {
  const large = {...metadata,input:{...metadata.input,width:300,height:300}};
  assert.equal(validateMetadata(large),large);
  const sharp = require('sharp');
  const image = await sharp({create:{width:1,height:1,channels:3,background:{r:10,g:20,b:30}}}).png().toBuffer();
  let shape;
  const model={metadata:large,session:{inputNames:['images'],outputNames:['probabilities'],run:async input=>{
    shape=input.images.dims;return {probabilities:{data:Float32Array.from([1,...Array(36).fill(0)])}};
  }}};
  await predict(image,require('onnxruntime-node'),model);
  assert.deepEqual(shape,[1,300,300,3]);
});
